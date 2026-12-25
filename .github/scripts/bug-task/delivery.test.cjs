'use strict';

const {test} = require('node:test');
const assert = require('node:assert/strict');
const {validateBugDelivery, bugSummary} = require('./delivery.cjs');

const task = {number: 301, claimant: 'Student', upstream: 5943, course: '6-xiangshan-debug'};
const repo = 'OpenXiangShan/XiangShanLab';
const head = 'b'.repeat(40);
const bugRoot = 'xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-5943/';
const bugVersions = 'xiangshan-course/docs/6-xiangshan-debug/VERSIONS.md';
function bugDelivery() {
  const files = [
    {filename: bugRoot + 'analysis.md', additions: 1, status: 'added', patch: '@@ -0,0 +1 @@\n+分析'},
    {filename: bugRoot + 'repro.S', additions: 1, status: 'added', patch: '@@ -0,0 +1 @@\n+nop'},
    {filename: bugVersions, additions: 1, status: 'modified', patch: '@@ -1 +1,2 @@\n+案例'},
  ];
  const pr = {
    user: {login: 'student'}, base: {repo: {full_name: repo}, ref: 'master'}, head: {sha: head},
    state: 'open', draft: false, merged: false, body: 'Refs #301\r\n\r\n香山 Issue #5943',
    changed_files: files.length,
  };
  return {task, pr, repo, defaultBranch: 'master', files};
}

test('Bug 交付允许目录内文档、二进制证据和章节 VERSIONS.md', () => {
  const input = bugDelivery();
  assert.deepEqual(validateBugDelivery(input), []);
  input.files.push({filename: bugRoot + 'assets/wave.png', status: 'added', additions: 0});
  input.files.push({filename: bugRoot + 'case/repro.elf', status: 'added', additions: 0});
  input.pr.changed_files = input.files.length;
  assert.deepEqual(validateBugDelivery(input), []);
});

test('Bug 交付拒绝错误作者、目标、任务引用、目录外文件和空材料', () => {
  for (const patch of [
    {user: {login: 'other'}}, {base: {repo: {full_name: 'other/test'}, ref: 'master'}},
    {base: {repo: {full_name: repo}, ref: 'dev'}}, {draft: true}, {state: 'closed'},
    {body: `Refs #302\n香山 Issue #5943`}, {body: '香山 Issue #5943'},
  ]) {
    const input = bugDelivery();
    Object.assign(input.pr, patch);
    assert.notDeepEqual(validateBugDelivery(input), [], JSON.stringify(patch));
  }
  for (const patch of [
    {filename: bugRoot.replace('5943', '5944') + 'analysis.md'},
    {filename: 'xiangshan-course/docs/6-xiangshan-debug/README.md'},
    {filename: bugRoot + 'assets/../analysis.md'},
    {status: 'removed'}, {status: 'renamed'}, {previous_filename: 'elsewhere.md'},
  ]) {
    const input = bugDelivery();
    Object.assign(input.files[0], patch);
    assert.notDeepEqual(validateBugDelivery(input), [], JSON.stringify(patch));
  }
  for (const mutate of [
    input => { input.files[0].additions = 0; input.files[0].patch = '@@ -1 +1 @@\n-有内容\n+  \t\n'; },
    input => { input.files.splice(0, 1); input.pr.changed_files = input.files.length; },
    input => { input.files[2].additions = 0; input.files[2].patch = '@@ -1 +1 @@\n+\n'; },
  ]) {
    const input = bugDelivery();
    mutate(input);
    assert.notDeepEqual(validateBugDelivery(input), []);
  }
});

test('Bug 交付放错目录时提示移动目录并重新申请验收', () => {
  const input = bugDelivery();
  const wrong = bugRoot.replace('5943', '5944');
  input.files.forEach(file => {
    if (file.filename.startsWith(bugRoot)) file.filename = file.filename.replace(bugRoot, wrong);
  });
  input.pr.number = 318;
  const errors = validateBugDelivery(input);
  assert.equal(errors.length, 1);
  assert.ok(errors[0].includes(bugRoot));
  assert.ok(errors[0].includes('xiangshan-issue-5944'));
  assert.match(errors[0], /Issue #301.*\/complete #318/);
});

function bugReview(login, state = 'APPROVED', commit_id = head) {
  return {user: {login}, body: '', state, commit_id};
}
function bugS(...reviews) {
  return bugSummary({reviews, head, claimant: task.claimant, maintainers: ['alice', 'bob', 'cindy', 'student']});
}

test('Bug 分析需要两位维护者批准当前版本，自审和普通评论不计入', () => {
  assert.deepEqual(bugS(bugReview('alice')), {
    items: ['待审核'], approved: ['alice'], blocked: false, ready: false,
  });
  assert.deepEqual(bugS(bugReview('alice'), bugReview('bob')), {
    items: ['通过'], approved: ['alice', 'bob'], blocked: false, ready: true,
  });
  assert.equal(bugS(bugReview('student'), bugReview('alice'), bugReview('outsider')).ready, false);
  assert.equal(bugS(bugReview('bob'), {user: {login: 'bo'}, state: 'APPROVED', commit_id: head}).ready, false);
  assert.equal(bugS(bugReview('student')).ready, false);
});

test('Bug 分析的新提交、修改意见和撤销分别阻止或恢复验收', () => {
  assert.equal(bugS(bugReview('alice', 'APPROVED', 'c'.repeat(40)), bugReview('bob')).ready, false);
  const blocked = bugS(bugReview('alice'), bugReview('bob'), bugReview('Cindy', 'CHANGES_REQUESTED'));
  assert.equal(blocked.ready, false);
  assert.equal(blocked.blocked, true);
  assert.deepEqual(blocked.items, ['待补充']);
  assert.equal(bugS(bugReview('alice'), bugReview('bob'), bugReview('Cindy', 'CHANGES_REQUESTED'),
    bugReview('Cindy', 'DISMISSED')).ready, true);
  assert.equal(bugS(bugReview('alice'), bugReview('bob'), bugReview('bob', 'DISMISSED')).ready, false);
});
