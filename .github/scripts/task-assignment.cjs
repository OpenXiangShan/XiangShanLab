module.exports = async ({ github, context, core }) => {
const timing = require('./task-deadline.cjs');
const {isBugTask} = require('./bug-task/identity.cjs');
let issue = context.payload.issue;
const command = context.payload.comment.body.trim().toLowerCase();
if (!['/assign', '/confirm'].includes(command) || issue.pull_request) {
  return;
}

const owner = context.repo.owner;
const repo = context.repo.repo;
const issueNumber = issue.number;
const actor = context.payload.comment.user.login;
const markerPattern = /<!-- task-assignment:(pending|resolved|failed) claimant=([A-Za-z0-9-]+) -->/;
const sameUser = (left, right) => left.toLowerCase() === right.toLowerCase();

async function reply(body) {
  await github.rest.issues.createComment({
    owner,
    repo,
    issue_number: issueNumber,
    body
  });
}

issue = (await github.rest.issues.get({owner, repo, issue_number: issueNumber})).data;
// ACT4 and bug-analysis tasks have their own claim and delivery rules, including on closed tasks.
if (issue.title.startsWith('[ACT4 Review] ') || isBugTask(issue)) return;
if (issue.state !== 'open') {
  await reply('任务已关闭，不能认领或确认。');
  return;
}

if (!/^\[TASK\]\s+\S/.test(issue.title)) {
  await reply('认领命令只适用于标题以 `[TASK]` 开头的任务 Issue。');
  return;
}

const comments = await github.paginate(github.rest.issues.listComments, {
  owner,
  repo,
  issue_number: issueNumber,
  per_page: 100
});
const lastState = [...comments].reverse().find(comment =>
  comment.user?.login === 'github-actions[bot]' && markerPattern.test(comment.body || '')
);
const stateMatch = lastState?.body.match(markerPattern);
const pendingClaimant = stateMatch?.[1] === 'pending' ? stateMatch[2] : null;
const assignees = issue.assignees.map(assignee => assignee.login);

if (command === '/assign') {
  if (assignees.length) {
    await reply(`该任务已由 ${assignees.map(login => `@${login}`).join('、')} 认领。`);
    return;
  }
  if (pendingClaimant) {
    await reply(`@${pendingClaimant} 的认领请求正在等待 Issue 发布者确认。`);
    return;
  }

  const marker = `<!-- task-assignment:pending claimant=${actor} -->`;
  await reply(`${marker}\n@${issue.user.login}，@${actor} 请求认领该任务。请回复 \`/confirm\` 确认。`);
  return;
}

if (!sameUser(actor, issue.user.login)) {
  await reply(`只有 Issue 发布者 @${issue.user.login} 可以使用 \`/confirm\` 确认认领。`);
  return;
}
if (!pendingClaimant) {
  await reply('当前没有等待确认的认领请求。');
  return;
}

const resolvedMarker = `<!-- task-assignment:resolved claimant=${pendingClaimant} -->`;
const failedMarker = `<!-- task-assignment:failed claimant=${pendingClaimant} -->`;
if (assignees.length && !assignees.some(login => sameUser(login, pendingClaimant))) {
  await reply(`${failedMarker}\n认领未完成：该任务已经分配给 ${assignees.map(login => `@${login}`).join('、')}。`);
  return;
}

if (!assignees.some(login => sameUser(login, pendingClaimant))) {
  // Validate before assigning; an invalid estimate must not start the task.
  try {
    timing.estimatedHours(issue.body);
  } catch (error) {
    await reply(`认领未完成：${error.message} 请发布者修正后重新回复 \`/confirm\`。`);
    return;
  }
  try {
    await github.rest.issues.addAssignees({
      owner,
      repo,
      issue_number: issueNumber,
      assignees: [pendingClaimant]
    });
  } catch (error) {
    await reply(`${failedMarker}\n无法将 @${pendingClaimant} 设为 Assignee。请确认该成员具有仓库协作权限后重新评论 \`/assign\`。`);
    core.setFailed(error.message);
    return;
  }
}

const refreshed = await github.rest.issues.get({ owner, repo, issue_number: issueNumber });
const assigned = refreshed.data.assignees.some(assignee =>
  sameUser(assignee.login, pendingClaimant)
);
if (!assigned) {
  await reply(`${failedMarker}\n无法将 @${pendingClaimant} 设为 Assignee。请确认该成员具有仓库协作权限后重新评论 \`/assign\`。`);
  core.setFailed(`GitHub did not assign ${pendingClaimant}`);
  return;
}

let hours;
try {
  hours = timing.estimatedHours(refreshed.data.body);
} catch (error) {
  await reply(`认领计时尚未开始：${error.message} 请发布者修正后重新回复 \`/confirm\`。`);
  return;
}
const record = timing.makeRecord(pendingClaimant, hours);
await reply(`${resolvedMarker}\n${timing.recordMarker(record)}\n认领已确认：@${pendingClaimant} 现为该任务的执行人。\n成功认领时间：\`${timing.format(record.claimedAt)}\`；预估工时：${hours} 小时（每天 8 小时）。\n截止时间（DDL）：\`${timing.format(record.deadline)}\`（北京时间 UTC+8）。非工作时间和休息日不计时；认领后修改预估工时不会自动改变此 DDL。`);

};
