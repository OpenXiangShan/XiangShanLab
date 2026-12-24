import { readFile, readdir } from 'node:fs/promises'
import { basename, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const defaultRoot = fileURLToPath(new URL('../../../xiangshan-bugs-library/xiangshan-bug-test-suites/', import.meta.url))
const REPORT_FILES = {
  run: 'report/run_report.md',
  wave: 'report/wave_analysis_report.md',
  spec: 'report/spec_analysis_report.md',
  readme: 'README.md',
}

async function readJson(path) {
  return JSON.parse(await readFile(path, 'utf8'))
}

async function readOptionalJson(path) {
  try {
    return await readJson(path)
  } catch (error) {
    if (error instanceof SyntaxError || error?.code === 'ENOENT') return null
    throw error
  }
}

async function readOptionalText(path) {
  try {
    return await readFile(path, 'utf8')
  } catch (error) {
    if (error?.code === 'ENOENT' || error?.code === 'EISDIR') return null
    throw error
  }
}

export function cleanTitle(title) {
  return String(title || '')
    .replace(/^\[(bug|kunminghu-v2)\]\s*/i, '')
    .replaceAll('`', '')
    .replaceAll('**', '')
    .trim()
}

export function bugVersion(issue, manifest, result) {
  const branch = [
    issue?.branch,
    manifest?.rtl_commit?.branch,
    result?.commit?.branch,
  ].filter(Boolean).join(' ')
  if (/kunminghu[-_ ]?v?3|kmhv3/i.test(branch)) return 'kmhv3'
  if (/kunminghu[-_ ]?v?2|kmhv2|master/i.test(branch)) return 'kmhv2'
  const title = String(manifest?.title || issue?.title || '')
  if (/kunminghu-v3/i.test(title)) return 'kmhv3'
  if (/kunminghu-v2/i.test(title)) return 'kmhv2'
  return 'other'
}

export function commitSha(result, manifest) {
  for (const value of [result?.commit, manifest?.rtl_commit]) {
    if (typeof value === 'string' && value) return value
    if (value && typeof value === 'object') {
      const sha = value.sha || value.short
      if (sha) return String(sha)
    }
  }
  return ''
}

function reportReason(result, runReport) {
  const core = runReport?.match(/^核心\s*bug[：:]\s*(.+)$/im)?.[1]?.trim()
  return core || result.rtl_bug_reason || result.reason || ''
}

function triggerConditions(issue) {
  const conditions = issue?.trigger_conditions
  if (!Array.isArray(conditions) || !conditions.length) return []
  if (!conditions.every(term => typeof term === 'string' && term.trim())) return []
  return conditions.map(term => term.trim())
}

function runRecords(result) {
  const runs = Array.isArray(result?.runs) ? result.runs : []
  return runs.map(run => ({
    program: String(run?.program || '').split('/').pop() || '',
    model: run?.model || '',
    outcome: run?.outcome || '',
    cycles: run?.metrics?.cycleCnt ?? run?.cycleCnt ?? null,
  }))
}

function extractSection(markdown, heading) {
  const lines = String(markdown || '').split(/\r?\n/)
  const start = lines.findIndex(line => line.startsWith('## ') && line.includes(heading))
  if (start === -1) return ''
  const rest = lines.slice(start + 1)
  const end = rest.findIndex(line => line.startsWith('## '))
  return (end === -1 ? rest : rest.slice(0, end)).join('\n').trim()
}

async function validResult(folder) {
  const result = await readJson(join(folder, 'run/result.json'))
  if (result.verdict !== 'reproduced' || result.reproduced !== true || result.is_rtl_bug !== true || result.deliver !== true) return null
  if (String(result.issue_id) !== basename(folder).slice(6)) return null
  return result
}

async function summarize(folder, category, result) {
  const manifest = await readJson(join(folder, 'manifest.json'))
  const wave = await readOptionalJson(join(folder, 'report/wave_analysis.json'))
  const spec = await readOptionalJson(join(folder, 'report/spec_analysis.json'))
  const validation = await readOptionalJson(join(folder, 'validation/reproduce.json'))
  const issue = await readOptionalJson(join(folder, 'case/issue.json'))

  const reportText = {}
  for (const [key, relative] of Object.entries(REPORT_FILES)) {
    const text = await readOptionalText(join(folder, relative))
    if (text !== null) reportText[key] = text
  }

  const id = Number(result.issue_id)
  const version = bugVersion(issue, manifest, result)
  const canonicalUrl = `https://github.com/OpenXiangShan/XiangShan/issues/${id}`
  const candidateUrl = typeof issue?.url === 'string' ? issue.url.trim() : ''
  const issueUrl = /^https:\/\/github\.com\/OpenXiangShan\/XiangShan\/issues\/\d+\/?$/i.test(candidateUrl) ? candidateUrl : canonicalUrl
  const summary = {
    version,
    id,
    title: cleanTitle(manifest.title || issue?.title || `Issue #${id}`),
    config: manifest.config || result.emulator?.config || 'unknown',
    commit: commitSha(result, manifest),
    date: manifest.generated_at || '',
    models: [...new Set((result.runs || []).map(run => run?.model).filter(Boolean))].sort(),
    programs: Array.isArray(result.programs) ? result.programs.length : 0,
    wave: wave?.bug_consistency?.verdict || 'missing',
    spec: spec?.overall_verdict || 'missing',
    rerun: validation?.status || 'missing',
    reports: Object.keys(reportText),
    issueUrl,
  }
  const detail = {
    reason: reportReason(result, reportText.run),
    triggerConditions: triggerConditions(issue),
    runs: runRecords(result),
    quickstart: extractSection(reportText.readme, '快速复跑'),
    reports: reportText,
  }
  return { summary, detail }
}

export async function buildBugCatalog(root = defaultRoot) {
  const issues = []
  const details = {}
  const skipped = []
  let categories
  try {
    categories = await readdir(root, { withFileTypes: true })
  } catch (error) {
    if (error?.code === 'ENOENT') return { issues, details, skipped }
    throw error
  }

  for (const category of categories.filter(entry => entry.isDirectory()).sort((a, b) => a.name.localeCompare(b.name))) {
    const categoryPath = join(root, category.name)
    let entries
    try {
      entries = await readdir(categoryPath, { withFileTypes: true })
    } catch {
      continue
    }
    const issueDirs = entries
      .filter(entry => entry.isDirectory() && /^issue-[1-9]\d*$/.test(entry.name))
      .sort((a, b) => Number(a.name.slice(6)) - Number(b.name.slice(6)))
    for (const entry of issueDirs) {
      const folder = join(categoryPath, entry.name)
      try {
        const result = await validResult(folder)
        if (!result) {
          skipped.push(`${category.name}/${entry.name}`)
          continue
        }
        const { summary, detail } = await summarize(folder, category.name, result)
        issues.push(summary)
        details[`${summary.version}-${summary.id}`] = detail
      } catch {
        skipped.push(`${category.name}/${entry.name}`)
      }
    }
  }

  issues.sort((a, b) => a.id - b.id || a.version.localeCompare(b.version))
  return { issues, details, skipped }
}
