import { execFile } from 'node:child_process'
import { mkdtemp, readFile, rm } from 'node:fs/promises'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { promisify } from 'node:util'
import { isBugSourceIssue, kindOf } from '../src/features/bug/source.js'

export { isBugType } from '../src/features/bug/source.js'

const REPOSITORY = 'https://github.com/OpenXiangShan/XiangShanLab'
const BRANCH = 'master'
const SOURCE_DIR = 'xiangshan-bugs-library/xiangshan-bugs-src'
const UPSTREAM_URL = /^https:\/\/github\.com\/OpenXiangShan\/XiangShan\/(issues|pull)\/(\d+)\/?$/i
const ISSUE_DIR = /^issue-([1-9]\d*)$/

const run = promisify(execFile)
let cachedCatalog

async function git(cwd, ...args) {
  const { stdout } = await run('git', args, {
    cwd,
    env: { ...process.env, GIT_TERMINAL_PROMPT: '0' },
    timeout: 60_000,
  })
  return stdout.trim()
}

function stringList(value) {
  if (!Array.isArray(value)) return []
  return value.filter(item => typeof item === 'string' && item.trim()).map(item => item.trim())
}

function listCount(value) {
  return Array.isArray(value) ? value.length : 0
}

function upstreamUrl(value, kind, id) {
  const match = String(value || '').trim().match(UPSTREAM_URL)
  if (match && Number(match[2]) === id) {
    return `https://github.com/OpenXiangShan/XiangShan/${match[1].toLowerCase()}/${match[2]}`
  }
  return `https://github.com/OpenXiangShan/XiangShan/${kind === 'pr' ? 'pull' : 'issues'}/${id}`
}

export function normalizeBugSrcIssue(metadata, folderName) {
  const folderId = Number(String(folderName).replace(/^issue-/, ''))
  const number = Number(metadata?.number)
  const id = Number.isInteger(number) && number > 0 ? number : folderId
  if (!Number.isInteger(id) || id <= 0) return null
  if (Number.isInteger(number) && number > 0 && number !== folderId) return null

  const kind = kindOf(metadata)
  const title = typeof metadata?.title === 'string' ? metadata.title.trim() : ''
  const state = metadata?.state === 'open' || metadata?.state === 'closed' ? metadata.state : 'unknown'
  return {
    id,
    kind,
    title: title || `Issue #${id}`,
    url: upstreamUrl(metadata?.url, kind, id),
    state,
    author: typeof metadata?.author === 'string' ? metadata.author : '',
    createdAt: metadata?.created_at || '',
    updatedAt: metadata?.updated_at || '',
    labels: stringList(metadata?.labels),
    categories: stringList(metadata?.bug_categories),
    sourceFiles: listCount(metadata?.source_files),
    archiveFiles: listCount(metadata?.archive_files),
    hasCommitLog: metadata?.has_commit_log === true || listCount(metadata?.commit_log_files) > 0,
  }
}

export function summarizeBugSrc(issues) {
  const categories = {}
  for (const issue of issues) {
    for (const category of issue.categories) {
      categories[category] = (categories[category] || 0) + 1
    }
  }
  return {
    total: issues.length,
    issues: issues.filter(issue => issue.kind === 'issue').length,
    prs: issues.filter(issue => issue.kind === 'pr').length,
    open: issues.filter(issue => issue.state === 'open').length,
    closed: issues.filter(issue => issue.state === 'closed').length,
    categories,
  }
}

async function readCatalog(checkout) {
  const commit = await git(checkout, 'rev-parse', 'HEAD')
  const directories = await git(checkout, 'ls-tree', '-d', '--name-only', `HEAD:${SOURCE_DIR}`)
  const folders = directories.split('\n')
    .filter(name => ISSUE_DIR.test(name))
    .sort((a, b) => Number(a.slice(6)) - Number(b.slice(6)))
  if (!folders.length) throw new Error(`No Issue directories in ${SOURCE_DIR} at ${commit}`)

  const issues = []
  const skipped = []
  let excluded = 0
  for (const folder of folders) {
    let metadata
    try {
      metadata = JSON.parse(await readFile(join(checkout, SOURCE_DIR, folder, 'metadata.json'), 'utf8'))
    } catch (error) {
      if (!(error instanceof SyntaxError) && error.code !== 'ENOENT') throw error
      skipped.push(folder)
      continue
    }
    if (!isBugSourceIssue(metadata)) {
      excluded += 1
      continue
    }
    const issue = normalizeBugSrcIssue(metadata, folder)
    if (issue) issues.push(issue)
    else skipped.push(folder)
  }
  if (skipped.length === folders.length) throw new Error(`No readable Bug metadata at ${commit}`)
  const stats = {
    ...summarizeBugSrc(issues),
    commit,
    sourceUrl: `${REPOSITORY}/tree/${BRANCH}/${SOURCE_DIR}`,
  }
  return { issues, stats, skipped, excluded }
}

export async function buildBugSrcCatalog() {
  const remote = `${REPOSITORY}.git`
  if (cachedCatalog) {
    const ref = await git(tmpdir(), 'ls-remote', '--exit-code', remote, `refs/heads/${BRANCH}`)
    if (ref.split('\t')[0] === cachedCatalog.stats.commit) return cachedCatalog
  }

  // Pin the full scan to one remote commit and fetch only the metadata blobs.
  const checkout = await mkdtemp(join(tmpdir(), 'act4-bug-src-'))
  try {
    await git(checkout, 'clone', '--quiet', '--depth=1', '--branch', BRANCH, '--no-tags',
      '--filter=blob:none', '--no-checkout', remote, '.')
    await git(checkout, 'sparse-checkout', 'set', '--no-cone', `/${SOURCE_DIR}/issue-*/metadata.json`)
    await git(checkout, '-c', 'core.symlinks=false', 'checkout', '--quiet', '--detach', 'HEAD')
    cachedCatalog = await readCatalog(checkout)
    return cachedCatalog
  } finally {
    await rm(checkout, { recursive: true, force: true })
  }
}
