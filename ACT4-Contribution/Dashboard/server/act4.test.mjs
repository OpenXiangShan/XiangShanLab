import test from 'node:test'
import assert from 'node:assert/strict'
import {mkdtemp, rename, rm, writeFile} from 'node:fs/promises'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
import {act4Body, createAct4Cache, normalizeAct4, summarizeAct4} from './act4.mjs'
import {fetchAct4} from '../src/features/act4/source.js'

test('normalizes ACT4 test results and recomputes summary counts', () => {
  const state = normalizeAct4({
    meta: {dut: 'XiangShan KMHv2', phase: 'running'},
    summary: {total: 999, passed: 999},
    tests: [
      {id: 'rv64i/I/I-addw-00', suite: 'I', path: 'rv64i/I/I-addw-00.elf', status: 'passed', cycles: 1200},
      {id: 'priv/H/H-00', suite: 'H', path: 'priv/H/H-00.elf', status: 'failed', failureType: 'selfcheck', message: 'RVCP-SUMMARY: TEST FAILED'},
      {id: 'priv/Sdtrig/Sdtrig-00', suite: 'Sdtrig', status: 'error', failureType: 'difftest'},
      {id: 'bad-failure-type', status: 'failed', failureType: 'weird'},
      {id: 'priv/S/S-00', suite: 'S', status: 'timeout'},
      {id: 'bad-status', status: 'weird'},
    ],
  })
  assert.equal(state.meta.dut, 'XiangShan KMHv2')
  assert.equal(state.tests.length, 6)
  assert.equal(state.tests[0].cycles, 1200)
  assert.equal(state.tests[1].failureType, 'selfcheck')
  assert.equal(state.tests[2].failureType, 'difftest')
  assert.equal(state.tests[3].failureType, '')
  assert.equal(state.tests[3].status, 'failed')
  assert.equal(state.tests[4].status, 'timeout')
  assert.equal(state.tests[5].status, 'error')
  assert.deepEqual(state.summary, {
    total: 6, passed: 1, failed: 2, timeout: 1, error: 2,
    running: 0, pending: 0, finished: 6,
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

async function fixture(t) {
  const dir = await mkdtemp(join(tmpdir(), 'act4-cache-'))
  t.after(() => rm(dir, {recursive: true, force: true}))
  const live = join(dir, 'live.json')
  const baseline = join(dir, 'baseline.json')
  const load = createAct4Cache({live, baseline})
  const publish = async (data, path = live) => {
    await writeFile(`${path}.tmp`, JSON.stringify(data))
    await rename(`${path}.tmp`, path)
  }
  return {load, live, baseline, publish}
}

test('ACT4 cache shares reads, tracks live/baseline replacements and ignores equivalent rewrites', async t => {
  const {load, live, baseline, publish} = await fixture(t)
  assert.equal((await load()).state.summary.total, 0)
  await publish({tests: [{id: 'a', status: 'failed'}]}, baseline)
  const baselineResult = await load()
  assert.equal(baselineResult.state.summary.failed, 1)
  const data = {tests: [{id: 'a', status: 'passed'}]}
  await publish(data)
  const first = load()
  assert.equal(load(), first)
  const result = await first
  assert.equal(result.state.summary.passed, 1)
  assert.equal(await load(), result)
  assert.equal(act4Body(result, result.etag), null)
  assert.deepEqual(JSON.parse(act4Body(result)), result.state)
  await publish({...data, summary: {total: 12}})
  assert.equal(await load(), result)
  await rm(live)
  assert.deepEqual((await load()).state, baselineResult.state)
})

test('ACT4 delta handles skipped revisions and metadata, retaining unchanged row identity', async t => {
  const {load, publish} = await fixture(t)
  const tests = ['a', 'b', 'c', 'd'].map(id => ({id, status: 'pending'}))
  await publish({tests})
  t.mock.method(globalThis, 'fetch', async (url, {headers}) => {
    assert.equal(url, '/api/act4?delta=1')
    const snapshot = await load()
    const body = act4Body(snapshot, headers['If-None-Match'], true)
    return new Response(body, {status: body === null ? 304 : 200, headers: {ETag: snapshot.etag}})
  })
  const first = await fetchAct4(false)
  assert.equal(await fetchAct4(false, first), first)
  tests[0].status = 'passed'
  await publish({tests})
  await load()
  tests[1].logTail = 'new log'
  await publish({tests})
  const updated = await fetchAct4(false, first)
  assert.deepEqual(updated.state, normalizeAct4({tests}))
  assert.equal(first.state.tests[0].status, 'pending')
  assert.equal(updated.state.tests[2], first.state.tests[2])
  assert.deepEqual(JSON.parse(act4Body(await load(), first.etag)), updated.state)
  await publish({tests, meta: {phase: 'running'}})
  const metadata = await fetchAct4(false, updated)
  assert.equal(metadata.state.meta.phase, 'running')
  assert.equal(metadata.state.tests, updated.state.tests)
  await publish({tests: tests.reverse()})
  const reordered = await fetchAct4(false, metadata)
  assert.deepEqual(reordered.state, normalizeAct4({tests}))
  assert.deepEqual(JSON.parse(act4Body(await load(), '"unknown:1"', true)), reordered.state)
  for (const test of tests) test.status = 'error'
  await publish({tests})
  assert.deepEqual(JSON.parse(act4Body(await load(), reordered.etag, true)), normalizeAct4({tests}))
})

test('Pages requests use a stable URL and retain the ACT4 snapshot on conditional hits', async t => {
  const state = normalizeAct4({tests: [{id: 'a', status: 'failed'}]})
  t.mock.method(globalThis, 'fetch', async (url, {headers}) => {
    assert.equal(url, './state.json')
    if (headers['If-None-Match'] === '"pages"') return new Response(null, {status: 304})
    return Response.json({act4: state}, {headers: {ETag: '"pages"'}})
  })
  const first = await fetchAct4(true)
  assert.deepEqual(first.state, state)
  assert.equal(await fetchAct4(true, first), first)
})
