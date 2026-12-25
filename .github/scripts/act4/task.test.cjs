'use strict';
const {test} = require('node:test');
const assert = require('node:assert/strict');
const {makeApi,record,parseForm} = require('./task.cjs');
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
  const process = (n=1,t=now)=>makeApi(github,context).process(n,t);
  const comment = (login,body,n=1)=>add(n,actor(login),body);
  const submit = async ()=>{comment('student','/assign');comment('PsyGH','/confirm');comment('student','/complete #318');return process();};
  const merge = ()=>Object.assign(pr,{state:'closed',merged:true,merged_at:'2026-12-22T10:00:00Z',merge_commit_sha:'b'.repeat(40)});
  return {process,store,notes,comment,submit,pr,files,reviews,merge,github,context,permissions,issues:github.rest.issues};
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
  checkReviewLabels(p.store.get(1),'completed');
  assert.equal(p.store.get(1).state,'closed');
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
  const listForRepo = () => [ordinary, outsider, {...issue,pull_request:{}}];
  const github = {rest:{repos:p.github.rest.repos,issues:{listForRepo}},paginate:async fn=>fn()};
  await run({github, context:p.context});
  await run({github:{}, context:{...p.context,repo:{owner:'student',repo:'XiangShanLab'}}});
  await run({github:{}, context:{...p.context,payload:{issue:ordinary}}});
  for (const command of ['/assign','/confirm']) {
    const comment = {body:command,user:actor('student')};
    await assign({github:p.github,context:{...p.context,payload:{issue,comment}}});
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
  assert.equal(created.length,10);
  assert.ok(created.includes('act4/issue') && created.includes('act4/followup') && created.includes('act4/review-task'));
  assert.ok(!created.includes('act4/bug-task'));
  assert.deepEqual(p.notes.get(1),[]);
  p.issues.listForRepo = () => [];
  await sync('workflow_dispatch');
  assert.equal(created.length,10);
  const issue = p.store.get(1);
  await sync('issues',{issue});
  checkReviewLabels(issue,'available');
  const name = 'act4/available';
  labels.splice(labels.findIndex(l=>l.name===name),1);
  issue.labels = issue.labels.filter(l=>l.name!==name);
  p.issues.listForRepo = () => [issue];
  await sync('label',{action:'deleted',label:{name}});
  checkReviewLabels(issue,'available');
  assert.deepEqual(created.slice(10),[name]);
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
  checkReviewLabels(issue,'completed');
  assert.equal(issue.state,'closed');
  assert.equal(p.notes.get(1).filter(c=>c.body.includes('记录号：task-1')).length,1);
  assert.equal(p.store.size,1);
});
