'use strict';

const upstream = {owner:'riscv',repo:'riscv-arch-test'};
const fortnight = 14 * 86400000;
const command = /^\/(upstream|followup|finish)(?:[ \t]+([\s\S]*))?$/i;
const commentLink = id => `#issuecomment-${id}`;
const same = (a,b) => Boolean(a && b) && a.toLowerCase() === b.toLowerCase();

// Resolve only GitHub's public discussion, review and inline-comment links for
// the assigned PR. Never use a comment-supplied URL as a request destination.
function parseLink(value, number) {
  const m = value.match(/^https:\/\/github\.com\/riscv\/riscv-arch-test\/pull\/([1-9]\d{0,8})(?:\/(?:files|changes))?\/?#(issuecomment-|pullrequestreview-|discussion_r)([1-9]\d*)$/i);
  if (!m || Number(m[1]) !== number || !Number.isSafeInteger(Number(m[3]))) return null;
  const type = m[2].toLowerCase();
  return {type,id:Number(m[3]),url:`https://github.com/riscv/riscv-arch-test/pull/${number}#${type}${m[3]}`};
}

async function verifyLink({issues,pulls}, link, number) {
  let result;
  try {
    if (link.type === 'pullrequestreview-') {
      result = await pulls.getReview({...upstream,pull_number:number,review_id:link.id});
    } else if (link.type === 'discussion_r') {
      result = await pulls.getReviewComment({...upstream,comment_id:link.id});
    } else {
      result = await issues.getComment({...upstream,comment_id:link.id});
    }
  } catch (error) {
    if ([404,422].includes(error.status)) return false;
    throw error;
  }
  return parseLink(result.data.html_url || '',number)?.url === link.url;
}

function describe(s) {
  const lines = [];
  if (s.upstreamFeedback) {
    const {url,by} = s.upstreamFeedback;
    lines.push(`@${by} 已登记[上游反馈](${url})。`);
    if (s.recheck) lines.push(`[查看 @${s.claimant} 的最新复核记录](${commentLink(s.recheck.id)})`);
  }
  if (s.closure) {
    lines.push(`@${s.closure.by} 已确认[${s.closure.reason}](${commentLink(s.closure.id)})。第二阶段积分由香山社区另行核实上游认可情况。`);
  } else if (s.status === 'awaiting-upstream') {
    lines.push(`**下一步**：请香山社区向 [上游 PR #${s.spec.upstream}](https://github.com/riscv/riscv-arch-test/pull/${s.spec.upstream}) 提交评审意见，首次反馈后在本单评论 \`/upstream <上游评论链接>\`。每单只登记一次。若无需对外反馈，仅发布人可评论 \`/finish 无需反馈 <理由>\`。`);
  } else if (s.status === 'followup') {
    lines.push(s.recheck
      ? '认领人有新进展时继续评论 `/followup <复核结论>`。请发布人核对最新记录，确认无待办后评论 `/finish`。'
      : `请 @${s.claimant} 核对上游回复或代码变更，在本单评论 \`/followup <复核结论>\`，注明版本、证据和后续待办。`);
    if (s.upstreamFeedback.reminded && !(s.recheck?.at >= s.upstreamFeedback.at + fortnight)) lines.push('登记已满 14 天。若上游仍无回复，认领人再次复核后，发布人可评论 `/finish 暂无回复` 接手后续跟踪。');
  }
  return lines;
}

// Keep the first upstream link and its timestamp. Later rounds update only
// the latest recheck pointer; the Issue comments retain the full history.
async function processFollowup({s,issue,comments,cursor,now,post,canWrite,rest}) {
  const mine = name => same(name,s.assigned) && same(name,s.claimant) && issue.assignees.some(a=>same(a.login,name));
  const notify = async (key,text) => {
    const marker = `<!-- act4-followup:${key} -->`;
    if (!comments.some(c=>c.user?.login === 'github-actions[bot]' && c.body?.startsWith(marker))) {
      await post(`${marker}\n${text}`);
    }
  };
  for (const c of comments) {
    if (c.id <= cursor || c.user?.type !== 'User' || !c.user.login) continue;
    const match = (c.body || '').trim().match(command);
    if (!match) continue;
    s.cursor = Math.max(s.cursor,c.id);
    const op = match[1].toLowerCase();
    const arg = (match[2] || '').trim();
    const actor = c.user.login;
    const reply = msg => post(`@${actor} ${msg}`);
    // A late scheduled run must not make an early command valid.
    const at = c.created_at ? Date.parse(c.created_at) : now;
    if (!s.receipt || !(at >= Date.parse(s.receipt.mergedAt))) {
      await reply('请先完成内部验收并合并交付 PR，再在本单发起上游跟进。');
      continue;
    }
    if (op === 'upstream') {
      if (!(await canWrite(c.user))) {
        await reply('只有对 XiangShanLab 有写权限的成员可以登记上游反馈。');
        continue;
      }
      if (s.upstreamFeedback) {
        await reply(`本单已登记[上游反馈](${s.upstreamFeedback.url})，无需再次登记。后续请 @${s.claimant} 用 \`/followup <复核结论>\` 更新进展，可附新的讨论链接。`);
        continue;
      }
      const link = parseLink(arg,s.spec.upstream);
      if (!link) {
        await reply(`请用 \`/upstream <上游评论链接>\` 登记 riscv/riscv-arch-test#${s.spec.upstream} 的具体评论、评审或行内评论，不能只贴 PR 首页。`);
        continue;
      }
      if (!(await verifyLink(rest,link,s.spec.upstream))) {
        await reply('未找到本单上游 PR 的对应评审或评论，请核对链接后重新登记。');
        continue;
      }
      s.upstreamFeedback = {url:link.url,by:actor,id:c.id,at};
      s.status = 'followup';
      await notify(`upstream-${c.id}`,`@${s.claimant} 已登记[上游反馈](${link.url})。请持续跟进回复和相关修改，每次有新进展时在本单评论 \`/followup <复核结论>\`。`);
    } else if (op === 'followup') {
      if (!mine(actor)) {
        await reply('只有本单原认领人且仍为 Assignee 才能提交复核记录。');
      } else if (!s.upstreamFeedback) {
        await reply('请先由香山社区用 `/upstream <上游评论链接>` 登记反馈。');
      } else if (!arg || /^<.*>$/.test(arg) || arg.startsWith('/')) {
        await reply('请评论 `/followup <复核结论>`，写明核对的版本、结果和后续待办。');
      } else {
        s.recheck = {id:c.id,at};
        await notify(`recheck-${c.id}`,`@${issue.user.login} 请核对[复核记录](${commentLink(c.id)})，确认无待办后评论 \`/finish\`。`);
      }
    } else {
      if (!same(actor,issue.user.login)) {
        await reply('只有原任务发布人可以确认结单。');
        continue;
      }
      let reason;
      if (s.status === 'awaiting-upstream') {
        if (!/^无需反馈[ \t]+(?!<[^>]*>$)\S/.test(arg)) {
          await reply('请先登记上游反馈。确实无需对外提交时，请评论 `/finish 无需反馈 <理由>` 并说明原因。');
          continue;
        }
        reason = '无需反馈';
      } else {
        if (arg && arg !== '暂无回复') {
          await reply('已登记上游反馈。请核对复核记录后评论 `/finish`，或按 14 天无回复规则处理。');
          continue;
        }
        const recheck = comments.find(entry=>entry.id === s.recheck?.id);
        if (!recheck || !mine(recheck.user?.login) || !/^\/followup[ \t]+\S/i.test(recheck.body.trim())) {
          await reply(`请 @${s.claimant} 先针对最新上游反馈提交 \`/followup <复核结论>\`。`);
          continue;
        }
        const due = s.upstreamFeedback.at + fortnight;
        if (arg && (at < due || s.recheck.at < due)) {
          await reply('请等首次登记上游反馈满 14 天后，由认领人再次复核，再评论 `/finish 暂无回复`。');
          continue;
        }
        reason = arg || '跟进完成';
      }
      s.closure = {id:c.id,at,by:actor,reason};
      s.status = 'completed';
      break;
    }
  }
  if (s.status !== 'followup') return;
  const feedback = s.upstreamFeedback;
  const due = feedback.at + fortnight;
  if (!feedback.reminded && now >= due && !(s.recheck?.at >= due)) {
    await notify(`reminder-${feedback.id}`,`@${s.claimant} 上游反馈已登记满 14 天，请复核最新版本和讨论，在本单评论 \`/followup <复核结论>\`。若仍无回复，请 @${issue.user.login} 核实后接手跟踪。`);
    feedback.reminded = true;
  }
}

module.exports = {processFollowup,describe};
