import test from 'node:test'
import assert from 'node:assert/strict'
import { bugTaskRecord, issueRecord, prRecord } from './github.mjs'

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

test('normalizes an ACT4 XiangShanBug task and ignores withdrawn work', () => {
  const issue={number:301,title:'[ACT4 XiangShanBug] 5943 前端取指错误',pull_request:null,state:'open',state_reason:null,updated_at:'2026-02-01',assignees:[{login:'alice'}],labels:[{name:'act4/bug-task'},{name:'act4/active'}],body:'### 香山 Issue\n\nhttps://github.com/OpenXiangShan/XiangShan/issues/5943\n\n### 复现基线\n\nkunminghu-v2 @ abc123\n\n### 复现配置\n\nDefaultConfig\n\n### 交付清单\n\n- [ ] 01 分析\n- [ ] 02 覆盖调查\n\n### 任务难度\n\n中\n\n### 质押积分\n\n30\n\n### 任务背景与目标\n\n复现并分析取指错误\n\n### 补充信息\n\n参考 issue 5943'}
  assert.deepEqual(bugTaskRecord(issue),{
    id:301,status:'active',title:'5943 前端取指错误',bugIssue:5943,
    bugUrl:'https://github.com/OpenXiangShan/XiangShan/issues/5943',
    baseline:'kunminghu-v2 @ abc123',config:'DefaultConfig',
    deliverables:'- [ ] 01 分析\n- [ ] 02 覆盖调查',goal:'复现并分析取指错误',
    notes:'参考 issue 5943',points:'30',difficulty:'中',owners:['alice'],updated:'2026-02-01',
  })
  assert.equal(bugTaskRecord({...issue,state:'closed',state_reason:'not_planned'}),null)
  assert.equal(bugTaskRecord({...issue,state:'closed',labels:[{name:'act4/bug-task'},{name:'act4/available'}]}),null)
  assert.equal(bugTaskRecord({...issue,title:'[ACT4 Review] x'}),null)
})

test('accepts numeric and alternate field labels for bug tasks', () => {
  const issue={number:302,title:'[ACT4 XiangShanBug] 5944 别名字段',pull_request:null,state:'open',state_reason:null,updated_at:'2026-02-02',assignees:[],labels:[{name:'act4/available'}],body:'### 上游 Issue\n\n#5944\n\n### 复现版本\n\nv2\n\n### 配置\n\nMinimalConfig\n\n### 难度\n\n低\n\n### 积分\n\n10\n\n### 任务背景\n\n背景'}
  const record=bugTaskRecord(issue)
  assert.equal(record.bugIssue,5944)
  assert.equal(record.bugUrl,'https://github.com/OpenXiangShan/XiangShan/issues/5944')
  assert.equal(record.baseline,'v2')
  assert.equal(record.config,'MinimalConfig')
  assert.equal(record.difficulty,'低')
  assert.equal(record.points,'10')
  assert.equal(record.goal,'背景')
})
