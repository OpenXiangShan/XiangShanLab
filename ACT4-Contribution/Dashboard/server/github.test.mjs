import test from 'node:test'
import assert from 'node:assert/strict'
import { issueRecord, prRecord } from './github.mjs'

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
