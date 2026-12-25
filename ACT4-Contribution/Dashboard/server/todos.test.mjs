import test from 'node:test'
import assert from 'node:assert/strict'
import {loadTodoBaseline} from './todos.mjs'

test('loads the manually maintained TODO reference lists from Git data', async () => {
  const todos = await loadTodoBaseline()
  assert.equal(todos.meta.source, 'git-baseline')
  assert.ok(todos.community.length > 0)
  assert.ok(todos.openIssues.length > 0)
  assert.ok(todos.code.length > 0)
  assert.equal('live' in todos.meta, false)
})
