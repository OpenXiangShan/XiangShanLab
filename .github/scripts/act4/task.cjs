'use strict';
const {createHash} = require('node:crypto');
const {DOCUMENTS, validateDelivery, validateBugDelivery, reviewSummary, bugSummary, reviewDir, bugDir} = require('./delivery.cjs');
const BOT = 'github-actions[bot]';
const timing = require('../task-deadline.cjs');
const PREFIX = '[ACT4 Review] ';
const BUG_LABEL = 'bug-task';
const hasBugLabel = issue => (issue.labels || []).some(label =>
  String(typeof label === 'string' ? label : label?.name || '').toLowerCase() === BUG_LABEL);
const isReview = issue => !issue.pull_request && Boolean(issue.title?.startsWith(PREFIX));
const isBugTask = issue => !issue.pull_request && /^\[TASK\]\s+\S/.test(issue.title || '') && hasBugLabel(issue);
const isTask = issue => isReview(issue) || isBugTask(issue);
const CATEGORIES = {
  'review-task': ['Review 评审任务', '0e7490'], issue: ['Issue 调研任务', '3556a8'],
  'bug-task': ['Bug 分析任务', 'b45309'],
};
const COURSE_DIRS = {
  'development-environment': '1-xiangshan-development-environment',
  'programming': '2-xiangshan-programming',
  'riscv-specification': '3-riscv-specification',
  'microarchitecture-analysis': '4-xiangshan-microarchitecture-analysis',
  'scenarios-analysis': '5-xiangshan-scenarios-analysis',
  'debug': '6-xiangshan-debug',
  'NoC': '7-xiangshan-NoC',
  'AI/basic-algorithm': '8-xiangshan-AI',
  'AIA': '9-xiangshan-AIA',
  'security': '10-xiangshan-security',
  'ddr': '11-xiangshan-ddr',
  'verification/uvm': '13-xiangshang-verification',
  'aglie-tools': '14-xiangshan-aglie-tools',
};
function resolveCourse(value) {
  if (Object.hasOwn(COURSE_DIRS, value)) return COURSE_DIRS[value];
  return /^\d+-[A-Za-z0-9-]+$/.test(value || '') ? value : null;
}
const STATUSES = {
  available: ['待认领', '238636'], pending: ['待确认', 'f9d0c4'], active: ['进行中', '0969da'],
  review: ['待验收', '8250df'], changes: ['待补充', 'cc5511'], ready: ['待合并', '1a7f37'],
  completed: ['已完成', '006b75'], invalid: ['待修正', 'b60205'],
};
// Reserve the upstream follow-up label without making it a Review task state.
const LABELS = {...CATEGORIES, ...STATUSES, followup: ['上游跟进', '5319e7']};
function isManaged(name) {
  return typeof name === 'string' && name.startsWith('act4/') && Object.hasOwn(LABELS, name.slice(5));
}
const same = (a,b) => Boolean(a && b) && a.toLowerCase() === b.toLowerCase();
const chinaTime = ms => timing.format(ms) + '（北京时间）';
const names = ['01 香山 RTL 场景分析','02 ACT4 测试形式化描述','03 上游评审意见'];
const DAY = 86400000;

function parseForm(body) {
  const sections = new Map();
  const errors = [];
  for (const block of (body || '').replace(/\r/g,'').split(/^### /m).slice(1)) {
    const [title,...lines] = block.split('\n');
    const key = title.trim();
    if (sections.has(key)) errors.push('表单标题重复，请保留每个字段一次。');
    sections.set(key,lines.join('\n').trim());
  }
  const section = key => sections.get(key) || '';
  const upstream = section('上游 PR').match(/^https:\/\/github\.com\/riscv\/riscv-arch-test\/pull\/([1-9]\d{0,8})\/?$/i)?.[1];
  if (!upstream) errors.push('请填写完整的 riscv/riscv-arch-test 上游 PR 链接。');
  const sha = section('评审版本').toLowerCase();
  if (!/^[a-f0-9]{40}$/.test(sha)) errors.push('评审版本应为 40 位提交 SHA。');
  if (!['指定部分','整个 PR'].includes(section('范围类型'))) errors.push('请选择范围类型。');
  const raw = section('子任务编号');
  const subtask = !raw || raw === '_No response_' ? null : Number(raw);
  if (subtask !== null && (!/^(0|[1-9]\d*)$/.test(raw) || !Number.isSafeInteger(subtask))) {
    errors.push('子任务编号从 0 开始，填写非负整数；未拆分请留空。');
  } else if (subtask !== null && section('范围类型') === '整个 PR') {
    errors.push('整个 PR 无需子任务编号。若已拆分，请选择「指定部分」。');
  }
  const goal = section('任务背景与目标');
  if (!goal || goal === '_No response_') errors.push('请填写「任务背景与目标」。');
  function integer(key,max) {
    const raw = section(key);
    if (!/^[1-9]\d*$/.test(raw) || Number(raw) > max) errors.push(`「${key}」应为 1 至 ${max} 的整数。`);
    return Number(raw);
  }
  const points = integer('质押积分',Number.MAX_SAFE_INTEGER);
  const level = section('任务难度');
  if (!['低','中','高'].includes(level)) errors.push('请选择任务难度。');
  const checklist = section('交付清单').replace(/\[[xX]\]/g,'[ ]');
  if ((checklist.match(/^\s*[-*] \[ \] \S/gm) || []).length < 3) errors.push('请在交付清单列出三份 Review 材料。');
  // Legacy claims included hours in their fingerprint. New claims have no deadline.
  const legacyHours = Number(section('预估工时')) || null;
  const scope = [goal,section('香山验证条件'),section('补充信息')];
  if (subtask !== null) scope.push(subtask);
  const fingerprint = createHash('sha256').update(JSON.stringify([upstream,sha,legacyHours,points,level,checklist,
    section('范围类型'),...scope])).digest('hex');
  return {errors, spec:{upstream:Number(upstream),sha,points,subtask,fingerprint}};
}

function parseBugForm(body) {
  const sections = new Map();
  const errors = [];
  for (const block of (body || '').replace(/\r/g,'').split(/^### /m).slice(1)) {
    const [title,...lines] = block.split('\n');
    const key = title.trim();
    if (sections.has(key)) errors.push('表单标题重复，请保留每个字段一次。');
    sections.set(key,lines.join('\n').trim());
  }
  const section = key => sections.get(key) || '';
  const rawIssue = section('香山 Issue');
  const linked = rawIssue.match(/https:\/\/github\.com\/OpenXiangShan\/XiangShan\/issues\/([1-9]\d{0,8})\b/i);
  const numeric = rawIssue.match(/^#?([1-9]\d{0,8})$/);
  const upstream = linked ? Number(linked[1]) : numeric ? Number(numeric[1]) : null;
  if (!upstream) errors.push('请填写香山 Issue 编号或完整链接（https://github.com/OpenXiangShan/XiangShan/issues/<编号>）。');
  const rawDirectory = section('所属目录');
  const course = resolveCourse(rawDirectory);
  if (!course) errors.push('请选择有效的所属目录。');
  const goal = section('任务背景与目标');
  if (!goal || goal === '_No response_') errors.push('请填写「任务背景与目标」。');
  function integer(key,max) {
    const raw = section(key);
    if (!/^[1-9]\d*$/.test(raw) || Number(raw) > max) errors.push(`「${key}」应为 1 至 ${max} 的整数。`);
    return Number(raw);
  }
  const points = integer('质押积分',Number.MAX_SAFE_INTEGER);
  const level = section('任务难度');
  if (!['低','中','高'].includes(level)) errors.push('请选择任务难度。');
  const checklist = section('交付清单').replace(/\[[xX]\]/g,'[ ]');
  if (!(checklist.match(/^\s*[-*] \[ \] \S/gm) || []).length) errors.push('请在交付清单列出可勾选的交付项。');
  const rawHours = section('预估工时');
  let hours = null;
  if (rawHours && rawHours !== '_No response_') {
    try { hours = timing.estimatedHours(body); } catch (error) { errors.push(error.message); }
  }
  const fingerprint = createHash('sha256').update(JSON.stringify([upstream,rawDirectory,hours,points,level,checklist,goal,section('补充信息')])).digest('hex');
  return {errors, spec:{upstream,course,directory:rawDirectory,hours,points,level,fingerprint}};
}

// Only a comment written by our Actions bot may hold the task record.
function record(comments, number) {
  for (const c of comments) {
    if (c.user?.login !== BOT) continue;
    const m = c.body?.match(/^<!-- act4-review-v1:([A-Za-z0-9+/=]+) -->/);
    if (!m) continue;
    const state = JSON.parse(Buffer.from(m[1],'base64').toString('utf8'));
    if (state.number === number) return {comment:c, state};
  }
  return {state:{number, cursor:0}};
}

function statusBody(s) {
  const bug = s.kind === 'bug';
  const encoded = Buffer.from(JSON.stringify(s)).toString('base64');
  const text = [`<!-- act4-review-v1:${encoded} -->`, `### ${bug ? 'Bug 分析任务' : 'ACT4 Review'} · ${STATUSES[s.status][0]}`,
    bug && s.spec ? `所属目录：\`xiangshan-course/docs/${s.spec.course}\`` : '所属目录：`ACT4-Contribution`'];
  if (s.spec) {
    text.push(bug
      ? `香山 Issue：#${s.spec.upstream} · 质押积分 ${s.spec.points} 分`
      : `上游 PR：riscv/riscv-arch-test#${s.spec.upstream} · 质押积分 ${s.spec.points} 分`);
  }
  if (s.spec && s.status !== 'invalid') {
    if (bug) {
      text.push(`**本单提交目录**：\`${bugDir(s.spec)}\`\n\n请在同一个 PR 中提交分析文档、复现程序、运行脚本和关键日志，并按任务要求更新章节 \`VERSIONS.md\`。`);
    } else {
      const part = s.spec.subtask == null ? '未拆分' : `子任务 ${s.spec.subtask}`;
      text.push(`**本单提交目录（${part}）**：\`${reviewDir(s.spec)}\`\n\n请按下列文件名保存三份材料，在同一个 PR 中提交。`);
      if (!s.pr || !s.summary) text.push(names.map((n,i)=>`- ${n}：\`${DOCUMENTS[i]}\``).join('\n'));
    }
  }
  if (s.claimant) text.push(`认领人：@${s.claimant}` + (s.due ? ` · 截止：${chinaTime(s.due)}` : ''));
  if (s.status === 'available') text.push('任务模板检测通过。评论 `/assign` 申请认领，发布人确认并设置 Assignee 后认领生效。');
  if (s.status === 'pending') text.push('等待发布人评论 `/confirm`。如需取消，请评论 `/unclaim`。');
  if (s.assigned && !s.receipt && !s.pr) {
    text.push(bug
      ? `提交交付材料后，在交付 PR 正文独立写一行 \`Refs #${s.number}\`。回到这里评论 \`/complete #交付PR号\`。`
      : `提交三份文档后，在交付 PR 正文独立写一行 \`Refs #${s.number}\`，附上游完整 SHA。回到这里评论 \`/complete #交付PR号\`。`);
  }
  if (s.pr && s.summary) {
    text.push(`交付 PR：#${s.pr} · 版本 \`${s.head.slice(0,10)}\` · 当前批准：${s.summary.approved.length} / 2`);
    text.push(bug
      ? ['| 交付项 | 核对结果 |','| --- | --- |',`| Bug 分析交付 | ${s.summary.items[0]} |`].join('\n')
      : ['| 交付项 | 文件名 | 核对结果 |','| --- | --- | --- |',...names.map((n,i)=>`| ${n} | \`${DOCUMENTS[i]}\` | ${s.summary.items[i]} |`)].join('\n'));
    if (s.status === 'ready') text.push(bug ? '交付通过，已获两人批准。请维护者合并上述版本。' : '三项通过，已获两人批准。请维护者合并上述版本。');
    else if (!s.receipt && !s.prematureMerge) text.push(`修改意见见交付 PR。新提交需重新审核。可评论 \`/sync\` 刷新状态。`);
  }
  if (s.notice && !s.receipt) text.push(s.notice);
  if (s.receipt) text.push(`交付 PR #${s.pr} 已合并，@${s.claimant} 验收通过（记录号：task-${s.number}）。质押积分 ${s.receipt.points} 分，由管理员核对后结算。`);
  return text.join('\n\n');
}

function makeApi(github, context) {
  const repo = context.repo;
  const {issues,pulls} = github.rest;
  const list = (fn,params) => github.paginate(fn, {...repo, per_page:100, ...params});
  // Scope the cache to this workflow run so permission changes take effect on the next sync.
  const permissions = new Map();
  async function canWrite(user) {
    if (!user?.login || user.type !== 'User') return false;
    const key = user.login.toLowerCase();
    if (!permissions.has(key)) {
      try {
        const {data} = await github.rest.repos.getCollaboratorPermissionLevel({...repo,username:user.login});
        // GitHub reports Maintain as write and Triage as read in the base permission.
        permissions.set(key, ['write','admin'].includes(data.permission));
      } catch (error) {
        if (error.status !== 404) throw error;
        permissions.set(key, false);
      }
    }
    return permissions.get(key);
  }
  return {
    canWrite,
    async inspect(s, n) {
      const args = {...repo, pull_number:n};
      const {data:pr} = await pulls.get(args);
      const files = await list(pulls.listFiles,args);
      const task = {...s.spec, number:s.number, claimant:s.claimant};
      const options = {pr, files, task, repo:`${repo.owner}/${repo.repo}`,
        defaultBranch:context.payload.repository.default_branch};
      const errors = s.kind === 'bug' ? validateBugDelivery(options) : validateDelivery(options);
      if (errors.length) return {errors,pr};
      const reviews = await list(pulls.listReviews,args);
      // Reviews made after the merge are not retroactive approval for this task.
      const eligible = pr.merged_at ? reviews.filter(r=>r.submitted_at && Date.parse(r.submitted_at)<=Date.parse(pr.merged_at)) : reviews;
      const reviewers = new Set();
      for (const review of eligible) {
        if (!['APPROVED','CHANGES_REQUESTED','DISMISSED'].includes(review.state)) continue;
        if (!same(review.user?.login,s.claimant) && await canWrite(review.user)) reviewers.add(review.user.login);
      }
      const summary = s.kind === 'bug'
        ? bugSummary({reviews:eligible,head:pr.head.sha,claimant:s.claimant,maintainers:[...reviewers]})
        : reviewSummary({reviews:eligible,head:pr.head.sha,claimant:s.claimant,maintainers:[...reviewers]});
      return {errors, pr, summary};
    },
    async label(issue, category, status) {
      // Patch only our own labels. Never replace a maintainer's unrelated labels.
      const params = {...repo, issue_number:issue.number};
      const current = issue.labels.map(l=>l.name);
      const desired = [category,status].filter(Boolean).map(key=>`act4/${key}`);
      const missing = desired.filter(name=>!current.includes(name));
      if (missing.length) await issues.addLabels({...params,labels:missing});
      for (const name of current) {
        if (isManaged(name) && !desired.includes(name)) await issues.removeLabel({...params,name});
      }
    },
    async process(number, now = Date.now()) {
      const params = {...repo, issue_number:number};
      const {data:issue} = await issues.get(params);
      // Neither an ACT4 label nor a copied form gives permission to manage an issue.
      if (!isTask(issue) || !(await canWrite(issue.user))) return;
      const kind = isBugTask(issue) ? 'bug' : 'review';
      const category = kind === 'bug' ? 'bug-task' : 'review-task';
      const comments = await list(issues.listComments,params);
      const {comment,state:s} = record(comments,number);
      if (!comment && issue.state !== 'open') return;
      if (!s.kind) s.kind = kind;
      const post = body => issues.createComment({...params,body});
      if (!s.receipt) {
        const {errors,spec} = s.kind === 'bug' ? parseBugForm(issue.body) : parseForm(issue.body);
        if (s.kind === 'review' && issue.title.trim() === PREFIX.trim()) errors.push('请在标题中写明本次评审的范围。');
        if (s.claimant && s.spec.fingerprint !== spec.fingerprint) {
          errors.push('认领后任务内容发生变化，验收已暂停。请维护者恢复原表单；如需改范围，请退领后再修改。');
        }
        if (issue.state === 'closed' && !s.claimant) {
          await this.label(issue,category);
          return;
        }
        if (!s.claimant) s.spec = errors.length ? undefined : spec;
        let submitted;
        // Commands are consumed in order, even when a burst of events is coalesced.
        for (const c of comments) {
          if (c.id <= s.cursor || !c.user?.login || c.user.type === 'Bot' || c.user.login === BOT) continue;
          const command = (c.body || '').trim().match(/^\/(assign|confirm|unclaim|sync|complete)(?:[ \t]+#([1-9]\d{0,8}))?$/i);
          if (!command || (command[2] && command[1].toLowerCase() !== 'complete')) continue;
          s.cursor = c.id;
          const op = command[1].toLowerCase();
          const actor = c.user.login;
          const mine = same(actor,s.claimant);
          const reply = msg => post(`@${actor} ${msg}`);
          if (op === 'sync') continue;
          if (op === 'unclaim') {
            if (!s.claimant || s.pr || (!mine && !(await canWrite(c.user)))) await reply('仅认领人或有仓库写权限的成员可在交付前退领。');
            else {
              await post(`@${s.claimant} 已退领，任务重新开放。`);
              delete s.claimant; delete s.due; delete s.reminder; delete s.claimedAt;
              if (issue.assignees?.some(a=>same(a.login, s.assigned))) {
                await issues.removeAssignees({...params,assignees:[s.assigned]});
                issue.assignees = issue.assignees.filter(a=>!same(a.login,s.assigned));
              }
              delete s.assigned;
            }
            continue;
          }
          if (errors.length) { await reply('请先由团队修正任务表单。'); continue; }
          if (op === 'assign') {
            if (s.claimant) { await reply(`已有 @${s.claimant} 申请或认领，请选择其他任务。`); continue; }
            if (issue.assignees?.length) { await reply('已有 Assignee，请发布人先核对。'); continue; }
            s.claimant = actor;
            await post(`@${issue.user.login}，@${actor} 请求认领该任务。请回复 \`/confirm\` 确认。`);
          } else if (op === 'confirm') {
            if (!same(actor,issue.user.login)) { await reply('只有任务发布人可以确认认领。'); continue; }
            if (!s.claimant || s.assigned) { await reply('当前没有等待确认的认领请求。'); continue; }
            if (issue.assignees.some(a=>!same(a.login,s.claimant))) {
              await reply('该任务已有其他 Assignee，请先核对。'); continue;
            }
            const claimant = s.claimant;
            // GitHub can silently ignore a requested assignee. Verify the assignment before accepting a delivery.
            try {
              if (!issue.assignees.length) await issues.addAssignees({...params,assignees:[claimant]});
              issue.assignees = (await issues.get(params)).data.assignees;
            } catch (err) {
              if (![403,422].includes(err.status)) throw err;
              issue.assignees = [];
            }
            if (!issue.assignees.some(a=>same(a.login,claimant))) {
              await post(`无法指派 @${claimant}，认领未生效。请核对权限后重新评论 \`/assign\`。`);
              delete s.claimant;
              continue;
            }
            s.assigned = claimant;
            s.claimedAt = new Date(now).toISOString();
            if (s.kind === 'bug' && s.spec?.hours) {
              const deadline = timing.makeRecord(claimant, s.spec.hours, new Date(now));
              s.due = Date.parse(deadline.deadline);
              await post(`<!-- task-assignment:resolved claimant=${claimant} -->\n${timing.recordMarker(deadline)}\n认领已确认：@${claimant}。\n成功认领时间：\`${timing.format(deadline.claimedAt)}\`；预估工时：${s.spec.hours} 小时（每天 8 小时）。\n截止时间（DDL）：\`${timing.format(deadline.deadline)}\`（北京时间 UTC+8）。非工作时间和休息日不计时；认领后修改预估工时不会自动改变此 DDL。`);
            } else {
              await post(`认领已确认：@${claimant}。`);
            }
          } else if (op === 'complete') {
            if (!mine || !same(actor,s.assigned) || !issue.assignees.some(a=>same(a.login,actor))) { await reply('只有已确认的当前 Assignee 可以申请验收。'); continue; }
            if (s.pr && !s.prematureMerge) { await reply(`本单已关联 #${s.pr}，请在原 PR 补充或使用 \`/sync\`。`); continue; }
            if (!command[2]) { await reply('请注明交付 PR 号，例如 `/complete #318`。'); continue; }
            try {
              const n = Number(command[2]);
              const info = await this.inspect(s,n);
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
        if (s.assigned && !issue.assignees.some(a=>same(a.login,s.claimant))) {
          s.notice = '原认领人已不在 Assignee 中，验收已暂停。请维护者核对指派。';
        }
        if (s.notice) s.status = 'invalid';
        else if (s.pr) {
          const {pr,errors:problems,summary} = submitted ?? await this.inspect(s,s.pr);
          if (pr.state === 'closed' && !pr.merged) {
            s.notice = `#${s.pr} 已关闭且未合并。请重新打开或另提交一个 PR，再申请验收。`;
            delete s.pr; delete s.head; delete s.summary;
            s.status = 'active';
          } else if (problems.length) {
            s.status = 'changes'; s.notice = problems.join('\n\n');
            s.head = pr.head.sha;
            s.summary = {items:(s.kind === 'bug' ? ['待复核'] : names.map(()=> '待复核')),approved:[],ready:false};
          } else {
            const approvedBeforeMerge = s.status === 'ready' && s.head === pr.head.sha;
            s.head = pr.head.sha; s.summary = summary;
            const needsChanges = summary.blocked || summary.items.includes('待补充');
            s.status = summary.ready ? 'ready' : needsChanges ? 'changes' : 'review';
            if (pr.merged) {
              if (approvedBeforeMerge && summary.ready) {
                s.status = 'completed';
                s.receipt = {points:s.spec.points, mergedAt:pr.merged_at, commit:pr.merge_commit_sha};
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
      // Persist the receipt before closing. Retries repair labels and closure without creating a second receipt.
      const body = statusBody(s);
      if (!comment) await post(body);
      else if (comment.body !== body) await issues.updateComment({...repo,comment_id:comment.id,body});
      await this.label(issue,category,s.status);
      if (s.receipt && issue.state !== 'closed') await issues.update({...params,state:'closed',state_reason:'completed'});
      if (!s.receipt && s.claimant && issue.state === 'closed') await issues.update({...params,state:'open'});
      return s;
    },
  };
}

module.exports = {makeApi,STATUSES,LABELS,parseForm,parseBugForm,isReview,isBugTask,isTask,record};
