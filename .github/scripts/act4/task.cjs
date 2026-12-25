'use strict';

const {createHash} = require('node:crypto');
const {DOCUMENTS, validateDelivery, reviewSummary, reviewDir} = require('./delivery.cjs');
const {BOT, same} = require('../common/identity.cjs');
const {parseSections, chinaTime} = require('../common/form.cjs');
const {STATUSES: sharedStatuses} = require('../common/labels.cjs');
const {createTaskApi} = require('../common/engine.cjs');
const todo = require('./todo.cjs');
const {parseTodoForm, validateLinks} = require('./todo-form.cjs');
const followup = require('./followup.cjs');

const PREFIXES = {
  'review-task': '[ACT4 Review] ', 'todo-task': '[ACT4 TODO] ',
  'test-plan-task': '[ACT4 Test Plan] ', 'dependency-task': '[ACT4 Dependency] ',
};
function categoryFor(issue) {
  if (!issue.pull_request) return Object.keys(PREFIXES).find(key => issue.title?.startsWith(PREFIXES[key]));
}
const isReview = issue => categoryFor(issue) === 'review-task';
const isTask = issue => Boolean(categoryFor(issue));
const CATEGORIES = {
  'review-task': ['评审已有 PR', '0e7490'], 'todo-task': ['ACT4 测试实现任务', '3556a8'],
  'test-plan-task': ['针对测试缺口提出新计划', '7654aa'],
  'dependency-task': ['改进 ACT4 依赖的上游项目', '966000'],
};
const STATUSES = {
  ...sharedStatuses,
  research: ['调研中', '0969da'], 'waiting-upstream': ['等待上游确认', 'd4a72c'], developing: ['开发中', '1158c7'],
  'awaiting-upstream': ['待提交上游', '1a7382'], followup: ['上游跟进中', '5319e7'],
};
const LABELS = {...CATEGORIES, ...STATUSES};
const names = ['香山 RTL 场景分析（可选）', 'ACT4 测试形式化描述（可选）', 'Review 报告（必交）'];

function parseForm(body, isTodo = false) {
  if (isTodo) return parseTodoForm(body);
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
  if (!/^[ \t]*[-*] \[ \] .*?(?:03-review\.md|Review\s*报告|上游评审意见)/im.test(checklist)) {
    errors.push('请在交付清单中列出必交项：- [ ] Review 报告（03-review.md）。');
  }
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
  if (issue.title.trim() === PREFIXES['review-task'].trim()) result.errors.push('请在标题中写明本次评审的范围。');
  return result;
}

// Only a comment written by our Actions bot may hold the task record.
function record(comments, number, kind = 'review') {
  for (const c of comments) {
    if (c.user?.login !== BOT) continue;
    const m = c.body?.match(/^<!-- act4-(review|todo)-v1:([A-Za-z0-9+/=]+) -->/);
    if (!m) continue;
    const state = JSON.parse(Buffer.from(m[2], 'base64').toString('utf8'));
    if (state.number === number) return {comment: c, state, wrongKind: m[1] !== kind || Boolean(state.kind && state.kind !== kind)};
  }
  return {state: {number, cursor: 0}};
}

function statusBody(s) {
  const encoded = Buffer.from(JSON.stringify(s)).toString('base64');
  if (s.kind === 'todo') return todo.statusBody(s, encoded, STATUSES[s.status][0]);
  const text = [
    `<!-- act4-review-v1:${encoded} -->`,
    `### ACT4 Review · ${STATUSES[s.status][0]}`,
    '所属目录：`ACT4-Contribution`',
  ];
  if (s.spec) text.push(`上游 PR：riscv/riscv-arch-test#${s.spec.upstream} · 质押积分 ${s.spec.points} 分`);
  if (s.spec && s.status !== 'invalid') {
    const part = s.spec.subtask == null ? '未拆分' : `子任务 ${s.spec.subtask}`;
    text.push(`**本单提交目录（${part}）**：\`${reviewDir(s.spec)}\`\n\n只需提交 Review 报告。其他两份分析材料按需附在同一个 PR 中，无需创建占位文件。`);
    if (!s.pr || !s.summary) text.push(names.map((n, i) => `- ${n}：\`${DOCUMENTS[i]}\``).join('\n'));
  }
  if (s.claimant) text.push(`认领人：@${s.claimant}` + (s.due ? ` · 截止：${chinaTime(s.due)}` : ''));
  if (s.status === 'available') text.push('评论 `/assign` 申请认领，原发布人回复 `/confirm` 后提交报告 PR，并在本单评论 `/complete #交付PR号`。合并后继续跟进上游，复核完成后由原发布人结单。');
  if (s.status === 'pending') text.push('等待发布人评论 `/confirm`。如需取消，请评论 `/unclaim`。');
  if (s.assigned && !s.receipt && !s.pr) {
    text.push(`提交报告后，在交付 PR 正文独立写一行 \`Refs #${s.number}\`，附上游完整 SHA。回到这里评论 \`/complete #交付PR号\`。`);
  }
  if (s.pr && s.summary) {
    text.push(`交付 PR：#${s.pr} · 版本 \`${s.head.slice(0, 10)}\` · 当前批准：${s.summary.approved.length} / 2`);
    text.push(['| 交付项 | 文件名 | 核对结果 |', '| --- | --- | --- |',
      ...names.map((n, i) => `| ${n} | \`${DOCUMENTS[i]}\` | ${s.summary.items[i]} |`)].join('\n'));
    if (s.status === 'ready') text.push('已提交的材料均通过审核，已获两人批准。请维护者合并上述版本。');
    else if (!s.receipt && !s.prematureMerge) text.push('修改意见见交付 PR。新提交需重新审核。可评论 `/sync` 刷新状态。');
  }
  if (s.notice && !s.receipt) text.push(s.notice);
  if (s.receipt && (s.status !== 'completed' || s.closure)) {
    text.push(`交付 PR #${s.pr} 已合并，@${s.claimant} 内部验收通过（记录号：task-${s.number}）。质押积分 ${s.receipt.points} 分，第一阶段积分由管理员核对后结算。`);
    text.push(...followup.describe(s));
  } else if (s.receipt) text.push(`交付 PR #${s.pr} 已合并，@${s.claimant} 验收通过（记录号：task-${s.number}）。质押积分 ${s.receipt.points} 分，由管理员核对后结算。`);
  return text.join('\n\n');
}

const desiredLabels = (status, issue) => [categoryFor(issue), status].filter(Boolean).map(key => `act4/${key}`);
const isManagedLabel = (name, issue) => {
  if (name === 'act4/issue') return true; // Retire the former standalone Issue category.
  if (typeof name !== 'string' || !name.startsWith('act4/')) return false;
  const category = categoryFor(issue);
  const managed = ['review-task', 'todo-task'].includes(category) ? LABELS : CATEGORIES;
  return Object.hasOwn(managed, name.slice(5));
};
const labelSpecs = Object.entries(LABELS).map(([key, [description, color]]) => ({
  name: `act4/${key}`, description, color,
}));
const isLabelEvent = name => typeof name === 'string' && name.startsWith('act4/') &&
  Object.hasOwn(LABELS, name.slice(5));

function makeApi(github, context, writer) {
  const {issues, pulls, git: reader} = github.rest;
  const repo = context.repo;
  function forIssue(issue, getReviews) {
    if (isReview(issue)) return {
      kind: 'review', parseForm: parseReviewForm,
      mergedStatus: 'awaiting-upstream', followup: followup.processFollowup,
    };
    if (categoryFor(issue) !== 'todo-task') return {labelOnly: true};
    const api = todo.makeApi({issues, pulls, getReviews, repo, same, reader, writer});
    return {
      kind: 'todo',
      async parseForm(body, current, s) {
        const {errors, spec} = parseTodoForm(body);
        if (current.title.trim() === PREFIXES['todo-task'].trim()) errors.push('请在标题中写明本次任务的范围。');
        if (!errors.length && !s.assigned && current.state === 'open') {
          errors.push(...await validateLinks(spec, {issues, pulls, repo}));
        }
        return {errors, spec};
      },
      delivery: {
        parseComment: todo.parseComment, prepare: api.prepareBranch, command: api.command, refresh: api.refresh,
        async confirm(s) {
          await api.prepareBranch(s);
          if (!s.spec.upstreamIssue) return todo.firstStep;
          s.upstreamIssue = s.spec.upstreamIssue;
          return `已登记[上游 Issue #${s.upstreamIssue}](https://github.com/riscv/riscv-arch-test/issues/${s.upstreamIssue})。请直接参与原讨论，无需重复开单。上游同意后贴回回复链接即可开发。`;
        },
        unclaimError(s, current, actor) {
          if (s.pr) return '已关联交付 PR，请先联系发布人核对该 PR。';
          if (s.upstreamIssue && !same(actor, current.user.login)) {
            return '上游 Issue 已登记。请联系原发布人确认后，由原发布人评论 `/unclaim` 重新开放任务。';
          }
        },
        reset(s) {
          delete s.upstreamIssue; delete s.upstreamConfirmedBy;
          delete s.branch; delete s.branchSha; delete s.branchError;
        },
      },
    };
  }
  return createTaskApi({github, context, config: {
    isTask, forIssue, validate: validateDelivery,
    summarize(votes) {
      const root = reviewDir(votes.task);
      const documents = DOCUMENTS.filter(name => votes.files.some(file => file.filename === root + name));
      return reviewSummary({...votes, documents});
    },
    pendingItems: names.map(() => '待复核'),
    desiredLabels, isManagedLabel, record, renderStatus: statusBody,
  }});
}

module.exports = {
  makeApi, STATUSES, LABELS, parseForm, categoryFor, isReview, isTask, record,
  desiredLabels, isManagedLabel, labelSpecs, isLabelEvent,
};
