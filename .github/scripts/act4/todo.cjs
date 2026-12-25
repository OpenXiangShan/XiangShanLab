'use strict';

// Repository identities and branch names never come from comment URLs.
const {upstream, community, taskBranch, ensureTaskBranch} = require('./branches.cjs');
const issueBase = 'https://github.com/riscv/riscv-arch-test/issues/';
const prBase = 'https://github.com/XiangShanLab/riscv-arch-test/pull/';
const issueExample = `/issue ${issueBase}<编号>`;
const prExample = `/pr ${prBase}<编号>`;
const firstStep = `请先核对现有测试和上游讨论。如已有他人创建的 Issue，请贴出链接，由原发布人核实后用 \`/issue\` 登记。否则，请用本人已有或新建的上游 Issue，在本单单独评论：\n\n\`${issueExample}\``;
const target = s => `XiangShanLab/riscv-arch-test:${taskBranch(s.number)}`;
const retryBranch = '任务分支尚未就绪，认领仍然有效。请在本单评论 `/sync` 重试，仍未就绪请联系发布人。';

// The source is a reference, not a delivery. Its owner and state belong to a separate task.
const analysisSource = /^https:\/\/github\.com\/OpenXiangShan\/XiangShanLab\/(?:issues|pull)\/[1-9]\d{0,8}\/?$/i;
function parseComment(body) {
  if (/^\/upstream-confirm$/i.test(body)) return {op:'upstream-confirm'};
  const issue = body.match(/^\/issue[ \t]+https:\/\/github\.com\/riscv\/riscv-arch-test\/issues\/([1-9]\d{0,8})\/?$/i);
  if (issue) return {op:'issue', number:Number(issue[1])};
  const pr = body.match(/^\/pr[ \t]+https:\/\/github\.com\/XiangShanLab\/riscv-arch-test\/pull\/([1-9]\d{0,8})\/?$/i);
  if (pr) return {op:'pr', number:Number(pr[1])};
  const malformed = body.match(/^\/(issue|pr)(?:\s|$)/i);
  if (malformed) return {op:'bad-link', example: malformed[1].toLowerCase() === 'issue' ? issueExample : prExample};
}

function statusBody(s, encoded, status) {
  const lines = [`<!-- act4-todo-v1:${encoded} -->`, `### ACT4 TODO · ${status}`];
  if (s.spec) lines.push(`所属目录：\`ACT4-Contribution\` · 质押积分 ${s.spec.points} 分` + (s.claimant ? ` · 认领人：@${s.claimant}` : ''));
  if (s.branch) lines.push(`任务分支：[\`${target(s)}\`](https://github.com/XiangShanLab/riscv-arch-test/tree/${taskBranch(s.number)})`);
  else if (s.branchError) lines.push(`${retryBranch}（${s.branchError}）`);
  if (analysisSource.test(s.spec?.source)) lines.push(`任务来源：[香山 Bug 分析](${s.spec.source})。请在本单独立认领、交付 ACT4 测试。`);
  if (s.upstreamIssue) lines.push(`[上游 Issue #${s.upstreamIssue}](${issueBase}${s.upstreamIssue})` +
    (s.upstreamConfirmedBy ? ` · @${s.upstreamConfirmedBy} 已核实上游同意方案` : ' · 已登记，等待核实上游意见'));
  else if (s.spec?.upstreamIssue) lines.push(`已预填[上游 Issue #${s.spec.upstreamIssue}](${issueBase}${s.spec.upstreamIssue})，确认认领后可直接参与讨论，无需重复登记。`);
  if (s.pr) lines.push(`[交付 PR #${s.pr}](${prBase}${s.pr})` +
    (s.head ? ` · 版本 \`${s.head.slice(0,10)}\` · 当前批准 ${s.summary.approved.length} / 2` : ''));
  const next = {
    available: '贡献者在本单单独评论 `/assign` 申请认领。',
    pending: '等待发布人回复 `/confirm`。申请人如需取消，可评论 `/unclaim`。',
    research: firstStep,
    'waiting-upstream': '上游明确同意方案后，请在本单贴出回复链接，即可开始开发，无需等待发布人确认。发布人核实后评论 `/upstream-confirm`，认领人即可用 `/pr` 申请验收。若上游不采纳，请同步结论并联系发布人。',
    developing: s.branch && `请向 \`${target(s)}\` 提交代码 PR，正文附本单及上游 Issue 的完整链接、改动和验证结果。提交交付 PR 后，在本单单独评论：\n\n\`${prExample}\``,
    review: '等待两位审核人批准最新版本。无需重复交付，可在本单评论 `/sync` 刷新。',
    changes: '请按评审意见更新原 PR，等待复审。无需重新贴链接，可在本单评论 `/sync` 刷新。',
    ready: '请维护者合并已审核的版本。新提交需重新审核。',
  };
  if (next[s.status]) lines.push(`**下一步**：${next[s.status]}`);
  if (s.notice && !s.receipt) lines.push(s.notice);
  if (s.receipt) lines.push(`交付 PR 已合并，@${s.claimant} 验收通过（记录号：task-${s.number}）。质押积分 ${s.receipt.points} 分，由管理员核对后结算。香山社区负责向上游提交。`);
  return lines.join('\n\n');
}

function makeApi({issues,pulls,getReviews,repo,same,reader,writer}) {
  async function prepareBranch(s) {
    if (s.branch === taskBranch(s.number)) return;
    try {
      s.branchSha = await ensureTaskBranch(reader,writer,s.number);
      s.branch = taskBranch(s.number);
      delete s.branchError;
    } catch (error) {
      // Keep the assignment and command cursor. Never copy API responses into public comments.
      delete s.branch; delete s.branchSha;
      s.branchError = !writer ? '请维护者检查跨仓库写权限' :
        [409,422].includes(error.status) ? '请维护者核对分支及快进条件' : '请维护者检查仓库访问权限和同步状态';
    }
  }

  async function inspect(s, number) {
    const args = {...community, pull_number:number};
    const {data:pr} = await pulls.get(args);
    const errors = [];
    if (pr.number !== number || !same(pr.base?.repo?.full_name,'XiangShanLab/riscv-arch-test') || pr.base?.ref !== taskBranch(s.number)) {
      errors.push(`交付 PR 的目标必须是 \`XiangShanLab/riscv-arch-test\` 的 \`${taskBranch(s.number)}\` 分支。`);
    }
    if (!same(pr.user?.login,s.claimant)) errors.push('请由本任务的认领人创建交付 PR。');
    if (pr.draft || (!pr.merged && pr.state !== 'open')) errors.push('请提交已开放、非草稿的 PR。');
    const taskUrl = `https://github.com/${repo.owner}/${repo.repo}/issues/${s.number}`;
    // Accept Markdown or bare links, but not a longer issue number or another task's delivery.
    const links = (pr.body || '').match(/https:\/\/github\.com\/[\w.-]+\/[\w.-]+\/issues\/[1-9]\d*(?=\/?(?:$|[\s)\]>，。；、]))/gi) || [];
    const tasks = links.filter(url=>url.toLowerCase().startsWith(taskUrl.slice(0,taskUrl.lastIndexOf('/')+1).toLowerCase()));
    const source = (s.spec.source || '').replace(/\/$/,'');
    if (!tasks.some(url=>same(url,taskUrl)) || tasks.some(url=>!same(url,taskUrl) && !same(url,source))) {
      errors.push(`请在 PR 正文关联本张 XiangShanLab 任务：${taskUrl}。可附原 Bug 分析链接，其他任务请另交 PR。`);
    }
    if (!links.some(url=>same(url,issueBase+s.upstreamIssue))) errors.push(`请在 PR 正文附上上游 Issue：${issueBase}${s.upstreamIssue}`);
    const latest = new Map();
    if (!errors.length) {
      for (const r of await getReviews(pr,args,s.claimant)) {
        if (r.commit_id === pr.head.sha) latest.set(r.user.login.toLowerCase(),r);
      }
    }
    const decisions = [...latest.values()];
    const approved = decisions.filter(r=>r.state === 'APPROVED').map(r=>r.user.login);
    const blocked = decisions.some(r=>r.state === 'CHANGES_REQUESTED');
    return {pr,errors,summary:{approved,blocked,ready:!blocked && approved.length >= 2}};
  }

  async function command({s,issue,actor,delivery,reply,post}) {
    const assigned = s.assigned && same(s.assigned,s.claimant) && issue.assignees.some(a=>same(a.login,s.assigned));
    const publisher = same(actor,issue.user.login);
    const {op,number} = delivery || {};
    if (op === 'upstream-confirm') {
      if (!publisher) await reply('仅原发布人可核实上游意见并确认方案。');
      else if (!assigned || !s.upstreamIssue) await reply('请先确认认领并登记有效的上游 Issue，再核实上游意见。');
      else if (!s.upstreamConfirmedBy) {
        s.upstreamConfirmedBy = actor;
        await post(`@${s.claimant} 上游回复已核实。完成验证并提交到 \`${target(s)}\` 后，在本单评论 \`${prExample}\`。`);
      }
      return;
    }
    const registering = op === 'issue' || (op === 'bad-link' && delivery.example === issueExample);
    if (!assigned) {
      await reply('请先由原发布人确认认领并完成指派。');
      return;
    }
    if (!same(actor,s.assigned) && !(registering && publisher)) {
      await reply(registering ? '只有认领人或原发布人可以登记上游 Issue。' : '只有已确认的认领人可以提交社区代码 PR 链接。');
      return;
    }
    if (!delivery || op === 'bad-link') {
      const hint = delivery?.example || (s.upstreamIssue ? prExample : issueExample);
      await reply(`TODO 任务请在本单单独评论 \`${hint}\`，将编号换成实际数字。无需使用 \`/complete\`。`);
      return;
    }
    if (op === 'issue') {
      if (s.upstreamIssue) {
        await reply(`已登记 ${issueBase}${s.upstreamIssue}，请在该 Issue 继续讨论。如需变更，请联系发布人。`);
        return;
      }
      try {
        const {data:item} = await issues.get({...upstream,issue_number:number});
        if (item.pull_request || item.number !== number || !same(item.html_url,issueBase+number)) {
          await reply('请填写 `riscv/riscv-arch-test` 中的真实 Issue 链接，不能使用 PR。');
          return;
        }
        if (!publisher && !same(item.user?.login,s.assigned)) {
          await reply(`认领人只能登记自己创建的 Issue。已有他人的讨论时，请原发布人 @${issue.user.login} 核实后用 \`/issue\` 登记，无需重复开单。`);
          return;
        }
      } catch (error) {
        if (error.status !== 404) throw error;
        await reply('未找到该上游 Issue，请核对链接后重新评论。');
        return;
      }
      s.upstreamIssue = number;
      await post(`@${s.assigned} 已登记[上游 Issue #${number}](${issueBase}${number})。上游同意后，在本单贴出回复链接即可开始开发。请 Fork [香山团队仓库](https://github.com/XiangShanLab/riscv-arch-test)，从其 \`${taskBranch(s.number)}\` 分支新建开发分支。请 @${issue.user.login} 核实回复后评论 \`/upstream-confirm\`，以便后续用 \`/pr\` 申请验收。`);
      return;
    }
    if (!s.upstreamConfirmedBy) {
      await reply(s.upstreamIssue ? '上游同意后即可开发。请提醒发布人核实本单中的上游回复链接，待其评论 `/upstream-confirm` 后，重新发送 `/pr <社区 PR 链接>` 申请验收。' : firstStep);
      return;
    }
    if (!s.branch) return reply(retryBranch);
    if (s.pr && !s.prematureMerge) {
      await reply(`已关联 ${prBase}${s.pr}。请更新原 PR，或评论 \`/sync\` 刷新状态。`);
      return;
    }
    try {
      const info = await inspect(s,number);
      if (info.pr.merged) await reply('请在交付 PR 合并前提交链接，申请验收。');
      else if (info.errors.length) await reply(info.errors.join('\n\n'));
      else {
        s.pr = number;
        delete s.prematureMerge;
        return info;
      }
    } catch (error) {
      if (error.status !== 404) throw error;
      await reply('未找到该社区代码 PR，请核对链接后重新评论。');
    }
  }

  async function refresh(s, submitted) {
    if (!s.pr) {
      s.status = s.upstreamConfirmedBy ? 'developing' : s.upstreamIssue ? 'waiting-upstream' :
        s.assigned ? 'research' : s.claimant ? 'pending' : 'available';
      return;
    }
    if (!s.branch) {
      s.status = 'invalid';
      return;
    }
    let info;
    try {
      info = submitted || await inspect(s,s.pr);
    } catch (error) {
      if (error.status !== 404) throw error;
      s.status = 'invalid';
      s.notice = '无法读取已关联的交付 PR，请联系发布人核对访问权限后评论 `/sync`。';
      return;
    }
    const {pr,errors,summary} = info;
    if (pr.state === 'closed' && !pr.merged) {
      s.notice = `交付 PR ${prBase}${s.pr} 已关闭未合并。请重新打开或提交新 PR，再次评论 \`${prExample}\`。`;
      delete s.pr; delete s.head; delete s.summary;
      s.status = 'developing';
      return;
    }
    s.head = pr.head.sha;
    s.summary = summary;
    s.notice = errors.join('\n\n');
    s.status = errors.length || summary.blocked ? 'changes' : summary.ready ? 'ready' : 'review';
    if (!pr.merged) return;
    // A cross-repo PR can be reviewed and merged between two scheduled polls.
    // getReviews only accepts decisions made before the merge on this exact revision.
    if (summary.ready && !errors.length && !s.prematureMerge) {
      s.status = 'completed';
      s.receipt = {points:s.spec.points,mergedAt:pr.merged_at,commit:pr.merge_commit_sha};
    } else {
      s.status = 'invalid';
      s.prematureMerge = true;
      s.notice = `合并前未通过验收。请认领人提交修订 PR，并在本单重新评论 \`${prExample}\`。`;
    }
  }
  return {prepareBranch,command,refresh};
}
module.exports = {makeApi,parseComment,statusBody,firstStep};
