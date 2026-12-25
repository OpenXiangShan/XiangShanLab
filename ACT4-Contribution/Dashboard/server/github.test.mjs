import test from 'node:test'
import assert from 'node:assert/strict'
import { bugTaskRecord, issueRecord, prRecord, todoTaskRecord } from './github.mjs'

test('normalizes an ACT4 issue and ignores withdrawn work', () => {
  const issue={number:217,title:'[ACT4 Review] 3458 PMP',pull_request:null,state:'open',state_reason:null,updated_at:'2026-01-01',assignees:[],labels:[{name:'act4/review-task'},{name:'act4/available'}],body:'### 上游 PR\n\nhttps://github.com/riscv/riscv-arch-test/pull/3458\n\n### 评审版本\n\nabc\n\n### 范围类型\n\n整个 PR\n\n### 质押积分\n\n30\n\n### 任务难度\n\n中\n\n### 任务背景与目标\n\n评审 PMP'}
  assert.deepEqual(issueRecord(issue),{id:217,pr:3458,status:'available',title:'3458 PMP',sha:'abc',scope:'整个 PR',sub:null,points:'30',difficulty:'中',goal:'评审 PMP',owners:[],updated:'2026-01-01'})
  assert.equal(issueRecord({...issue,state:'closed',state_reason:'not_planned'}),null)
})

test('uses draft and label status for upstream PRs', () => {
  const base={number:1,title:'T',head:{sha:'abc'},user:{login:'u'},updated_at:'x',state:'open',merged_at:null,labels:[{name:'status: needs-review'}]}
  assert.equal(prRecord({...base,draft:false}).status,'needs-review')
  assert.equal(prRecord({...base,draft:true}).status,'draft')
})

test('normalizes existing ACT4 TODO tasks and their real source fields', () => {
  const issue={number:421,title:'[ACT4 TODO] Float rounding coverage',state:'open',state_reason:null,updated_at:'2026-12-25',assignees:[{login:'alice'}],labels:[{name:'act4/todo-task'},{name:'act4/waiting-upstream'}],body:'### 任务来源\n\nhttps://github.com/riscv/riscv-arch-test/issues/3040#issuecomment-123\n\n### 任务背景与目标\n\nAdd coverage\n\n### 任务难度\n\n中\n\n### 质押积分\n\n30'}
  const encoded=Buffer.from(JSON.stringify({number:421,claimant:'alice',upstreamIssue:3040,pr:91,upstreamConfirmedBy:'maintainer'})).toString('base64')
  const task=todoTaskRecord(issue,[{user:{login:'github-actions[bot]'},body:`<!-- act4-todo-v1:${encoded} -->`}])
  assert.deepEqual(task,{id:421,title:'Float rounding coverage',status:'waiting-upstream',source:'https://github.com/riscv/riscv-arch-test/issues/3040#issuecomment-123',sourceLabel:'上游 TODO',goal:'Add coverage',difficulty:'中',points:'30',updated:'2026-12-25',claimant:'alice',upstreamIssue:3040,pr:91,upstreamConfirmedBy:'maintainer'})
  assert.equal(todoTaskRecord({...issue,title:'[ACT4 Review] wrong type'}),null)
  assert.equal(todoTaskRecord({...issue,labels:[{name:'act4/todo-task'},{name:'bug-task'}]}),null)
  assert.equal(todoTaskRecord({...issue,state:'closed'}),null)
  assert.equal(todoTaskRecord({...issue,state:'closed',labels:[{name:'act4/todo-task'},{name:'act4/completed'}]}).status,'completed')
})

test('normalizes an ACT4 XiangShanBug task and ignores withdrawn work', () => {
  const issue={number:301,title:'[ACT4 XiangShanBug] 5943 前端取指错误',pull_request:null,state:'open',state_reason:null,updated_at:'2026-02-01',assignees:[{login:'alice'}],labels:[{name:'bug-task'},{name:'act4/active'}],body:'### 香山 Issue\n\nhttps://github.com/OpenXiangShan/XiangShan/issues/5943\n\n### 复现基线\n\nkunminghu-v2 @ abc123\n\n### 复现配置\n\nDefaultConfig\n\n### 交付清单\n\n- [ ] 01 分析\n- [ ] 02 覆盖调查\n\n### 任务难度\n\n中\n\n### 质押积分\n\n30\n\n### 任务背景与目标\n\n复现并分析取指错误\n\n### 补充信息\n\n参考 issue 5943'}
  assert.deepEqual(bugTaskRecord(issue),{
    id:301,status:'active',title:'5943 前端取指错误',bugIssue:5943,
    bugUrl:'https://github.com/OpenXiangShan/XiangShan/issues/5943',
    baseline:'kunminghu-v2 @ abc123',config:'DefaultConfig',
    deliverables:'- [ ] 01 分析\n- [ ] 02 覆盖调查',goal:'复现并分析取指错误',
    notes:'参考 issue 5943',points:'30',difficulty:'中',owners:['alice'],updated:'2026-02-01',
  })
  assert.equal(bugTaskRecord({...issue,state:'closed',state_reason:'not_planned'}),null)
  assert.equal(bugTaskRecord({...issue,state:'closed',labels:[{name:'bug-task'},{name:'act4/available'}]}),null)
  assert.equal(bugTaskRecord({...issue,title:'[ACT4 Review] x',labels:[{name:'act4/review-task'}]}),null)
})

test('accepts numeric and alternate field labels for bug tasks', () => {
  const issue={number:302,title:'[ACT4 XiangShanBug] 5944 别名字段',pull_request:null,state:'open',state_reason:null,updated_at:'2026-02-02',assignees:[],labels:[{name:'bug-task'},{name:'act4/available'}],body:'### 上游 Issue\n\n#5944\n\n### 复现版本\n\nv2\n\n### 配置\n\nMinimalConfig\n\n### 难度\n\n低\n\n### 积分\n\n10\n\n### 任务背景\n\n背景'}
  const record=bugTaskRecord(issue)
  assert.equal(record.bugIssue,5944)
  assert.equal(record.bugUrl,'https://github.com/OpenXiangShan/XiangShan/issues/5944')
  assert.equal(record.baseline,'v2')
  assert.equal(record.config,'MinimalConfig')
  assert.equal(record.difficulty,'低')
  assert.equal(record.points,'10')
  assert.equal(record.goal,'背景')
})

test('reads published debug tasks without treating repair PRs as upstream Issues', () => {
  const issue = {
    number: 186, title: '[TASK] 香山 Issue #6467：StoreQueue 指针异常',
    labels: [{name: 'bug-task'}], state: 'closed', state_reason: 'completed',
    assignees: [{login: 'alice'}],
    body: [
      '### 所属目录', 'debug', '### 任务背景与目标',
      '[Issue #6467](https://github.com/OpenXiangShan/XiangShan/issues/6467)',
      '[PR #6474](https://github.com/OpenXiangShan/XiangShan/pull/6474)',
      '### 交付清单', '- [x] 复核 #6467', '### 预估工时', '40', '### 补充信息', '_No response_',
    ].join('\r\n\r\n'),
  }
  const task = bugTaskRecord(issue)
  assert.equal(task.title, '香山 Issue #6467：StoreQueue 指针异常')
  assert.equal(task.bugIssue, 6467)
  assert.equal(task.bugIssues, undefined)
  assert.equal(task.status, 'completed')
  assert.equal(task.deliverables, '- [x] 复核 #6467')
  assert.equal(task.estimatedHours, '40')
  assert.equal(task.notes, '')
  assert.deepEqual(task.owners, ['alice'])
  assert.equal(bugTaskRecord({...issue, title: '[TASK] StoreQueue 指针异常'}).bugIssue, 6467)
  assert.equal(bugTaskRecord({...issue, body: ''}).bugIssue, 6467)
})

test('prioritizes the upstream field and workflow status on labeled tasks with ordinary titles', () => {
  const issue = {
    number: 17, title: '复现香山 Issue #5991', state: 'open',
    labels: [{name: 'bug-task'}],
    body: '### 香山 Issue 链接\n\n#6135/#6137、#6149 #6135\n\n### 交付清单\n\n参考 #4702 的分析报告',
  }
  const task = bugTaskRecord(issue)
  assert.deepEqual(task.bugIssues, [6135, 6137, 6149])
  assert.equal(task.bugIssue, 6135)
  assert.equal(task.status, 'available')
  const assigned = {...issue, assignees: [{login: 'bob'}]}
  assert.equal(bugTaskRecord(assigned).status, 'active')
  assert.equal(bugTaskRecord({...assigned, labels: [...issue.labels, {name: 'act4/review'}]}).status, 'review')
  assert.equal(bugTaskRecord({...issue, body: '### 香山 Issue\n\n6137'}).bugIssue, 6137)
})

test('requires the exact bug-task label even for matching task titles and bodies', () => {
  const issue = {
    number: 55, state: 'open', title: '[TASK] 香山 Issue #6149 Bug 复现',
    body: '### 香山 Issue\n\nhttps://github.com/OpenXiangShan/XiangShan/issues/6149',
  }
  assert.equal(bugTaskRecord(issue), null)
  for (const name of ['fix bug task', '修bug任务', 'xiangshanbug', 'act4/bug-task', 'bug-task-2']) {
    assert.equal(bugTaskRecord({...issue, labels: [{name}]}), null)
  }
  assert.equal(bugTaskRecord({...issue, title: '[ACT4 XiangShanBug] 6149 复现'}), null)
  assert.equal(bugTaskRecord({...issue, labels: [{name: 'Bug-Task'}]}).bugIssue, 6149)
})

test('keeps labeled tasks without an upstream Issue and skips unrelated references', () => {
  const issue = {number: 56, title: '复现与分析', state: 'open', labels: [{name: 'bug-task'}]}
  const task = bugTaskRecord(issue)
  assert.equal(task.title, issue.title)
  assert.equal(task.bugIssue, null)
  assert.equal(task.bugUrl, '')
  assert.equal(bugTaskRecord({...issue, title: '修复 PR #6474', body: '### 交付清单\n\n参照 #123'}).bugIssue, null)
  assert.equal(bugTaskRecord({...issue, body: '### 香山 Issue\n\nhttps://github.com/OpenXiangShan/XiangShan/pull/6474'}).bugIssue, null)
  assert.equal(bugTaskRecord({...issue, body: '分析 https://github.com/OpenXiangShan/XiangShan/issues/6149'}).bugIssue, 6149)
})

test('excludes labeled PRs, invalid reports, and withdrawn or duplicate work', () => {
  const issue = {title: '香山 Issue #6149 复现', state: 'open', labels: [{name: 'bug-task'}]}
  for (const override of [
    {pull_request: {}},
    {labels: [...issue.labels, {name: 'type: bug/invalid'}]},
    {state_reason: 'not_planned'},
    {state: 'closed', state_reason: 'duplicate'},
  ]) {
    assert.equal(bugTaskRecord({...issue, ...override}), null)
  }
})

test('prefers bug-task status labels and keeps legacy act4 labels as fallback', () => {
  const issue = {number: 303, title: '[TASK] 香山 Issue #6149', state: 'open', labels: [{name: 'bug-task'}]}
  const status = labels => bugTaskRecord({...issue, labels: [...issue.labels, ...labels.map(name => ({name}))]}).status
  assert.equal(status(['bug-task/ready']), 'ready')
  assert.equal(status(['bug-task/review', 'act4/ready']), 'review')
  assert.equal(status(['act4/changes']), 'changes')
  assert.equal(status(['bug-task/unknown']), 'available')
})
