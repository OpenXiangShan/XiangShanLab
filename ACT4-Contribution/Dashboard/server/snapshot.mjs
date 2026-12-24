import {mkdir, writeFile} from 'node:fs/promises'
import {buildPlanning} from './plans.mjs'
import {issues,pulls} from './github.mjs'

const [{plans,splits},lab]=await Promise.all([buildPlanning(),issues()])
const up=await pulls([...lab,...Object.values(plans),...Object.keys(splits).map(Number)])
const time=new Date().toISOString()
if(!up.length||lab.some(issue=>!issue.pr))throw Error('Incomplete GitHub data')
const state={plans,splits,lab,up,time:{lab:time,up:time}}
await mkdir(new URL('../public/',import.meta.url),{recursive:true})
await Promise.all([
  writeFile(new URL('../src/snapshot.json',import.meta.url),JSON.stringify(state)),
  writeFile(new URL('../public/state.json',import.meta.url),JSON.stringify(state)),
])
console.log(`Snapshot: ${up.length} upstream PRs, ${Object.keys(plans).length} plans, ${lab.length} XiangShanLab tasks`)
