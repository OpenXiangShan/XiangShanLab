<script setup>
import {computed,onBeforeUnmount,onMounted,ref} from 'vue'
import {Search,RefreshCw,ExternalLink,ChevronRight,X,CircleAlert,GitPullRequest,ClipboardList,Split} from 'lucide-vue-next'
import fallback from './snapshot.json'

const staticMode=import.meta.env.VITE_STATIC_DATA==='true'
const state=ref(fallback),view=ref('upstream'),selected=ref(null),query=ref(''),prState=ref('all'),planState=ref('all'),taskState=ref('all'),claimState=ref('all')
const loading=ref(false),online=ref(true),error=ref(''),updated=ref(new Date(fallback.time?.lab||Date.now()))
let timer
const taskLabels={available:'待认领',pending:'待确认',active:'进行中',review:'待验收',changes:'待补充',ready:'待合并',completed:'已完成',invalid:'待修正',unknown:'状态未知'}
const prLabels={'needs-review':'待评审',approved:'已批准',blocked:'受阻',deferred:'暂缓',draft:'草稿',open:'开放',closed:'已关闭',merged:'已合并'}
const stageIndex={available:1,pending:2,active:3,changes:3,review:4,ready:5,completed:6}
const plans=computed(()=>state.value.plans||{})
const splits=computed(()=>state.value.splits||{})
const byPr=computed(()=>Object.groupBy(state.value.lab||[],item=>item.pr))
const allRows=computed(()=>(state.value.up||[]).map(pr=>({...pr,plan:plans.value[pr.n],split:splits.value[pr.n],tasks:byPr.value[pr.n]||[]})))
const planLabel=row=>row.plan?(row.plan.mode==='whole'?'当前整单计划':`当前 ${row.plan.tasks.length} 个子任务`):row.split?`${row.split.tasks.length} 个既有拆分项`:'待规划'
const planningSha=row=>row.plan?.reviewedSha||row.split?.sha||''
const hasSplitPlanning=row=>row.plan?row.plan.mode==='split':Boolean(row.split)
const stale=row=>Boolean(hasSplitPlanning(row)&&planningSha(row)&&!row.sha.startsWith(planningSha(row)))
const matchIssue=(pr,subtask)=>(byPr.value[pr]||[]).find(issue=>issue.sub===subtask)
const planningState=row=>stale(row)?'stale':row.plan?(row.plan.tasks.every(item=>matchIssue(row.n,item.subtask))?'published':row.plan.tasks.some(item=>matchIssue(row.n,item.subtask))?'partial':'planned'):row.split?'split':'unplanned'
const planLabels={unplanned:'待规划',split:'已有拆分',planned:'发布规划待发布',partial:'部分发布',published:'全部发布',stale:'版本已变化'}
const upstreamRows=computed(()=>allRows.value.filter(row=>{
  const q=query.value.trim().toLowerCase(),text=`${row.n} ${row.title} ${row.author}`.toLowerCase()
  return(!q||text.includes(q))&&(prState.value==='all'||row.status===prState.value)&&(planState.value==='all'||planningState(row)===planState.value)
}))
const planningRows=computed(()=>allRows.value.filter(row=>{
  const q=query.value.trim().toLowerCase(),text=`${row.n} ${row.title} ${row.plan?.title||''} ${row.split?.title||''} ${(row.plan?.tasks||[]).map(x=>x.title).join(' ')} ${(row.split?.tasks||[]).map(x=>x.name).join(' ')}`.toLowerCase()
  return(!q||text.includes(q))&&(planState.value==='all'||planningState(row)===planState.value)
}))
const taskRows=computed(()=>(state.value.lab||[]).map(task=>{
  const prRow=allRows.value.find(row=>row.n===task.pr)
  const planTask=prRow?.plan?.tasks?.find(item=>item.subtask===task.sub)
  return{...task,prRow,planTask,stage:stageIndex[task.status]||0}
}).filter(task=>{
  const q=query.value.trim().toLowerCase(),text=`${task.id} ${task.pr} ${task.title} ${task.owners.join(' ')} ${task.planTask?.title||''}`.toLowerCase()
  return(!q||text.includes(q))&&(taskState.value==='all'||task.status===taskState.value)&&(claimState.value==='all'||(claimState.value==='claimed'?task.owners.length:!task.owners.length))
}))
const stats=computed(()=>({prs:(state.value.up||[]).length,unplanned:allRows.value.filter(row=>!row.plan&&!row.split).length,splitPrs:Object.keys(splits.value).length,splitTasks:Object.values(splits.value).reduce((n,p)=>n+p.tasks.length,0),plans:Object.keys(plans.value).length,issues:(state.value.lab||[]).length,active:(state.value.lab||[]).filter(x=>x.owners.length&&x.status!=='completed').length}))
function date(value){return new Intl.DateTimeFormat('zh-CN',{month:'2-digit',day:'2-digit',hour:'2-digit',minute:'2-digit'}).format(new Date(value))}
function open(row){if(!row)return;selected.value=row;history.replaceState(null,'',`#pr-${row.n}`)}
function close(){selected.value=null;history.replaceState(null,'',location.pathname+location.search)}
function switchView(next){view.value=next;query.value='';planState.value='all';taskState.value='all'}
async function refresh(force=false){
  loading.value=true
  try{
    const endpoint=staticMode?`./state.json?v=${Date.now()}`:'/api/state'+(force?'?refresh=1':'')
    const res=await fetch(endpoint,{cache:'no-store'}),value=await res.json()
    if(!res.ok)throw new Error(value.error||'同步失败')
    state.value=value;updated.value=new Date(value.time.lab);online.value=true;error.value=''
  }catch(e){online.value=false;error.value=e.message}
  finally{loading.value=false}
}
onMounted(async()=>{await refresh();const id=Number(location.hash.match(/pr-(\d+)/)?.[1]);if(id)open(allRows.value.find(row=>row.n===id));timer=setInterval(()=>refresh(),staticMode?300_000:20_000)})
onBeforeUnmount(()=>clearInterval(timer))
</script>

<template>
  <header><div><span class="eyebrow">XiangShanLab · ACT4</span><h1>ACT4 任务平台</h1><p>社区贡献任务的规划与执行状态</p></div><div class="sync"><span :class="['dot',online?'ok':'bad']"></span>{{online?(staticMode?'每 30 分钟更新':'实时同步'):'离线快照'}} · {{date(updated)}}<span class="sync-help"><button aria-describedby="sync-tip" @click="refresh(true)" :disabled="loading"><RefreshCw :class="{spin:loading}"/>刷新</button><span id="sync-tip" role="tooltip">{{staticMode?'读取 Actions 最近生成的快照。上游 PR 和 XiangShanLab 任务每 30 分钟更新一次。':'立即通过服务端 gh api 更新上游 PR 和 XiangShanLab 任务。'}}只读，不会修改 GitHub。</span></span></div></header>
  <div class="app-shell">
    <nav class="task-nav" aria-label="ACT4 任务类型"><span>任务类型</span><button class="active"><GitPullRequest/><span><strong>PR Review</strong><small>上游评审任务</small></span><b>{{stats.issues}}</b></button></nav>
  <main>
    <div class="task-heading"><div><span class="eyebrow">当前任务</span><h2>PR Review</h2><p>跟踪上游 PR，维护人工拆分规划，并查看 XiangShanLab 中的实际执行状态。</p></div></div>
    <section class="metrics"><article><b>{{stats.prs}}</b><span>上游 PR</span></article><article><b>{{stats.unplanned}}</b><span>待人工拆分</span></article><article><b>{{stats.splitPrs}}</b><span>已有拆分 PR</span></article><article><b>{{stats.splitTasks}}</b><span>既有拆分项</span></article><article><b>{{stats.plans}}</b><span>当前发布规划</span></article><article><b>{{stats.issues}}</b><span>已发布 Issue</span></article><article><b>{{stats.active}}</b><span>已认领进行中</span></article></section>
    <div v-if="error" class="notice"><CircleAlert/>数据刷新失败：{{error}}。当前保留最近快照。</div>
    <nav class="view-tabs" aria-label="看板视图"><button :class="{active:view==='upstream'}" @click="switchView('upstream')"><GitPullRequest/>上游 PR</button><button :class="{active:view==='planning'}" @click="switchView('planning')"><Split/>拆分规划 <span>{{stats.splitPrs}}</span></button><button :class="{active:view==='tasks'}" @click="switchView('tasks')"><ClipboardList/>任务进度 <span>{{stats.issues}}</span></button></nav>

    <template v-if="view==='upstream'">
      <section class="toolbar"><label class="search"><Search/><input v-model="query" placeholder="搜索 PR 编号、标题或作者"></label><select v-model="prState"><option value="all">全部上游状态</option><option value="needs-review">待评审</option><option value="approved">已批准</option><option value="draft">草稿</option><option value="blocked">受阻</option><option value="closed">已关闭</option></select><select v-model="planState"><option value="all">全部规划状态</option><option value="unplanned">待拆分</option><option value="split">已有拆分</option><option value="planned">发布规划待发布</option><option value="partial">部分发布</option><option value="published">全部发布</option><option value="stale">版本已变化</option></select><span class="count">{{upstreamRows.length}} 项</span></section>
      <section class="table-wrap"><table><thead><tr><th>PR</th><th>上游改动</th><th>上游状态</th><th>规划状态</th><th>实际任务</th><th>更新</th><th></th></tr></thead><tbody><tr v-for="row in upstreamRows" :key="row.n" @click="open(row)"><td><a :href="`https://github.com/riscv/riscv-arch-test/pull/${row.n}`" target="_blank" @click.stop>#{{row.n}}</a></td><td><strong>{{row.title}}</strong><small>{{row.author}} · {{row.sha.slice(0,8)}}</small></td><td><span :class="['tag','pr-'+row.status]">{{prLabels[row.status]||row.status}}</span></td><td><span :class="['tag','plan-'+planningState(row)]">{{planLabels[planningState(row)]}}</span><small>{{planLabel(row)}}</small></td><td>{{row.tasks.length}} 个 Issue</td><td>{{date(row.updated)}}</td><td><ChevronRight/></td></tr><tr v-if="!upstreamRows.length"><td colspan="7" class="empty">没有符合条件的 PR</td></tr></tbody></table></section>
    </template>

    <template v-else-if="view==='planning'">
      <section class="toolbar"><label class="search"><Search/><input v-model="query" placeholder="搜索 PR 或拆分项"></label><select v-model="planState"><option value="all">全部规划状态</option><option value="unplanned">待拆分</option><option value="split">已有拆分</option><option value="planned">发布规划待发布</option><option value="partial">部分发布</option><option value="published">全部发布</option><option value="stale">版本已变化</option></select><span class="count">{{planningRows.length}} 项</span></section>
      <section class="table-wrap planning-table"><table><thead><tr><th>PR</th><th>拆分规划</th><th>拆分项</th><th>发布情况</th><th>规划版本</th><th></th></tr></thead><tbody><tr v-for="row in planningRows" :key="row.n" @click="open(row)"><td><a :href="`https://github.com/riscv/riscv-arch-test/pull/${row.n}`" target="_blank" @click.stop>#{{row.n}}</a><small>{{row.split?.topic||'待拆分'}}</small></td><td><span :class="['tag','plan-'+planningState(row)]">{{planLabels[planningState(row)]}}</span><strong>{{row.plan?.title||row.split?.title||'尚未建立拆分规划'}}</strong><small>{{planLabel(row)}}</small></td><td><div v-if="row.plan" class="plan-task-list"><span v-for="item in row.plan.tasks" :key="item.subtask??'whole'"><code>{{item.subtask==null?'整单':item.subtask}}</code>{{item.title}}</span></div><div v-else-if="row.split" class="plan-task-list"><span v-for="item in row.split.tasks" :key="item.id"><code>{{item.id.split('-').at(-1)}}</code>{{item.name}}</span></div><span v-else class="muted">—</span></td><td><template v-if="row.plan">{{row.tasks.length}} / {{row.plan.tasks.length}}</template><span v-else class="muted">尚未形成发布规划</span></td><td><template v-if="planningSha(row)"><code>{{planningSha(row).slice(0,8)}}</code><em v-if="stale(row)">当前 {{row.sha.slice(0,8)}}</em></template><span v-else class="muted">—</span></td><td><ChevronRight/></td></tr></tbody></table></section>
    </template>

    <template v-else>
      <section class="toolbar"><label class="search"><Search/><input v-model="query" placeholder="搜索 Issue、PR、规划项或负责人"></label><select v-model="claimState"><option value="all">全部认领情况</option><option value="claimed">已认领</option><option value="unclaimed">待认领</option></select><select v-model="taskState"><option value="all">全部流程环节</option><option value="available">待认领</option><option value="pending">待确认</option><option value="active">进行中</option><option value="review">待验收</option><option value="changes">待补充</option><option value="ready">待合并</option><option value="completed">已完成</option><option value="invalid">待修正</option></select><span class="count">{{taskRows.length}} 项</span></section>
      <section class="table-wrap task-table"><table><thead><tr><th>XiangShanLab 任务</th><th>对应 PR</th><th>对应规划项</th><th>负责人</th><th>当前环节</th><th>更新</th><th></th></tr></thead><tbody><tr v-for="task in taskRows" :key="task.id" @click="open(task.prRow)"><td><a :href="`https://github.com/OpenXiangShan/XiangShanLab/issues/${task.id}`" target="_blank" @click.stop>#{{task.id}}</a><strong>{{task.title}}</strong><small>{{task.difficulty}}难度 · {{task.points}} 分</small></td><td><a :href="`https://github.com/riscv/riscv-arch-test/pull/${task.pr}`" target="_blank" @click.stop>#{{task.pr}}</a><small>{{task.sha.slice(0,8)}}</small></td><td><template v-if="task.planTask"><code>{{task.sub==null?'整单':task.sub}}</code><strong>{{task.planTask.title}}</strong></template><span v-else class="tag task-invalid">未匹配规划</span></td><td><div v-if="task.owners.length" class="owners"><span v-for="owner in task.owners" :key="owner">@{{owner}}</span></div><span v-else class="muted">暂无负责人</span></td><td><div class="stage-cell"><span :class="['tag','task-'+task.status]">{{taskLabels[task.status]}}</span><div v-if="task.stage" class="stage-track"><i v-for="n in 6" :key="n" :class="{done:n<=task.stage}"></i></div><small v-if="task.stage">{{task.stage}} / 6</small></div></td><td>{{date(task.updated)}}</td><td><ChevronRight/></td></tr><tr v-if="!taskRows.length"><td colspan="7" class="empty">没有符合条件的任务</td></tr></tbody></table></section><p class="flow-note">流程：待认领 → 待确认 → 进行中 → 待验收 → 待合并 → 已完成；待补充和待修正表示需要处理反馈。</p>
    </template>
  </main>
  </div>

  <div v-if="selected" class="overlay" @click.self="close"><aside><div class="drawer-head"><div><span class="eyebrow">PR #{{selected.n}}</span><h2>{{selected.title}}</h2></div><button class="icon" @click="close"><X/></button></div><div class="facts"><span><b>{{prLabels[selected.status]||selected.status}}</b>上游状态</span><span><b>{{planLabels[planningState(selected)]}}</b>规划状态</span><span><b>{{selected.tasks.length}}</b>实际 Issue</span></div>
    <section><div class="section-title"><h3>拆分规划</h3><span>{{planningSha(selected)?`依据 ${planningSha(selected).slice(0,8)}`:'尚未拆分'}}</span></div><template v-if="selected.plan"><div class="subsection-title"><strong>当前发布规划</strong><span>决定实际发布为整单还是子任务</span></div><div class="checks plan-details"><article v-for="item in selected.plan.tasks" :key="item.subtask??'whole'"><code>{{item.subtask==null?'整单':`子任务 ${item.subtask}`}}</code><div><h4>{{item.title}}</h4><p>{{item.goal}}</p><small>{{item.difficulty}}难度 · {{item.points}} 分</small><ul><li v-for="rule in item.acceptance" :key="rule">{{rule}}</li></ul><span :class="['tag',matchIssue(selected.n,item.subtask)?'task-completed':'task-available']">{{matchIssue(selected.n,item.subtask)?`已发布 #${matchIssue(selected.n,item.subtask).id}`:'尚未发布'}}</span></div></article></div></template><template v-if="selected.split"><div class="subsection-title"><strong>既有拆分记录</strong><span>{{selected.split.topic}} · {{selected.split.tasks.length}} 项</span></div><div class="checks"><article v-for="item in selected.split.tasks" :key="item.id"><code>{{item.id}}</code><div><h4>{{item.name}}</h4><p>{{item.description}}</p><a v-for="[label,url] in item.links" :key="url" :href="url" target="_blank">{{label}} <ExternalLink/></a></div></article></div></template><p v-if="!selected.plan&&!selected.split" class="muted panel">尚未建立拆分规划。</p></section>
    <section><div class="section-title"><h3>XiangShanLab 任务</h3></div><div v-if="selected.tasks.length" class="published"><a v-for="task in selected.tasks" :key="task.id" :href="`https://github.com/OpenXiangShan/XiangShanLab/issues/${task.id}`" target="_blank"><span :class="['tag','task-'+task.status]">{{taskLabels[task.status]}}</span><strong>#{{task.id}} {{task.title}}</strong><small>{{task.owners.length?'负责人：'+task.owners.join('、'):'暂无负责人'}}</small></a></div><p v-else class="muted panel">尚未发布任务。</p></section><footer><a :href="`https://github.com/riscv/riscv-arch-test/pull/${selected.n}`" target="_blank">打开上游 PR <ExternalLink/></a></footer></aside></div>
</template>
