<script setup>
import {computed,ref,watch} from 'vue'
import {Search,ChevronRight,X,ExternalLink,BookOpen,ClipboardList,Download,Copy,Check} from 'lucide-vue-next'
import MarkdownView from './MarkdownView.vue'

const props=defineProps({state:{type:Object,required:true}})
const bugs=computed(()=>props.state.bugs||[])
const details=computed(()=>props.state.bugDetails||{})
const tasks=computed(()=>props.state.bugTasks||[])

const specLabels={violation:'违反规范',compliant:'符合规范',implementation_defined:'实现定义',not_covered:'规范未覆盖',ambiguous:'规范存疑',unknown:'未知',missing:'未进行规范分析'}
const waveLabels={consistent:'一致',inconsistent:'不一致',missing:'未分析'}
const rerunLabels={pass:'通过',fail:'失败',missing:'未复跑'}
const modelLabels={nemu:'NEMU',spike:'Spike',selfcheck:'自检'}
const taskLabels={available:'待认领',pending:'待确认',active:'进行中',review:'待验收',changes:'待补充',ready:'待合并',completed:'已完成',invalid:'待修正',unknown:'状态未知'}
const stageIndex={available:1,pending:2,active:3,changes:3,review:4,ready:5,completed:6}
const reportLabels={run:'复现报告',wave:'波形分析',spec:'规范分析',readme:'复现说明'}
const reportOrder=['run','wave','spec','readme']
const statusOptions=['available','pending','active','review','changes','ready','completed','invalid']

const view=ref(location.hash.startsWith('#bugtask-')?'tasks':'library')
const selectedBug=ref(null),selectedTask=ref(null),activeTab=ref('overview'),copied=ref(false)
const bugQuery=ref(''),bugVersion=ref('all'),bugConfig=ref('all'),bugModel=ref('all'),bugSpec=ref('all')
const taskQuery=ref(''),taskStatus=ref('all'),taskClaim=ref('all')

const bugKey=bug=>`${bug.version}-${bug.id}`
const detailFor=bug=>details.value[bugKey(bug)]||{}
const configs=computed(()=>[...new Set(bugs.value.map(bug=>bug.config))].sort())
const versions=computed(()=>[...new Set(bugs.value.map(bug=>bug.version))].sort())
const models=computed(()=>[...new Set(bugs.value.flatMap(bug=>bug.models||[]))].sort())
const specs=computed(()=>[...new Set(bugs.value.map(bug=>bug.spec))].sort())
const filteredBugs=computed(()=>bugs.value.filter(bug=>{
  const q=bugQuery.value.trim().toLowerCase(),text=`${bug.id} ${bug.version} ${bug.title} ${bug.config} ${bug.commit} ${bug.issueUrl}`.toLowerCase()
  return(!q||text.includes(q))
    &&(bugVersion.value==='all'||bug.version===bugVersion.value)
    &&(bugConfig.value==='all'||bug.config===bugConfig.value)
    &&(bugModel.value==='all'||(bug.models||[]).includes(bugModel.value))
    &&(bugSpec.value==='all'||bug.spec===bugSpec.value)
}))
function bugForTask(task){
  if(!task.bugIssue)return null
  return bugs.value.find(bug=>bug.id===task.bugIssue)||null
}
const taskRows=computed(()=>tasks.value.map(task=>({...task,bug:bugForTask(task)})).filter(task=>{
  const q=taskQuery.value.trim().toLowerCase(),text=`${task.id} ${task.title} ${task.bugIssue||''} ${task.owners.join(' ')} ${task.baseline} ${task.goal} ${task.bug?.version||''} ${task.bug?.title||''}`.toLowerCase()
  return(!q||text.includes(q))
    &&(taskStatus.value==='all'||task.status===taskStatus.value)
    &&(taskClaim.value==='all'||(taskClaim.value==='claimed'?task.owners.length:!task.owners.length))
}))
const stats=computed(()=>({
  bugs:bugs.value.length,
  wave:bugs.value.filter(bug=>bug.wave==='consistent').length,
  spec:bugs.value.filter(bug=>(bug.reports||[]).includes('spec')).length,
  tasks:tasks.value.length,
  active:tasks.value.filter(task=>task.owners.length&&task.status!=='completed').length,
}))
const activeDetail=computed(()=>selectedBug.value?detailFor(selectedBug.value):null)
const tabs=computed(()=>{
  if(!activeDetail.value)return []
  const reports=activeDetail.value.reports||{}
  return ['overview',...reportOrder.filter(key=>Object.prototype.hasOwnProperty.call(reports,key))]
})
const formula=computed(()=>{
  const conditions=activeDetail.value?.triggerConditions||[]
  return conditions.map(term=>`(${term})`).join('\n∧ ')
})
const selectedTaskBug=computed(()=>selectedTask.value?bugForTask(selectedTask.value):null)

function date(value){
  if(!value)return '—'
  const parsed=new Date(value)
  return Number.isNaN(parsed.getTime())?String(value).slice(0,10):new Intl.DateTimeFormat('zh-CN',{year:'numeric',month:'2-digit',day:'2-digit'}).format(parsed)
}
function shortSha(sha){return sha?sha.slice(0,8):'—'}
function commitUrl(bug){return bug.commit?`https://github.com/OpenXiangShan/XiangShan/commit/${encodeURIComponent(bug.commit)}`:''}
function openBug(bug){
  if(!bug)return
  selectedTask.value=null;selectedBug.value=bug;activeTab.value='overview';copied.value=false
  history.replaceState(null,'',`#bug-${bug.version}-${bug.id}`)
}
function openTask(task){
  if(!task)return
  selectedBug.value=null;selectedTask.value=task
  history.replaceState(null,'',`#bugtask-${task.id}`)
}
function close(){
  selectedBug.value=null;selectedTask.value=null
  history.replaceState(null,'',location.pathname+location.search)
}
function switchView(next){
  view.value=next;selectedBug.value=null;selectedTask.value=null
  if(location.hash.startsWith('#bug'))history.replaceState(null,'',location.pathname+location.search)
}
function openBugFromTask(bug){if(!bug)return;view.value='library';openBug(bug)}
async function copyFormula(){
  const text=formula.value
  if(!text)return
  try{
    if(navigator.clipboard?.writeText)await navigator.clipboard.writeText(text)
    else{
      const area=document.createElement('textarea')
      area.value=text;area.style.position='fixed';area.style.opacity='0'
      document.body.appendChild(area);area.select()
      const ok=document.execCommand('copy');area.remove()
      if(!ok)throw Error('copy failed')
    }
    copied.value=true;setTimeout(()=>{copied.value=false},1600)
  }catch{copied.value=false}
}
function csvCell(value){
  let text=String(value??'')
  if(/^[=+\-@\t\r]/.test(text))text=`'${text}`
  return `"${text.replaceAll('"','""')}"`
}
function exportCsv(){
  const rows=[['版本','Issue','Bug 标题','RTL 配置','RTL Commit','验证方式','规范判定','波形一致性','独立复跑','交付日期','GitHub Issue']]
  for(const bug of filteredBugs.value){
    rows.push([bug.version,bug.id,bug.title,bug.config,bug.commit,(bug.models||[]).map(model=>modelLabels[model]||model).join(' / '),specLabels[bug.spec]||bug.spec,waveLabels[bug.wave]||bug.wave,rerunLabels[bug.rerun]||bug.rerun,bug.date,bug.issueUrl])
  }
  const csv='﻿'+rows.map(row=>row.map(csvCell).join(',')).join('\r\n')
  const url=URL.createObjectURL(new Blob([csv],{type:'text/csv;charset=utf-8'}))
  const link=document.createElement('a');link.href=url;link.download='xiangshan-bugs.csv';link.click();URL.revokeObjectURL(url)
}

let pendingBug=null,pendingTask=0
const bugMatch=location.hash.match(/^#bug-([A-Za-z0-9._-]+)-(\d+)$/)
if(bugMatch)pendingBug={version:bugMatch[1],id:Number(bugMatch[2])}
const taskMatch=location.hash.match(/^#bugtask-(\d+)$/)
if(taskMatch)pendingTask=Number(taskMatch[1])
function tryOpenHash(){
  if(pendingBug){
    const bug=bugs.value.find(item=>item.version===pendingBug.version&&item.id===pendingBug.id)
    if(bug){pendingBug=null;openBug(bug)}
  }
  if(pendingTask){
    const task=tasks.value.find(item=>item.id===pendingTask)
    if(task){pendingTask=0;openTask(task)}
  }
}
watch([bugs,tasks],tryOpenHash,{immediate:true})
</script>

<template>
  <div class="task-heading"><div><span class="eyebrow">当前任务</span><h2>Bug 分析</h2><p>查看已交付的 XiangShan Bug 复现记录，并跟踪 XiangShanLab 中的 Bug 分析任务。</p></div></div>
  <section class="metrics bug-metrics"><article><b>{{stats.bugs}}</b><span>已复现 Bug</span></article><article><b>{{stats.wave}}</b><span>波形一致</span></article><article><b>{{stats.spec}}</b><span>规范分析报告</span></article><article><b>{{stats.tasks}}</b><span>Bug 任务</span></article><article><b>{{stats.active}}</b><span>已认领进行中</span></article></section>
  <nav class="view-tabs" aria-label="Bug 看板视图"><button :class="{active:view==='library'}" @click="switchView('library')"><BookOpen/>Bug 库 <span>{{stats.bugs}}</span></button><button :class="{active:view==='tasks'}" @click="switchView('tasks')"><ClipboardList/>任务进度 <span>{{stats.tasks}}</span></button></nav>

  <template v-if="view==='library'">
    <section class="toolbar"><label class="search"><Search/><input v-model="bugQuery" placeholder="搜索 Issue、标题、配置或 Commit"></label><select v-model="bugVersion"><option value="all">全部版本</option><option v-for="version in versions" :key="version" :value="version">{{version}}</option></select><select v-model="bugConfig"><option value="all">全部 RTL 配置</option><option v-for="config in configs" :key="config" :value="config">{{config}}</option></select><select v-model="bugModel"><option value="all">全部验证方式</option><option v-for="model in models" :key="model" :value="model">{{modelLabels[model]||model}}</option></select><select v-model="bugSpec"><option value="all">全部规范判定</option><option v-for="spec in specs" :key="spec" :value="spec">{{specLabels[spec]||spec}}</option></select><button :disabled="!filteredBugs.length" @click="exportCsv"><Download/>导出 CSV</button><span class="count">{{filteredBugs.length}} 项</span></section>
    <section class="table-wrap bug-table"><table><thead><tr><th>Issue</th><th>Bug 标题</th><th>验证方式</th><th>规范判定</th><th>波形 / 复跑</th><th>交付日期</th><th></th></tr></thead><tbody><tr v-for="bug in filteredBugs" :key="bugKey(bug)" @click="openBug(bug)"><td><a :href="bug.issueUrl" target="_blank" @click.stop>#{{bug.id}}</a><small><span class="tag">{{bug.version}}</span></small></td><td><strong>{{bug.title}}</strong><small>{{bug.config}} · {{shortSha(bug.commit)}} · {{bug.programs}} 个程序</small></td><td><div class="task-tags"><span v-for="model in bug.models" :key="model" class="tag">{{modelLabels[model]||model}}</span></div></td><td><span :class="['tag','spec-'+bug.spec]">{{specLabels[bug.spec]||bug.spec}}</span></td><td><div class="task-tags"><span :class="['tag','wave-'+bug.wave]">波形{{waveLabels[bug.wave]||bug.wave}}</span><span :class="['tag','rerun-'+bug.rerun]">复跑{{rerunLabels[bug.rerun]||bug.rerun}}</span></div></td><td>{{date(bug.date)}}</td><td><ChevronRight/></td></tr><tr v-if="!filteredBugs.length"><td colspan="7" class="empty">没有符合条件的 Bug 记录</td></tr></tbody></table></section>
  </template>

  <template v-else>
    <section class="toolbar"><label class="search"><Search/><input v-model="taskQuery" placeholder="搜索任务、香山 Issue 或负责人"></label><select v-model="taskClaim"><option value="all">全部认领情况</option><option value="claimed">已认领</option><option value="unclaimed">待认领</option></select><select v-model="taskStatus"><option value="all">全部流程环节</option><option v-for="status in statusOptions" :key="status" :value="status">{{taskLabels[status]}}</option></select><span class="count">{{taskRows.length}} 项</span></section>
    <section class="table-wrap bug-task-table"><table><thead><tr><th>XiangShanLab 任务</th><th>香山 Issue</th><th>对应 Bug 库</th><th>负责人</th><th>当前环节</th><th>更新</th><th></th></tr></thead><tbody><tr v-for="task in taskRows" :key="task.id" @click="openTask(task)"><td><a :href="`https://github.com/OpenXiangShan/XiangShanLab/issues/${task.id}`" target="_blank" @click.stop>#{{task.id}}</a><strong>{{task.title}}</strong><small>{{task.difficulty||'未标注'}}难度 · {{task.points||'—'}} 分</small></td><td><template v-if="task.bugIssue"><a :href="task.bugUrl" target="_blank" @click.stop>#{{task.bugIssue}}</a><small>{{task.baseline||'未填写复现基线'}}</small></template><span v-else class="muted">—</span></td><td><template v-if="task.bug"><span class="tag">{{task.bug.version}}</span><strong>{{task.bug.title}}</strong><small>{{task.bug.config}}</small></template><span v-else class="tag task-invalid">未收录</span></td><td><div v-if="task.owners.length" class="owners"><span v-for="owner in task.owners" :key="owner">@{{owner}}</span></div><span v-else class="muted">暂无负责人</span></td><td><div class="stage-cell"><span :class="['tag','task-'+task.status]">{{taskLabels[task.status]||task.status}}</span><div v-if="stageIndex[task.status]" class="stage-track"><i v-for="n in 6" :key="n" :class="{done:n<=stageIndex[task.status]}"></i></div><small v-if="stageIndex[task.status]">{{stageIndex[task.status]}} / 6</small></div></td><td>{{date(task.updated)}}</td><td><ChevronRight/></td></tr><tr v-if="!taskRows.length"><td colspan="7" class="empty">没有符合条件的 Bug 任务</td></tr></tbody></table></section><p class="flow-note">流程：待认领 → 待确认 → 进行中 → 待验收 → 待合并 → 已完成；任务按 Bug 参与指南提交 01、02、03 三份材料。</p>
  </template>

  <div v-if="selectedBug" class="overlay" @click.self="close"><aside><div class="drawer-head"><div><span class="eyebrow">XiangShan Bug #{{selectedBug.id}} · {{selectedBug.version}}</span><h2>{{selectedBug.title}}</h2></div><button class="icon" @click="close"><X/></button></div><div class="facts"><span><b>{{selectedBug.version}}</b>复现版本</span><span><b>{{selectedBug.config}}</b>RTL 配置</span><span><b><a v-if="selectedBug.commit" :href="commitUrl(selectedBug)" target="_blank" class="fact-link">{{shortSha(selectedBug.commit)}} <ExternalLink/></a><template v-else>—</template></b>RTL Commit</span></div>
    <div class="bug-meta"><div><span>交付日期</span><b>{{date(selectedBug.date)}}</b></div><div><span>验证方式</span><b class="task-tags"><span v-for="model in selectedBug.models" :key="model" class="tag">{{modelLabels[model]||model}}</span></b></div><div><span>波形一致性</span><b><span :class="['tag','wave-'+selectedBug.wave]">{{waveLabels[selectedBug.wave]||selectedBug.wave}}</span></b></div><div><span>规范判定</span><b><span :class="['tag','spec-'+selectedBug.spec]">{{specLabels[selectedBug.spec]||selectedBug.spec}}</span></b></div><div><span>独立复跑</span><b><span :class="['tag','rerun-'+selectedBug.rerun]">{{rerunLabels[selectedBug.rerun]||selectedBug.rerun}}</span></b></div><div><span>测试程序</span><b>{{selectedBug.programs}}</b></div></div>
    <nav class="view-tabs bug-tabs" aria-label="Bug 详情视图"><button v-for="tab in tabs" :key="tab" :class="{active:activeTab===tab}" @click="activeTab=tab">{{tab==='overview'?'复现概览':reportLabels[tab]}}</button></nav>
    <template v-if="activeTab==='overview'">
      <section><div class="section-title"><h3>核心问题</h3></div><p class="bug-reason">{{activeDetail?.reason||'复现报告未提供核心问题摘要，请查看复现报告。'}}</p></section>
      <section><div class="section-title"><h3>触发条件合取式</h3><button v-if="formula" class="small-btn" @click="copyFormula"><Check v-if="copied"/><Copy v-else/>{{copied?'已复制':'复制合取式'}}</button></div><pre v-if="formula" class="formula">{{formula}}</pre><p v-else class="muted panel">该 Bug 的 case/issue.json 未记录触发条件。</p></section>
      <section><div class="section-title"><h3>运行记录</h3><span>{{activeDetail?.runs?.length||0}} 次</span></div><div v-if="activeDetail?.runs?.length" class="run-list"><div v-for="(run,index) in activeDetail.runs" :key="index" class="run-row"><code>{{run.program||'—'}}</code><span class="tag">{{modelLabels[run.model]||run.model}}</span><span class="tag">{{run.outcome}}</span><small v-if="run.cycles!=null">{{Number(run.cycles).toLocaleString('zh-CN')}} cycles</small></div></div><p v-else class="muted panel">暂无运行记录。</p></section>
      <section v-if="activeDetail?.quickstart"><div class="section-title"><h3>快速复跑</h3></div><MarkdownView :source="activeDetail.quickstart"/></section>
    </template>
    <section v-else class="bug-report"><MarkdownView :source="activeDetail?.reports?.[activeTab]||''"/></section>
    <footer><a :href="selectedBug.issueUrl" target="_blank">打开香山 Issue <ExternalLink/></a></footer>
  </aside></div>

  <div v-if="selectedTask" class="overlay" @click.self="close"><aside><div class="drawer-head"><div><span class="eyebrow">XiangShanLab #{{selectedTask.id}}</span><h2>{{selectedTask.title}}</h2></div><button class="icon" @click="close"><X/></button></div><div class="facts"><span><b><span :class="['tag','task-'+selectedTask.status]">{{taskLabels[selectedTask.status]||selectedTask.status}}</span></b>当前环节</span><span><b><a v-if="selectedTask.bugIssue" :href="selectedTask.bugUrl" target="_blank" class="fact-link">#{{selectedTask.bugIssue}} <ExternalLink/></a><template v-else>—</template></b>香山 Issue</span><span><b>{{selectedTask.owners.length?selectedTask.owners.map(owner=>'@'+owner).join(' '):'暂无负责人'}}</b>负责人</span></div>
    <div class="bug-meta"><div><span>任务难度</span><b>{{selectedTask.difficulty||'未标注'}}</b></div><div><span>质押积分</span><b>{{selectedTask.points||'—'}}</b></div><div><span>复现基线</span><b>{{selectedTask.baseline||'未填写'}}</b></div><div><span>复现配置</span><b>{{selectedTask.config||'未填写'}}</b></div></div>
    <section><div class="section-title"><h3>任务背景与目标</h3></div><MarkdownView v-if="selectedTask.goal" :source="selectedTask.goal"/><p v-else class="muted panel">任务单未填写背景说明。</p></section>
    <section><div class="section-title"><h3>交付清单</h3></div><MarkdownView v-if="selectedTask.deliverables" :source="selectedTask.deliverables"/><p v-else class="muted panel">任务单未填写交付清单，按 Bug 参与指南提交 01、02、03 三份材料。</p></section>
    <section v-if="selectedTask.notes"><div class="section-title"><h3>补充信息</h3></div><MarkdownView :source="selectedTask.notes"/></section>
    <section><div class="section-title"><h3>对应 Bug 库记录</h3></div><div v-if="selectedTaskBug" class="published"><a :href="`#bug-${selectedTaskBug.version}-${selectedTaskBug.id}`" @click.prevent="openBugFromTask(selectedTaskBug)"><span class="tag">{{selectedTaskBug.version}}</span><strong>#{{selectedTaskBug.id}} {{selectedTaskBug.title}}</strong><small>{{selectedTaskBug.config}} · {{shortSha(selectedTaskBug.commit)}} · {{specLabels[selectedTaskBug.spec]||selectedTaskBug.spec}}</small></a></div><p v-else class="muted panel">Bug 库中暂无 #{{selectedTask.bugIssue||'—'}} 的复现记录。</p></section>
    <footer><a :href="`https://github.com/OpenXiangShan/XiangShanLab/issues/${selectedTask.id}`" target="_blank">打开任务单 <ExternalLink/></a></footer>
  </aside></div>
</template>
