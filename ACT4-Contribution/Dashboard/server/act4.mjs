import {randomUUID} from 'node:crypto'
import {readFile, stat} from 'node:fs/promises'
import {homedir} from 'node:os'
import {join} from 'node:path'

const dataUrl = new URL('../data/act4-xs.json', import.meta.url)
const livePath = process.env.ACT4_LIVE_PATH || join(homedir(), 'act4-xs/live.json')
const STATUSES = ['passed', 'failed', 'timeout', 'error', 'running', 'pending']

export const EMPTY_ACT4 = {
  meta: {
    dut: 'XiangShan KMHv2',
    config: 'xiangshan-kmhv2',
    repository: 'https://github.com/riscv/riscv-arch-test',
    revision: '',
    phase: 'unavailable',
    updatedAt: '',
  },
  summary: {total: 0, passed: 0, failed: 0, timeout: 0, error: 0, running: 0, pending: 0, finished: 0},
  tests: [],
}

export function summarizeAct4(tests) {
  const summary = Object.fromEntries([['total', tests.length], ...STATUSES.map(status => [status, 0])])
  for (const test of tests) {
    const status = STATUSES.includes(test?.status) ? test.status : 'error'
    summary[status] += 1
  }
  summary.finished = summary.passed + summary.failed + summary.timeout + summary.error
  return summary
}

export function normalizeAct4(raw) {
  if (!raw || typeof raw !== 'object') return EMPTY_ACT4
  const tests = (Array.isArray(raw.tests) ? raw.tests : [])
    .filter(test => test && typeof test === 'object' && typeof test.id === 'string')
    .map(test => ({
      id: test.id,
      suite: typeof test.suite === 'string' && test.suite ? test.suite : 'root',
      path: typeof test.path === 'string' ? test.path : test.id + '.elf',
      status: STATUSES.includes(test.status) ? test.status : 'error',
      failureType: ['selfcheck', 'difftest', 'infra'].includes(test.failureType) ? test.failureType : '',
      durationSec: Number.isFinite(test.durationSec) ? test.durationSec : null,
      cycles: Number.isFinite(test.cycles) ? test.cycles : null,
      instructions: Number.isFinite(test.instructions) ? test.instructions : null,
      message: typeof test.message === 'string' ? test.message : '',
      logTail: typeof test.logTail === 'string' ? test.logTail : '',
    }))
  const rawMeta = raw.meta && typeof raw.meta === 'object' ? raw.meta : {}
  const allowedMeta = [
    'dut', 'config', 'emulatorConfig', 'emulatorCommit', 'emulatorBranch',
    'emulatorBuiltAt', 'emulatorSha256', 'difftestEnabled', 'difftestCommit',
    'nemuRefCommit', 'nemuRefSha256', 'readyToRunCommit', 'repository', 'revision',
    'localAct4Commit', 'upstreamAct4Commit', 'testedAct4Commit',
    'testedUpstreamAct4Commit', 'testedLocalAct4Commit', 'branch',
    'elfManifestSha256', 'parserVersion', 'cycleLimit', 'timeoutSeconds',
    'jobs', 'phase', 'startedAt', 'updatedAt', 'completedAt', 'valid', 'conclusion',
  ]
  const meta = {...EMPTY_ACT4.meta}
  for (const key of allowedMeta) {
    if (key in rawMeta) meta[key] = rawMeta[key]
  }
  return {meta, summary: summarizeAct4(tests), tests}
}

export async function loadAct4Baseline() {
  try {
    return normalizeAct4(JSON.parse(await readFile(dataUrl, 'utf8')))
  } catch (error) {
    if (error?.code === 'ENOENT') return EMPTY_ACT4
    throw error
  }
}

// A generation has a stable test order. One revision per slot lets clients miss
// several polls without keeping a history of large results or log tails.
function snapshot(state, previous) {
  const {tests, meta} = state
  const old = previous?.state.tests
  const compatible = old?.length === tests.length && tests.every((test, i) => test.id === old[i].id)
  const generation = compatible ? previous.generation : randomUUID()
  const revision = compatible ? previous.revision + 1 : 1
  const changedAt = tests.map((test, i) => {
    if (!compatible || Object.keys(test).some(key => test[key] !== old[i][key])) return revision
    return previous.changedAt[i]
  })
  if (compatible && !changedAt.includes(revision) && JSON.stringify(meta) === JSON.stringify(previous.state.meta)) {
    return previous
  }

  return {state, generation, revision, changedAt, etag: `"${generation}:${revision}"`}
}

export function act4Body(snapshot, ifNoneMatch, delta = false) {
  if (ifNoneMatch === snapshot.etag) return null
  const match = delta && ifNoneMatch?.match(/^"([\da-f-]+):(\d+)"$/)
  const since = match && match[1] === snapshot.generation ? Number(match[2]) : 0
  if (since > 0 && since < snapshot.revision) {
    const {tests, meta, summary} = snapshot.state
    const changes = []
    for (let i = 0; i < tests.length; i++) {
      if (snapshot.changedAt[i] > since) changes.push([i, tests[i]])
    }
    if (changes.length <= tests.length / 2) return JSON.stringify({meta, summary, changes})
  }
  return snapshot.fullBody ??= JSON.stringify(snapshot.state)
}

export function createAct4Cache({live = livePath, baseline = dataUrl} = {}) {
  let current, sourceKey, inflight
  async function readSource(path) {
    const {ino, size, mtimeNs, ctimeNs} = await stat(path, {bigint: true})
    const key = `${path}:${ino}:${size}:${mtimeNs}:${ctimeNs}`
    if (key === sourceKey) return current
    const raw = JSON.parse(await readFile(path, 'utf8'))
    current = snapshot(normalizeAct4(raw), current)
    sourceKey = key
    return current
  }

  async function load() {
    try {
      return await readSource(live)
    } catch (error) {
      if (error?.code !== 'ENOENT') console.warn(`ACT4 live file unreadable: ${error.message}`)
    }
    try {
      return await readSource(baseline)
    } catch (error) {
      if (error?.code !== 'ENOENT') throw error
      if (sourceKey !== null) current = snapshot(EMPTY_ACT4, current)
      sourceKey = null
      return current
    }
  }
  return () => inflight ??= load().finally(() => { inflight = null })
}

export const loadAct4Snapshot = createAct4Cache()

export async function loadAct4Live() {
  return (await loadAct4Snapshot()).state
}
