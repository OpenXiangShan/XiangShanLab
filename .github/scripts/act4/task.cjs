'use strict';

const {createHash} = require('node:crypto');
const {DOCUMENTS, validateDelivery, reviewSummary, reviewDir} = require('./delivery.cjs');
const {BOT} = require('../common/identity.cjs');
const {parseSections, chinaTime} = require('../common/form.cjs');
const {STATUSES} = require('../common/labels.cjs');
const {createTaskApi} = require('../common/engine.cjs');
const timing = require('../task-deadline.cjs');

const PREFIX = '[ACT4 Review] ';
const isReview = issue => !issue.pull_request && Boolean(issue.title?.startsWith(PREFIX));
const isTask = isReview;
const CATEGORIES = {
  'review-task': ['Review 评审任务', '0e7490'],
  issue: ['Issue 调研任务', '3556a8'],
};
// Reserve the upstream follow-up label without making it a Review task state.
const LABELS = {...CATEGORIES, ...STATUSES, followup: ['上游跟进', '5319e7']};
const names = ['01 香山 RTL 场景分析', '02 ACT4 测试形式化描述', '03 上游评审意见'];
const DAY = 86400000;

function parseForm(body) {
  const {sections, errors} = parseSections(body);
  const section = key => sections.get(key) || '';
  const upstream = section('上游 PR').match(/^https:\/\/github\.com\/riscv\/riscv-arch-test\/pull\/([1-9]\d{0,8})\/?$/i)?.[1];
  if (!upstream) errors.push('请填写完整的 riscv/riscv-arch-test 上游 PR 链接。');
  const sha = section('评审版本').toLowerCase();
  if (!/^[a-f0-9]{40}$/.test(sha)) errors.push('评审版本应为 40 位提交 SHA。');
  if (!['指定部分', '整个 PR'].includes(section('范围类型'))) errors.push('请选择范围类型。');
  const raw = section('子任务编号');
  const subtask = !raw || raw === '_No response_' ? null : Number(raw);
  if (subtask !== null && (!/^(0|[1-9]\d*)$/.test(raw) || !Number.isSafeInteger(subtask))) {
    errors.push('子任务编号从 0 开始，填写非负整数；未拆分请留空。');
  } else if (subtask !== null && section('范围类型') === '整个 PR') {
    errors.push('整个 PR 无需子任务编号。若已拆分，请选择「指定部分」。');
  }
  const goal = section('任务背景与目标');
  if (!goal || goal === '_No response_') errors.push('请填写「任务背景与目标」。');
  function integer(key, max) {
    const raw = section(key);
    if (!/^[1-9]\d*$/.test(raw) || Number(raw) > max) errors.push(`「${key}」应为 1 至 ${max} 的整数。`);
    return Number(raw);
  }
  const points = integer('质押积分', Number.MAX_SAFE_INTEGER);
  const level = section('任务难度');
  if (!['低', '中', '高'].includes(level)) errors.push('请选择任务难度。');
  const checklist = section('交付清单').replace(/\[[xX]\]/g, '[ ]');
  if ((checklist.match(/^\s*[-*] \[ \] \S/gm) || []).length < 3) errors.push('请在交付清单列出三份 Review 材料。');
  // Legacy claims included hours in their fingerprint. New claims have no deadline.
  const legacyHours = Number(section('预估工时')) || null;
  const scope = [goal, section('香山验证条件'), section('补充信息')];
  if (subtask !== null) scope.push(subtask);
  const fingerprint = createHash('sha256').update(JSON.stringify([upstream, sha, legacyHours, points, level, checklist,
    section('范围类型'), ...scope])).digest('hex');
  return {errors, spec: {upstream: Number(upstream), sha, points, subtask, fingerprint}};
}

function parseReviewForm(body, issue) {
  const result = parseForm(body);
  if (issue.title.trim() === PREFIX.trim()) result.errors.push('请在标题中写明本次评审的范围。');
  return result;
}

// Only a comment written by our Actions bot may hold the task record.
function record(comments, number) {
  for (const c of comments) {
    if (c.user?.login !== BOT) continue;
    const m = c.body?.match(/^<!-- act4-review-v1:([A-Za-z0-9+/=]+) -->/);
    if (!m) continue;
    const state = JSON.parse(Buffer.from(m[1], 'base64').toString('utf8'));
    if (state.number === number) return {comment: c, state};
  }
  return {state: {number, cursor: 0}};
}

function statusBody(s) {
  const encoded = Buffer.from(JSON.stringify(s)).toString('base64');
  const text = [
    `<!-- act4-review-v1:${encoded} -->`,
    `### ACT4 Review · ${STATUSES[s.status][0]}`,
    '所属目录：`ACT4-Contribution`',
  ];
  if (s.spec) text.push(`上游 PR：riscv/riscv-arch-test#${s.spec.upstream} · 质押积分 ${s.spec.points} 分`);
  if (s.spec && s.status !== 'invalid') {
    const part = s.spec.subtask == null ? '未拆分' : `子任务 ${s.spec.subtask}`;
    text.push(`**本单提交目录（${part}）**：\`${reviewDir(s.spec)}\`\n\n请按下列文件名保存三份材料，在同一个 PR 中提交。`);
    if (!s.pr || !s.summary) text.push(names.map((n, i) => `- ${n}：\`${DOCUMENTS[i]}\``).join('\n'));
  }
  if (s.claimant) text.push(`认领人：@${s.claimant}` + (s.due ? ` · 截止：${chinaTime(s.due)}` : ''));
  if (s.status === 'available') text.push('任务模板检测通过。评论 `/assign` 申请认领，发布人确认并设置 Assignee 后认领生效。');
  if (s.status === 'pending') text.push('等待发布人评论 `/confirm`。如需取消，请评论 `/unclaim`。');
  if (s.assigned && !s.receipt && !s.pr) {
    text.push(`提交三份文档后，在交付 PR 正文独立写一行 \`Refs #${s.number}\`，附上游完整 SHA。回到这里评论 \`/complete #交付PR号\`。`);
  }
  if (s.pr && s.summary) {
    text.push(`交付 PR：#${s.pr} · 版本 \`${s.head.slice(0, 10)}\` · 当前批准：${s.summary.approved.length} / 2`);
    text.push(['| 交付项 | 文件名 | 核对结果 |', '| --- | --- | --- |',
      ...names.map((n, i) => `| ${n} | \`${DOCUMENTS[i]}\` | ${s.summary.items[i]} |`)].join('\n'));
    if (s.status === 'ready') text.push('三项通过，已获两人批准。请维护者合并上述版本。');
    else if (!s.receipt && !s.prematureMerge) text.push('修改意见见交付 PR。新提交需重新审核。可评论 `/sync` 刷新状态。');
  }
  if (s.notice && !s.receipt) text.push(s.notice);
  if (s.receipt) text.push(`交付 PR #${s.pr} 已合并，@${s.claimant} 验收通过（记录号：task-${s.number}）。质押积分 ${s.receipt.points} 分，由管理员核对后结算。`);
  return text.join('\n\n');
}

const desiredLabels = status => ['act4/review-task', ...(status ? [`act4/${status}`] : [])];
const isManagedLabel = name => typeof name === 'string' && name.startsWith('act4/') &&
  Object.hasOwn(LABELS, name.slice(5));
const labelSpecs = Object.entries(LABELS).map(([key, [description, color]]) => ({
  name: `act4/${key}`, description, color,
}));
const isLabelEvent = name => typeof name === 'string' && name.startsWith('act4/') &&
  Object.hasOwn(LABELS, name.slice(5));

function makeApi(github, context) {
  return createTaskApi({github, context, config: {
    kind: 'review',
    isTask,
    parseForm: parseReviewForm,
    validate: validateDelivery,
    summarize: reviewSummary,
    pendingItems: names.map(() => '待复核'),
    usesHours: false,
    desiredLabels,
    isManagedLabel,
    record,
    renderStatus: statusBody,
  }});
}

module.exports = {
  makeApi, STATUSES, LABELS, parseForm, isReview, isTask, record,
  desiredLabels, isManagedLabel, labelSpecs, isLabelEvent,
};
