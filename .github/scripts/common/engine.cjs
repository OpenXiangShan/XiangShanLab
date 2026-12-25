'use strict';

const {BOT, same} = require('./identity.cjs');
const {chinaTime} = require('./form.cjs');
const timing = require('../task-deadline.cjs');

const DAY = 86400000;

function createTaskApi({github, context, config}) {
  const repo = context.repo;
  const {issues, pulls} = github.rest;
  const list = (fn, params) => github.paginate(fn, {...repo, per_page: 100, ...params});
  // Scope the cache to this workflow run so permission changes take effect on the next sync.
  const permissions = new Map();

  async function canWrite(user) {
    if (!user?.login || user.type !== 'User') return false;
    const key = user.login.toLowerCase();
    if (!permissions.has(key)) {
      try {
        const {data} = await github.rest.repos.getCollaboratorPermissionLevel({...repo, username: user.login});
        // GitHub reports Maintain as write and Triage as read in the base permission.
        permissions.set(key, ['write', 'admin'].includes(data.permission));
      } catch (error) {
        if (error.status !== 404) throw error;
        permissions.set(key, false);
      }
    }
    return permissions.get(key);
  }

  // Only decisions from eligible reviewers on or before the merge can count.
  async function getReviews(pr, args, claimant) {
    const reviews = await list(pulls.listReviews, args);
    const eligible = [];
    for (const review of reviews) {
      if (!['APPROVED', 'CHANGES_REQUESTED', 'DISMISSED'].includes(review.state)) continue;
      if (pr.merged && !(Date.parse(review.submitted_at) <= Date.parse(pr.merged_at))) continue;
      if (!same(review.user?.login, claimant) && await canWrite(review.user)) eligible.push(review);
    }
    return eligible;
  }

  return {
    canWrite,
    async inspect(s, n) {
      const args = {...repo, pull_number: n};
      const {data: pr} = await pulls.get(args);
      const files = await list(pulls.listFiles, args);
      const task = {...s.spec, number: s.number, claimant: s.claimant};
      const options = {
        pr, files, task, repo: `${repo.owner}/${repo.repo}`,
        defaultBranch: context.payload.repository.default_branch,
      };
      const errors = config.validate(options);
      if (errors.length) return {errors, pr};
      const eligible = await getReviews(pr, args, s.claimant);
      const summary = config.summarize({
        reviews: eligible, head: pr.head.sha, claimant: s.claimant, maintainers: eligible.map(r => r.user.login),
        files, task,
      });
      return {errors, pr, summary};
    },
    async label(issue, status) {
      // Patch only our own labels. Never replace a maintainer's unrelated labels.
      const params = {...repo, issue_number: issue.number};
      const current = issue.labels.map(l => l.name);
      const desired = config.desiredLabels(status, issue);
      const missing = desired.filter(name => !current.includes(name));
      if (missing.length) await issues.addLabels({...params, labels: missing});
      for (const name of current) {
        if (config.isManagedLabel(name, issue) && !desired.includes(name)) {
          await issues.removeLabel({...params, name});
        }
      }
    },
    async process(number, now = Date.now()) {
      const params = {...repo, issue_number: number};
      const {data: issue} = await issues.get(params);
      // Neither a workflow label nor a copied form gives permission to manage an issue.
      if (!config.isTask(issue) || !(await canWrite(issue.user))) return;
      const policy = config.forIssue ? config.forIssue(issue, getReviews) : config;
      if (policy.labelOnly) return this.label(issue, null);
      const comments = await list(issues.listComments, params);
      const {comment, state: s, wrongKind} = config.record(comments, number, policy.kind);
      if (wrongKind) {
        const warning = '任务类型已改变，自动流转暂停。请发布人恢复原任务的标题前缀。';
        if (!comment.body.includes(warning)) {
          await issues.updateComment({...repo, comment_id: comment.id, body: comment.body + '\n\n' + warning});
        }
        return this.label(issue, 'invalid');
      }
      if (!comment && issue.state !== 'open') return;
      if (!s.kind) s.kind = policy.kind;
      const cursor = s.cursor;
      const {delivery} = policy;
      const post = body => issues.createComment({...params, body});
      if (!s.receipt) {
        const {errors, spec} = await policy.parseForm(issue.body, issue, s);
        if (s.claimant && s.spec?.fingerprint !== spec.fingerprint) {
          errors.push('认领后任务内容发生变化，验收已暂停。请维护者恢复原表单；如需改范围，请退领后再修改。');
        }
        if (issue.state === 'closed' && !s.claimant) {
          await this.label(issue, null);
          return;
        }
        if (!s.claimant) s.spec = errors.length ? undefined : spec;
        if (!errors.length && s.assigned && issue.assignees.some(a => same(a.login, s.assigned))) {
          await delivery?.prepare(s);
        }
        let submitted;
        // Commands are consumed in order, even when a burst of events is coalesced.
        for (const c of comments) {
          if (c.id <= s.cursor || !c.user?.login || c.user.type === 'Bot' || c.user.login === BOT) continue;
          const text = (c.body || '').trim();
          const custom = delivery?.parseComment(text);
          const command = text.match(/^\/(assign|confirm|unclaim|sync|complete)(?:[ \t]+#([1-9]\d{0,8}))?$/i);
          if (!custom && (!command || (command[2] && command[1].toLowerCase() !== 'complete'))) continue;
          s.cursor = c.id;
          const op = custom?.op || command[1].toLowerCase();
          const actor = c.user.login;
          const mine = same(actor, s.claimant);
          const reply = msg => post(`@${actor} ${msg}`);
          if (op === 'sync') continue;
          if (op === 'unclaim') {
            const refusal = delivery?.unclaimError(s, issue, actor);
            if (refusal) await reply(refusal);
            else if (!s.claimant || s.pr || (!mine && !(await canWrite(c.user)))) await reply('仅认领人或有仓库写权限的成员可在交付前退领。');
            else {
              await post(`@${s.claimant} 已退领，任务重新开放。`);
              delete s.claimant; delete s.due; delete s.reminder; delete s.claimedAt;
              if (issue.assignees?.some(a => same(a.login, s.assigned))) {
                await issues.removeAssignees({...params, assignees: [s.assigned]});
                issue.assignees = issue.assignees.filter(a => !same(a.login, s.assigned));
              }
              delete s.assigned;
              delivery?.reset(s);
            }
            continue;
          }
          if (errors.length) { await reply('请先由发布人修正任务表单。'); continue; }
          if (op === 'assign') {
            if (s.claimant) { await reply(`已有 @${s.claimant} 申请或认领，请选择其他任务。`); continue; }
            if (issue.assignees?.length) { await reply('已有 Assignee，请发布人先核对。'); continue; }
            s.claimant = actor;
            await post(`@${issue.user.login}，@${actor} 请求认领该任务。请回复 \`/confirm\` 确认。`);
          } else if (op === 'confirm') {
            if (!same(actor, issue.user.login)) { await reply('只有任务发布人可以确认认领。'); continue; }
            if (!s.claimant || s.assigned) { await reply('当前没有等待确认的认领请求。'); continue; }
            if (issue.assignees.some(a => !same(a.login, s.claimant))) {
              await reply('该任务已有其他 Assignee，请先核对。'); continue;
            }
            const claimant = s.claimant;
            // GitHub can silently ignore a requested assignee. Verify the assignment before accepting a delivery.
            try {
              if (!issue.assignees.length) await issues.addAssignees({...params, assignees: [claimant]});
              issue.assignees = (await issues.get(params)).data.assignees;
            } catch (err) {
              if (![403, 422].includes(err.status)) throw err;
              issue.assignees = [];
            }
            if (!issue.assignees.some(a => same(a.login, claimant))) {
              await post(`无法指派 @${claimant}，认领未生效。请核对权限后重新评论 \`/assign\`。`);
              delete s.claimant;
              continue;
            }
            s.assigned = claimant;
            s.claimedAt = new Date(now).toISOString();
            if (delivery) {
              const instructions = await delivery.confirm(s);
              await post(`认领已确认：@${claimant}。${instructions}`);
            } else if (policy.usesHours && s.spec?.hours) {
              const deadline = timing.makeRecord(claimant, s.spec.hours, new Date(now));
              s.due = Date.parse(deadline.deadline);
              await post(`<!-- task-assignment:resolved claimant=${claimant} -->\n${timing.recordMarker(deadline)}\n认领已确认：@${claimant}。\n成功认领时间：\`${timing.format(deadline.claimedAt)}\`；预估工时：${s.spec.hours} 小时（每天 8 小时）。\n截止时间（DDL）：\`${timing.format(deadline.deadline)}\`（北京时间 UTC+8）。非工作时间和休息日不计时；认领后修改预估工时不会自动改变此 DDL。`);
            } else {
              await post(`认领已确认：@${claimant}。`);
            }
          } else if (delivery) {
            submitted = await delivery.command({s, issue, actor, delivery: custom, reply, post}) || submitted;
          } else if (op === 'complete') {
            if (!mine || !same(actor, s.assigned) || !issue.assignees.some(a => same(a.login, actor))) {
              await reply('只有已确认的当前 Assignee 可以申请验收。'); continue;
            }
            if (s.pr && !s.prematureMerge) { await reply(`本单已关联 #${s.pr}，请在原 PR 补充或使用 \`/sync\`。`); continue; }
            if (!command[2]) { await reply('请注明交付 PR 号，例如 `/complete #318`。'); continue; }
            try {
              const n = Number(command[2]);
              const info = await this.inspect(s, n);
              if (info.pr.merged) { await reply('交付 PR 已合并，请在合并前申请验收。'); continue; }
              if (info.errors.length) { await reply(info.errors.join('\n\n')); continue; }
              delete s.prematureMerge;
              s.pr = n;
              submitted = info;
            } catch (err) {
              if (err.status !== 404) throw err;
              await reply('找不到该交付 PR，请填写本仓库的 PR 号。');
            }
          }
        }
        s.notice = errors.join('\n\n');
        if (!s.claimant && issue.assignees?.length) s.notice = '已有手动设置的 Assignee。请发布人核对并清除后再开放认领。';
        if (s.assigned && !issue.assignees.some(a => same(a.login, s.claimant))) {
          s.notice = '原认领人已不在 Assignee 中，验收已暂停。请维护者核对指派。';
        }
        if (s.notice) s.status = 'invalid';
        else if (delivery) await delivery.refresh(s, submitted);
        else if (s.pr) {
          const {pr, errors: problems, summary} = submitted ?? await this.inspect(s, s.pr);
          if (pr.state === 'closed' && !pr.merged) {
            s.notice = `#${s.pr} 已关闭且未合并。请重新打开或另提交一个 PR，再申请验收。`;
            delete s.pr; delete s.head; delete s.summary;
            s.status = 'active';
          } else if (problems.length) {
            s.status = 'changes'; s.notice = problems.join('\n\n');
            s.head = pr.head.sha;
            s.summary = {items: [...config.pendingItems], approved: [], ready: false};
          } else {
            const approvedBeforeMerge = s.status === 'ready' && s.head === pr.head.sha;
            s.head = pr.head.sha; s.summary = summary;
            const needsChanges = summary.blocked || summary.items.includes('待补充');
            s.status = summary.ready ? 'ready' : needsChanges ? 'changes' : 'review';
            if (pr.merged) {
              if (approvedBeforeMerge && summary.ready) {
                s.status = policy.mergedStatus || 'completed';
                s.receipt = {points: s.spec.points, mergedAt: pr.merged_at, commit: pr.merge_commit_sha};
              } else {
                s.status = 'invalid';
                s.prematureMerge = true;
                s.notice = '该版本未在合并前完成验收，未生成验收记录。请认领人提交修订 PR，并重新评论 `/complete #新PR号`。';
              }
            }
          }
        } else {
          s.status = s.assigned ? 'active' : s.claimant ? 'pending' : 'available';
          // Only previously confirmed tasks can still have a deadline.
          if (s.due && !s.reminder && s.due - now <= DAY) {
            await post(`@${s.claimant} 本单${s.due > now ? '将在 24 小时内到期' : '已到期'}，请提交交付 PR 或联系维护者。截止：${chinaTime(s.due)}。`);
            s.reminder = true;
          }
        }
      }
      // Keep the original cursor: a coalesced /sync must not consume a follow-up command.
      if (policy.followup && s.status !== 'completed') {
        await policy.followup({s, issue, comments, cursor, now, post, canWrite, rest: github.rest});
      }
      const finished = s.receipt && s.status === 'completed';
      // Persist the receipt before closing. Retries repair labels and closure without creating a second receipt.
      const body = config.renderStatus(s);
      if (!comment) await post(body);
      else if (comment.body !== body) await issues.updateComment({...repo, comment_id: comment.id, body});
      await this.label(issue, s.status);
      if (finished && issue.state !== 'closed') await issues.update({...params, state: 'closed', state_reason: 'completed'});
      if (!finished && s.claimant && issue.state === 'closed') await issues.update({...params, state: 'open'});
      return s;
    },
  };
}

module.exports = {createTaskApi};
