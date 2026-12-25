import assert from 'node:assert/strict'
import test from 'node:test'
import {mergeTaskState} from './task-state.mjs'

test('updates repository tasks without replacing external data', () => {
  const base = {
    plans: {1: {pr: 1}}, up: [{n: 1}], bugSrc: [{id: 2}],
    lab: [{id: 10}], bugTasks: [{id: 20}],
    time: {lab: 'old', bugTasks: 'old', up: 'external', bugSrc: 'external', bugs: 'old'},
  }
  const state = mergeTaskState(base, {lab: [{id: 11}], bugTasks: [{id: 21}]}, 'now')

  assert.deepEqual(state.lab, [{id: 11}])
  assert.deepEqual(state.bugTasks, [{id: 21}])
  assert.equal(state.time.lab, 'now')
  assert.equal(state.time.bugTasks, 'now')
  assert.equal(state.time.up, 'external')
  assert.equal(state.time.bugSrc, 'external')
  assert.strictEqual(state.up, base.up)
  assert.strictEqual(state.bugSrc, base.bugSrc)
})
