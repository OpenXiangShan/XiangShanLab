'use strict';
const {test} = require('node:test');
const assert = require('node:assert/strict');
const {makeApi,record,parseForm,LABELS} = require('./task.cjs');
const bot = {login:'github-actions[bot]',type:'Bot'};
const actor = login => ({login,type:'User'});
const now = Date.parse('2026-12-22T08:00:00Z');
const sha = '5e3c745b8fb490babcc964a83e594a90d0d41e29';
const head = 'a'.repeat(40);
const review = (login,body,state='APPROVED',commit_id=head) => ({user:actor(login),body,state,commit_id,submitted_at:'2026-12-22T09:00:00Z'});
const votes = [review('PsyGH','01: 通过\n03: 通过'), review('yoga416','02: 通过\n03: 通过')];

function checkReviewLabels(issue, status, ...extra) {
  assert.deepEqual(issue.labels.map(l=>l.name).sort(), ['act4/review-task', `act4/${status}`, ...extra].sort(),
    `任务 #${issue.number} 应仅保留 Review 类别、${status} 状态及无关标签`);
}

// In-memory GitHub REST double: the only persistent task data are issue comments.
async function pilot() {
  const body = `### 任务背景与目标

评审 FADD.S 的 NaN-boxing 用例。

### 上游 PR

https://github.com/riscv/riscv-arch-test/pull/2618

### 评审版本

${sha}

### 范围类型

指定部分

### 子任务编号

0

### 交付清单

- [ ] 01 香山 RTL 场景分析
- [ ] 02 ACT4 测试形式化描述
- [ ] 03 上游评审意见

### 任务难度

中

### 质押积分

1

### 补充信息

请提供基线对比。`;
  const issue = {number:1,user:actor('PsyGH'),title:'[ACT4 Review] FADD.S',body,state:'open',labels:[],assignees:[]};
  const store = new Map([[1,issue]]);
  const notes = new Map([[1,[]]]);
  let seq = 100;
  const context = {repo:{owner:'OpenXiangShan',repo:'XiangShanLab'},payload:{repository:{default_branch:'master'}}};
  const pr = {number:318,user:actor('student'),base:{ref:'master',repo:{full_name:'OpenXiangShan/XiangShanLab'}},
    head:{sha:head,repo:{full_name:'student/XiangShanLab'}},changed_files:3,state:'open',draft:false,body:`Refs #1\n${sha}`,merged:false};
  const files = ['01-rtl-analysis.md','02-test-description.md','03-review.md'].map(f=>({filename:`ACT4-Contribution/Review/2618/0/${f}`,additions:2,status:'added'}));
  const reviews = [];
  const permissions = new Map([['psygh','write'],['yoga416','admin'],['xyz517','write']]);
  const wrap = data=>({data:structuredClone(data)});
  const get = a=>store.get(a.issue_number);
  function add(number,user,body) {
    const c = {id:seq++,user,body};
    notes.get(number).push(c);
    return c;
  }
  const github = {paginate:async (fn,args)=>structuredClone(await fn(args)),rest:{
    repos:{getCollaboratorPermissionLevel:({owner,repo,username})=>{
      assert.deepEqual({owner,repo},context.repo);
      return wrap({permission:permissions.get(username.toLowerCase()) ?? 'read'});
    }},
    issues:{
      get:a=>wrap(get(a)),
      update:a=>{for (const key of ['state','title','body']) if (a[key] !== undefined) get(a)[key]=a[key];return wrap(get(a));},
      listComments:a=>notes.get(a.issue_number),createComment:a=>wrap(add(a.issue_number,bot,a.body)),
      updateComment:a=>{const c=[...notes.values()].flat().find(c=>c.id===a.comment_id);c.body=a.body;return wrap(c);},
      addLabels:a=>{for(const name of a.labels) get(a).labels.push({name});},
      removeLabel:a=>{get(a).labels=get(a).labels.filter(l=>l.name!==a.name);},
      addAssignees:a=>{get(a).assignees=a.assignees.map(actor);return wrap(get(a));},removeAssignees:a=>{get(a).assignees=[];},
    },
    pulls:{get:()=>wrap(pr),listFiles:()=>files,listReviews:()=>reviews},
  }};
  const fork = {};
  const process = (n=1,t=now)=>makeApi(github,context,fork.writer).process(n,t);
  const comment = (login,body,n=1)=>add(n,actor(login),body);
  const submit = async ()=>{comment('student','/assign');comment('PsyGH','/confirm');comment('student','/complete #318');return process();};
  const merge = ()=>Object.assign(pr,{state:'closed',merged:true,merged_at:'2026-12-22T10:00:00Z',merge_commit_sha:'b'.repeat(40)});
  return {process,store,notes,comment,submit,pr,files,reviews,merge,github,context,permissions,issues:github.rest.issues,fork};
}

test('普通 Issue、未授权发布、前缀近似或交付 PR：即使带 ACT4 标签与命令也不改动', async ()=>{
  for (const patch of [
    {title:'[TASK] Review: 旧任务'}, {title:'[TASK] 原有课程任务'}, {title:'[ACT4 Review]无空格'},
    {title:'[ACT4 上游 Review] 跟进'}, {title:'普通讨论'}, {title:' [ACT4 Review] 错误前缀'},
    {user:actor('student')}, {user:bot}, {pull_request:{}}, {state:'closed'},
  ]) {
    const p=await pilot();
    const i=Object.assign(p.store.get(1),{labels:[{name:'act4/available'}]},patch);
    p.comment('student','/assign');p.comment('PsyGH','/confirm');
    const before=structuredClone([i,p.notes]);
    assert.equal(await p.process(),undefined);
    assert.deepEqual([i,p.notes],before);
  }
});

test('仅按本仓库当前权限处理发布人的任务，收回写权限后暂停处理',async ()=>{
  const p=await pilot();const issue=p.store.get(1);issue.user=actor('new-author');
  p.permissions.set('new-author','triage');
  assert.equal(await p.process(),undefined);
  assert.deepEqual(p.notes.get(1),[]);
  p.permissions.set('new-author','write');
  p.comment('student','/assign');assert.equal((await p.process()).status,'pending');
  p.permissions.set('new-author','read');p.comment('new-author','/confirm');
  assert.equal(await p.process(),undefined);
  checkReviewLabels(issue,'pending');assert.deepEqual(issue.assignees,[]);
});

test('审批人失去写权限后批准不再计入，新获得写权限者可以参与验收',async ()=>{
  const p=await pilot();await p.submit();p.reviews.push(...votes);
  assert.equal((await p.process()).status,'ready');
  p.permissions.set('yoga416','read');
  const s=await p.process();assert.equal(s.status,'review');
  assert.deepEqual(s.summary.approved,['PsyGH']);
  p.permissions.set('new-reviewer','write');
  p.reviews.push(review('new-reviewer','02: 通过\n03: 通过'));
  assert.equal((await p.process()).status,'ready');
});

test('仅有写权限的其他用户能在交付前代退领',async ()=>{
  const p=await pilot();const issue=p.store.get(1);
  p.comment('student','/assign');p.comment('PsyGH','/confirm');await p.process();
  p.comment('other','/unclaim');assert.equal((await p.process()).status,'active');
  assert.deepEqual(issue.assignees,[actor('student')]);
  p.permissions.set('other','write');p.comment('other','/unclaim');
  assert.equal((await p.process()).status,'available');assert.deepEqual(issue.assignees,[]);
});

test('旧版表单保留原指纹，已认领任务仍能确认和交付',async ()=>{
  const p=await pilot();const issue=p.store.get(1);
  issue.body=issue.body.replace('### 质押积分','### 预估工时\n\n16\n\n### 质押积分');
  issue.body=issue.body.replace('### 交付清单','### 香山验证条件\n\n昆明湖 V2，记录源寄存器和写回值。\n\n### 交付清单');
  p.comment('student','/assign');const pending=await p.process();
  assert.equal(pending.status,'pending');
  // Fingerprint persisted by the original workflow for this form.
  assert.equal(pending.spec.fingerprint,'7c1e29c53329f778c0ddaf44f35c41d1549be298aa997f4fe19c49b08ec1647c');
  p.comment('PsyGH','/confirm');const active=await p.process();
  assert.equal(active.assigned,'student');assert.equal(active.due,undefined);
  p.comment('student','/complete #318');assert.equal((await p.process()).status,'review');
});

test('重复同步只维护本单的状态标签和一条机器人记录，不能伪造记录',async ()=>{
  const p=await pilot();const i=p.store.get(1);
  const extra=['documentation','act4/floating-point'];
  i.labels=[...extra,'act4/active','act4/completed'].map(name=>({name}));
  await p.process();await p.process();
  checkReviewLabels(i,'available',...extra);
  assert.equal(p.notes.get(1).length,1);
  assert.equal(record([{user:actor('student'),body:p.notes.get(1)[0].body}],1).state.status,undefined);
  assert.equal(record(p.notes.get(1),2).state.status,undefined);
});

test('竞争认领、身份检查和退领；新任务不计算截止时间或提醒', async ()=>{
  const p=await pilot();
  p.comment('student','/assign');p.comment('other','/assign');p.comment('other','/confirm');
  const pending=await p.process();assert.equal(pending.claimant,'student');assert.equal(pending.status,'pending');
  checkReviewLabels(p.store.get(1),'pending');
  p.comment('PsyGH','/confirm');p.comment('other','/complete #318');
  const active=await p.process();assert.equal(active.status,'active');
  checkReviewLabels(p.store.get(1),'active');
  assert.equal(active.assigned,'student');assert.equal(active.due,undefined);
  assert.equal((await p.process(1,now+7*86400000)).reminder,undefined);
  assert.ok(p.notes.get(1).every(c=>!/预估工时|计时|截止|到期/.test(c.body)));
  assert.match(record(p.notes.get(1),1).comment.body,/Refs #1[\s\S]*\/complete #交付PR号/);
  p.comment('student','/unclaim');assert.equal((await p.process()).status,'available');
  assert.deepEqual(p.store.get(1).assignees,[]);
  checkReviewLabels(p.store.get(1),'available');
});

test('只交 Review 报告：双人批准并合并后，原任务仍由认领人跟进', async () => {
  const p = await pilot();
  const issue = p.store.get(1);
  issue.body = issue.body.replace(/### 交付清单[\s\S]*?### 任务难度/,
    '### 交付清单\n\n- [ ] [03 Review 报告（必交）](report.md)\n\n### 任务难度');
  p.files.splice(0, 2);
  p.pr.changed_files = p.files.length;
  const submitted = await p.submit();
  assert.equal(submitted.status, 'review');
  assert.deepEqual(submitted.summary.items, ['未提交（可选）', '未提交（可选）', '待审核']);
  p.reviews.push(review('PsyGH', '03: 通过'));
  assert.equal((await p.process()).status, 'review');
  p.reviews.push(review('yoga416', '03: 通过'));
  assert.equal((await p.process()).status, 'ready');
  p.merge();
  assert.equal((await p.process()).status, 'awaiting-upstream');
  assert.equal(issue.state, 'open');
  assert.deepEqual(issue.assignees,[actor('student')]);
});

test('若附上 01 或 02，双人通过 03 后仍须至少一人审核该附件', async () => {
  for (const index of [0, 1]) {
    const p = await pilot();
    p.files.splice(1 - index, 1);
    p.pr.changed_files = p.files.length;
    assert.equal((await p.submit()).status, 'review');
    p.reviews.push(review('PsyGH', '03: 通过'), review('yoga416', '03: 通过'));
    const pending = await p.process();
    assert.equal(pending.status, 'review');
    assert.equal(pending.summary.items[index], '待审核');
    p.reviews.push(review('PsyGH', `0${index + 1}: 通过\n03: 通过`));
    assert.equal((await p.process()).status, 'ready');
  }
});

test('交付、补充、复核、手动合并后只留一份验收记录，积分由管理员结算', async ()=>{
  const p=await pilot();
  assert.equal((await p.submit()).status,'review');
  checkReviewLabels(p.store.get(1),'review');
  p.reviews.push(review('PsyGH','01: 补充 请附波形\n03: 通过','CHANGES_REQUESTED'),votes[1]);
  const change = await p.process();assert.equal(change.status,'changes');
  checkReviewLabels(p.store.get(1),'changes');
  assert.deepEqual(change.summary.items,['待补充','通过','通过']);
  p.reviews.push(votes[0]);assert.equal((await p.process()).status,'ready');
  p.pr.head.sha = 'd'.repeat(40);assert.equal((await p.process()).status,'review');
  p.reviews.push(...votes.map(v=>({...v,commit_id:p.pr.head.sha})));
  assert.equal((await p.process()).status,'ready');
  checkReviewLabels(p.store.get(1),'ready');
  p.merge();
  assert.equal((await p.process()).receipt.points,1);await p.process();
  checkReviewLabels(p.store.get(1),'awaiting-upstream');
  assert.equal(p.store.get(1).state,'open');
  assert.equal(p.notes.get(1).filter(c=>c.body.includes('记录号：task-1')).length,1);
  assert.match(record(p.notes.get(1),1).comment.body,/管理员核对后结算/);
});

test('未通过三项审核就合并，事后补票也不生成验收记录',async ()=>{
  const p=await pilot();await p.submit();p.merge();p.reviews.push(...votes);
  for(let i=0;i<2;i++) {const s=await p.process();assert.equal(s.receipt,undefined);assert.equal(s.status,'invalid');}
  p.comment('other','/complete #319');
  assert.equal((await p.process()).pr,318);
  Object.assign(p.pr,{number:319,state:'open',merged:false,merged_at:null,head:{sha:'c'.repeat(40)}});
  p.reviews.length=0;
  p.comment('student','/complete #319');
  const revised=await p.process();
  assert.equal(revised.pr,319);assert.equal(revised.status,'review');assert.equal(revised.receipt,undefined);
});

test('拒绝错误范围和缺失材料；关闭但未合并的 PR 可以重新交付',async ()=>{
  const p=await pilot();const missing=p.files.pop();assert.equal((await p.submit()).status,'active');
  p.files.push(missing);p.comment('student','/complete #318');assert.equal((await p.process()).status,'review');
  p.pr.state='closed';const state=await p.process();assert.equal(state.status,'active');assert.equal(state.pr,undefined);
  p.pr.state='open';p.comment('student','/complete #318');assert.equal((await p.process()).status,'review');
});

test('已认领的范围和分值不能被静默替换，表单还原后可继续',async ()=>{
  const p=await pilot();const i=p.store.get(1);i.user=actor('PsyGH');
  const body=i.body;p.comment('student','/assign');await p.process();
  i.body=body.replace('### 质押积分\n\n1','### 质押积分\n\n500');assert.equal((await p.process()).status,'invalid');
  i.body=body;p.comment('PsyGH','/confirm');assert.equal((await p.process()).status,'active');
  assert.ok(parseForm(body.replace(`### 评审版本\n\n${sha}`,'### 评审版本\n\nabc')).errors.length);
});


test('只有作者能确认，机器人点名通知并指派认领人',async ()=>{
  const p=await pilot();const issue=p.store.get(1);issue.user=actor('yoga416');
  p.comment('student','/assign');p.comment('PsyGH','/confirm');
  const pending=await p.process();assert.equal(pending.status,'pending');assert.equal(pending.due,undefined);
  assert.ok(p.notes.get(1).some(c=>c.body.includes('@yoga416，@student 请求认领')));
  p.comment('yoga416','/confirm');const s=await p.process();
  assert.equal(s.status,'active');assert.equal(s.assigned,'student');assert.equal(s.due,undefined);
  assert.equal(issue.assignees[0].login,'student');
  assert.ok(p.notes.get(1).some(c=>c.body.includes('认领已确认')&&c.body.includes('@student')));
});

test('旧任务保留已记录的截止时间，临近到期只提醒一次',async ()=>{
  const p=await pilot();const issue=p.store.get(1);
  issue.body=issue.body.replace('### 质押积分','### 预估工时\n\n16\n\n### 质押积分');
  p.comment('student','/assign');p.comment('PsyGH','/confirm');await p.process();
  const {comment,state}=record(p.notes.get(1),1);
  state.spec.hours=16;
  state.due=now+2*86400000;
  const encoded=Buffer.from(JSON.stringify(state)).toString('base64');
  comment.body=`<!-- act4-review-v1:${encoded} -->`;
  const active=await p.process();
  assert.equal(active.status,'active');assert.equal(active.due,state.due);
  assert.match(comment.body,/截止：2026-12-24 16:00/);
  assert.equal((await p.process(1,now+86400000)).reminder,true);
  await p.process(1,now+7*86400000);
  assert.equal(p.notes.get(1).filter(c=>c.body.includes('本单')&&c.body.includes('到期')).length,1);
});

test('GitHub 拒绝指派或静默忽略申请，认领不生效',async ()=>{
  for(const code of [0,422]) {
    const p=await pilot();p.issues.addAssignees=()=>{if(code)throw Object.assign(new Error('unavailable'),{status:code});return {data:{assignees:[]}};};
    p.comment('student','/assign');p.comment('PsyGH','/confirm');
    const s=await p.process();assert.equal(s.status,'available');assert.equal(s.claimant,undefined);assert.equal(s.assigned,undefined);
    assert.ok(p.notes.get(1).some(c=>c.body.includes('无法指派 @student，认领未生效')));
  }
});

test('已有人负责的任务不会被覆盖；PR 类任务不进入 Review 流程',async ()=>{
  const p=await pilot();const i=p.store.get(1);i.assignees=[actor('other')];p.comment('student','/assign');
  assert.equal((await p.process()).claimant,undefined);assert.equal(i.assignees[0].login,'other');
  i.title='[TASK] PR: 增补测试';assert.equal(await p.process(),undefined);
});

test('发布时显示具体目录，0 号和 1 号独立，未拆分的任务不增加层级',async ()=>{
  const p=await pilot();
  await p.process();
  assert.ok(p.notes.get(1)[0].body.includes('`ACT4-Contribution/Review/2618/0/`'));
  const i=p.store.get(1);
  const change = n=>i.body.replace('### 子任务编号\n\n0',`### 子任务编号\n\n${n}`);
  assert.equal(parseForm(change(1)).spec.subtask,1);
  for(const value of ['01','-1','../0','1.5','task-0']) assert.ok(parseForm(change(value)).errors.length);
  assert.ok(parseForm(i.body.replace('指定部分','整个 PR')).errors.length);
  i.body=change('_No response_').replace('指定部分','整个 PR');
  assert.equal((await p.process()).status,'available');
  assert.ok(p.notes.get(1)[0].body.includes('`ACT4-Contribution/Review/2618/`'));
  assert.equal((await p.submit()).status,'active');
  p.files.forEach(file=>file.filename=file.filename.replace('/2618/0/','/2618/'));
  p.comment('student','/complete #318');assert.equal((await p.process()).status,'review');
});

test('请求修改可直接阻止验收；恢复批准后仍核对实际 Assignee',async ()=>{
  const p=await pilot();await p.submit();
  p.reviews.push(...votes,review('xyz517','请附波形。','CHANGES_REQUESTED'));
  assert.equal((await p.process()).status,'changes');
  p.reviews.push(review('xyz517','','DISMISSED'));
  assert.equal((await p.process()).status,'ready');
  p.store.get(1).assignees=[actor('other')];
  p.merge();const state=await p.process();
  assert.equal(state.status,'invalid');assert.equal(state.receipt,undefined);
  assert.equal(p.store.get(1).state,'open');
});

test('正常任务不触发 ACT4 写操作；旧认领入口忽略 ACT4 指令', async ()=>{
  const {run} = require('./run.cjs');
  const assign = require('../task-assignment.cjs');
  const p = await pilot();
  const issue = p.store.get(1);
  const ordinary = {...issue, title:'[TASK] 课程作业'};
  const outsider = {...issue, user:actor('student')};
  const bug = {...issue,title:'[TASK] 香山 Issue #5943',labels:[{name:'bug-task'}]};
  const listForRepo = () => [ordinary, bug, outsider, {...issue,pull_request:{}}];
  const github = {rest:{repos:p.github.rest.repos,issues:{listForRepo}},paginate:async fn=>fn()};
  await run({github, context:p.context});
  await run({github:{}, context:{...p.context,repo:{owner:'student',repo:'XiangShanLab'}}});
  await run({github:{}, context:{...p.context,payload:{issue:ordinary}}});
  for (const title of ['[ACT4 Review] FADD.S', '[ACT4 TODO] FADD.S']) {
    issue.title = title;
    for (const command of ['/assign','/confirm']) {
      const comment = {body:command,user:actor('student')};
      await assign({github:p.github,context:{...p.context,payload:{issue,comment}}});
    }
  }
  assert.deepEqual(p.notes.get(1),[]);
});

test('首单发布前可初始化标签；重复同步不覆盖现有标签，删除后恢复任务状态', async ()=>{
  const {run} = require('./run.cjs');
  const p = await pilot();
  const labels = [{name:'documentation'}, {name:'act4/active', color:'abcdef'}];
  const created = [];
  p.issues.listLabelsForRepo = () => labels;
  p.issues.createLabel = ({name,color,description}) => {
    created.push(name);
    labels.push({name,color,description});
  };
  const sync = (eventName,payload={}) => run({github:p.github,core:{error:assert.fail,setFailed:assert.fail},
    context:{...p.context,eventName,payload:{...p.context.payload,...payload}}});
  await sync('push');
  const expected = Object.keys(LABELS).length - 1; // act4/active already exists.
  assert.equal(created.length,expected);
  for (const key of ['review-task','todo-task','test-plan-task','dependency-task','awaiting-upstream','followup']) {
    assert.ok(created.includes(`act4/${key}`));
  }
  assert.ok(!created.includes('act4/issue'));
  assert.ok(!created.includes('act4/bug-task'));
  assert.deepEqual(p.notes.get(1),[]);
  p.issues.listForRepo = () => [];
  await sync('workflow_dispatch');
  assert.equal(created.length,expected);
  const issue = p.store.get(1);
  await sync('issues',{issue});
  checkReviewLabels(issue,'available');
  const name = 'act4/available';
  labels.splice(labels.findIndex(l=>l.name===name),1);
  issue.labels = issue.labels.filter(l=>l.name!==name);
  p.issues.listForRepo = () => [issue];
  await sync('label',{action:'deleted',label:{name}});
  checkReviewLabels(issue,'available');
  assert.deepEqual(created.slice(expected),[name]);
  assert.deepEqual(labels.slice(0,2),[{name:'documentation'},{name:'act4/active',color:'abcdef'}]);
  await run({github:{},context:{...p.context,eventName:'label',payload:{label:{name:'documentation'}}}});
});

test('原任务 Issue 跟进跨 fork 交付和复核，合并后重试仅记录一次验收', async ()=>{
  const {run} = require('./run.cjs');
  const p = await pilot();
  const labels = [];
  const i = p.issues;
  i.listLabelsForRepo = () => labels;
  i.createLabel = ({name}) => {assert.ok(!labels.some(l=>l.name===name));labels.push({name});};
  i.create = () => assert.fail('不应新建额外 Issue');
  const core = {info(){},error:assert.fail,setFailed:assert.fail};
  const sync = (context=p.context)=>run({github:p.github,context,core});
  const issue = p.store.get(1);
  await sync({...p.context,payload:{...p.context.payload,issue}});
  checkReviewLabels(issue,'available');
  assert.ok(record(p.notes.get(1),1).comment.body.includes('Review/2618/0/'));
  i.listForRepo = () => [...p.store.values()];
  p.comment('student','/assign');p.comment('PsyGH','/confirm');p.comment('student','/complete #318');
  await sync();
  checkReviewLabels(issue,'review');
  assert.equal(record(p.notes.get(1),1).state.pr,318);
  p.reviews.push(...votes);await sync();
  checkReviewLabels(issue,'ready');
  p.merge();await sync();await sync();
  checkReviewLabels(issue,'awaiting-upstream');
  assert.equal(issue.state,'open');
  p.comment('PsyGH','/finish 无需反馈 本单验证范围已由同组任务反馈。');
  await sync();await sync();
  checkReviewLabels(issue,'completed');
  assert.equal(issue.state,'closed');
  assert.equal(p.notes.get(1).filter(c=>c.body.includes('记录号：task-1')).length,1);
  assert.equal(p.store.size,1);
});

test('测试计划、上游依赖只分配各自的类别标签，不进入认领流程', async ()=>{
  const {run} = require('./run.cjs');
  for (const [prefix,key] of [['Test Plan','test-plan-task'],['Dependency','dependency-task']]) {
    const p = await pilot();
    const issue = p.store.get(1);
    issue.title = `[ACT4 ${prefix}] FADD.S`;
    issue.labels = [{name:'documentation'},{name:'act4/todo-task'},{name:'act4/issue'}];
    p.issues.listLabelsForRepo = () => Object.keys(LABELS).map(k=>({name:`act4/${k}`}));
    p.comment('student','/assign');
    await run({github:p.github,core:{error:assert.fail,setFailed:assert.fail},
      context:{...p.context,eventName:'issues',payload:{...p.context.payload,issue}}});
    assert.deepEqual(issue.labels.map(l=>l.name).sort(),[`act4/${key}`,'documentation']);
    assert.deepEqual(issue.assignees,[]);
    assert.equal(p.notes.get(1).length,1);
  }
});

const upstreamURL = 'https://github.com/riscv/riscv-arch-test/issues/23';
const taskURL = 'https://github.com/OpenXiangShan/XiangShanLab/issues/1';
const deliveryURL = 'https://github.com/XiangShanLab/riscv-arch-test/pull/318';
const submitIssue = `/issue ${upstreamURL}`;
const submitPR = `/pr ${deliveryURL}`;

function attachFork({fork,github}) {
  const refs = new Map([['heads/act4','f'.repeat(40)]]);
  const writes = [];
  const wrap = (ref,sha)=>({data:{ref:`refs/${ref}`,object:{type:'commit',sha}}});
  github.rest.git = {getRef:async ({owner,ref})=>{
    if (owner==='riscv') return wrap(ref,sha);
    if (!refs.has(ref)) throw Object.assign(new Error('Missing ref'),{status:404});
    return wrap(ref,refs.get(ref));
  }};
  const write = ({ref,sha})=>{
    ref = ref.replace(/^refs\//,'');
    writes.push(ref);
    refs.set(ref,sha);
    return wrap(ref,sha);
  };
  Object.assign(fork,{refs,writes,writer:{updateRef:write,createRef:write}});
}

async function todoPilot() {
  const p = await pilot();
  attachFork(p);
  const issue = p.store.get(1);
  issue.title = '[ACT4 TODO] FADD.S';
  issue.body = `### TODO 位置\n\nhttps://github.com/riscv/riscv-arch-test/blob/act4/test.s#L9

### 任务背景与目标\n\n补充 FADD.S 测试。

### 任务难度\n\n中

### 质押积分\n\n1`;
  const upstream = {number:23,html_url:upstreamURL,user:actor('student'),state:'open'};
  const localGet = p.issues.get;
  p.issues.get = a => {
    if (a.owner === p.context.repo.owner) return localGet(a);
    assert.deepEqual([a.owner,a.repo,a.issue_number],['riscv','riscv-arch-test',23]);
    return {data:structuredClone(upstream)};
  };
  Object.assign(p.pr,{html_url:deliveryURL,base:{ref:'task-1',repo:{full_name:'XiangShanLab/riscv-arch-test'}},
    body:`${taskURL}\n${upstreamURL}\n本地验证通过。`});
  const external = a => assert.deepEqual([a.owner,a.repo,a.pull_number],['XiangShanLab','riscv-arch-test',318]);
  p.github.rest.pulls.get = a => {external(a);return {data:structuredClone(p.pr)};};
  p.github.rest.pulls.listReviews = a => {external(a);return p.reviews;};
  p.github.rest.pulls.listFiles = () => assert.fail('TODO 无需核对 Review 文档目录');
  const step = (body,login='student') => {p.comment(login,body);return p.process();};
  const claim = () => {p.comment('student','/assign');p.comment('PsyGH','/confirm');};
  const develop = () => {claim();p.comment('student',submitIssue);p.comment('PsyGH','/upstream-confirm');};
  return {...p,issue,upstream,step,claim,develop};
}

const bugURL = 'https://github.com/OpenXiangShan/XiangShanLab/issues/227';
const bugPrURL = 'https://github.com/OpenXiangShan/XiangShanLab/pull/228';

// Include GitHub's empty-field marker so optional inputs behave like the rendered form.
async function newTodo({source='独立发起',bug='',issue=''}={}) {
  const p = await todoPilot();
  p.issue.body = Object.entries({
    '任务来源类型':source, '前置 Bug 任务':bug, '上游 Issue':issue,
    '任务背景':'已有测试未覆盖负零。','任务目标':'补充 FADD.S 输入组合。','验收要求':'运行生成的测试，核对结果。',
    '参考资料':'', '交付清单':'第一次交付：上游 Issue。第二次交付：代码 PR。', '任务难度':'中', '质押积分':'1', '补充信息':'',
  }).map(([label,value])=>`### ${label}\n\n${value || '_No response_'}`).join('\n\n');
  return p;
}

function attachBug(p) {
  const analysis = {number:227,title:'[TASK] 香山 Issue #5943',state:'closed',state_reason:'completed',
    html_url:bugURL,labels:[{name:'bug-task'},{name:'bug-task/completed'}],assignees:[actor('analyst')]};
  const pr = {number:228,html_url:bugPrURL,state:'closed',merged:true,merged_at:'2026-12-21T10:00:00Z',
    base:{ref:'master',repo:{full_name:'OpenXiangShan/XiangShanLab'}},body:'Refs #227\n\n交付 Bug 分析'};
  p.store.set(227,analysis);
  const read = p.github.rest.pulls.get;
  p.github.rest.pulls.get = a=>{
    if (a.owner!==p.context.repo.owner) return read(a);
    assert.deepEqual([a.repo,a.pull_number],['XiangShanLab',228]);
    return {data:structuredClone(pr)};
  };
  return {analysis,pr};
}

test('独立发起无需来源链接，未预填上游 Issue 时仍由认领人分两次交付',async ()=>{
  const p = await newTodo();
  assert.equal((await p.process()).status,'available');
  p.claim();
  const claimed = await p.process();
  assert.equal(claimed.status,'research');
  assert.equal(claimed.upstreamIssue,undefined);
  assert.equal((await p.step(submitIssue)).status,'waiting-upstream');
  await p.step('/upstream-confirm','PsyGH');
  assert.equal((await p.step(submitPR)).status,'review');
});

test('新版 TODO 不能缺少背景、目标或验收要求，即使其他字段完整也不能认领',async ()=>{
  for (const field of ['任务背景','任务目标','验收要求']) {
    const p = await newTodo();
    p.issue.body = p.issue.body.replace(new RegExp(`### ${field}\\n\\n[^\\n]+`),`### ${field}\n\n_No response_`);
    const state = await p.step('/assign');
    assert.equal(state.status,'invalid',field);
    assert.equal(state.claimant,undefined);
  }
});

test('预填他人已有的上游 Issue：确认认领后直接等待上游，仍需核实通过才接受代码 PR',async ()=>{
  const p = await newTodo({issue:upstreamURL});
  p.upstream.user = actor('upstream-author');
  assert.equal((await p.step('/assign')).status,'pending');
  const claimed = await p.step('/confirm','PsyGH');
  assert.equal(claimed.status,'waiting-upstream');
  assert.equal(claimed.upstreamIssue,23);
  assert.equal(claimed.assigned,'student');
  assert.equal((await p.step(submitPR)).pr,undefined);
  assert.equal((await p.step('/upstream-confirm','PsyGH')).status,'developing');
  assert.equal((await p.step(submitPR)).status,'review');
});

test('预填链接必须指向指定仓库的真实 Issue，错误链接不会创建任务分支', async () => {
  for (const patch of [{pull_request: {}}, {html_url: upstreamURL.replace('riscv/', 'other/')}, {number: 42}]) {
    const p = await newTodo({issue: upstreamURL});
    Object.assign(p.upstream, patch);
    p.claim();
    const state = await p.process();
    assert.equal(state.status, 'invalid');
    assert.equal(state.claimant, undefined);
    assert.deepEqual(p.fork.writes, []);
  }
});

test('承接 Bug 并预填 Issue：重新认领沿用讨论和任务分支，须重新核实方案', async () => {
  const p = await newTodo({source: '承接 Bug 分析', bug: bugPrURL, issue: upstreamURL});
  const {analysis} = attachBug(p);
  const before = structuredClone(analysis);
  p.upstream.user = actor('upstream-author');
  p.claim();
  assert.equal((await p.process()).status, 'waiting-upstream');
  assert.equal((await p.step('/upstream-confirm', 'PsyGH')).status, 'developing');
  assert.equal((await p.step('/unclaim', 'PsyGH')).status, 'available');
  await p.step('/assign', 'other');
  const reassigned = await p.step('/confirm', 'PsyGH');
  assert.equal(reassigned.status, 'waiting-upstream');
  assert.equal(reassigned.assigned, 'other');
  assert.equal(reassigned.upstreamIssue, 23);
  assert.equal(reassigned.upstreamConfirmedBy, undefined);
  assert.deepEqual(p.fork.writes, ['heads/act4', 'heads/task-1']);
  assert.deepEqual(p.store.get(227), before);
});

test('认领后发现他人已创建 Issue：只有原发布人可以代登记，登记不代表批准',async ()=>{
  const p = await newTodo();
  p.upstream.user = actor('upstream-author');
  p.claim();
  for (const user of ['student','yoga416']) assert.equal((await p.step(submitIssue,user)).status,'research');
  const delegated = await p.step(submitIssue,'PsyGH');
  assert.equal(delegated.status,'waiting-upstream');
  assert.equal(delegated.upstreamIssue,23);
  assert.equal(delegated.assigned,'student');
  assert.equal(delegated.upstreamConfirmedBy,undefined);
  await p.step('/upstream-confirm','PsyGH');
  assert.equal((await p.step(submitPR)).status,'review');
});

test('承接 Bug 分析须关联已关闭且带完整完成标签的 Bug 任务，缺失或未完成则不能认领',async ()=>{
  for (const [bug,patch] of [['',{}],[bugURL,{state:'open'}],[bugURL,{labels:[{name:'bug-task'}]}],
    [bugURL,{labels:[{name:'bug-task/completed'}]}]]) {
    const p = await newTodo({source:'承接 Bug 分析',bug});
    const {analysis} = attachBug(p);
    Object.assign(analysis,patch);
    p.claim();
    const state = await p.process();
    assert.equal(state.status,'invalid');
    assert.equal(state.claimant,undefined);
    assert.deepEqual(p.issue.assignees,[]);
    assert.deepEqual(p.fork.writes,[]);
  }
});

test('承接已完成的 Bug 任务或其已合并交付 PR 后，TODO 独立认领，不改动前置任务',async ()=>{
  for (const bug of [bugURL,bugPrURL]) {
    const p = await newTodo({source:'承接 Bug 分析',bug});
    const {analysis} = attachBug(p);
    const before = structuredClone(analysis);
    p.claim();
    const state = await p.process();
    assert.equal(state.status,'research');
    assert.equal(state.assigned,'student');
    assert.deepEqual(p.store.get(227),before);
  }
});

test('前置交付 PR 必须已合并，正文须有独立一行 Refs 指向已完成的 Bug 任务',async ()=>{
  for (const patch of [{merged:false,merged_at:null},{body:'仅提及 #227'},{body:'Refs #227'}]) {
    const p = await newTodo({source:'承接 Bug 分析',bug:bugPrURL});
    const {analysis,pr} = attachBug(p);
    Object.assign(pr,patch);
    if (patch.body==='Refs #227') analysis.labels = [{name:'bug-task'},{name:'bug-task/active'}];
    const state = await p.step('/assign');
    assert.equal(state.status,'invalid');
    assert.equal(state.claimant,undefined);
  }
});

test('只有 TODO 确认指派后才从最新 act4 创建分支，退领后重新认领保留已有代码',async ()=>{
  const p = await todoPilot();
  const {refs,writes} = p.fork;
  await p.step('/assign');
  await p.step('/confirm','other');
  assert.deepEqual(writes,[]);
  const assigned = await p.step('/confirm','PsyGH');
  assert.equal(assigned.branch,'task-1');
  assert.equal(refs.get('heads/task-1'),sha);
  assert.deepEqual(writes,['heads/act4','heads/task-1']);
  assert.ok(p.notes.get(1).some(c=>c.user.login===bot.login && c.body.includes('task-1')));
  refs.set('heads/task-1',head);
  await p.step('/unclaim');
  await p.step('/assign','other');
  const next = await p.step('/confirm','PsyGH');
  assert.equal(next.assigned,'other');
  assert.equal(next.branch,'task-1');
  assert.equal(refs.get('heads/task-1'),head);
  assert.deepEqual(writes,['heads/act4','heads/task-1']);
});

test('任务 #217 使用 task-217，分支名与上游 Issue #23、交付 PR #318 无关',async ()=>{
  const p = await todoPilot();
  const n = 217;
  p.store.set(n,{...p.issue,number:n});
  p.notes.set(n,[]);
  p.pr.body = p.pr.body.replace('/issues/1','/issues/217');
  p.pr.base.ref = 'task-217';
  p.comment('student','/assign',n);
  p.comment('PsyGH','/confirm',n);
  p.comment('student',submitIssue,n);
  p.comment('PsyGH','/upstream-confirm',n);
  p.comment('student',submitPR,n);
  const submitted = await p.process(n);
  assert.equal(submitted.status,'review');
  assert.equal(submitted.branch,'task-217');
  assert.deepEqual(p.fork.writes,['heads/act4','heads/task-217']);
});

test('TODO 分支创建失败保留认领，恢复写权限后 /sync 重试即可',async ()=>{
  const p = await todoPilot();
  const {writer,refs} = p.fork;
  const create = writer.createRef;
  writer.createRef = async ()=>{throw Object.assign(new Error('Forbidden'),{status:403});};
  p.claim();
  const failed = await p.process();
  assert.equal(failed.assigned,'student');
  assert.deepEqual(p.issue.assignees,[actor('student')]);
  assert.equal(failed.branch,undefined);
  assert.equal(refs.has('heads/task-1'),false);
  assert.ok(p.notes.get(1).some(c=>c.user.login===bot.login && c.body.includes('/sync')));
  writer.createRef = create;
  const recovered = await p.step('/sync');
  assert.equal(recovered.assigned,'student');
  assert.equal(recovered.branch,'task-1');
  assert.equal(recovered.status,'research');
  assert.equal(refs.get('heads/task-1'),sha);
});

test('Review 任务和指派失败的 TODO 不创建跨仓库分支',async ()=>{
  const reviewTask = await pilot();
  attachFork(reviewTask);
  const reviewing = await reviewTask.submit();
  assert.equal(reviewing.status,'review');
  assert.equal(reviewing.branch,undefined);
  assert.deepEqual(reviewTask.fork.writes,[]);
  const todo = await todoPilot();
  todo.issues.addAssignees = ()=>{};
  todo.claim();
  const unassigned = await todo.process();
  assert.equal(unassigned.assigned,undefined);
  assert.equal(unassigned.branch,undefined);
  assert.deepEqual(todo.fork.writes,[]);
});

test('Bug 分析只作来源：新 TODO 独立认领，原单不代替两次交付，也不被改动', async ()=>{
  for (const type of ['issues','pull']) {
    const p = await todoPilot();
    const source = `https://github.com/OpenXiangShan/XiangShanLab/${type}/227`;
    p.issue.body = p.issue.body.replace(/^### TODO 位置\n\n\S+/, `### 任务来源\n\n${source}`);
    const analysis = {number:227, title:'[TASK] 香山 Issue #5943', state:'closed',
      labels:[{name:'bug-task'},{name:'act4/completed'}],assignees:[actor('analyst')]};
    p.store.set(227,structuredClone(analysis));
    const initial = await p.process();
    assert.equal(initial.status,'available');
    assert.equal(initial.claimant,undefined);
    assert.equal(initial.spec.source,source);
    p.claim();
    assert.equal((await p.step(`/issue ${source}`)).status,'research');
    assert.equal((await p.step(submitIssue)).status,'waiting-upstream');
    await p.step('/upstream-confirm','PsyGH');
    p.pr.body = `${source}\n${upstreamURL}`;
    assert.equal((await p.step(submitPR)).status,'developing');
    p.pr.body += `\n${taskURL}`;
    assert.equal((await p.step(submitPR)).status,'review');
    assert.deepEqual(p.store.get(227),analysis);
  }
});

test('TODO 认领和两次交付：每步显示回复方式，须由发布人单独确认上游同意', async ()=>{
  const p = await todoPilot();
  const verify = (s,status,hint) => {
    assert.equal(s.status,status);
    assert.deepEqual(p.issue.labels.map(l=>l.name).sort(),['act4/todo-task',`act4/${status}`].sort());
    const records = p.notes.get(1).filter(c=>c.user.login===bot.login && c.body.startsWith('<!-- act4-todo-v1:'));
    assert.equal(records.length,1);
    if (hint) assert.match(records[0].body,hint);
  };
  verify(await p.process(),'available',/\/assign/);
  verify(await p.step('/assign'),'pending',/\/confirm/);
  verify(await p.step('/confirm','PsyGH'),'research',/\/issue https:\/\/github\.com\/riscv\//);
  assert.deepEqual(p.issue.assignees,[actor('student')]);
  const waiting = await p.step(submitIssue);
  verify(waiting,'waiting-upstream',/\/upstream-confirm/);
  assert.equal(waiting.upstreamIssue,23);
  assert.equal(waiting.receipt,undefined);
  for (const who of ['student','yoga416']) verify(await p.step('/upstream-confirm',who),'waiting-upstream');
  verify(await p.step(submitPR),'waiting-upstream');
  const confirmed = await p.step('/upstream-confirm','PsyGH');
  verify(confirmed,'developing',/\/pr https:\/\/github\.com\/XiangShanLab\//);
  assert.equal(confirmed.upstreamConfirmedBy,'PsyGH');
  verify(await p.step('/complete #318'),'developing');
  const submitted = await p.step(submitPR);
  verify(submitted,'review');
  assert.equal(submitted.pr,318);
});

test('TODO 链接仅由单独的 /issue 和 /pr 命令交付，普通讨论、引用和旧格式不改变进度', async ()=>{
  const p = await todoPilot();
  p.claim();
  for (const body of [upstreamURL, `上游 Issue：${upstreamURL}`, `> ${submitIssue}`, `${submitIssue}\n请审核`, '/issue']) {
    assert.equal((await p.step(body)).status,'research');
  }
  assert.equal((await p.step(submitIssue)).status,'waiting-upstream');
  assert.equal((await p.step(`@PsyGH 上游已同意：${upstreamURL}#issuecomment-10`)).status,'waiting-upstream');
  await p.step('/upstream-confirm','PsyGH');
  for (const body of [deliveryURL, `交付 PR：${deliveryURL}`, `示例：${submitPR}`, '/pr #318', `${submitPR} extra`]) {
    assert.equal((await p.step(body)).status,'developing');
  }
  assert.equal((await p.step(submitPR)).status,'review');
});

test('TODO 只接受认领人自己的真实上游 Issue，交付后仅发布人能退领并清除关联', async ()=>{
  const p = await todoPilot();
  p.issue.user = actor('student');
  assert.equal(await p.process(),undefined);
  p.issue.user = actor('PsyGH');
  p.claim();
  assert.equal((await p.step(submitIssue,'other')).status,'research');
  assert.equal((await p.step(submitIssue.replace('riscv/','other/'))).status,'research');
  p.upstream.pull_request = {};
  assert.equal((await p.step(submitIssue)).status,'research');
  delete p.upstream.pull_request;
  p.upstream.user = actor('other');
  assert.equal((await p.step(submitIssue)).status,'research');
  p.upstream.user = actor('student');
  assert.equal((await p.step(submitIssue)).status,'waiting-upstream');
  for (const who of ['student','yoga416']) assert.equal((await p.step('/unclaim',who)).status,'waiting-upstream');
  const released = await p.step('/unclaim','PsyGH');
  assert.equal(released.status,'available');
  assert.equal(released.upstreamIssue,undefined);
  assert.deepEqual(p.issue.assignees,[]);
});

test('认领后换成 Review 前缀不会把同一份任务重新开放或覆盖 TODO 进度', async ()=>{
  const p = await todoPilot();
  p.claim();
  await p.step(submitIssue);
  const title = p.issue.title;
  p.issue.title = '[ACT4 Review] FADD.S';
  await p.step('/assign','other');
  checkReviewLabels(p.issue,'invalid');
  assert.deepEqual(p.issue.assignees,[actor('student')]);
  p.issue.title = title;
  const s = await p.process();
  assert.equal(s.status,'waiting-upstream');
  assert.equal(s.upstreamIssue,23);
});

test('TODO 交付 PR 必须由本人提交至本任务分支，正文准确关联两单；关闭未合并后允许重交', async ()=>{
  const p = await todoPilot();
  p.develop();
  assert.equal((await p.step(submitPR,'other')).status,'developing');
  assert.equal((await p.step(submitPR.replace('XiangShanLab/','riscv/'))).status,'developing');
  const original = structuredClone(p.pr);
  for (const patch of [{user:actor('other')},{draft:true},{base:{...original.base,ref:'main'}},
    {base:{...original.base,ref:'act4'}},{base:{...original.base,ref:'task-2'}},
    {base:{...original.base,repo:{full_name:'riscv/riscv-arch-test'}}},
    {body:`${taskURL}0\n${upstreamURL}`},{body:`${taskURL}\n${upstreamURL}4`}]) {
    Object.assign(p.pr,original,patch);
    assert.equal((await p.step(submitPR)).status,'developing');
  }
  Object.assign(p.pr,original);
  assert.equal((await p.step(submitPR)).status,'review');
  p.pr.state = 'closed';
  const closed = await p.process();
  assert.equal(closed.status,'developing');
  assert.equal(closed.pr,undefined);
  p.pr.state = 'open';
  assert.equal((await p.step(submitPR)).status,'review');
});

test('TODO 已批准的 PR 改投其他任务分支后不再待合并，误合并也不能验收',async ()=>{
  const p = await todoPilot();
  p.develop();
  p.reviews.push(review('PsyGH',''),review('yoga416',''));
  assert.equal((await p.step(submitPR)).status,'ready');
  p.pr.base.ref = 'task-2';
  const changed = await p.step('/sync');
  assert.equal(changed.status,'changes');
  assert.equal(changed.summary.ready,false);
  assert.match(changed.notice,/task-1/);
  p.merge();
  const merged = await p.process();
  assert.equal(merged.status,'invalid');
  assert.equal(merged.receipt,undefined);
  assert.equal(p.issue.state,'open');
});

test('TODO 仅统计当前版本的不同维护者，改动后需复审，合并后定时同步只验收一次', async ()=>{
  const {run} = require('./run.cjs');
  const p = await todoPilot();
  p.develop();
  assert.equal((await p.step(submitPR)).status,'review');
  p.permissions.set('student','write');
  p.reviews.push(...['student','other','PsyGH','psygh'].map(name=>review(name,'')));
  assert.equal((await p.step('/sync')).status,'review');
  p.reviews.push(review('yoga416','','CHANGES_REQUESTED'));
  assert.equal((await p.process()).status,'changes');
  p.reviews.push(review('yoga416',''));
  assert.equal((await p.process()).status,'ready');
  p.pr.head.sha = 'd'.repeat(40);
  assert.equal((await p.process()).status,'review');
  p.reviews.push(...['PsyGH','yoga416'].map(name=>review(name,'','APPROVED',p.pr.head.sha)));
  p.merge();
  p.issues.listForRepo = () => [p.issue];
  p.issues.listLabelsForRepo = () => Object.keys(LABELS).map(k=>({name:`act4/${k}`}));
  const sync = () => run({github:p.github,core:{error:assert.fail,setFailed:assert.fail},context:{...p.context,eventName:'schedule'}});
  await sync();
  assert.equal(p.issue.state,'closed');
  assert.deepEqual(p.issue.labels.map(l=>l.name).sort(),['act4/completed','act4/todo-task']);
  const before = structuredClone(p.notes);
  await sync();
  assert.deepEqual(p.notes,before);
});

test('TODO 合并后补批不能追认，任务保持开放', async ()=>{
  const p = await todoPilot();
  p.develop();
  await p.step(submitPR);
  p.merge();
  p.reviews.push(review('PsyGH',''),{...review('yoga416',''),submitted_at:'2026-12-22T11:00:00Z'});
  const s = await p.process();
  assert.equal(s.status,'invalid');
  assert.equal(s.receipt,undefined);
  assert.equal(p.issue.state,'open');
});

// Exercise the public Issue commands through the same persisted bot comment as Actions.
const upstreamPr = 'https://github.com/riscv/riscv-arch-test/pull/2618';
const registration = `/upstream ${upstreamPr}#issuecomment-879`;
const start = Date.parse('2026-12-22T11:00:00Z');
const due = start + 14*86400000;
async function reviewPilot() {
  const p = await pilot();
  await p.submit();
  p.reviews.push(...votes);
  assert.equal((await p.process()).status,'ready');
  const seen = [];
  function get(args,anchor,id) {
    assert.equal(args.owner,'riscv');
    assert.equal(args.repo,'riscv-arch-test');
    seen.push(id);
    if (id === 404) throw Object.assign(new Error('Not Found'),{status:404});
    return {data:{html_url:`${id === 321 ? upstreamPr.replace('2618','2617') : upstreamPr}#${anchor}${id}`}};
  }
  p.issues.getComment = args=>get(args,'issuecomment-',args.comment_id);
  p.github.rest.pulls.getReview = args=>{
    assert.equal(args.pull_number,2618);
    return get(args,'pullrequestreview-',args.review_id);
  };
  p.github.rest.pulls.getReviewComment = args=>get(args,'discussion_r',args.comment_id);
  const send = (who,msg,at=start)=>Object.assign(p.comment(who,msg),{created_at:new Date(at).toISOString()});
  return {...p,seen,send,issue:p.store.get(1),sync:(at=start)=>p.process(1,at)};
}

test('内部验收只记录一次，真实评审链接与原认领人的复核齐全后仅原发布人可结单',async ()=>{
  const p = await reviewPilot();
  p.merge();
  const first = await p.sync();
  assert.equal(first.status,'awaiting-upstream');
  assert.equal(p.issue.state,'open');
  p.send('student','/followup 先行提交');
  p.send('PsyGH','/finish');
  p.send('student',registration);
  assert.equal((await p.sync()).status,'awaiting-upstream');
  assert.deepEqual(p.seen,[]);
  p.send('yoga416',registration);
  p.send('PsyGH','/finish');
  p.send('PsyGH','/finish 无需反馈 已经提交后不可跳过');
  p.send('other','/followup 代替他人提交');
  p.send('student','/followup <复核结论>');
  assert.equal((await p.sync()).recheck,undefined);
  checkReviewLabels(p.issue,'followup');
  p.issue.state='closed';
  await p.sync();
  assert.equal(p.issue.state,'open');
  const check=p.send('student','/followup 核对更新后的场景，复测通过。');
  p.send('yoga416','/finish');
  assert.equal((await p.sync()).recheck.id,check.id);
  assert.equal(p.issue.state,'open');
  p.send('PsyGH','/finish');
  const done=await p.sync();
  checkReviewLabels(p.issue,'completed');
  assert.equal(p.issue.state,'closed');
  assert.equal(done.closure.by,'PsyGH');
  assert.deepEqual(done.receipt,first.receipt);
  assert.deepEqual(await p.sync(),done);
  assert.equal(p.notes.get(1).filter(c=>c.body.includes('记录号：task-1')).length,1);
});

test('首次登记拒绝错误仓库、其他 PR 与伪造锚点，修正后可登记行内评论',async ()=>{
  const p=await reviewPilot();p.merge();
  for (const bad of [upstreamPr,upstreamPr.replace('2618','88')+'#issuecomment-879',
    upstreamPr.replace('riscv/','other/')+'#issuecomment-879',upstreamPr+'#discussion_r404',
    upstreamPr+'#issuecomment-321',upstreamPr+'#issuecomment-879\n/finish']) {
    p.send('PsyGH',`/upstream ${bad}`);
  }
  assert.equal((await p.sync()).status,'awaiting-upstream');
  assert.deepEqual(p.seen,[404,321]);
  p.send('PsyGH',`/upstream ${upstreamPr}/files#discussion_r102`);
  assert.equal((await p.sync()).upstreamFeedback.url,`${upstreamPr}#discussion_r102`);
  assert.deepEqual(p.seen,[404,321,102]);
});

test('每单只登记一次：换链接不覆盖原反馈、复核或计时，认领人可多次直接更新',async ()=>{
  const p=await reviewPilot();p.merge();
  const reviewLink=`${upstreamPr}#pullrequestreview-111`;
  p.send('PsyGH',`/upstream ${reviewLink}`);
  const first=p.send('student','/followup 已复核第一次修改，仍有遗留问题。');
  p.send('PsyGH',`/upstream ${reviewLink}`,start+1000);
  const before=await p.sync(start+1000);
  assert.equal(before.recheck.id,first.id);
  assert.equal(before.upstreamFeedback.url,reviewLink);
  assert.equal(before.upstreamFeedback.at,start);
  p.send('yoga416',registration,start+2000);
  const after=await p.sync(start+2000);
  assert.equal(after.status,'followup');
  assert.deepEqual(after.upstreamFeedback,before.upstreamFeedback);
  assert.deepEqual(after.recheck,before.recheck);
  assert.deepEqual(p.seen,[111]);
  const last=p.send('student',`/followup 最新修改已解决原问题，见 ${upstreamPr}#issuecomment-879`,start+3000);
  const updated=await p.sync(start+3000);
  assert.equal(updated.recheck.id,last.id);
  assert.equal(updated.upstreamFeedback.at,start);
  assert.ok(record(p.notes.get(1),1).comment.body.includes(`#issuecomment-${last.id}`));
  p.send('PsyGH','/finish',start+4000);
  assert.equal((await p.sync(start+4000)).status,'completed');
});

test('无回复：满 14 天只提醒一次，登记后满 14 天的复核和原发布人确认缺一不可',async ()=>{
  const p=await reviewPilot();p.merge();
  p.send('PsyGH',registration);
  p.send('yoga416',`/upstream ${upstreamPr}#issuecomment-880`,due-3000);
  p.send('student','/followup 上游未回复。',due-2000);
  p.send('PsyGH','/finish 暂无回复',due-1000);
  assert.equal((await p.sync(due-1)).status,'followup');
  const reminders=()=>p.notes.get(1).filter(c=>c.body.startsWith('<!-- act4-followup:reminder-'));
  assert.equal(reminders().length,0);
  await p.sync(due);await p.sync(due+60000);
  assert.equal(reminders().length,1);
  assert.equal(p.issue.state,'open');
  p.send('PsyGH','/finish 暂无回复',due+60000);
  assert.equal((await p.sync(due+60000)).status,'followup');
  p.send('student','/followup 已核对最新提交，无回复也没有相关变动。',due+62000);
  p.send('PsyGH','/finish 暂无回复',due+64000);
  assert.equal((await p.sync(due+64000)).closure.reason,'暂无回复');
  assert.equal(p.issue.state,'closed');
});

test('无需对外提交：提前命令不能在延迟同步时结单，需合并后发布人写明理由',async ()=>{
  const p=await reviewPilot();
  p.send('PsyGH','/finish 无需反馈 尚未合并',now);
  p.merge();
  p.send('yoga416','/finish 无需反馈 非发布人');
  p.send('PsyGH','/finish 无需反馈');
  p.send('PsyGH','/finish 无需反馈 <理由>');
  assert.equal((await p.sync()).status,'awaiting-upstream');
  p.send('PsyGH','/finish 无需反馈 同组已统一反馈，无需重复提交。');
  assert.equal((await p.sync()).closure.reason,'无需反馈');
  assert.equal(p.issue.state,'closed');
});

test('同批合并、登记、刷新不丢命令；撤销指派或删除复核记录不能直接结单',async ()=>{
  const p=await reviewPilot();p.merge();
  p.send('PsyGH',registration);p.send('student','/sync');
  assert.equal((await p.sync()).status,'followup');
  p.issue.assignees=[];
  p.send('student','/followup 复核');p.send('PsyGH','/finish');
  assert.equal((await p.sync()).recheck,undefined);
  p.issue.assignees=[actor('student')];
  const check=p.send('student','/followup 复核通过。');
  await p.sync();
  p.notes.set(1,p.notes.get(1).filter(c=>c.id!==check.id));
  p.send('PsyGH','/finish');
  assert.equal((await p.sync()).status,'followup');
});

test('历史已完成任务不重新打开，不补发跟进提醒',async ()=>{
  const p=await reviewPilot();p.merge();
  const s=await p.sync();s.status='completed';
  const {comment}=record(p.notes.get(1),1);
  comment.body=`<!-- act4-review-v1:${Buffer.from(JSON.stringify(s)).toString('base64')} -->`;
  p.issue.state='closed';
  p.send('PsyGH',registration);
  const count=p.notes.get(1).length;
  assert.equal((await p.sync(due)).status,'completed');
  assert.equal(p.issue.state,'closed');
  assert.equal(p.notes.get(1).length,count);
  assert.deepEqual(p.seen,[]);
});
