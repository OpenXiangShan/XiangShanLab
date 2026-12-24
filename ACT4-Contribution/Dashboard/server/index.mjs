import {createServer} from 'node:http'
import {readFile, stat} from 'node:fs/promises'
import {extname, join, resolve} from 'node:path'
import {fileURLToPath} from 'node:url'
import {buildPlanning} from './plans.mjs'
import {buildBugCatalog} from './bugs.mjs'
import {bugTasks as fetchBugTasks, issues, pulls} from './github.mjs'

const root=resolve(fileURLToPath(new URL('../dist',import.meta.url)))
const dev=process.argv.includes('--dev')
const port=Number(process.env.PORT||4173)
let cache={data:null,at:0,inflight:null}

async function live(force=false) {
  if(!force&&cache.data&&Date.now()-cache.at<18_000)return cache.data
  if(cache.inflight)return cache.inflight
  cache.inflight=(async()=>{
    const [{plans,splits},lab,bugTaskList,{issues:bugs,details:bugDetails}]=await Promise.all([buildPlanning(),issues(),fetchBugTasks(),buildBugCatalog()])
    const up=await pulls([...lab,...Object.values(plans),...Object.keys(splits).map(Number)])
    const now=new Date().toISOString()
    cache.data={plans,splits,lab,up,bugs,bugDetails,bugTasks:bugTaskList,time:{lab:now,up:now,bugs:now}}
    cache.at=Date.now()
    return cache.data
  })().finally(()=>{cache.inflight=null})
  return cache.inflight
}

const types={'.html':'text/html; charset=utf-8','.js':'text/javascript; charset=utf-8','.css':'text/css; charset=utf-8','.json':'application/json'}
async function sendFile(res,pathname){
  let path=join(root,pathname==='/'?'index.html':pathname)
  try{if((await stat(path)).isDirectory())path=join(path,'index.html')}catch{path=join(root,'index.html')}
  const body=await readFile(path)
  res.writeHead(200,{'content-type':types[extname(path)]||'application/octet-stream','cache-control':'no-store'})
  res.end(body)
}

const server=createServer(async(req,res)=>{
  try{
    const url=new URL(req.url,`http://${req.headers.host}`)
    if(url.pathname==='/api/state'){
      const data=await live(url.searchParams.has('refresh'))
      res.writeHead(200,{'content-type':'application/json; charset=utf-8','cache-control':'no-store'})
      return res.end(JSON.stringify(data))
    }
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
    if(req.url.startsWith('/api/state')){
      try{const data=await live(req.url.includes('refresh'));res.setHeader('content-type','application/json');return res.end(JSON.stringify(data))}
      catch(error){res.statusCode=503;return res.end(JSON.stringify({error:error.message,stale:cache.data}))}
    }
    vite.middlewares(req,res)
  })
}
server.listen(port,'0.0.0.0',()=>console.log(`ACT4 Review Board listening on 0.0.0.0:${port}`))
