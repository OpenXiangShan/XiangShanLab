<script setup>
import {computed,ref} from 'vue'
import {Search,ChevronRight,X,ExternalLink,ClipboardList,MessagesSquare,Code2} from 'lucide-vue-next'

const props=defineProps({state:{type:Object,required:true}})
const todos=computed(()=>props.state.todos||{community:[],openIssues:[],code:[],meta:{}})
const community=computed(()=>todos.value.community||[])
const issues=computed(()=>todos.value.openIssues||[])
const code=computed(()=>todos.value.code||[])
const todoTasks=computed(()=>props.state.todoTasks||[])

const hash=location.hash
const view=ref(hash.startsWith('#todo-issue')?'issues':hash.startsWith('#todo-code')?'code':hash.startsWith('#todo-tasks')?'tasks':'community')
const selected=ref(null)
const query=ref(''),importance=ref('all'),communityState=ref('all'),suite=ref('all')
const issueStatus=ref('all'),issueState=ref('all')
const marker=ref('all'),area=ref('all')
const todoTaskState=ref('all')

const importanceLabels={Blocking:'阻断', 'Should fix':'应修复',Minor:'次要',Doubtful:'待确认',Unspecified:'未标注'}
const communityLabels={verify:'先验证',claimed:'已有人处理',waiting:'等待条件','related-pr':'关联 PR'}
const issueLabels={ready:'可开展',claimed:'已认领','in-progress':'已有进展',waiting:'等待条件',triage:'待分类'}
const workflowLabels={'ready-to-work':'可开展','in-progress':'进行中',blocked:'受阻',deferred:'暂缓','fix-in-pr':'PR 修复中','needs-decision':'等待决策','needs-triage':'待分类',unclassified:'未分类'}
const taskLabels={available:'待认领',pending:'待确认',research:'调研中','waiting-upstream':'等待上游确认',developing:'开发中',review:'待验收',changes:'待补充',ready:'待合并',completed:'已完成',invalid:'待修正',unknown:'状态未知'}
const suites=computed(()=>[...new Set(community.value.map(item=>item.suite))].sort((a,b)=>a.localeCompare(b,'en')))
const areas=computed(()=>[...new Set(code.value.map(item=>item.area))].sort())
const todoTaskRows=computed(()=>todoTasks.value.filter(task=>{
  const q=query.value.trim().toLowerCase(),text=`${task.id} ${task.title} ${task.claimant} ${task.sourceLabel} ${task.upstreamIssue||''} ${task.pr||''}`.toLowerCase()
  return(!q||text.includes(q))&&(todoTaskState.value==='all'||task.status===todoTaskState.value)
}))

const communityRows=computed(()=>community.value.filter(item=>{
  const text=`${item.id} ${item.suite} ${item.finding} ${item.status}`.toLowerCase()
  const q=query.value.trim().toLowerCase()
  return(!q||text.includes(q))&&(importance.value==='all'||item.importance===importance.value)
    &&(communityState.value==='all'||item.disposition===communityState.value)&&(suite.value==='all'||item.suite===suite.value)
}))
const issueRows=computed(()=>issues.value.filter(item=>{
  const text=`${item.id} ${item.title} ${item.labels.join(' ')} ${item.assignees.join(' ')}`.toLowerCase()
  const q=query.value.trim().toLowerCase()
  return(!q||text.includes(q))&&(issueStatus.value==='all'||item.status===issueStatus.value)
    &&(issueState.value==='all'||item.disposition===issueState.value)
}))
const codeRows=computed(()=>code.value.filter(item=>{
  const text=`${item.path} ${item.text} ${item.marker}`.toLowerCase()
  const q=query.value.trim().toLowerCase()
  return(!q||text.includes(q))&&(marker.value==='all'||item.marker===marker.value)&&(area.value==='all'||item.area===area.value)
}))
const stats=computed(()=>({
  community:community.value.length,
  blocking:community.value.filter(item=>item.importance==='Blocking').length,
  shouldFix:community.value.filter(item=>item.importance==='Should fix').length,
  ready:issues.value.filter(item=>item.disposition==='ready').length,
  issues:issues.value.length,
  markers:code.value.length,
  files:new Set(code.value.map(item=>item.path)).size,
}))

function date(value){
  if(!value)return '—'
  return new Intl.DateTimeFormat('zh-CN',{year:'numeric',month:'2-digit',day:'2-digit'}).format(new Date(value))
}
function switchView(next){view.value=next;selected.value=null;query.value='';history.replaceState(null,'',`#todo-${next==='tasks'?'tasks':next}`)}
function open(type,item){selected.value={type,item};history.replaceState(null,'',`#todo-${type}-${encodeURIComponent(item.id)}`)}
function close(){selected.value=null;history.replaceState(null,'',`#todo-${view.value}`)}
function sourceLabel(){return selected.value?.type==='community'?'社区工作项':selected.value?.type==='issue'?'开放 Issue':'代码标记'}
function linkedTasks(item){return todoTasks.value.filter(task=>task.source&&item.url&&task.source.replace(/\/$/,'')===item.url.replace(/\/$/,''))}
</script>

<template>
  <div class="task-heading"><div><span class="eyebrow">当前任务</span><h2>TODO</h2><p>汇总 ACT4 社区工作项、开放 Issue 与代码中的明确标记，保留来源和当前处置状态。</p></div></div>
  <div v-if="todos.meta.live===false" class="notice todo-offline"><span>上游 TODO 同步失败，当前展示 Git 管理的离线基线。{{todos.meta.error||''}}</span></div>
  <section class="metrics todo-metrics">
    <article><b>{{stats.community}}</b><span>#3040 TODO</span></article>
    <article><b>{{stats.blocking}}</b><span>阻断项</span></article>
    <article><b>{{stats.shouldFix}}</b><span>应修复项</span></article>
    <article><b>{{stats.ready}}</b><span>未认领可开展 Issue</span></article>
    <article><b>{{stats.issues}}</b><span>开放 Issue</span></article>
    <article><b>{{stats.markers}}</b><span>代码标记</span></article>
    <article><b>{{stats.files}}</b><span>涉及文件</span></article>
  </section>
  <section class="todo-policy"><ClipboardList/><span><b>#3040 是维护者工作清单。</b>其中条目用于验证和协调；若真实 DUT 受阻，应先单独报告 Issue，经维护者确认后再修改。</span><a :href="todos.meta.workList" target="_blank">查看原文 <ExternalLink/></a></section>
  <nav class="view-tabs" aria-label="TODO 看板视图">
    <button :class="{active:view==='community'}" @click="switchView('community')"><ClipboardList/>社区 TODO <span>{{stats.community}}</span></button>
    <button :class="{active:view==='issues'}" @click="switchView('issues')"><MessagesSquare/>开放 Issue <span>{{stats.issues}}</span></button>
    <button :class="{active:view==='code'}" @click="switchView('code')"><Code2/>代码标记 <span>{{stats.markers}}</span></button>
    <button :class="{active:view==='tasks'}" @click="switchView('tasks')"><ClipboardList/>XiangShanLab 任务 <span>{{todoTasks.length}}</span></button>
  </nav>

  <template v-if="view==='tasks'">
    <section class="toolbar"><label class="search"><Search/><input v-model="query" placeholder="搜索任务、认领人或 Issue/PR 编号"></label><select v-model="todoTaskState" aria-label="TODO 任务流程环节"><option value="all">全部流程环节</option><option v-for="(label,key) in taskLabels" :key="key" :value="key">{{label}}</option></select><span class="count">{{todoTaskRows.length}} 项</span></section>
    <section v-if="todoTaskRows.length" class="table-wrap todo-task-table"><table><thead><tr><th>XiangShanLab 任务</th><th>任务来源</th><th>认领人</th><th>当前环节</th><th>上游 Issue</th><th>交付 PR</th></tr></thead><tbody><tr v-for="task in todoTaskRows" :key="task.id"><td><a :href="`https://github.com/OpenXiangShan/XiangShanLab/issues/${task.id}`" target="_blank">#{{task.id}}</a><strong>{{task.title}}</strong><small>{{task.difficulty&&task.points?`${task.difficulty}难度 · ${task.points} 分`:''}}</small></td><td><a v-if="task.source" :href="task.source" target="_blank">{{task.sourceLabel}}</a><span v-else class="muted">—</span></td><td><span v-if="task.claimant">@{{task.claimant}}</span><span v-else class="muted">—</span></td><td><span :class="['tag','task-'+task.status]">{{taskLabels[task.status]}}</span></td><td><a v-if="task.upstreamIssue" :href="`https://github.com/riscv/riscv-arch-test/issues/${task.upstreamIssue}`" target="_blank">#{{task.upstreamIssue}}</a><span v-else class="muted">—</span></td><td><a v-if="task.pr" :href="`https://github.com/XiangShanLab/riscv-arch-test/pull/${task.pr}`" target="_blank">#{{task.pr}}</a><span v-else class="muted">—</span></td></tr></tbody></table></section><p v-else class="empty">{{todoTasks.length?'没有符合条件的任务':'尚无已发布的 XiangShanLab TODO 任务'}}</p>
    <p class="flow-note">流程：待认领 → 待确认 → 调研中 → 等待上游确认 → 开发中 → 待验收 → 待合并 → 已完成。</p>
  </template>
  <template v-else-if="view==='community'">
    <section class="toolbar"><label class="search"><Search/><input v-model="query" placeholder="搜索编号、套件、问题或状态"></label>
      <select v-model="importance" aria-label="重要程度"><option value="all">全部重要程度</option><option v-for="(label,key) in importanceLabels" :key="key" :value="key">{{label}}</option></select>
      <select v-model="communityState" aria-label="处置状态"><option value="all">全部处置状态</option><option v-for="(label,key) in communityLabels" :key="key" :value="key">{{label}}</option></select>
      <select v-model="suite" aria-label="套件"><option value="all">全部套件</option><option v-for="name in suites" :key="name" :value="name">{{name}}</option></select><span class="count">{{communityRows.length}} 项</span>
    </section>
    <section class="table-wrap todo-table"><table><thead><tr><th>编号</th><th>明确工作项</th><th>重要程度</th><th>处置</th><th>上游状态</th><th>套件</th><th>XiangShanLab</th><th></th></tr></thead><tbody>
      <tr v-for="item in communityRows" :key="item.id" @click="open('community',item)"><td><a :href="item.url" target="_blank" @click.stop>{{item.id}}</a></td><td><strong>{{item.finding}}</strong></td><td><span :class="['tag','todo-importance-'+item.importance.toLowerCase().replaceAll(' ','-')]">{{importanceLabels[item.importance]}}</span></td><td><span :class="['tag','todo-state-'+item.disposition]">{{communityLabels[item.disposition]}}</span></td><td><small class="todo-status-text">{{item.status}}</small></td><td>{{item.suite}}</td><td><a v-for="task in linkedTasks(item)" :key="task.id" :href="`https://github.com/OpenXiangShan/XiangShanLab/issues/${task.id}`" target="_blank" @click.stop>#{{task.id}} · {{taskLabels[task.status]}}</a><span v-if="!linkedTasks(item).length" class="muted">未关联</span></td><td><ChevronRight/></td></tr>
    </tbody></table><p v-if="!communityRows.length" class="empty">没有符合条件的社区 TODO</p></section>
  </template>

  <template v-else-if="view==='issues'">
    <section class="toolbar"><label class="search"><Search/><input v-model="query" placeholder="搜索 Issue 编号、标题、标签或负责人"></label>
      <select v-model="issueStatus" aria-label="社区状态"><option value="all">全部社区状态</option><option v-for="(label,key) in workflowLabels" :key="key" :value="key">{{label}}</option></select>
      <select v-model="issueState" aria-label="处置状态"><option value="all">全部处置状态</option><option v-for="(label,key) in issueLabels" :key="key" :value="key">{{label}}</option></select><span class="count">{{issueRows.length}} 项</span>
    </section>
    <section class="table-wrap todo-issue-table"><table><thead><tr><th>Issue</th><th>标题</th><th>社区状态</th><th>处置</th><th>负责人</th><th>更新</th><th>XiangShanLab</th><th></th></tr></thead><tbody>
      <tr v-for="item in issueRows" :key="item.id" @click="open('issue',item)"><td><a :href="item.url" target="_blank" @click.stop>#{{item.id}}</a></td><td><strong>{{item.title}}</strong><small>{{item.labels.filter(label=>!label.startsWith('status: ')).slice(0,3).join(' · ')||'无其他标签'}}</small></td><td><span :class="['tag','todo-workflow-'+item.status]">{{workflowLabels[item.status]||item.status}}</span></td><td><span :class="['tag','todo-state-'+item.disposition]">{{issueLabels[item.disposition]}}</span></td><td><div v-if="item.assignees.length" class="owners"><span v-for="owner in item.assignees" :key="owner">@{{owner}}</span></div><span v-else class="muted">未指派</span></td><td>{{date(item.updated)}}</td><td><a v-for="task in linkedTasks(item)" :key="task.id" :href="`https://github.com/OpenXiangShan/XiangShanLab/issues/${task.id}`" target="_blank" @click.stop>#{{task.id}} · {{taskLabels[task.status]}}</a><span v-if="!linkedTasks(item).length" class="muted">未关联</span></td><td><ChevronRight/></td></tr>
    </tbody></table><p v-if="!issueRows.length" class="empty">没有符合条件的开放 Issue</p></section>
  </template>

  <template v-else>
    <section class="source-summary"><span><b>{{stats.markers}}</b> 个明确标记</span><span><b>{{stats.files}}</b> 个文件</span><a class="source-link" :href="`https://github.com/riscv/riscv-arch-test/tree/${todos.meta.revision}`" target="_blank" :title="'扫描提交 ' + todos.meta.revision">act4 · {{todos.meta.revision?.slice(0,8)}} <ExternalLink/></a></section>
    <section class="toolbar"><label class="search"><Search/><input v-model="query" placeholder="搜索路径或标记内容"></label>
      <select v-model="marker" aria-label="标记类型"><option value="all">全部标记</option><option value="TODO">TODO</option><option value="FIXME">FIXME</option><option value="TBD">TBD</option></select>
      <select v-model="area" aria-label="代码区域"><option value="all">全部代码区域</option><option v-for="name in areas" :key="name" :value="name">{{name}}</option></select><span class="count">{{codeRows.length}} 项</span>
    </section>
    <section class="table-wrap todo-code-table"><table><thead><tr><th>位置</th><th>标记内容</th><th>类型</th><th>区域</th><th>XiangShanLab</th><th></th></tr></thead><tbody>
      <tr v-for="item in codeRows" :key="item.id" @click="open('code',item)"><td><a :href="item.url" target="_blank" @click.stop>{{item.path}}:{{item.line}}</a></td><td><code>{{item.text}}</code></td><td><span class="tag todo-code-marker">{{item.marker}}</span></td><td>{{item.area}}</td><td><a v-for="task in linkedTasks(item)" :key="task.id" :href="`https://github.com/OpenXiangShan/XiangShanLab/issues/${task.id}`" target="_blank" @click.stop>#{{task.id}} · {{taskLabels[task.status]}}</a><span v-if="!linkedTasks(item).length" class="muted">未关联</span></td><td><ChevronRight/></td></tr>
    </tbody></table><p v-if="!codeRows.length" class="empty">没有符合条件的代码标记</p></section>
  </template>

  <div v-if="selected" class="overlay" @click.self="close"><aside class="todo-drawer"><div class="drawer-head"><div><span class="eyebrow">{{sourceLabel()}}</span><h2>{{selected.type==='community'?selected.item.id:selected.type==='issue'?'#'+selected.item.id:selected.item.path+':'+selected.item.line}}</h2></div><button class="icon" aria-label="关闭 TODO 详情" @click="close"><X/></button></div>
    <div v-if="selected.type==='community'" class="facts"><span><b>{{importanceLabels[selected.item.importance]}}</b>重要程度</span><span><b>{{communityLabels[selected.item.disposition]}}</b>处置</span><span><b>{{selected.item.suite}}</b>套件</span></div>
    <div v-else-if="selected.type==='issue'" class="facts"><span><b>{{workflowLabels[selected.item.status]||selected.item.status}}</b>社区状态</span><span><b>{{issueLabels[selected.item.disposition]}}</b>处置</span><span><b>{{selected.item.assignees.map(x=>'@'+x).join(' ')||'未指派'}}</b>负责人</span></div>
    <div v-else class="facts"><span><b>{{selected.item.marker}}</b>类型</span><span><b>{{selected.item.area}}</b>区域</span><span><b>第 {{selected.item.line}} 行</b>位置</span></div>
    <section><div class="section-title"><h3>{{selected.type==='issue'?'Issue 标题':selected.type==='code'?'源码内容':'问题描述'}}</h3></div><p class="todo-detail-text">{{selected.type==='community'?selected.item.finding:selected.type==='issue'?selected.item.title:selected.item.text}}</p></section>
    <section v-if="selected.type==='community'"><div class="section-title"><h3>上游记录状态</h3></div><p class="todo-detail-text">{{selected.item.status}}</p><p class="flow-note">该项来自 #3040，先形成验证证据并与维护者协调。</p></section>
    <section v-if="selected.type==='issue'&&selected.item.labels.length"><div class="section-title"><h3>标签</h3></div><div class="task-tags"><span v-for="label in selected.item.labels" :key="label" class="tag">{{label}}</span></div></section>
    <section v-if="selected.type==='code'"><div class="section-title"><h3>扫描版本</h3></div><p class="todo-detail-text"><code>{{todos.meta.revision}}</code></p><p class="flow-note">代码标记仅说明源码中存在待办文字，需要先核对是否已由社区 Issue 或 PR 跟踪。</p></section>
    <section><div class="section-title"><h3>XiangShanLab 任务</h3><span>{{linkedTasks(selected.item).length}} 项</span></div><div v-if="linkedTasks(selected.item).length" class="todo-linked-tasks"><a v-for="task in linkedTasks(selected.item)" :key="task.id" :href="`https://github.com/OpenXiangShan/XiangShanLab/issues/${task.id}`" target="_blank"><span :class="['tag','task-'+task.status]">{{taskLabels[task.status]}}</span><strong>#{{task.id}} {{task.title}}</strong><small>{{task.claimant?'认领人：@'+task.claimant:'暂无认领人'}} · 更新于 {{date(task.updated)}}</small></a></div><p v-else class="muted panel">尚未关联 XiangShanLab 任务。</p></section>
    <footer><a :href="selected.item.url" target="_blank">打开上游来源 <ExternalLink/></a></footer>
  </aside></div>
</template>
