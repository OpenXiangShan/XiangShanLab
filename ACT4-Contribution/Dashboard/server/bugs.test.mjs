import test from 'node:test'
import assert from 'node:assert/strict'
import { mkdtemp, mkdir, writeFile } from 'node:fs/promises'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { buildBugCatalog, bugVersion, cleanTitle, commitSha } from './bugs.mjs'

async function put(root, relative, content) {
  const path = join(root, relative)
  await mkdir(join(path, '..'), { recursive: true })
  await writeFile(path, typeof content === 'string' ? content : JSON.stringify(content))
}

async function fixture() {
  const root = await mkdtemp(join(tmpdir(), 'act4-bugs-'))
  const category = '01_前端_Frontend'

  await put(root, `${category}/issue-5943/run/result.json`, {
    issue_id: 5943,
    verdict: 'reproduced',
    reproduced: true,
    is_rtl_bug: true,
    deliver: true,
    rtl_bug_reason: 'fallback reason',
    commit: { branch: 'kunminghu-v2', sha: 'abc123' },
    runs: [
      { program: 'case/programs/bin/t.bin', model: 'nemu', outcome: 'diff_mismatch', metrics: { cycleCnt: 123 } },
      { program: 'case/programs/bin/t.bin', model: 'spike', outcome: 'good_trap', metrics: { cycleCnt: 45 } },
    ],
    programs: ['a', 'b'],
  })
  await put(root, `${category}/issue-5943/manifest.json`, {
    config: 'DefaultConfig',
    title: '[Bug] `Kunminghu-v2`: bad thing',
    generated_at: '2026-01-01T00:00:00Z',
    rtl_commit: 'abc123',
  })
  await put(root, `${category}/issue-5943/report/run_report.md`, '# 复现报告\n\n核心 bug：触发器错误\n')
  await put(root, `${category}/issue-5943/report/wave_analysis.json`, { bug_consistency: { verdict: 'consistent' } })
  await put(root, `${category}/issue-5943/report/wave_analysis_report.md`, '# 波形分析\n')
  await put(root, `${category}/issue-5943/report/spec_analysis.json`, { overall_verdict: 'violation' })
  await put(root, `${category}/issue-5943/report/spec_analysis_report.md`, '# 规范分析\n')
  await put(root, `${category}/issue-5943/validation/reproduce.json`, { status: 'pass' })
  await put(root, `${category}/issue-5943/case/issue.json`, {
    url: 'https://github.com/OpenXiangShan/XiangShan/issues/5943',
    branch: 'kunminghu-v2',
    trigger_conditions: ['a && b', 'c'],
  })
  await put(root, `${category}/issue-5943/README.md`, '## 快速复跑\n\n```bash\nmake run\n```\n\n## 其他\n\n忽略\n')

  await put(root, `${category}/issue-5944/run/result.json`, {
    issue_id: 5944,
    verdict: 'reproduced',
    reproduced: true,
    is_rtl_bug: true,
    deliver: true,
    commit: 'def456',
    runs: [{ program: 'p.bin', model: 'selfcheck', outcome: 'selfcheck_mismatch' }],
    programs: [],
  })
  await put(root, `${category}/issue-5944/manifest.json`, {
    config: 'KunminghuV2Config',
    title: 'Issue 5944',
    rtl_commit: { branch: 'master (kunminghu-v2)', short: 'def456' },
  })
  await put(root, `${category}/issue-5944/case/issue.json`, { branch: 'master (kunminghu-v2)' })

  await put(root, `${category}/issue-6000/run/result.json`, { issue_id: 6000, verdict: 'not_reproduced' })
  await put(root, `${category}/issue-7000/run/result.json`, {
    issue_id: 7001,
    verdict: 'reproduced',
    reproduced: true,
    is_rtl_bug: true,
    deliver: true,
  })
  return root
}

test('builds a catalog from valid bug suites and skips malformed records', async () => {
  const root = await fixture()
  const { issues, details, skipped } = await buildBugCatalog(root)

  assert.deepEqual(issues.map(item => [item.version, item.id]), [['kmhv2', 5943], ['kmhv2', 5944]])
  assert.deepEqual(skipped, ['01_前端_Frontend/issue-6000', '01_前端_Frontend/issue-7000'])

  const first = issues[0]
  assert.deepEqual(first, {
    version: 'kmhv2',
    id: 5943,
    title: 'Kunminghu-v2: bad thing',
    config: 'DefaultConfig',
    commit: 'abc123',
    date: '2026-01-01T00:00:00Z',
    models: ['nemu', 'spike'],
    programs: 2,
    wave: 'consistent',
    spec: 'violation',
    rerun: 'pass',
    reports: ['run', 'wave', 'spec', 'readme'],
    issueUrl: 'https://github.com/OpenXiangShan/XiangShan/issues/5943',
  })

  const detail = details['kmhv2-5943']
  assert.equal(detail.reason, '触发器错误')
  assert.deepEqual(detail.triggerConditions, ['a && b', 'c'])
  assert.deepEqual(detail.runs, [
    { program: 't.bin', model: 'nemu', outcome: 'diff_mismatch', cycles: 123 },
    { program: 't.bin', model: 'spike', outcome: 'good_trap', cycles: 45 },
  ])
  assert.equal(detail.quickstart, '```bash\nmake run\n```')
  assert.match(detail.reports.run, /触发器错误/)

  const second = issues[1]
  assert.equal(second.title, 'Issue 5944')
  assert.equal(second.commit, 'def456')
  assert.equal(second.wave, 'missing')
  assert.equal(second.spec, 'missing')
  assert.equal(second.rerun, 'missing')
  assert.deepEqual(second.reports, [])
  assert.equal(second.issueUrl, 'https://github.com/OpenXiangShan/XiangShan/issues/5944')
  assert.deepEqual(details['kmhv2-5944'].triggerConditions, [])
})

test('returns an empty catalog when the suite root is absent', async () => {
  const result = await buildBugCatalog(join(tmpdir(), 'act4-bugs-does-not-exist'))
  assert.deepEqual(result, { issues: [], details: {}, skipped: [] })
})

test('normalizes bug versions, titles, and commit fields', () => {
  assert.equal(bugVersion({ branch: 'kunminghu-v3 (also affects kunminghu-v2)' }, {}, {}), 'kmhv3')
  assert.equal(bugVersion({ branch: 'master (kunminghu-v2)' }, {}, {}), 'kmhv2')
  assert.equal(bugVersion({}, { title: '[Bug] Kunminghu-v3: x' }, {}), 'kmhv3')
  assert.equal(bugVersion({}, { title: 'no branch' }, {}), 'other')
  assert.equal(cleanTitle('[Bug] `Kunminghu-v2`: **x**'), 'Kunminghu-v2: x')
  assert.equal(commitSha({ commit: { sha: 'a' } }, { rtl_commit: 'b' }), 'a')
  assert.equal(commitSha({}, { rtl_commit: { short: 'b' } }), 'b')
  assert.equal(commitSha({}, {}), '')
})
