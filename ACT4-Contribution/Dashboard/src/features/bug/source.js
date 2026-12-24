export const BUG_TASK_LABEL = 'bug-task'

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
