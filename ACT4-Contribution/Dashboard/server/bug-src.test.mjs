import test from 'node:test'
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { mkdtemp, mkdir, rm, writeFile } from 'node:fs/promises'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { pathToFileURL } from 'node:url'
import { buildBugSrcCatalog, isBugType, normalizeBugSrcIssue, summarizeBugSrc } from './bug-src.mjs'
import { bugStageCounts, linkBugTasks } from '../src/features/bug/source.js'

async function put(root, relative, content) {
  const path = join(root, relative)
  await mkdir(join(path, '..'), { recursive: true })
  await writeFile(path, typeof content === 'string' ? content : JSON.stringify(content))
}

// Redirect only the expected GitHub URL to a disposable repository for offline tests.
async function remoteFixture(t) {
  const dir = await mkdtemp(join(tmpdir(), 'act4-bug-remote-'))
  const repo = join(dir, 'upstream')
  const config = join(dir, 'gitconfig')
  const previous = process.env.GIT_CONFIG_GLOBAL
  t.after(async () => {
    if (previous === undefined) delete process.env.GIT_CONFIG_GLOBAL
    else process.env.GIT_CONFIG_GLOBAL = previous
    await rm(dir, { recursive: true, force: true })
  })
  await mkdir(repo)
  const git = (...args) => execFileSync('git', args, { cwd: repo, encoding: 'utf8' }).trim()
  process.env.GIT_CONFIG_GLOBAL = config
  git('init', '-q', '-b', 'master')
  git('config', '--file', config, `url.${pathToFileURL(repo)}.insteadOf`, 'https://github.com/OpenXiangShan/XiangShanLab.git')
  git('config', 'uploadpack.allowFilter', 'true')
  git('config', 'user.name', 'Test')
  git('config', 'user.email', 'test@example.org')
  function commit() {
    git('add', '.')
    git('commit', '-qm', 'Update metadata')
    return git('rev-parse', 'HEAD')
  }
  return { root: join(repo, 'xiangshan-bugs-library/xiangshan-bugs-src'), commit }
}

test('counts only Bug Issues, excluding PRs and invalid reports before aggregation', async t => {
  const { root, commit } = await remoteFixture(t)
  await put(root, 'issue-2464/metadata.json', {
    number: 2464,
    title: 'Fusion decoder does not prevent rs1=rs2',
    url: 'https://github.com/OpenXiangShan/XiangShan/issues/2464',
    state: 'closed',
    labels: ['type: bug/fixed'],
    author: 'poemonsense',
    created_at: '2023-11-07T06:46:26Z',
    updated_at: '2025-08-26T13:09:57Z',
    source_files: ['issue-2464/source/program-01.txt'],
    archive_files: [],
    bug_categories: ['frontend'],
  })
  await put(root, 'issue-3208/metadata.json', {
    number: 3208,
    title: 'MemBlock: fix timing of scalar load/store issue and writeback',
    url: 'https://github.com/OpenXiangShan/XiangShan/pull/3208',
    state: 'closed',
    labels: ['type: bug/confirmed', 'topic: timing'],
    author: 'weidingliu',
    is_pull_request: true,
    has_commit_log: true,
    commit_log_files: ['issue-3208/commit-log.md'],
    bug_categories: ['mem/cache'],
  })
  await put(root, 'issue-4093/metadata.json', {
    number: 4093,
    title: 'PR without is_pull_request flag',
    url: 'https://github.com/OpenXiangShan/XiangShan/pull/4093',
    state: 'open',
    labels: ['type: bug/fixed'],
    author: 'someone',
  })
  await put(root, 'issue-4094/metadata.json', {
    number: 4094,
    title: 'No type label',
    url: 'https://github.com/OpenXiangShan/XiangShan/issues/4094',
    state: 'open',
    author: 'someone',
  })
  await put(root, 'issue-4095/metadata.json', {
    number: 4095,
    labels: ['type: bug/WIP feature', 'type: bug/invalid'],
    state: 'closed',
    bug_categories: ['backend'],
  })
  await put(root, 'issue-4096/metadata.json', {
    number: 4096,
    labels: ['type: bug/confirmed'],
    is_pull_request: true,
  })
  await put(root, 'issue-4097/metadata.json', {
    number: 4097,
    labels: ['type: bug/reported'],
    state: 'open',
    has_commit_log: true,
    bug_categories: ['mem/cache'],
  })
  await put(root, 'issue-5000/metadata.json', 'not json')
  await put(root, 'issue-6000/metadata.json', {
    number: 6001,
    title: 'number mismatch',
    url: 'https://github.com/OpenXiangShan/XiangShan/issues/6001',
    labels: ['type: bug/fixed'],
  })

  const revision = commit()
  const { issues, stats, skipped, excluded } = await buildBugSrcCatalog()
  assert.deepEqual(issues.map(item => [item.id, item.kind]), [[2464, 'issue'], [4097, 'issue']])
  assert.deepEqual(skipped, ['issue-5000', 'issue-6000'])
  assert.equal(excluded, 5)
  assert.deepEqual(stats, {
    commit: revision,
    sourceUrl: 'https://github.com/OpenXiangShan/XiangShanLab/tree/master/xiangshan-bugs-library/xiangshan-bugs-src',
    total: 2,
    issues: 2,
    prs: 0,
    open: 1,
    closed: 1,
    categories: { frontend: 1, 'mem/cache': 1 },
  })

  const first = issues[0]
  assert.deepEqual(first, {
    id: 2464,
    kind: 'issue',
    title: 'Fusion decoder does not prevent rs1=rs2',
    url: 'https://github.com/OpenXiangShan/XiangShan/issues/2464',
    state: 'closed',
    author: 'poemonsense',
    createdAt: '2023-11-07T06:46:26Z',
    updatedAt: '2025-08-26T13:09:57Z',
    labels: ['type: bug/fixed'],
    categories: ['frontend'],
    sourceFiles: 1,
    archiveFiles: 0,
    hasCommitLog: false,
  })
  assert.equal(issues[1].hasCommitLog, true)
})

test('uses only committed master metadata and checks the remote before reusing a catalog', async t => {
  const { root, commit } = await remoteFixture(t)
  await put(root, 'issue-1/metadata.json', { labels: ['type: bug/fixed'] })
  const first = commit()
  await put(root, 'issue-2/metadata.json', { labels: ['type: bug/reported'] })
  const catalog = await buildBugSrcCatalog()
  assert.equal(catalog.stats.commit, first)
  assert.deepEqual(catalog.issues.map(issue => issue.id), [1])
  assert.equal(await buildBugSrcCatalog(), catalog)

  const second = commit()
  const updated = await buildBugSrcCatalog()
  assert.equal(updated.stats.commit, second)
  assert.deepEqual(updated.issues.map(issue => issue.id), [1, 2])

  await rm(root, { recursive: true })
  commit()
  await assert.rejects(buildBugSrcCatalog(), /xiangshan-bugs-library\/xiangshan-bugs-src/)
})

test('detects bug type labels case-insensitively', () => {
  assert.equal(isBugType({ labels: ['type: bug/fixed'] }), true)
  assert.equal(isBugType({ labels: ['Type: BUG'] }), true)
  assert.equal(isBugType({ labels: ['type: bug/invalid'] }), false)
  assert.equal(isBugType({ labels: [' Type: BUG/INVALID ', 'type: bug/reported'] }), false)
  assert.equal(isBugType({ labels: ['type: bug/WIP feature', 'act4/invalid'] }), true)
  assert.equal(isBugType({ labels: ['type: feature/planned'] }), false)
  assert.equal(isBugType({ labels: ['topic: timing'] }), false)
  assert.equal(isBugType({}), false)
})

test('links both directions once per task and supports older single-Issue snapshots', () => {
  const records = [
    {id: 6137, labels: ['type: bug/reported']},
    {id: 6149, labels: ['type: bug/fixed']},
    {id: 6265, labels: ['type: bug/invalid']},
    {id: 6474, labels: ['type: bug/fixed'], kind: 'pr'},
  ]
  const {sources, tasks} = linkBugTasks(records, [
    {id: 55, bugIssue: 6149},
    {id: 17, bugIssues: [6137, 6149, 6149]},
    {id: 184, bugIssue: 6650},
  ])
  assert.deepEqual(sources.map(item => item.tasks.map(task => task.id)), [[17], [55, 17]])
  assert.deepEqual(tasks.map(task => task.issues.map(item => item.id)), [[6149], [6137, 6149], [6650]])
  assert.equal(tasks[0].issues[0].source, sources[1])
  assert.equal(tasks[2].issues[0].source, undefined)
  assert.equal(tasks[2].issues[0].url, 'https://github.com/OpenXiangShan/XiangShan/issues/6650')
})

test('normalizes upstream links and infers missing metadata fields', () => {
  const issue = normalizeBugSrcIssue({
    number: 123,
    url: 'https://github.com/OpenXiangShan/XiangShan/issues/999',
    state: 'other',
  }, 'issue-123')
  assert.equal(issue.url, 'https://github.com/OpenXiangShan/XiangShan/issues/123')
  assert.equal(issue.state, 'unknown')
  assert.equal(issue.title, 'Issue #123')
  assert.equal(issue.kind, 'issue')

  const pr = normalizeBugSrcIssue({ number: 456, is_pull_request: true }, 'issue-456')
  assert.equal(pr.url, 'https://github.com/OpenXiangShan/XiangShan/pull/456')
  assert.equal(pr.kind, 'pr')
  assert.equal(normalizeBugSrcIssue({ number: 1 }, 'issue-2'), null)

  assert.deepEqual(summarizeBugSrc([issue, pr]), {
    total: 2,
    issues: 1,
    prs: 1,
    open: 0,
    closed: 0,
    categories: {},
  })
})

test('counts all six bug task stages and groups changes under active', () => {
  const tasks = [
    {status: 'available'}, {status: 'available'}, {status: 'pending'},
    {status: 'active'}, {status: 'changes'}, {status: 'review'},
    {status: 'ready'}, {status: 'completed'}, {status: 'invalid'}, {},
  ]
  assert.deepEqual(bugStageCounts(tasks), {
    available: 2, pending: 1, active: 2, review: 1, ready: 1, completed: 1,
  })
})
