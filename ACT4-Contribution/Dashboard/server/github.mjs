import { execFile } from 'node:child_process'
import { promisify } from 'node:util'
import { BUG_TASK_LABEL, bugTaskStatus } from '../src/features/bug/source.js'
const run = promisify(execFile)
const wait = ms => new Promise(resolve => setTimeout(resolve, ms))
const ghEnv = { ...process.env, GH_PROMPT_DISABLED:'1', GH_NO_UPDATE_NOTIFIER:'1', GH_HOST:'github.com' }
if (!ghEnv.HTTPS_PROXY && !ghEnv.https_proxy) {
  try { ghEnv.HTTPS_PROXY = (await run('git',['config','--get','http.https://github.com.proxy'])).stdout.trim() } catch { /* optional */ }
}
async function github(path, paged=true) {
  const args=['api',`repos/${path}`]
  if (paged) args.push('--paginate','--slurp')
  let result
  for (let attempt=0; attempt<2; attempt++) {
    try {
      result=await run('gh',args,{env:ghEnv,maxBuffer:48*1024*1024,timeout:30000})
      break
    } catch (error) {
      const message=`${error.message || ''}\n${error.stderr || ''}`
      const transient=/connection reset|timeout|timed out|TLS handshake|unexpected EOF|connection refused/i.test(message)
      if (!transient || attempt===1) throw error
      await wait(500)
    }
  }
  const {stdout}=result
  const value=JSON.parse(stdout)
  return paged ? value.flat() : value
}
function field(body,key) {
  return body.split(/^### /m).find(x=>x.startsWith(key+'\n'))?.slice(key.length).trim() || ''
}
function fieldAny(body,keys) {
  for (const key of keys) {
    const value=field(body,key)
    if (value) return value
  }
  return ''
}
function upstreamIssueIds(value) {
  const links = value.matchAll(/https:\/\/github\.com\/OpenXiangShan\/XiangShan\/issues\/(\d+)\b/gi)
  return Array.from(links, match => Number(match[1]))
}

function bugIssueIds(upstream, title, goal) {
  if (upstream && upstream !== '_No response_') {
    if (/^#?\d+(?:[\s,，、/]+#?\d+)*$/.test(upstream)) {
      return upstream.match(/\d+/g).map(Number)
    }
    return upstreamIssueIds(upstream)
  }
  const subject = title.match(/(?:香山\s*Issue|XiangShan(?:\s*Issue)?)\s*#(\d+)\b/i)
  return subject ? [Number(subject[1])] : upstreamIssueIds(goal)
}
export function issueRecord(issue) {
  if (issue.pull_request || !issue.title.startsWith('[ACT4 Review] ') || issue.state_reason==='not_planned') return null
  const body=(issue.body || '').replaceAll('\r','')
  const n=Number(field(body,'上游 PR').match(/^https:\/\/github\.com\/riscv\/riscv-arch-test\/pull\/(\d+)\/?$/i)?.[1])
  const labels=issue.labels.map(l=>l.name)
  const status=labels.find(l=>/^act4\/(available|pending|active|review|changes|ready|completed|invalid)$/.test(l))?.split('/')[1]
  if(issue.state==='closed' && status!=='completed') return null
  const sub=field(body,'子任务编号')
  return {id:issue.number,pr:n||null,status:status||'unknown',title:issue.title.slice(14).trim(),
    sha:field(body,'评审版本'),scope:field(body,'范围类型'),sub:/^\d+$/.test(sub)?Number(sub):null,
    points:field(body,'质押积分'),difficulty:field(body,'任务难度'),goal:field(body,'任务背景与目标').replaceAll('`',''),
    owners:issue.assignees.map(a=>a.login),updated:issue.updated_at}
}
export function bugTaskRecord(issue) {
  if (issue.pull_request || ['not_planned', 'duplicate'].includes(issue.state_reason)) return null
  const labels = (issue.labels || []).map(label => label.name.toLowerCase())
  if (!labels.includes(BUG_TASK_LABEL) || labels.includes('type: bug/invalid')) return null

  const title = issue.title.replace(/^\[(ACT4 XiangShanBug|TASK)\]\s*/, '').trim()
  const body = (issue.body || '').replaceAll('\r', '')
  const owners = (issue.assignees || []).map(owner => owner.login)
  const goal = fieldAny(body, ['任务背景与目标', '任务背景']) || body.split(/^### /m, 1)[0].trim()
  const upstream = fieldAny(body, ['香山 Issue', '香山 Issue 链接', '上游 Issue'])
  const ids = bugIssueIds(upstream, title, goal)
  const bugIssues = [...new Set(ids)].filter(id => Number.isSafeInteger(id) && id > 0)

  let status = bugTaskStatus(labels)
  if (!status) {
    status = owners.length ? 'active' : 'available'
    if (issue.state_reason === 'completed') status = 'completed'
  }
  if (issue.state === 'closed' && status !== 'completed') return null

  const bugIssue = bugIssues[0] || null
  const notes = fieldAny(body, ['补充信息', '补充说明'])
  const estimatedHours = field(body, '预估工时')
  return {
    id: issue.number, title, status, owners, updated: issue.updated_at,
    bugIssue, bugUrl: bugIssue ? `https://github.com/OpenXiangShan/XiangShan/issues/${bugIssue}` : '',
    ...(bugIssues.length > 1 && {bugIssues}),
    ...(estimatedHours && {estimatedHours}),
    baseline: fieldAny(body, ['复现基线', '复现版本']),
    config: fieldAny(body, ['复现配置', '配置']),
    deliverables: fieldAny(body, ['交付清单', '交付物']),
    goal, notes: notes === '_No response_' ? '' : notes,
    points: fieldAny(body, ['质押积分', '积分']),
    difficulty: fieldAny(body, ['任务难度', '难度']),
  }
}
export function prRecord(p) {
  const status=p.labels.find(l=>l.name.startsWith('status: '))?.name.slice(8)
  return {n:p.number,title:p.title,sha:p.head.sha,author:p.user.login,updated:p.updated_at,
    status:p.state==='closed'?(p.merged_at?'merged':'closed'):(p.draft?'draft':status||'open')}
}
function unique(rows, key) {
  const entries=new Map(rows.map(row=>[row[key],row]))
  if(entries.size!==rows.length) throw Error('GitHub pagination changed. Retry later.')
  return rows
}
export async function issues() {
  const data=await github('OpenXiangShan/XiangShanLab/issues?state=all&labels=act4%2Freview-task&per_page=100&sort=created')
  return unique(data.map(issueRecord).filter(Boolean),'id')
}
export async function bugTasks() {
  const data = await github(`OpenXiangShan/XiangShanLab/issues?state=all&labels=${BUG_TASK_LABEL}&per_page=100&sort=created`)
  return unique(data.map(bugTaskRecord).filter(Boolean), 'id')
}
const todoPrefix = '[ACT4 TODO] '
const todoLabel = /^act4\/(available|pending|research|waiting-upstream|developing|review|changes|ready|completed|invalid)$/
const positiveId = id => Number.isSafeInteger(id) && id > 0 ? id : null
function todoState(comments, number) {
  for (const comment of comments) {
    if (comment.user?.login !== 'github-actions[bot]') continue
    const encoded = comment.body?.match(/^<!-- act4-todo-v1:([A-Za-z0-9+/=]+) -->/)?.[1]
    if (!encoded) continue
    try {
      const state = JSON.parse(Buffer.from(encoded, 'base64').toString())
      if (state.number === number) return state
    } catch { /* Ignore malformed automation records. */ }
  }
  return {}
}
export function todoTaskRecord(issue, comments = []) {
  const labels = (issue.labels || []).map(label => label.name.toLowerCase())
  if (issue.pull_request || !issue.title.startsWith(todoPrefix) || !labels.includes('act4/todo-task') ||
      labels.includes(BUG_TASK_LABEL) || ['not_planned', 'duplicate'].includes(issue.state_reason)) return null
  const status = labels.find(label => todoLabel.test(label))?.split('/')[1] || 'unknown'
  if (issue.state === 'closed' && status !== 'completed') return null
  const body = (issue.body || '').replaceAll('\r', '')
  const source = fieldAny(body, ['任务来源', 'TODO 位置'])
  const analysis = source.match(/^https:\/\/github\.com\/OpenXiangShan\/XiangShanLab\/(issues|pull)\/([1-9]\d*)\/?$/i)
  const upstream = /^https:\/\/github\.com\/riscv\/riscv-arch-test\/(?:blob|tree|issues|pull)\/\S+$/i.test(source)
  const sourceLabel = analysis ? `Bug 分析 ${analysis[1].toLowerCase() === 'pull' ? 'PR' : 'Issue'} #${analysis[2]}` : upstream ? '上游 TODO' : ''
  const state = todoState(comments, issue.number)
  return {
    id: issue.number, title: issue.title.slice(todoPrefix.length).trim(), status,
    source: sourceLabel ? source : '', sourceLabel,
    goal: field(body, '任务背景与目标').replaceAll('`', ''), difficulty: field(body, '任务难度'),
    points: field(body, '质押积分'), updated: issue.updated_at,
    claimant: state.claimant || issue.assignees?.[0]?.login || '',
    upstreamIssue: positiveId(state.upstreamIssue), pr: positiveId(state.pr),
    upstreamConfirmedBy: state.upstreamConfirmedBy || '',
  }
}
const todoTaskCache = new Map()
export async function todoTasks() {
  const repo = 'OpenXiangShan/XiangShanLab/issues'
  const data = await github(`${repo}?state=all&labels=act4%2Ftodo-task&per_page=100&sort=created`)
  const tasks = []
  for (const issue of data) {
    let task = todoTaskRecord(issue)
    if (!task) continue
    if (issue.comments && task.status !== 'available') {
      const cached = todoTaskCache.get(task.id)
      if (cached?.updated === task.updated) task = cached
      else {
        task = todoTaskRecord(issue, await github(`${repo}/${task.id}/comments?per_page=100`))
        todoTaskCache.set(task.id, task)
      }
    }
    tasks.push(task)
  }
  return unique(tasks, 'id')
}
export async function pulls(tracked=[]) {
  const repo='riscv/riscv-arch-test/pulls'
  const data=await github(repo+'?state=open&per_page=100&sort=created')
  const ids=new Set(data.map(p=>p.number))
  const missing=[...new Set(tracked.map(item=>typeof item==='number'?item:item.pr).filter(n=>n&&!ids.has(n)))]
  const other=await Promise.allSettled(missing.map(n=>github(`${repo}/${n}`,false)))
  for (const result of other) {
    if (result.status==='rejected') throw result.reason
    data.push(result.value)
  }
  return unique(data.map(prRecord),'n')
}
