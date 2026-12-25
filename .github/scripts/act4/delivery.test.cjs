'use strict';

const {test} = require('node:test');
const assert = require('node:assert/strict');
const {validateDelivery, reviewSummary} = require('./delivery.cjs');

const task = {number: 301, claimant: 'Student', upstream: 55, subtask: 0, sha: 'a'.repeat(40)};
const repo = 'OpenXiangShan/XiangShanLab';
const head = 'b'.repeat(40);
const dir = 'ACT4-Contribution/Review/55/0/';
function delivery() {
  const files = ['01-rtl-analysis.md', '02-test-description.md', '03-review.md'].map(name => ({
    filename: dir + name, additions: 1, status: 'added', patch: '@@ -0,0 +1 @@\n+场景分析',
  }));
  const pr = {
    user: {login: 'student'}, base: {repo: {full_name: repo}, ref: 'master'}, head: {sha: head},
    state: 'open', draft: false, merged: false, body: `Refs #301\r\n\r\n评审版本：\`${task.sha}\``,
    changed_files: files.length,
  };
  return {task, pr, repo, defaultBranch: 'master', files};
}

test('同一任务下三份材料和可选二进制证据，支持更新或已合并的交付', () => {
  const input = delivery();
  assert.deepEqual(validateDelivery(input), []);
  input.files[0].status = 'modified';
  input.files.push({filename: dir + 'assets/dut/writeback.png', status: 'added', additions: 0});
  Object.assign(input.pr, {state: 'closed', merged: true, changed_files: 4});
  assert.deepEqual(validateDelivery(input), []);
});

test('仅 Review 报告必交，可选文档允许缺省但不能是空文件', () => {
  for (const optional of [[], [0], [1]]) {
    const input = delivery();
    input.files = [...optional, 2].map(i => input.files[i]);
    input.pr.changed_files = input.files.length;
    assert.deepEqual(validateDelivery(input), []);
    input.files[0].additions = 0;
    assert.notDeepEqual(validateDelivery(input), []);
  }
  const missing = delivery();
  missing.files = [];
  missing.pr.changed_files = 0;
  assert.deepEqual(validateDelivery(missing), [`缺少交付文档：${dir}03-review.md。`]);
});

test('三份文档放错同一子任务目录时，只提示移动目录和重新申请验收', () => {
  const input = delivery();
  input.task = {...task, subtask: 1};
  input.pr.number = 318;
  const errors = validateDelivery(input);
  assert.equal(errors.length, 1);
  assert.match(errors[0], /文件名.*无需改名/);
  assert.ok(errors[0].includes(dir));
  assert.ok(errors[0].includes('ACT4-Contribution/Review/55/1/'));
  assert.match(errors[0], /Issue #301.*\/complete #318/);

  input.files.pop();
  input.pr.changed_files--;
  assert.ok(validateDelivery(input).some(error => error.includes('缺少交付文档')));
});

test('不接受他人提交、跨库、非默认分支、草稿或未合并即关闭的 PR', () => {
  for (const patch of [
    {user: {login: 'other'}}, {base: {repo: {full_name: 'other/test'}, ref: 'master'}},
    {base: {repo: {full_name: repo}, ref: 'dev'}}, {draft: true}, {state: 'closed'},
  ]) {
    const input = delivery();
    Object.assign(input.pr, patch);
    assert.notDeepEqual(validateDelivery(input), [], JSON.stringify(patch));
  }
});

test('任务引用必须唯一、独占一行，不能使用另一个任务或其他版本', () => {
  for (const body of [
    `Refs #302\n${task.sha}`, `Refs #3010\n${task.sha}`, `见 Refs #301\n${task.sha}`,
    `Refs #301 探讨\n${task.sha}`, `Refs #301\nRefs #302\n${task.sha}`,
    `Refs #301\n${head}`, `Refs #301\n${task.sha}0`, `Refs #301\nX${task.sha}`,
  ]) {
    const input = delivery();
    input.pr.body = body;
    assert.notDeepEqual(validateDelivery(input), [], body);
  }
});

test('不接受同一上游 PR 的其他任务、跨目录文件、改名、删除或空白材料', () => {
  for (const patch of [
    {filename: dir.replace('/0/', '/1/') + '01-rtl-analysis.md'},
    {filename: dir.replace('/55/', '/56/') + '01-rtl-analysis.md'},
    {status: 'removed'}, {status: 'renamed'}, {previous_filename: 'elsewhere.md'},
    {additions: 0}, {patch: '@@ -1 +1 @@\n-有内容\n+  \t\n'},
  ]) {
    const input = delivery();
    Object.assign(input.files[0], patch);
    assert.notDeepEqual(validateDelivery(input), [], JSON.stringify(patch));
  }
  for (const filename of ['README.md', dir + 'extra.md', dir + 'assets/../extra.md', dir + 'assets2/f.png']) {
    const input = delivery();
    input.files.push({filename, status: 'added', additions: 1});
    input.pr.changed_files++;
    assert.notDeepEqual(validateDelivery(input), [], filename);
  }
  const input = delivery();
  input.pr.changed_files++;
  assert.notDeepEqual(validateDelivery(input), []);
  input.files.pop();
  input.pr.changed_files = input.files.length;
  assert.notDeepEqual(validateDelivery(input), []);
});

function review(login, body, state = 'APPROVED', commit_id = head) {
  return {user: {login}, body, state, commit_id};
}
function summary(...reviews) {
  return reviewSummary({reviews, head, claimant: task.claimant, maintainers: ['alice', 'bob', 'cindy', 'student']});
}
const a = review('Alice', '01：通过\r\n03: 通过');
const b = review('bob', '- 02: 通过\n- 03: 通过');
const passed = ['通过', '通过', '通过'];

test('两名维护者分审 01、02，共审 03；一般评论不撤销已有批准', () => {
  assert.deepEqual(summary(a, b, review('bob', '', 'COMMENTED')), {
    items: passed, approved: ['Alice', 'bob'], blocked: false, ready: true,
  });
  assert.deepEqual(summary(a, review('bob', '02: 通过')).items, ['通过', '通过', '待审核']);
  assert.equal(summary(a, review('bob', '02: 通过')).ready, false);
});

test('只交报告仍需两人分别 Approve 并明确通过 03，已交附件至少需一人审核', () => {
  const reports = [review('alice', '03: 通过'), review('bob', '03: 通过')];
  const documents = ['03-review.md'];
  const check = reviews => reviewSummary({reviews, head, claimant: task.claimant, maintainers: ['alice', 'bob'], documents});
  assert.equal(check([reports[0], review('bob', '')]).ready, false);
  assert.equal(check([reports[0], review('bob', '03: 通过', 'COMMENTED')]).ready, false);
  assert.equal(check(reports).ready, true);
  documents.push('02-test-description.md');
  assert.equal(check(reports).ready, false);
  assert.equal(check([reports[0], b]).ready, true);
});

test('一人多票、执行人自审和非维护者的意见不计入验收', () => {
  const result = summary(a, review('ALICE', b.body), review('STUDENT', a.body), review('outsider', a.body));
  assert.deepEqual(result, {items: ['待审核', '通过', '待审核'], approved: ['ALICE'], blocked: false, ready: false});
  assert.equal(summary(a, b, review('outsider', '', 'CHANGES_REQUESTED')).ready, true);
});

test('新提交不能沿用旧版批准，所有分项需重新确认', () => {
  const old = [a, b].map(r => ({...r, commit_id: 'c'.repeat(40)}));
  assert.deepEqual(summary(...old), {items: ['待复核', '待复核', '待复核'], approved: [], blocked: false, ready: false});
  assert.deepEqual(summary(...old, a).items, ['通过', '待复核', '待复核']);
  assert.equal(summary(...old, a, b).ready, true);
});

test('分项补充保留其他结论，只有新决定解除阻塞，撤销后的批准不再计入', () => {
  const changes = review('Alice', '01: 补充 写回周期\n03：通过', 'CHANGES_REQUESTED');
  assert.deepEqual(summary(a, b, changes), {items: ['待补充', '通过', '通过'], approved: ['bob'], blocked: true, ready: false});
  assert.equal(summary(a, b, changes, a).ready, true);
  assert.equal(summary(a, b, review('Cindy', '需要补充基线', 'CHANGES_REQUESTED')).ready, false);
  assert.equal(summary(a, b, review('Cindy', '03: 补充 说明验证限制')).ready, false);
  assert.equal(summary(a, b, review('bob', '', 'DISMISSED')).ready, false);
  assert.equal(summary(a, review('bob', '02: 通过不了\n03: 通过')).ready, false);
});

