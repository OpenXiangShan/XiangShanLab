import {mkdir, readFile, writeFile} from 'node:fs/promises'
import {loadAct4Baseline} from './act4.mjs'

const source = new URL('../src/snapshot.json', import.meta.url)
const base = JSON.parse(await readFile(source, 'utf8'))
const act4 = await loadAct4Baseline()
const state = {...base, act4, time: {...base.time, act4: act4.meta.updatedAt || new Date().toISOString()}}

await mkdir(new URL('../public/', import.meta.url), {recursive: true})
await Promise.all([
  writeFile(source, JSON.stringify(state)),
  writeFile(new URL('../public/state.json', import.meta.url), JSON.stringify(state)),
])
console.log(`ACT4 snapshot: ${act4.summary.finished}/${act4.summary.total} finished, ${act4.summary.passed} passed, ${act4.summary.failed} failed, ${act4.summary.timeout} timeout, ${act4.summary.error} error`)
