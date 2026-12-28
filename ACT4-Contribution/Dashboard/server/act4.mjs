import {readFile} from 'node:fs/promises'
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

export async function loadAct4Live() {
  try {
    return normalizeAct4(JSON.parse(await readFile(livePath, 'utf8')))
  } catch (error) {
    if (error?.code !== 'ENOENT') console.warn(`ACT4 live file unreadable: ${error.message}`)
    return loadAct4Baseline()
  }
}
