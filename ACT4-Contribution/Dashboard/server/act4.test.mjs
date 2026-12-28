import test from 'node:test'
import assert from 'node:assert/strict'
import {normalizeAct4, summarizeAct4} from './act4.mjs'

test('normalizes ACT4 test results and recomputes summary counts', () => {
  const state = normalizeAct4({
    meta: {dut: 'XiangShan KMHv2', phase: 'running'},
    summary: {total: 999, passed: 999},
    tests: [
      {id: 'rv64i/I/I-addw-00', suite: 'I', path: 'rv64i/I/I-addw-00.elf', status: 'passed', cycles: 1200},
      {id: 'priv/H/H-00', suite: 'H', path: 'priv/H/H-00.elf', status: 'failed', message: 'RVCP-SUMMARY: TEST FAILED'},
      {id: 'priv/S/S-00', suite: 'S', status: 'timeout'},
      {id: 'bad-status', status: 'weird'},
    ],
  })
  assert.equal(state.meta.dut, 'XiangShan KMHv2')
  assert.equal(state.tests.length, 4)
  assert.equal(state.tests[0].cycles, 1200)
  assert.equal(state.tests[3].status, 'error')
  assert.deepEqual(state.summary, {
    total: 4, passed: 1, failed: 1, timeout: 1, error: 1,
    running: 0, pending: 0, finished: 4,
  })
})

test('summarizeAct4 counts every status', () => {
  const summary = summarizeAct4([
    {status: 'passed'}, {status: 'passed'}, {status: 'failed'},
    {status: 'timeout'}, {status: 'error'}, {status: 'running'}, {status: 'pending'},
  ])
  assert.deepEqual(summary, {
    total: 7, passed: 2, failed: 1, timeout: 1, error: 1,
    running: 1, pending: 1, finished: 5,
  })
})
