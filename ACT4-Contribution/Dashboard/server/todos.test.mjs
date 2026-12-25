import test from 'node:test'
import assert from 'node:assert/strict'
import {normalizeOpenIssues,parseCommunityTodos,scanCodeMarkers} from './todos.mjs'

test('parses only table rows whose status is explicitly todo',()=>{
  const rows=parseCommunityTodos([{url:'https://example.test/comment',body:`
| ID | Importance | Finding | Status |
|---|---|---|---|
| Sm-1 | Should fix | Add a directed check. | todo |
| Sm-2 | Minor | This sentence mentions TODO. | PR #12 |
| GM-1 | Vx | Blocking | Preserve state. | bug/1 | todo (claimed by user) |
`}])
  assert.deepEqual(rows.map(row=>row.id),['GM-1','Sm-1'])
  assert.equal(rows[0].importance,'Blocking')
  assert.equal(rows[0].disposition,'claimed')
  assert.equal(rows[1].finding,'Add a directed check.')
})

test('normalizes workflow and assignment state for open issues',()=>{
  const rows=normalizeOpenIssues([
    {number:2,title:'Ready',html_url:'u2',updated_at:'now',labels:[{name:'status: ready-to-work'}],assignees:[]},
    {number:1,title:'Busy',html_url:'u1',updated_at:'then',labels:[{name:'status: ready-to-work'}],assignees:[{login:'owner'}]},
    {number:3,title:'PR',pull_request:{},labels:[],assignees:[]},
  ])
  assert.deepEqual(rows.map(row=>[row.id,row.disposition]),[[2,'ready'],[1,'claimed']])
})

test('scans source markers and excludes documentation and generated tests',()=>{
  assert.equal(scanCodeMarkers('docs/guide.adoc','TODO: prose','abc').length,0)
  assert.equal(scanCodeMarkers('tests/out.S','// TODO test','abc').length,0)
  assert.deepEqual(scanCodeMarkers('framework/tool.py','# TODO: parse traps\npass # FIXME later','abc').map(row=>[row.marker,row.line]),[['TODO',1],['FIXME',2]])
})
