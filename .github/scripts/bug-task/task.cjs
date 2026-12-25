'use strict';

const {BOT} = require('../common/identity.cjs');
const {chinaTime} = require('../common/form.cjs');
const {createTaskApi} = require('../common/engine.cjs');
const {bugDir, validateBugDelivery, bugSummary} = require('./delivery.cjs');
const {parseBugForm} = require('./form.cjs');
const {isBugTask} = require('./identity.cjs');
const {
  STATUSES, desiredLabels, isManagedLabel, labelSpecs, isLabelEvent,
} = require('./labels.cjs');

const BUG_TASK_MARKER = 'bug-task-v1';
const LEGACY_MARKER = 'act4-review-v1';
const isTask = isBugTask;

function decodeState(encoded) {
  return JSON.parse(Buffer.from(encoded, 'base64').toString('utf8'));
}

// Prefer the new marker. During migration, adopt a Bug task record written by
// the old ACT4 workflow; Review records are never accepted here.
function record(comments, number) {
  let legacy = null;
  for (const c of comments) {
    if (c.user?.login !== BOT) continue;
    const current = c.body?.match(new RegExp(`^<!-- ${BUG_TASK_MARKER}:([A-Za-z0-9+/=]+) -->`));
    if (current) {
      const state = decodeState(current[1]);
      if (state.number === number) return {comment: c, state};
      continue;
    }
    const old = c.body?.match(new RegExp(`^<!-- ${LEGACY_MARKER}:([A-Za-z0-9+/=]+) -->`));
    if (old) {
      const state = decodeState(old[1]);
      if (state.number === number && state.kind === 'bug') legacy = {comment: c, state};
    }
  }
  return legacy || {state: {number, cursor: 0}};
}

function statusBody(s) {
  const encoded = Buffer.from(JSON.stringify(s)).toString('base64');
  const text = [
    `<!-- ${BUG_TASK_MARKER}:${encoded} -->`,
    `### Bug 分析任务 · ${STATUSES[s.status][0]}`,
    s.spec ? `所属目录：\`xiangshan-course/docs/${s.spec.course}\`` : '所属目录：`xiangshan-course/docs/`',
  ];
  if (s.spec) text.push(`香山 Issue：#${s.spec.upstream} · 质押积分 ${s.spec.points} 分`);
  if (s.spec && s.status !== 'invalid') {
    text.push(`**本单提交目录**：\`${bugDir(s.spec)}\`\n\n请在同一个 PR 中提交分析文档、复现程序、运行脚本和关键日志，并按任务要求更新章节 \`VERSIONS.md\`。`);
  }
  if (s.claimant) text.push(`认领人：@${s.claimant}` + (s.due ? ` · 截止：${chinaTime(s.due)}` : ''));
  if (s.status === 'available') text.push('任务模板检测通过。评论 `/assign` 申请认领，发布人确认并设置 Assignee 后认领生效。');
  if (s.status === 'pending') text.push('等待发布人评论 `/confirm`。如需取消，请评论 `/unclaim`。');
  if (s.assigned && !s.receipt && !s.pr) {
    text.push(`提交交付材料后，在交付 PR 正文独立写一行 \`Refs #${s.number}\`。回到这里评论 \`/complete #交付PR号\`。`);
  }
  if (s.pr && s.summary) {
    text.push(`交付 PR：#${s.pr} · 版本 \`${s.head.slice(0, 10)}\` · 当前批准：${s.summary.approved.length} / 2`);
    text.push(['| 交付项 | 核对结果 |', '| --- | --- |', `| Bug 分析交付 | ${s.summary.items[0]} |`].join('\n'));
    if (s.status === 'ready') text.push('交付通过，已获两人批准。请维护者合并上述版本。');
    else if (!s.receipt && !s.prematureMerge) text.push('修改意见见交付 PR。新提交需重新审核。可评论 `/sync` 刷新状态。');
  }
  if (s.notice && !s.receipt) text.push(s.notice);
  if (s.receipt) text.push(`交付 PR #${s.pr} 已合并，@${s.claimant} 验收通过（记录号：task-${s.number}）。质押积分 ${s.receipt.points} 分，由管理员核对后结算。`);
  return text.join('\n\n');
}

function makeApi(github, context) {
  return createTaskApi({github, context, config: {
    kind: 'bug',
    isTask,
    parseForm: parseBugForm,
    validate: validateBugDelivery,
    summarize: bugSummary,
    pendingItems: ['待复核'],
    usesHours: true,
    desiredLabels,
    isManagedLabel,
    record,
    renderStatus: statusBody,
  }});
}

module.exports = {
  BUG_TASK_MARKER, LEGACY_MARKER, makeApi, STATUSES, parseBugForm, isBugTask, isTask, record,
  statusBody, desiredLabels, isManagedLabel, labelSpecs, isLabelEvent,
};
