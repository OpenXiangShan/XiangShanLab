import {readFile, readdir} from 'node:fs/promises'
import {buildSplits} from './splits.mjs'

const root = new URL('../data/', import.meta.url)
const text = value => typeof value === 'string' && value.trim().length > 0

export function validatePlan(plan, filename = '') {
  const errors = []
  if (!Number.isSafeInteger(plan?.pr) || plan.pr <= 0) errors.push('pr must be a positive integer')
  if (filename && filename !== `${plan?.pr}.json`) errors.push('filename must match the PR number')
  if (!/^[a-f0-9]{40}$/i.test(plan?.reviewedSha || '')) errors.push('reviewedSha must be a full commit SHA')
  if (!text(plan?.title)) errors.push('title is required')
  if (!['whole','split'].includes(plan?.mode)) errors.push('mode must be whole or split')
  if (!Array.isArray(plan?.tasks) || !plan.tasks.length) errors.push('tasks must not be empty')

  const tasks = Array.isArray(plan?.tasks) ? plan.tasks : []
  const numbers = []
  for (const [index, task] of tasks.entries()) {
    const at = `tasks[${index}]`
    if (!text(task?.title)) errors.push(`${at}.title is required`)
    if (!text(task?.goal)) errors.push(`${at}.goal is required`)
    if (!['低','中','高'].includes(task?.difficulty)) errors.push(`${at}.difficulty is invalid`)
    if (!Number.isSafeInteger(task?.points) || task.points <= 0) errors.push(`${at}.points must be a positive integer`)
    if (!Array.isArray(task?.acceptance) || !task.acceptance.length || task.acceptance.some(item=>!text(item))) errors.push(`${at}.acceptance must contain non-empty items`)
    if (task?.subtask !== null && (!Number.isSafeInteger(task?.subtask) || task.subtask < 0)) errors.push(`${at}.subtask must be null or a non-negative integer`)
    if (task?.subtask !== null) numbers.push(task.subtask)
  }
  if (plan?.mode === 'whole' && (tasks.length !== 1 || tasks[0]?.subtask !== null)) errors.push('whole plans require one task with a null subtask number')
  if (plan?.mode === 'split') {
    if (tasks.length < 2 || numbers.length !== tasks.length) errors.push('split plans require at least two numbered tasks')
    const sorted = [...numbers].sort((a,b)=>a-b)
    if (sorted.some((value,index)=>value !== index)) errors.push('split task numbers must be consecutive from 0')
  }
  if (new Set(numbers).size !== numbers.length) errors.push('subtask numbers must be unique')
  if (errors.length) throw new Error(`Invalid review plan ${filename || plan?.pr || ''}: ${errors.join('; ')}`)
  return plan
}

export async function buildPlanning() {
  const splits = await buildSplits()
  const directory = new URL('plans/', root)
  const files = (await readdir(directory)).filter(name=>/^\d+\.json$/.test(name)).sort((a,b)=>Number(a.slice(0,-5))-Number(b.slice(0,-5)))
  const plans = {}
  for (const filename of files) {
    const plan = validatePlan(JSON.parse(await readFile(new URL(filename, directory), 'utf8')), filename)
    if (plans[plan.pr]) throw new Error(`Duplicate review plan for PR ${plan.pr}`)
    plans[plan.pr] = plan
  }
  return {plans, splits}
}
