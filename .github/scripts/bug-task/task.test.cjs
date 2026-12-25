'use strict';
const {test} = require('node:test');
const assert = require('node:assert/strict');
const {makeApi, record, parseBugForm, isBugTask, isTask} = require('./task.cjs');
const bot = {login:'github-actions[bot]',type:'Bot'};
const actor = login => ({login,type:'User'});
const now = Date.parse('2026-12-22T08:00:00Z');
const head = 'a'.repeat(40);
const review = (login,body='',state='APPROVED',commit_id=head) =>
  ({user:actor(login),body,state,commit_id,submitted_at:'2026-12-22T09:00:00Z'});

function bugBody({directory='debug', issue='https://github.com/OpenXiangShan/XiangShan/issues/5943'} = {}) {
  return `### 所属目录

${directory}

### 香山 Issue

${issue}

### 任务背景与目标

围绕香山 Issue #5943 完成问题复现、根因分析及修复验证。

### 交付清单

- [ ] 提交测试用例、运行方法及结果
- [ ] 分析触发条件与根因

### 任务难度

高

### 预估工时

32

### 质押积分

50

### 补充信息

提交目录：xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-5943/`;
}

function checkLabels(issue, status, ...extra) {
  assert.deepEqual(issue.labels.map(l=>l.name).sort(),
    ['bug-task', `bug-task/${status}`, ...extra].sort(),
    `任务 #${issue.number} 应保留 bug-task、bug-task/${status} 状态及无关标签`);
}

async function pilot() {
  const issue = {number:1,user:actor('PsyGH'),title:'[TASK] 香山 Issue #5943：Incorrect mtval',
    body:bugBody(),state:'open',labels:[{name:'bug-task'}],assignees:[]};
  const store = new Map([[1,issue]]);
  const notes = new Map([[1,[]]]);
  let seq = 100;
  const context = {repo:{owner:'OpenXiangShan',repo:'XiangShanLab'},
    payload:{repository:{default_branch:'master'}}};
  const root = 'xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-5943/';
  const pr = {number:318,user:actor('student'),base:{ref:'master',repo:{full_name:'OpenXiangShan/XiangShanLab'}},
    head:{sha:head,repo:{full_name:'student/XiangShanLab'}},changed_files:3,state:'open',draft:false,
    body:'Refs #1',merged:false};
  const files = [
    {filename:root+'analysis.md',additions:2,status:'added',patch:'@@ -0,0 +1,2 @@\n+分析'},
    {filename:root+'repro.S',additions:1,status:'added',patch:'@@ -0,0 +1 @@\n+nop'},
    {filename:'xiangshan-course/docs/6-xiangshan-debug/VERSIONS.md',additions:1,status:'modified',patch:'@@ -1 +1,2 @@\n+案例'},
  ];
  const reviews = [];
  const permissions = new Map([['psygh','write'],['alice','write'],['bob','write'],['student','read']]);
  const wrap = data=>({data:structuredClone(data)});
  const get = a=>store.get(a.issue_number);
  function add(number,user,body) {
    const c = {id:seq++,user,body};
    notes.get(number).push(c);
    return c;
  }
  const github = {paginate:async (fn,args)=>structuredClone(await fn(args)),rest:{
    repos:{getCollaboratorPermissionLevel:({username})=>wrap({permission:permissions.get(username.toLowerCase()) ?? 'read'})},
    issues:{
      get:a=>wrap(get(a)),
      update:a=>{for (const key of ['state','title','body','state_reason']) if (a[key] !== undefined) get(a)[key]=a[key];return wrap(get(a));},
      listComments:a=>notes.get(a.issue_number),createComment:a=>wrap(add(a.issue_number,bot,a.body)),
      updateComment:a=>{const c=[...notes.values()].flat().find(c=>c.id===a.comment_id);c.body=a.body;return wrap(c);},
      addLabels:a=>{for(const name of a.labels) get(a).labels.push({name});},
      removeLabel:a=>{get(a).labels=get(a).labels.filter(l=>l.name!==a.name);},
      addAssignees:a=>{get(a).assignees=a.assignees.map(actor);return wrap(get(a));},removeAssignees:a=>{get(a).assignees=[];},
    },
    pulls:{get:()=>wrap(pr),listFiles:()=>files,listReviews:()=>reviews},
  }};
  const process = (n=1,t=now)=>makeApi(github,context).process(n,t);
  const comment = (login,body,n=1)=>add(n,actor(login),body);
  const submit = async ()=>{comment('student','/assign');comment('PsyGH','/confirm');comment('student','/complete #318');return process();};
  const merge = ()=>Object.assign(pr,{state:'closed',merged:true,merged_at:'2026-12-22T10:00:00Z',merge_commit_sha:'b'.repeat(40)});
  return {process,store,notes,comment,submit,pr,files,reviews,merge,github,context,permissions,issues:github.rest.issues};
}

test('识别带 bug-task 标签的 [TASK] Issue，普通 [TASK] 与 Review 任务不混淆', () => {
  const bug = {title:'[TASK] 香山 Issue #5943：mtval',labels:[{name:'bug-task'}]};
  assert.equal(isBugTask(bug), true);
  assert.equal(isTask(bug), true);
  assert.equal(isBugTask({...bug,labels:[]}), false);
  assert.equal(isTask({title:'[TASK] 课程作业',labels:[{name:'bug-task'}]}), true);
  assert.equal(isBugTask({title:'[TASK] 课程作业',labels:[]}), false);
  assert.equal(isBugTask({title:'[ACT4 Review] x',labels:[{name:'bug-task'}]}), false);
  assert.equal(isBugTask({...bug,pull_request:{}}), false);
});

test('解析 Bug 分析表单并计算冻结指纹', () => {
  const valid = parseBugForm(bugBody());
  assert.deepEqual(valid.errors, []);
  assert.equal(valid.spec.upstream, 5943);
  assert.equal(valid.spec.course, '6-xiangshan-debug');
  assert.equal(valid.spec.hours, 32);
  assert.equal(valid.spec.points, 50);
  assert.equal(valid.spec.level, '高');
  assert.match(valid.spec.fingerprint, /^[0-9a-f]{64}$/);
  for (const override of [
    {issue:'https://github.com/OpenXiangShan/XiangShan/pull/5943'},
    {issue:'_No response_'}, {directory:'unknown'}, {directory:'../debug'},
  ]) {
    assert.ok(parseBugForm(bugBody(override)).errors.length, JSON.stringify(override));
  }
  const body = bugBody();
  assert.ok(parseBugForm(body.replace(/- \[ \] .*/g, '- 无清单')).errors.length);
  assert.ok(parseBugForm(body.replace('### 质押积分\n\n50', '### 质押积分\n\n0')).errors.length);
  assert.ok(parseBugForm(body.replace('### 预估工时\n\n32', '### 预估工时\n\n0')).errors.length);
});

test('Bug 任务走完整状态机：待认领 → 待确认 → 进行中 → 待验收 → 待合并 → 已完成', async () => {
  const p = await pilot();
  const issue = p.store.get(1);
  const available = await p.process();
  assert.equal(available.status, 'available');
  checkLabels(issue, 'available');
  assert.ok(p.notes.get(1)[0].body.includes('<!-- bug-task-v1:'));
  assert.ok(p.notes.get(1)[0].body.includes('xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-5943/'));
  assert.ok(p.notes.get(1)[0].body.includes('香山 Issue：#5943'));

  p.comment('student', '/assign');
  assert.equal((await p.process()).status, 'pending');
  checkLabels(issue, 'pending');

  p.comment('PsyGH', '/confirm');
  const active = await p.process();
  assert.equal(active.status, 'active');
  checkLabels(issue, 'active');
  assert.deepEqual(issue.assignees, [actor('student')]);
  assert.ok(Number.isFinite(active.due));
  const confirmation = p.notes.get(1).find(c => c.body.includes('认领已确认'));
  assert.match(confirmation.body, /<!-- task-assignment:resolved claimant=student -->/);
  assert.match(confirmation.body, /<!-- task-deadline:/);

  const reviewState = await p.submit();
  assert.equal(reviewState.status, 'review');
  checkLabels(issue, 'review');
  assert.equal(reviewState.pr, 318);
  assert.deepEqual(reviewState.summary.items, ['待审核']);
  assert.ok(record(p.notes.get(1), 1).comment.body.includes('Bug 分析交付'));

  p.reviews.push(review('alice'));
  assert.equal((await p.process()).status, 'review');
  p.reviews.push(review('bob'));
  assert.equal((await p.process()).status, 'ready');
  checkLabels(issue, 'ready');

  p.merge();
  const done = await p.process();
  assert.equal(done.status, 'completed');
  assert.equal(done.receipt.points, 50);
  assert.equal(issue.state, 'closed');
  assert.equal(issue.state_reason, 'completed');
  await p.process();
  checkLabels(issue, 'completed');
  assert.equal(p.notes.get(1).filter(c => c.body.includes('记录号：task-1')).length, 1);
});

test('Bug 交付初检失败不进入待验收；修改意见和新提交可回到待补充/待验收', async () => {
  const p = await pilot();
  const removed = p.files.filter(file => file.filename.includes('/xiangshan-issue-5943/'));
  for (let i = p.files.length - 1; i >= 0; i--) {
    if (p.files[i].filename.includes('/xiangshan-issue-5943/')) p.files.splice(i, 1);
  }
  p.pr.changed_files = p.files.length;
  p.comment('student', '/assign');
  p.comment('PsyGH', '/confirm');
  p.comment('student', '/complete #318');
  const rejected = await p.process();
  assert.equal(rejected.status, 'active');
  assert.equal(rejected.pr, undefined);
  assert.ok(p.notes.get(1).some(c => c.body.includes('缺少交付材料')));

  p.files.push(...removed);
  p.pr.changed_files = p.files.length;
  p.comment('student', '/complete #318');
  assert.equal((await p.process()).status, 'review');

  p.reviews.push(review('alice', '请补充波形', 'CHANGES_REQUESTED'));
  assert.equal((await p.process()).status, 'changes');
  p.reviews.push(review('alice', '', 'DISMISSED'), review('alice'), review('bob'));
  assert.equal((await p.process()).status, 'ready');
  p.pr.head.sha = 'd'.repeat(40);
  assert.equal((await p.process()).status, 'review');
});

test('未完成两人验收就合并的 Bug 交付不计验收，修订后重新申请', async () => {
  const p = await pilot();
  await p.submit();
  p.merge();
  const invalid = await p.process();
  assert.equal(invalid.status, 'invalid');
  assert.equal(invalid.receipt, undefined);
  assert.equal(invalid.prematureMerge, true);
});

test('旧 ACT4 Bug 状态评论和标签会在同步时迁移到 bug-task/*', async () => {
  const p = await pilot();
  const issue = p.store.get(1);
  await p.process();
  const {comment, state} = record(p.notes.get(1), 1);
  comment.body = comment.body.replace(/^<!-- bug-task-v1:/, '<!-- act4-review-v1:');
  issue.labels = [
    {name: 'bug-task'},
    {name: 'act4/bug-task'},
    {name: 'act4/available'},
    {name: 'documentation'},
  ];
  const synced = await p.process();
  assert.equal(synced.status, 'available');
  checkLabels(issue, 'available', 'documentation');
  assert.match(comment.body, /^<!-- bug-task-v1:/);
  assert.equal(state.number, 1);
});

test('普通 [TASK] 任务不进入 Bug 状态机；旧认领脚本忽略 bug-task 任务', async () => {
  const {run} = require('./run.cjs');
  const assign = require('../task-assignment.cjs');
  const core = {error:assert.fail,setFailed:assert.fail};
  const p = await pilot();
  const issue = p.store.get(1);
  const ordinary = {...issue, title:'[TASK] 课程作业', labels:[]};
  const listForRepo = () => [ordinary];
  const github = {rest:{repos:p.github.rest.repos, issues:{listForRepo}},paginate:async fn=>fn()};
  await run({github, context:{...p.context, eventName:'issues', payload:{issue:ordinary}}, core});
  assert.deepEqual(p.notes.get(1), []);
  // Old assignment workflow must ignore bug-task issues.
  const comment = {body:'/assign', user:actor('student')};
  await assign({github:p.github, context:{...p.context, payload:{issue, comment}}, core});
  assert.deepEqual(p.notes.get(1), []);
});

test('Bug 工作流只创建 bug-task/<status> 标签，并修复被删除的状态标签', async () => {
  const {run} = require('./run.cjs');
  const p = await pilot();
  const labels = [{name:'documentation'}];
  const created = [];
  p.issues.listLabelsForRepo = () => labels;
  p.issues.createLabel = ({name, color, description}) => {
    created.push(name);
    labels.push({name, color, description});
  };
  const sync = (eventName, payload = {}) => run({
    github: p.github,
    core: {error: assert.fail, setFailed: assert.fail},
    context: {...p.context, eventName, payload: {...p.context.payload, ...payload}},
  });
  await sync('push');
  assert.equal(created.length, 8);
  assert.ok(created.includes('bug-task/available'));
  assert.ok(created.includes('bug-task/completed'));
  assert.ok(!created.some(name => name.startsWith('act4/')));
  p.issues.listForRepo = () => [];
  await sync('workflow_dispatch');
  assert.equal(created.length, 8);
  const issue = p.store.get(1);
  await sync('issues', {issue});
  checkLabels(issue, 'available');
  const name = 'bug-task/available';
  labels.splice(labels.findIndex(label => label.name === name), 1);
  issue.labels = issue.labels.filter(label => label.name !== name);
  p.issues.listForRepo = () => [issue];
  await sync('label', {action: 'deleted', label: {name}});
  checkLabels(issue, 'available');
  assert.deepEqual(created.slice(8), [name]);
});
