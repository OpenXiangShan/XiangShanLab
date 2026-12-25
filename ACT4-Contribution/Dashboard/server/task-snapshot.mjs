import {mkdir, readFile, writeFile} from 'node:fs/promises'
import {bugTasks, issues} from './github.mjs'
import {mergeTaskState} from './task-state.mjs'

const source = new URL('../src/snapshot.json', import.meta.url)
const base = JSON.parse(await readFile(source, 'utf8'))
const [lab, bugTaskList] = await Promise.all([issues(), bugTasks()])
const state = mergeTaskState(base, {lab, bugTasks: bugTaskList})

await mkdir(new URL('../public/', import.meta.url), {recursive: true})
await Promise.all([
  writeFile(source, JSON.stringify(state)),
  writeFile(new URL('../public/state.json', import.meta.url), JSON.stringify(state)),
])
console.log(`Task snapshot: ${lab.length} ACT4 Review tasks, ${bugTaskList.length} Bug tasks`)
