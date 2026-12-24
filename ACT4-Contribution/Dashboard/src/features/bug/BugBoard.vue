<script setup>
import {computed,ref} from 'vue'
import {Search,ChevronRight,X,ExternalLink,ClipboardList,Download,Database} from 'lucide-vue-next'
import MarkdownView from './MarkdownView.vue'
import { BUG_TASK_LABEL, linkBugTasks } from './source.js'

const props=defineProps({state:{type:Object,required:true}})
const board = computed(() => linkBugTasks(props.state.bugSrc || [], props.state.bugTasks || []))
const tasks = computed(() => board.value.tasks)
const sources = computed(() => board.value.sources.map(item => ({
  ...item,
  taskStatuses: sourceTaskStatuses(item.tasks),
})).sort((a, b) => {
  const createdA = Date.parse(a.createdAt) || 0
  const createdB = Date.parse(b.createdAt) || 0
  return createdB - createdA || b.id - a.id
}))
const sourceStats = computed(() => ({
  open: sources.value.filter(item => item.state === 'open').length,
  closed: sources.value.filter(item => item.state === 'closed').length,
  published: sources.value.filter(item => item.tasks.length).length,
}))

const taskLabels={unpublished:'未发布任务',available:'待认领',pending:'待确认',active:'进行中',review:'待验收',changes:'待补充',ready:'待合并',completed:'已完成',invalid:'待修正',unknown:'状态未知'}
const stageIndex={available:1,pending:2,active:3,changes:3,review:4,ready:5,completed:6}
const statusOptions=['available','pending','active','review','changes','ready','completed','invalid']
const sourceStateLabels={open:'开放',closed:'已关闭',unknown:'未知'}

const view=ref(location.hash.startsWith('#bugtask-')?'tasks':'sources')
const selectedTaskId = ref(Number(location.hash.match(/^#bugtask-(\d+)$/)?.[1]) || null)
const selectedSourceId = ref(null)
const selectedTask = computed(() => tasks.value.find(task => task.id === selectedTaskId.value))
const selectedSource = computed(() => sources.value.find(item => item.id === selectedSourceId.value))
const taskQuery=ref(''),taskStatus=ref('all'),taskClaim=ref('all')
const sourceQuery=ref(''),sourceState=ref('all')
const sourceTaskStatus = ref('all')

function sourceTaskStatuses(tasks) {
  if (!Array.isArray(props.state.bugTasks)) return ['unknown']
  if (!tasks.length) return ['unpublished']
  return [...new Set(tasks.map(task => task.status || 'unknown'))]
}

const filteredSources = computed(() => {
  const query = sourceQuery.value.trim().toLowerCase()
  const status = sourceTaskStatus.value
  return sources.value.filter(item => {
    if (sourceState.value !== 'all' && item.state !== sourceState.value) return false
    if (status === 'published' && !item.tasks.length) return false
    if (status !== 'all' && status !== 'published' && !item.taskStatuses.includes(status)) return false
    if (!query) return true
    const fields = [`#${item.id}`, item.title, item.author, item.url, ...(item.labels || [])]
    return fields.join(' ').toLowerCase().includes(query)
  })
})
const taskRows = computed(() => {
  const query = taskQuery.value.trim().toLowerCase()
  return tasks.value.filter(task => {
    if (taskStatus.value !== 'all' && task.status !== taskStatus.value) return false
    if (taskClaim.value === 'claimed' && !task.owners.length) return false
    if (taskClaim.value === 'unclaimed' && task.owners.length) return false
    if (!query) return true
    const fields = [`#${task.id}`, task.title, task.baseline, task.goal, ...task.owners.map(owner => '@' + owner)]
    for (const {id, source} of task.issues) {
      fields.push(`#${id}`, source?.title, ...(source?.labels || []))
    }
    return fields.join(' ').toLowerCase().includes(query)
  })
})
const stats=computed(()=>({
  sources:sources.value.length,
  tasks:tasks.value.length,
  available:tasks.value.filter(task=>task.status==='available').length,
  active:tasks.value.filter(task=>task.owners.length&&task.status!=='completed').length,
  completed:tasks.value.filter(task=>task.status==='completed').length,
}))

function date(value){
  if(!value)return '—'
  const parsed=new Date(value)
  return Number.isNaN(parsed.getTime())?String(value).slice(0,10):new Intl.DateTimeFormat('zh-CN',{year:'numeric',month:'2-digit',day:'2-digit'}).format(parsed)
}
function openTask(task){
  view.value = 'tasks'
  selectedSourceId.value = null
  selectedTaskId.value = task.id
  history.replaceState(null,'',`#bugtask-${task.id}`)
}
function openSource(item){
  switchView('sources')
  selectedSourceId.value = item.id
}
function close(){
  selectedTaskId.value = null
  selectedSourceId.value = null
  history.replaceState(null, '', view.value === 'tasks' ? '#bugtask-list' : location.pathname + location.search)
}
function switchView(next){
  view.value = next
  close()
}
function taskUrl(id) {
  return `https://github.com/OpenXiangShan/XiangShanLab/issues/${id}`
}
function csvCell(value){
  let text=String(value??'')
  if(/^[=+\-@\t\r]/.test(text))text=`'${text}`
  return `"${text.replaceAll('"','""')}"`
}
function exportSourceCsv(){
  const rows=[['编号','类型','标题','状态','作者','标签','创建时间','更新时间','上游链接','任务状态']]
  for(const item of filteredSources.value){
    const statuses = item.taskStatuses.map(status => taskLabels[status] || status).join(' / ')
    rows.push([item.id,'Issue',item.title,sourceStateLabels[item.state]||item.state,item.author,(item.labels||[]).join(' / '),item.createdAt,item.updatedAt,item.url,statuses])
  }
  const csv='﻿'+rows.map(row=>row.map(csvCell).join(',')).join('\r\n')
  const url=URL.createObjectURL(new Blob([csv],{type:'text/csv;charset=utf-8'}))
  const link=document.createElement('a');link.href=url;link.download='xiangshan-bugs-src.csv';link.click();URL.revokeObjectURL(url)
}

</script>

<template>
  <div class="task-heading">
    <div>
      <span class="eyebrow">当前任务</span>
      <h2>Bug 分析</h2>
      <p>跟踪 XiangShanLab 中带 {{ BUG_TASK_LABEL }} 标签的任务，按香山 Issue 编号关联上游源库。</p>
    </div>
  </div>
  <section class="metrics bug-metrics">
    <article><b>{{stats.sources}}</b><span>上游源库</span></article>
    <article><b>{{sourceStats.published}}</b><span>已关联任务的 Issue</span></article>
    <article><b>{{stats.tasks}}</b><span>XiangShanLab 任务</span></article>
    <article><b>{{stats.available}}</b><span>待认领</span></article>
    <article><b>{{stats.active}}</b><span>已认领进行中</span></article>
    <article><b>{{stats.completed}}</b><span>已完成</span></article>
  </section>
  <nav class="view-tabs" aria-label="Bug 看板视图"><button :class="{active:view==='sources'}" @click="switchView('sources')"><Database/>上游源库 <span>{{stats.sources}}</span></button><button :class="{active:view==='tasks'}" @click="switchView('tasks')"><ClipboardList/>任务进度 <span>{{stats.tasks}}</span></button></nav>

  <template v-if="view==='sources'">
    <section class="source-summary">
      <span><b>{{stats.sources}}</b> 个 Bug Issue</span>
      <span>开放 <b>{{sourceStats.open}}</b></span>
      <span>已关闭 <b>{{sourceStats.closed}}</b></span>
      <a v-if="state.bugSrcStats?.commit" class="source-link" :href="state.bugSrcStats.sourceUrl"
        target="_blank" :title="'查看 GitHub 源库，本次快照提交为 ' + state.bugSrcStats.commit">
        XiangShanLab / master · {{state.bugSrcStats.commit.slice(0, 8)}} <ExternalLink/>
      </a>
    </section>
    <section class="toolbar bug-source-toolbar">
      <label class="search"><Search/><input v-model="sourceQuery" placeholder="搜索编号、标题、作者、标签或链接"></label>
      <select v-model="sourceState" aria-label="Issue 状态">
        <option value="all">全部状态</option>
        <option value="open">开放</option>
        <option value="closed">已关闭</option>
      </select>
      <select v-model="sourceTaskStatus" aria-label="任务状态">
        <option value="all">全部任务状态</option>
        <option value="unpublished">{{taskLabels.unpublished}}</option>
        <option value="published">已发布任务</option>
        <option v-for="status in statusOptions" :key="status" :value="status">{{taskLabels[status]}}</option>
      </select>
      <button :disabled="!filteredSources.length" @click="exportSourceCsv"><Download/>导出 CSV</button>
      <span class="count">{{filteredSources.length}} 项</span>
    </section>
    <section class="table-wrap bug-source-table">
      <table>
        <thead>
          <tr><th>Issue</th><th>标题</th><th>Issue 状态</th><th>实际任务</th><th>标签</th><th>任务状态</th><th></th></tr>
        </thead>
        <tbody>
          <tr v-for="item in filteredSources" :key="item.id" @click="openSource(item)">
            <td><a :href="item.url" :title="'打开上游 Issue #' + item.id" target="_blank" @click.stop>#{{item.id}}</a></td>
            <td><strong>{{item.title}}</strong><small>{{item.author||'—'}} · {{date(item.createdAt)}}</small></td>
            <td><span :class="['tag','source-'+item.state]">{{sourceStateLabels[item.state]||item.state}}</span></td>
            <td :class="{muted: !item.tasks.length}">{{item.tasks.length}} 个任务</td>
            <td>
              <div class="task-tags">
                <span v-for="label in (item.labels||[]).slice(0,2)" :key="label" class="tag">{{label}}</span>
                <span v-if="(item.labels||[]).length>2" class="tag">+{{item.labels.length-2}}</span>
                <span v-if="!(item.labels||[]).length" class="muted">—</span>
              </div>
            </td>
            <td>
              <div class="task-tags">
                <span v-for="status in item.taskStatuses" :key="status" :class="['tag', 'task-' + status]">
                  {{taskLabels[status] || status}}
                </span>
              </div>
            </td>
            <td><ChevronRight/></td>
          </tr>
        </tbody>
      </table>
      <p v-if="!filteredSources.length" class="empty">没有符合条件的源库记录</p>
    </section>
  </template>

  <template v-else>
    <section class="toolbar bug-task-toolbar">
      <label class="search"><Search/><input v-model="taskQuery" placeholder="搜索任务、香山 Issue 或负责人"></label>
      <select v-model="taskClaim" aria-label="认领情况">
        <option value="all">全部认领情况</option>
        <option value="claimed">已认领</option>
        <option value="unclaimed">无负责人</option>
      </select>
      <select v-model="taskStatus" aria-label="流程环节">
        <option value="all">全部流程环节</option>
        <option v-for="status in statusOptions" :key="status" :value="status">{{taskLabels[status]}}</option>
      </select>
      <span class="count">{{taskRows.length}} 项</span>
    </section>
    <section class="table-wrap task-table bug-task-table">
      <table>
        <thead>
          <tr><th>XiangShanLab 任务</th><th>香山 Issue</th><th>对应上游源库</th><th>负责人</th><th>当前环节</th><th>更新</th><th></th></tr>
        </thead>
        <tbody>
          <tr v-for="task in taskRows" :key="task.id" @click="openTask(task)">
            <td>
              <a :href="taskUrl(task.id)" target="_blank" @click.stop>#{{task.id}}</a>
              <strong>{{task.title}}</strong>
              <small v-if="task.difficulty || task.points || task.estimatedHours" class="bug-task-info">
                <span v-if="task.difficulty">{{task.difficulty}}难度</span>
                <span v-if="task.points">{{task.points}} 分</span>
                <span v-if="task.estimatedHours">{{task.estimatedHours}} 小时</span>
              </small>
            </td>
            <td>
              <a v-for="issue in task.issues" :key="issue.id" :href="issue.url" target="_blank" @click.stop>#{{issue.id}}</a>
              <small v-if="task.baseline">{{task.baseline}}</small>
              <span v-if="!task.issues.length" class="muted">—</span>
            </td>
            <td>
              <template v-if="task.issues.length > 1">
                <strong>共 {{task.issues.length}} 个 Issue</strong>
                <small>源库已收录 {{task.issues.filter(issue => issue.source).length}} 个</small>
              </template>
              <template v-else-if="task.issues[0]?.source">
                <strong :title="task.issues[0].source.title">{{task.issues[0].source.title}}</strong>
                <small>{{sourceStateLabels[task.issues[0].source.state]}} · {{task.issues[0].source.author||'—'}}</small>
              </template>
              <span v-else class="tag">{{task.issues.length ? '未收录' : '未填写编号'}}</span>
            </td>
            <td>
              <div v-if="task.owners.length" class="owners"><span v-for="owner in task.owners" :key="owner">@{{owner}}</span></div>
              <span v-else class="muted">暂无负责人</span>
            </td>
            <td>
              <div class="stage-cell">
                <span :class="['tag','task-'+task.status]">{{taskLabels[task.status]||task.status}}</span>
                <div v-if="stageIndex[task.status]" class="stage-track"><i v-for="n in 6" :key="n" :class="{done:n<=stageIndex[task.status]}"></i></div>
                <small v-if="stageIndex[task.status]">{{stageIndex[task.status]}} / 6</small>
              </div>
            </td>
            <td>{{date(task.updated)}}</td>
            <td><ChevronRight/></td>
          </tr>
        </tbody>
      </table>
      <p v-if="!taskRows.length" class="empty">
        {{tasks.length ? '没有符合条件的 Bug 任务' : `尚无带 ${BUG_TASK_LABEL} 标签的 XiangShanLab 任务。`}}
      </p>
    </section>
    <p class="flow-note">待认领 → 待确认 → 进行中 → 待验收 → 待合并 → 已完成。缺少流程标签时，根据负责人和关闭原因显示进度。</p>
  </template>

  <div v-if="selectedTask" class="overlay" @click.self="close">
    <aside class="bug-drawer">
      <div class="drawer-head">
        <div><span class="eyebrow">XiangShanLab #{{selectedTask.id}}</span><h2>{{selectedTask.title}}</h2></div>
        <button class="icon" aria-label="关闭任务详情" @click="close"><X/></button>
      </div>
      <div class="facts">
        <span><b><span :class="['tag','task-'+selectedTask.status]">{{taskLabels[selectedTask.status]||selectedTask.status}}</span></b>当前环节</span>
        <span>
          <b>
            <a v-for="issue in selectedTask.issues" :key="issue.id" :href="issue.url" target="_blank" class="fact-link">#{{issue.id}} <ExternalLink/></a>
            <template v-if="!selectedTask.issues.length">—</template>
          </b>香山 Issue
        </span>
        <span><b>{{selectedTask.owners.length?selectedTask.owners.map(owner=>'@'+owner).join(' '):'暂无负责人'}}</b>负责人</span>
      </div>
      <div class="bug-meta">
        <div><span>任务难度</span><b>{{selectedTask.difficulty||'未标注'}}</b></div>
        <div><span>质押积分</span><b>{{selectedTask.points||'—'}}</b></div>
        <div v-if="selectedTask.estimatedHours"><span>预估工时</span><b>{{selectedTask.estimatedHours}} 小时</b></div>
        <div v-if="selectedTask.baseline"><span>复现基线</span><b>{{selectedTask.baseline}}</b></div>
        <div v-if="selectedTask.config"><span>复现配置</span><b>{{selectedTask.config}}</b></div>
      </div>
      <section>
        <div class="section-title"><h3>任务背景与目标</h3></div>
        <MarkdownView v-if="selectedTask.goal" :source="selectedTask.goal"/>
        <p v-else class="muted panel">任务单未填写背景说明。</p>
      </section>
      <section>
        <div class="section-title"><h3>交付清单</h3></div>
        <MarkdownView v-if="selectedTask.deliverables" :source="selectedTask.deliverables"/>
        <p v-else class="muted panel">请打开任务单确认交付要求。</p>
      </section>
      <section v-if="selectedTask.notes">
        <div class="section-title"><h3>补充信息</h3></div>
        <MarkdownView :source="selectedTask.notes"/>
      </section>
      <section>
        <div class="section-title"><h3>对应上游源库记录</h3></div>
        <div v-if="selectedTask.issues.length" class="published">
          <template v-for="issue in selectedTask.issues" :key="issue.id">
            <a v-if="issue.source" :href="issue.url" @click.exact.prevent="openSource(issue.source)">
              <strong>#{{issue.id}} {{issue.source.title}}</strong>
              <small>{{sourceStateLabels[issue.source.state]}} · {{issue.source.author||'—'}} · {{(issue.source.labels||[]).join(' / ')||'无标签'}}</small>
            </a>
            <a v-else :href="issue.url" target="_blank" class="source-link">#{{issue.id}} 源库未收录，查看上游 Issue <ExternalLink/></a>
          </template>
        </div>
        <p v-else class="muted panel">任务单未填写香山 Issue 编号。</p>
      </section>
      <footer><a :href="taskUrl(selectedTask.id)" target="_blank">打开任务单 <ExternalLink/></a></footer>
    </aside>
  </div>

  <div v-if="selectedSource" class="overlay" @click.self="close"><aside class="bug-drawer"><div class="drawer-head"><div><span class="eyebrow">XiangShan Issue #{{selectedSource.id}}</span><h2>{{selectedSource.title}}</h2></div><button class="icon" aria-label="关闭源库详情" @click="close"><X/></button></div><div class="facts"><span><b><span :class="['tag','source-'+selectedSource.state]">{{sourceStateLabels[selectedSource.state]||selectedSource.state}}</span></b>状态</span><span><b>#{{selectedSource.id}}</b>Issue 编号</span><span><b>{{selectedSource.author||'—'}}</b>作者</span></div>
    <div class="bug-meta">
      <div><span>创建日期</span><b>{{date(selectedSource.createdAt)}}</b></div>
      <div><span>更新日期</span><b>{{date(selectedSource.updatedAt)}}</b></div>
      <div><span>源文件</span><b>{{selectedSource.sourceFiles}}</b></div>
      <div><span>提交日志</span><b>{{selectedSource.hasCommitLog?'有':'无'}}</b></div>
    </div>
    <section v-if="(selectedSource.labels||[]).length"><div class="section-title"><h3>标签</h3></div><div class="task-tags"><span v-for="label in selectedSource.labels" :key="label" class="tag">{{label}}</span></div></section>
    <section>
      <div class="section-title"><h3>XiangShanLab 任务</h3></div>
      <div v-if="selectedSource.tasks.length" class="published">
        <div v-for="task in selectedSource.tasks" :key="task.id" class="published bug-published">
          <a :href="'#bugtask-' + task.id" @click.exact.prevent="openTask(task)">
            <span :class="['tag','task-'+task.status]">{{taskLabels[task.status]||task.status}}</span>
            <strong>#{{task.id}} {{task.title}}</strong>
            <small>{{task.owners.length ? '负责人 ' + task.owners.map(owner => '@'+owner).join('、') : '暂无负责人'}}</small>
          </a>
          <a :href="taskUrl(task.id)" class="source-link" target="_blank" :aria-label="'打开任务单 #' + task.id">打开任务单 <ExternalLink/></a>
        </div>
      </div>
      <p v-else class="muted panel">尚未发布任务。</p>
    </section>
    <section><div class="section-title"><h3>上游链接</h3></div><p class="source-url"><a :href="selectedSource.url" target="_blank">{{selectedSource.url}} <ExternalLink/></a></p></section>
    <footer><a :href="selectedSource.url" target="_blank">打开上游链接 <ExternalLink/></a></footer>
  </aside></div>
</template>
