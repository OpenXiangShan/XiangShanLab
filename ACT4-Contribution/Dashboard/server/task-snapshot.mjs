import {mkdir, readFile, writeFile} from 'node:fs/promises'
import {bugTasks, issues, todoTasks} from './github.mjs'
import {mergeTaskState} from './task-state.mjs'

const source = new URL('../src/snapshot.json', import.meta.url)
const base = JSON.parse(await readFile(source, 'utf8'))
const [lab, bugTaskList, todoTaskList] = await Promise.all([issues(), bugTasks(), todoTasks()])
const state = mergeTaskState(base, {lab, bugTasks: bugTaskList, todoTasks: todoTaskList})

await mkdir(new URL('../public/', import.meta.url), {recursive: true})
await Promise.all([
  writeFile(source, JSON.stringify(state)),
  writeFile(new URL('../public/state.json', import.meta.url), JSON.stringify(state)),
])
console.log(`Task snapshot: ${lab.length} ACT4 Review tasks, ${bugTaskList.length} Bug tasks, ${todoTaskList.length} TODO tasks`)
