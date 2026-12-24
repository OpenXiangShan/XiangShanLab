import {createServer} from 'node:http'
import {readFile, stat} from 'node:fs/promises'
import {extname, join, resolve} from 'node:path'
import {fileURLToPath} from 'node:url'
import {buildPlanning} from './plans.mjs'
import {buildBugSrcCatalog} from './bug-src.mjs'
import {bugTasks as fetchBugTasks, issues, pulls} from './github.mjs'

const root=resolve(fileURLToPath(new URL('../dist',import.meta.url)))
const dev=process.argv.includes('--dev')
const port=Number(process.env.PORT||4173)
const cache = {data: null, at: 0, inflight: null}
const bugCache = {data: null, at: 0, inflight: null}

function cached(entry, force, load) {
  if (!force && entry.data && Date.now() - entry.at < 18_000) return entry.data
  if (entry.inflight) return entry.inflight
  entry.inflight = load().then(data => {
    entry.data = data
    entry.at = Date.now()
    return data
  }).finally(() => { entry.inflight = null })
  return entry.inflight
}

function liveBugs(force) {
  return cached(bugCache, force, async () => {
    // A rate-limited task lookup must not hide a new Git revision.
    const [{issues: bugSrc, stats: bugSrcStats}, bugTasks] = await Promise.all([
      buildBugSrcCatalog(), fetchBugTasks().catch(() => null),
    ])
    return {bugSrc, bugSrcStats, bugTasks, time: {bugs: new Date().toISOString()}}
  })
}

function live(force) {
  return cached(cache, force, async () => {
    const [{plans, splits}, lab, bugs] = await Promise.all([buildPlanning(), issues(), liveBugs(force)])
    if (bugs.bugTasks === null) throw new Error('读取 XiangShanLab Bug 任务失败')
    const up = await pulls([...lab, ...Object.values(plans), ...Object.keys(splits).map(Number)])
    const now = new Date().toISOString()
    return {plans, splits, lab, up, ...bugs, time: {lab: now, up: now, bugs: bugs.time.bugs}}
  })
}

async function sendState(res, url) {
  const bugsOnly = url.searchParams.get('scope') === 'bugs'
  const force = url.searchParams.has('refresh')
  res.setHeader('content-type', 'application/json; charset=utf-8')
  res.setHeader('cache-control', 'no-store')
  try {
    const data = await (bugsOnly ? liveBugs(force) : live(force))
    res.end(JSON.stringify(data))
  } catch (error) {
    res.statusCode = 503
    res.end(JSON.stringify({error: error.message, stale: bugsOnly ? bugCache.data : cache.data}))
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
    await sendFile(res,decodeURIComponent(url.pathname))
  }catch(error){
    res.writeHead(503,{'content-type':'application/json; charset=utf-8','cache-control':'no-store'})
    res.end(JSON.stringify({error:error.message,stale:cache.data||null}))
  }
})

if(dev){
  const {createServer:createVite}=await import('vite')
  const vite=await createVite({root:resolve(root,'..'),server:{middlewareMode:true},appType:'spa'})
  server.removeAllListeners('request')
  server.on('request',async(req,res)=>{
    const url = new URL(req.url, 'http://localhost')
    if (url.pathname === '/api/state') return sendState(res, url)
    vite.middlewares(req,res)
  })
}
server.listen(port,'0.0.0.0',()=>console.log(`ACT4 Review Board listening on 0.0.0.0:${port}`))
