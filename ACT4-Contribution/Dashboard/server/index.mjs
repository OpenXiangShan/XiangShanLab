import {createServer} from 'node:http'
import {readFile, stat} from 'node:fs/promises'
import {extname, join, resolve} from 'node:path'
import {fileURLToPath} from 'node:url'
import {buildPlanning} from './plans.mjs'
import {buildBugSrcCatalog} from './bug-src.mjs'
import {bugTasks as fetchBugTasks, issues, pulls, todoTasks as fetchTodoTasks} from './github.mjs'
import {loadTodoBaseline} from './todos.mjs'
import {act4Body, loadAct4Live, loadAct4Snapshot} from './act4.mjs'

const root=resolve(fileURLToPath(new URL('../dist',import.meta.url)))
const dev=process.argv.includes('--dev')
const port=Number(process.env.PORT||4173)
const TASK_TTL = 30_000
const EXTERNAL_TTL = 30 * 60_000
const taskCache = {data: null, at: 0, inflight: null}
const pullCache = {data: null, at: 0, inflight: null}
const bugSourceCache = {data: null, at: 0, inflight: null}

function cached(entry, ttl, load) {
  if (entry.data && Date.now() - entry.at < ttl) return entry.data
  if (entry.inflight) return entry.inflight
  entry.inflight = load().then(data => {
    entry.data = data
    entry.at = Date.now()
    return data
  }).finally(() => { entry.inflight = null })
  return entry.inflight
}

function ownTasks() {
  return cached(taskCache, TASK_TTL, async () => {
    const [lab, bugTasks, todoTasks] = await Promise.all([issues(), fetchBugTasks(), fetchTodoTasks()])
    const time = new Date().toISOString()
    return {lab, bugTasks, todoTasks, time: {lab: time, bugTasks: time, todoTasks: time, bugs: time}}
  })
}

function bugSource() {
  return cached(bugSourceCache, EXTERNAL_TTL, async () => {
    const {issues: bugSrc, stats: bugSrcStats} = await buildBugSrcCatalog()
    return {bugSrc, bugSrcStats, time: {bugSrc: new Date().toISOString()}}
  })
}

async function liveBugs() {
  const [tasks, source] = await Promise.all([ownTasks(), bugSource()])
  return {
    bugTasks: tasks.bugTasks,
    todoTasks: tasks.todoTasks,
    ...source,
    time: {...tasks.time, ...source.time},
  }
}

async function live() {
  const [tasks, {plans, splits}, source, todos, act4] = await Promise.all([ownTasks(), buildPlanning(), bugSource(), loadTodoBaseline(), loadAct4Live()])
  const review = await cached(pullCache, EXTERNAL_TTL, async () => ({
    up: await pulls([...tasks.lab, ...Object.values(plans), ...Object.keys(splits).map(Number)]),
    time: {up: new Date().toISOString()},
  }))
  return {plans, splits, ...tasks, ...review, ...source, todos, act4, time: {...tasks.time, ...review.time, ...source.time, todos: todos.meta.checkedAt, act4: act4.meta.updatedAt || new Date().toISOString()}}
}

async function sendState(res, url) {
  const bugsOnly = url.searchParams.get('scope') === 'bugs'
  res.setHeader('content-type', 'application/json; charset=utf-8')
  res.setHeader('cache-control', 'no-store')
  try {
    const data = await (bugsOnly ? liveBugs() : live())
    res.end(JSON.stringify(data))
  } catch (error) {
    res.statusCode = 503
    res.end(JSON.stringify({error: error.message, stale: null}))
  }
}

async function sendAct4(req, res, url) {
  res.setHeader('content-type', 'application/json; charset=utf-8')
  res.setHeader('cache-control', 'no-store')
  try {
    const snapshot = await loadAct4Snapshot()
    const body = act4Body(snapshot, req.headers['if-none-match'], url.searchParams.get('delta') === '1')
    res.setHeader('ETag', snapshot.etag)
    if (body === null) res.statusCode = 304
    res.end(body)
  } catch (error) {
    res.statusCode = 503
    res.end(JSON.stringify({error: error.message}))
  }
}

const types={'.html':'text/html; charset=utf-8','.js':'text/javascript; charset=utf-8','.css':'text/css; charset=utf-8','.json':'application/json'}
async function sendFile(res,pathname){
  let path=join(root,pathname==='/'?'index.html':pathname)
  try{if((await stat(path)).isDirectory())path=join(path,'index.html')}catch{path=join(root,'index.html')}
  const body=await readFile(path)
  // A Pages build can also be served here. Only the Node host offers live Bug updates.
  if (pathname === '/state.json') res.setHeader('X-Bug-Api', '1')
  res.writeHead(200,{'content-type':types[extname(path)]||'application/octet-stream','cache-control':'no-store'})
  res.end(body)
}

const server=createServer(async(req,res)=>{
  try{
    const url=new URL(req.url,`http://${req.headers.host}`)
    if (url.pathname === '/api/state') return sendState(res, url)
    if (url.pathname === '/api/act4') return sendAct4(req, res, url)
    await sendFile(res,decodeURIComponent(url.pathname))
  }catch(error){
    res.writeHead(503,{'content-type':'application/json; charset=utf-8','cache-control':'no-store'})
    res.end(JSON.stringify({error:error.message,stale:null}))
  }
})

if(dev){
  const {createServer:createVite}=await import('vite')
  const vite=await createVite({root:resolve(root,'..'),server:{middlewareMode:true},appType:'spa'})
  server.removeAllListeners('request')
  server.on('request',async(req,res)=>{
    const url = new URL(req.url, 'http://localhost')
    if (url.pathname === '/api/state') return sendState(res, url)
    if (url.pathname === '/api/act4') return sendAct4(req, res, url)
    vite.middlewares(req,res)
  })
}
server.listen(port,'0.0.0.0',()=>console.log(`ACT4 Review Board listening on 0.0.0.0:${port}`))
