export const BUG_TASK_LABEL = 'bug-task'

const BUG_TASK_STATUS_PREFIX = 'bug-task/'
const BUG_TASK_STATUSES = [
  'available', 'pending', 'active', 'review', 'changes', 'ready', 'completed', 'invalid',
]

export const BUG_TASK_STAGES = [
  {key: 'available', label: '待认领'},
  {key: 'pending', label: '待确认'},
  {key: 'active', label: '进行中'},
  {key: 'review', label: '待验收'},
  {key: 'ready', label: '待合并'},
  {key: 'completed', label: '已完成'},
]

// Prefer the Bug task state label, falling back to the retired act4/* label
// only while existing tasks are being migrated.
export function bugTaskStatus(labels) {
  const names = (Array.isArray(labels) ? labels : []).map(label => {
    const value = typeof label === 'string' ? label : label?.name
    return typeof value === 'string' ? value.trim().toLowerCase() : ''
  })
  for (const name of names) {
    if (!name.startsWith(BUG_TASK_STATUS_PREFIX)) continue
    const status = name.slice(BUG_TASK_STATUS_PREFIX.length)
    if (BUG_TASK_STATUSES.includes(status)) return status
  }
  for (const name of names) {
    if (!name.startsWith('act4/')) continue
    const status = name.slice(5)
    if (BUG_TASK_STATUSES.includes(status)) return status
  }
  return null
}

export function bugStageOf(status) {
  if (status === 'changes') return 'active'
  return BUG_TASK_STAGES.some(stage => stage.key === status) ? status : null
}

export function bugStageCounts(tasks) {
  const counts = Object.fromEntries(BUG_TASK_STAGES.map(stage => [stage.key, 0]))
  for (const task of tasks || []) {
    const key = bugStageOf(task?.status)
    if (key) counts[key]++
  }
  return counts
}

const bugType = /^type\s*:\s*bug(?:$|\/|\s)/i
const invalidBug = /^type\s*:\s*bug\s*\/\s*invalid$/i

export function isBugType(metadata) {
  const labels = Array.isArray(metadata?.labels) ? metadata.labels : []
  let hasBugLabel = false
  for (const label of labels) {
    if (typeof label !== 'string') continue
    const value = label.trim()
    if (invalidBug.test(value)) return false
    if (bugType.test(value)) hasBugLabel = true
  }
  return hasBugLabel
}

export function kindOf(metadata) {
  const url = String(metadata?.url || '').trim()
  const isPullRequest = metadata?.is_pull_request === true || metadata?.kind === 'pr' || /\/pull\/\d+\/?$/i.test(url)
  return isPullRequest ? 'pr' : 'issue'
}

export function isBugSourceIssue(metadata) {
  return kindOf(metadata) === 'issue' && isBugType(metadata)
}

export function linkBugTasks(records, tasks) {
  const sources = records.filter(isBugSourceIssue).map(item => ({...item, tasks: []}))
  const byId = new Map(sources.map(item => [item.id, item]))
  const taskRows = tasks.map(task => {
    const ids = task.bugIssues || (task.bugIssue ? [task.bugIssue] : [])
    const issues = []
    for (const id of new Set(ids)) {
      const source = byId.get(id)
      source?.tasks.push(task)
      issues.push({id, source, url: source?.url || `https://github.com/OpenXiangShan/XiangShan/issues/${id}`})
    }
    return {...task, issues}
  })
  return {sources, tasks: taskRows}
}
