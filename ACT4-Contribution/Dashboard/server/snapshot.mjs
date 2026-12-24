import {mkdir, writeFile} from 'node:fs/promises'
import {buildPlanning} from './plans.mjs'
import {buildBugCatalog} from './bugs.mjs'
import {bugTasks,issues,pulls} from './github.mjs'

const [{plans,splits},lab,bugTaskList,{issues:bugs,details:bugDetails,skipped:skippedBugs}]=await Promise.all([buildPlanning(),issues(),bugTasks(),buildBugCatalog()])
const up=await pulls([...lab,...Object.values(plans),...Object.keys(splits).map(Number)])
const time=new Date().toISOString()
if(!up.length||lab.some(issue=>!issue.pr))throw Error('Incomplete GitHub data')
const state={plans,splits,lab,up,bugs,bugDetails,bugTasks:bugTaskList,time:{lab:time,up:time,bugs:time}}
await mkdir(new URL('../public/',import.meta.url),{recursive:true})
await Promise.all([
  writeFile(new URL('../src/snapshot.json',import.meta.url),JSON.stringify(state)),
  writeFile(new URL('../public/state.json',import.meta.url),JSON.stringify(state)),
])
if(skippedBugs.length)console.warn(`Skipped ${skippedBugs.length} bug suite folders: ${skippedBugs.join(', ')}`)
console.log(`Snapshot: ${up.length} upstream PRs, ${Object.keys(plans).length} plans, ${lab.length} XiangShanLab tasks, ${bugs.length} bug records, ${bugTaskList.length} bug tasks`)
