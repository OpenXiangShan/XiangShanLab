import {mkdir, writeFile} from 'node:fs/promises'
import {buildPlanning} from './plans.mjs'
import {buildBugSrcCatalog} from './bug-src.mjs'
import {bugTasks,issues,pulls,todoTasks} from './github.mjs'
import {loadTodoBaseline} from './todos.mjs'
import {loadAct4Baseline} from './act4.mjs'

const [{plans,splits},lab,bugTaskList,todoTaskList,{issues:bugSrc,stats:bugSrcStats,skipped:skippedBugSrc,excluded:excludedBugSrc},todos,act4]=await Promise.all([buildPlanning(),issues(),bugTasks(),todoTasks(),buildBugSrcCatalog(),loadTodoBaseline(),loadAct4Baseline()])
const up=await pulls([...lab,...Object.values(plans),...Object.keys(splits).map(Number)])
const time=new Date().toISOString()
if(!up.length||lab.some(issue=>!issue.pr))throw Error('Incomplete GitHub data')
const state={plans,splits,lab,up,bugTasks:bugTaskList,todoTasks:todoTaskList,bugSrc,bugSrcStats,todos,act4,time:{lab:time,bugTasks:time,todoTasks:time,up:time,bugSrc:time,todos:todos.meta.checkedAt,bugs:time,act4:act4.meta.updatedAt||time}}
await mkdir(new URL('../public/',import.meta.url),{recursive:true})
await Promise.all([
  writeFile(new URL('../src/snapshot.json',import.meta.url),JSON.stringify(state)),
  writeFile(new URL('../public/state.json',import.meta.url),JSON.stringify(state)),
])
if(skippedBugSrc.length)console.warn(`Skipped ${skippedBugSrc.length} bug source folders: ${skippedBugSrc.join(', ')}`)
console.log(`Snapshot: ${up.length} upstream PRs, ${Object.keys(plans).length} plans, ${lab.length} XiangShanLab tasks, ${bugTaskList.length} bug tasks, ${todoTaskList.length} TODO tasks, ${bugSrcStats.total} bug issues (${excludedBugSrc} records excluded), ${todos.community.length} community TODOs, ${todos.openIssues.length} open issues, ${todos.code.length} code markers, ${act4.summary.total} ACT4 tests (${act4.summary.passed} passed)`)
