import {execFile} from 'node:child_process'
import {readFile} from 'node:fs/promises'
import {promisify} from 'node:util'

const run=promisify(execFile)
const upstream='riscv/riscv-arch-test'
const baselineUrl=new URL('../data/todos.json',import.meta.url)
const ghEnv={...process.env,GH_PROMPT_DISABLED:'1',GH_NO_UPDATE_NOTIFIER:'1',GH_HOST:'github.com'}

if(!ghEnv.HTTPS_PROXY&&!ghEnv.https_proxy){
  try{ghEnv.HTTPS_PROXY=(await run('git',['config','--get','http.https://github.com.proxy'])).stdout.trim()}catch{/* optional */}
}

async function gh(path,args=[]){
  const {stdout}=await run('gh',['api',path,...args],{env:ghEnv,maxBuffer:64*1024*1024,timeout:45_000})
  return JSON.parse(stdout)
}

async function ghPages(path){
  const pages=await gh(path,['--paginate','--slurp'])
  return pages.flat()
}

function markdownCells(line){
  const value=line.trim().replace(/^\|/,'').replace(/\|$/,'')
  const cells=[]
  let cell='',escaped=false
  for(const char of value){
    if(escaped){cell+=char;escaped=false;continue}
    if(char==='\\'){cell+=char;escaped=true;continue}
    if(char==='|'){cells.push(cell.trim());cell='';continue}
    cell+=char
  }
  cells.push(cell.trim())
  return cells
}

function plain(value){
  return value
    .replace(/<!--.*?-->/g,'')
    .replace(/\[([^\]]+)\]\([^\)]+\)/g,'$1')
    .replace(/[`*_~]/g,'')
    .replace(/<[^>]+>/g,'')
    .replace(/\\\|/g,'|')
    .replace(/\s+/g,' ')
    .trim()
}

function importanceOf(cells){
  const labels=['Blocking','Should fix','Minor','Doubtful']
  return labels.find(label=>cells.some(cell=>plain(cell).toLowerCase()===label.toLowerCase()))||'Unspecified'
}

function communityDisposition(status){
  const value=status.toLowerCase()
  if(/claim|assign|owner/.test(value))return 'claimed'
  if(/wait|block|depend|after /.test(value))return 'waiting'
  if(/pr #\d+|add to #\d+/.test(value))return 'related-pr'
  return 'verify'
}

export function parseCommunityTodos(parts){
  const rows=new Map()
  for(const part of parts){
    for(const line of String(part.body||'').split('\n')){
      if(!/^\s*\|/.test(line))continue
      const cells=markdownCells(line)
      const id=plain(cells[0]||'')
      const status=plain(cells.at(-1)||'')
      if(!/^[A-Za-z][A-Za-z0-9_*.-]*\d+$/.test(id)||!(/\btodo\b/i.test(status)))continue
      const importance=importanceOf(cells.slice(1,-1))
      const candidates=cells.slice(1,-1).filter(cell=>plain(cell).toLowerCase()!==importance.toLowerCase())
      const finding=plain(candidates.sort((a,b)=>plain(b).length-plain(a).length)[0]||'')
      const suite=id.replace(/-?\d+$/,'').replace(/\*+/g,'')||'Cross-suite'
      rows.set(id,{id,suite,importance,finding,status,disposition:communityDisposition(status),url:part.url})
    }
  }
  return [...rows.values()].sort((a,b)=>a.suite.localeCompare(b.suite,'en')||a.id.localeCompare(b.id,'en',{numeric:true}))
}

function workflowOf(labels){
  return labels.find(label=>label.startsWith('status: '))?.slice(8)||'unclassified'
}

function issueDisposition(status,assignees){
  if(assignees.length)return 'claimed'
  if(status==='ready-to-work')return 'ready'
  if(['in-progress','fix-in-pr'].includes(status))return 'in-progress'
  if(['blocked','deferred','needs-decision'].includes(status))return 'waiting'
  return 'triage'
}

export function normalizeOpenIssues(issues){
  return issues.filter(issue=>!issue.pull_request).map(issue=>{
    const labels=(issue.labels||[]).map(label=>label.name)
    const assignees=(issue.assignees||[]).map(user=>user.login)
    const status=workflowOf(labels)
    return{id:issue.number,title:issue.title,url:issue.html_url,labels,assignees,status,
      disposition:issueDisposition(status,assignees),updated:issue.updated_at}
  }).sort((a,b)=>b.id-a.id)
}

function includeCodePath(path){
  if(/^(tests|docs)\//.test(path))return false
  if(/(^|\/)(node_modules|vendor|third_party|dist|build)(\/|$)/.test(path))return false
  return !/\.(md|rst|adoc|html?|svg|json|toml|lock)$/i.test(path)
}

export function scanCodeMarkers(path,content,revision){
  if(!includeCodePath(path))return[]
  const rows=[]
  content.split(/\r?\n/).forEach((line,index)=>{
    const markers=[...line.matchAll(/\b(TODO|FIXME|TBD)\b/gi)]
    if(!markers.length)return
    const marker=markers[0][1].toUpperCase()
    const lineNumber=index+1
    rows.push({id:`${path}:${lineNumber}`,marker,path,line:lineNumber,
      text:line.trim().slice(0,600),area:path.split('/')[0]||'root',
      url:`https://github.com/${upstream}/blob/${revision}/${path}#L${lineNumber}`})
  })
  return rows
}

async function searchPaths(term){
  const pages=await gh('search/code',['-X','GET','-f',`q=${term} repo:${upstream}`,'-f','per_page=100','--paginate','--slurp'])
  return pages.flatMap(page=>page.items||[]).map(item=>item.path)
}

async function mapLimit(values,limit,mapper){
  const result=new Array(values.length)
  let next=0
  async function worker(){
    while(next<values.length){
      const index=next++
      result[index]=await mapper(values[index],index)
    }
  }
  await Promise.all(Array.from({length:Math.min(limit,values.length)},worker))
  return result
}

async function codeMarkers(revision){
  const paths=[...new Set((await Promise.all(['TODO','FIXME','TBD'].map(searchPaths))).flat())]
    .filter(includeCodePath).sort()
  const records=await mapLimit(paths,8,async path=>{
    const encoded=path.split('/').map(encodeURIComponent).join('/')
    const file=await gh(`repos/${upstream}/contents/${encoded}?ref=${revision}`)
    const content=Buffer.from(file.content||'','base64').toString('utf8')
    return scanCodeMarkers(path,content,revision)
  })
  return records.flat().sort((a,b)=>a.path.localeCompare(b.path)||a.line-b.line)
}

export async function fetchTodoCatalog(){
  const [commit,issues,comments]=await Promise.all([
    gh(`repos/${upstream}/commits/act4`),
    ghPages(`repos/${upstream}/issues?state=open&per_page=100&sort=created`),
    ghPages(`repos/${upstream}/issues/3040/comments?per_page=100`),
  ])
  const workListIssue=issues.find(issue=>issue.number===3040)
  if(!workListIssue)throw Error('ACT4 community work list #3040 is unavailable')
  const community=parseCommunityTodos([
    {body:workListIssue.body,url:workListIssue.html_url},
    ...comments.map(comment=>({body:comment.body,url:comment.html_url})),
  ])
  const code=await codeMarkers(commit.sha)
  const openIssues=normalizeOpenIssues(issues)
  const checkedAt=new Date().toISOString()
  return{
    meta:{repository:upstream,branch:'act4',revision:commit.sha,revisionDate:commit.commit.committer.date,
      checkedAt,live:true,workList:workListIssue.html_url,
      policy:'Issue #3040 is a maintainer work list. Validate findings and coordinate before proposing changes.'},
    community,openIssues,code,
  }
}

export async function loadTodoBaseline(){
  return JSON.parse(await readFile(baselineUrl,'utf8'))
}

export async function buildTodoCatalog({fallback=true}={}){
  try{return await fetchTodoCatalog()}
  catch(error){
    if(!fallback)throw error
    const value=await loadTodoBaseline()
    value.meta={...value.meta,live:false,error:error.message}
    console.warn(`Using committed TODO baseline: ${error.message}`)
    return value
  }
}
