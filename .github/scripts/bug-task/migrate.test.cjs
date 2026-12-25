'use strict';
const {test} = require('node:test');
const assert = require('node:assert/strict');
const {migrate, planIssue} = require('./migrate.cjs');

const bot = {login: 'github-actions[bot]', type: 'Bot'};
const state = {number: 227, kind: 'bug', status: 'review', claimant: 'yoga416', cursor: 10, spec: {upstream: 5943, course: '6-xiangshan-debug', points: 50}};
const encoded = Buffer.from(JSON.stringify(state)).toString('base64');
const oldComment = {id: 9, user: bot, body: `<!-- act4-review-v1:${encoded} -->\n### Bug 分析任务 · 待验收`};
const newComment = {id: 9, user: bot, body: `<!-- bug-task-v1:${encoded} -->\n### Bug 分析任务 · 待验收`};

function issue(overrides = {}) {
  return {
    number: 227, title: '[TASK] 香山 Issue #5943：Incorrect mtval',
    labels: [{name: 'bug-task'}, {name: 'act4/bug-task'}, {name: 'act4/review'}, {name: 'documentation'}],
    ...overrides,
  };
}

test('规划旧 Bug 任务迁移：新增 bug-task 状态、移除旧 act4 标签并转换评论标记', () => {
  const plan = planIssue(issue(), [oldComment]);
  assert.equal(plan.status, 'review');
  assert.deepEqual(plan.add, ['bug-task/review']);
  assert.deepEqual(plan.remove.sort(), ['act4/bug-task', 'act4/review']);
  assert.ok(plan.commentUpdate);
  assert.match(plan.commentUpdate.body, /^<!-- bug-task-v1:/);
  assert.ok(!plan.commentUpdate.body.includes('act4-review-v1'));
});

test('已迁移任务无需改动；缺少状态评论时跳过', () => {
  const done = planIssue(issue({labels: [{name: 'bug-task'}, {name: 'bug-task/review'}]}), [newComment]);
  assert.deepEqual(done.add, []);
  assert.deepEqual(done.remove, []);
  assert.equal(done.commentUpdate, null);
  assert.equal(done.status, 'review');

  const missing = planIssue(issue(), []);
  assert.equal(missing.skip, '缺少机器人状态评论');
});

test('新标记但残留旧标签时只修正标签', () => {
  const plan = planIssue(issue(), [newComment]);
  assert.deepEqual(plan.add, ['bug-task/review']);
  assert.deepEqual(plan.remove.sort(), ['act4/bug-task', 'act4/review']);
  assert.equal(plan.commentUpdate, null);
});

function mockGithub(issues, commentsByIssue) {
  const calls = [];
  const github = {rest: {issues: {
    listForRepo: () => issues,
    listComments: ({issue_number}) => commentsByIssue.get(issue_number) || [],
    updateComment: args => { calls.push(['updateComment', args]); },
    addLabels: args => { calls.push(['addLabels', args]); },
    removeLabel: args => { calls.push(['removeLabel', args]); },
  }}};
  github.paginate = async (fn, args) => structuredClone(await fn(args));
  return {github, calls};
}

test('默认预演不写 GitHub；apply 时更新评论和标签', async () => {
  const comments = new Map([[227, [structuredClone(oldComment)]]]);
  const issues = [issue(), {...issue(), number: 228, title: '[ACT4 Review] x', labels: [{name: 'bug-task'}]}];
  const core = {info() {}, error: assert.fail, setFailed: assert.fail};
  const context = {repo: {owner: 'OpenXiangShan', repo: 'XiangShanLab'}};

  const dry = mockGithub(structuredClone(issues), comments);
  const dryReport = await migrate({github: dry.github, context, core});
  assert.equal(dryReport.scanned, 1);
  assert.equal(dryReport.migrated, 1);
  assert.equal(dry.calls.length, 0);

  const apply = mockGithub(structuredClone(issues), comments);
  const applied = await migrate({github: apply.github, context, core, apply: 'true'});
  assert.equal(applied.migrated, 1);
  assert.deepEqual(apply.calls.map(call => call[0]), ['updateComment', 'addLabels', 'removeLabel', 'removeLabel']);
  assert.match(apply.calls[0][1].body, /^<!-- bug-task-v1:/);
  assert.deepEqual(apply.calls[1][1].labels, ['bug-task/review']);
  assert.deepEqual(apply.calls.slice(2).map(call => call[1].name).sort(), ['act4/bug-task', 'act4/review']);
});
