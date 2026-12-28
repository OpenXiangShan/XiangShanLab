<script setup>
import {computed,onBeforeUnmount,onMounted,ref,watch} from 'vue'
import {CircleAlert,GitPullRequest,Bug,ListTodo,Cpu} from 'lucide-vue-next'
import fallback from './snapshot.json'
import ReviewBoard from './features/review/ReviewBoard.vue'
import BugBoard from './features/bug/BugBoard.vue'
import TodoBoard from './features/todo/TodoBoard.vue'
import Act4Board from './features/act4/Act4Board.vue'
import { BUG_TASK_LABEL } from './features/bug/source.js'

const staticMode=import.meta.env.VITE_STATIC_DATA==='true'
function hashTask(){return /^#bugtask-/.test(location.hash)?'bug':/^#todo-/.test(location.hash)?'todo':/^#act4(?:-|$)/.test(location.hash)?'act4':'review'}
const state=ref(fallback),task=ref(hashTask())
const loading=ref(false),online=ref(true),error=ref('')
const hasBugApi = ref(!staticMode)
const liveBugs = computed(() => task.value === 'bug' && hasBugApi.value)
const bugData = ref(null)
const bugState = computed(() => bugData.value || state.value)
const act4Live = ref(null)
const act4State = computed(() => act4Live.value || state.value.act4 || {meta:{},summary:{total:0,passed:0,failed:0,timeout:0,error:0,running:0,pending:0},tests:[]})
const staleBugTasks = ref(false)
const updated = computed(() => task.value === 'bug' ? (bugState.value.time?.bugTasks || bugState.value.time?.bugs) : task.value === 'todo' ? state.value.time?.todoTasks : task.value === 'act4' ? act4State.value.meta?.updatedAt : state.value.time?.lab)
const syncLabel = computed(() => {
  if (!online.value) return '离线快照'
  if (task.value === 'act4') return staticMode ? 'Git 快照 · 最近一次 ACT4 测试结果' : 'XiangShan kmhv2 测试结果实时刷新 · 每 5 秒检查'
  return task.value === 'todo' ? '仓库任务每 30 秒检查 · 上游参考信息使用已提交快照' : '仓库任务每 30 秒检查 · 外部数据每 30 分钟更新'
})
let timer, request, act4Timer, act4Request
const reviewStats=computed(()=>({issues:(state.value.lab||[]).length}))
const bugStats=computed(()=>({tasks:(bugState.value.bugTasks||[]).length}))
const todoStats=computed(()=>({items:(state.value.todos?.community||[]).length}))
const act4Stats=computed(()=>({total:act4State.value.summary?.total ?? (act4State.value.tests||[]).length}))
function date(value){return new Intl.DateTimeFormat('zh-CN',{month:'2-digit',day:'2-digit',hour:'2-digit',minute:'2-digit'}).format(new Date(value))}
function switchTask(next){
  task.value=next
  if(location.hash)history.replaceState(null,'',location.pathname+location.search)
}
function onHashChange(){
  const next=hashTask()
  if(next!==task.value&&location.hash)task.value=next
}
async function refresh() {
  const bugsOnly = liveBugs.value
  const controller = new AbortController()
  request = controller
  loading.value = true
  try {
    const endpoint = bugsOnly
      ? '/api/state?scope=bugs'
      : staticMode ? `./state.json?v=${Date.now()}` : '/api/state'
    const res = await fetch(endpoint, {cache: 'no-store', signal: controller.signal})
    const value = await res.json()
    if (controller.signal.aborted) return
    if (!res.ok) throw new Error(value.error || '同步失败')
    if (bugsOnly) {
      staleBugTasks.value = value.bugTasks === null
      bugData.value = {...value, bugTasks: value.bugTasks ?? bugState.value.bugTasks}
    } else {
      state.value = value
      if (!staticMode) bugData.value = null
      if (res.headers.get('X-Bug-Api') === '1') hasBugApi.value = true
    }
    online.value = true
    error.value = ''
  } catch (e) {
    if (controller.signal.aborted) return
    online.value = false
    error.value = e.message
  } finally {
    if (request === controller) loading.value = false
  }
}
async function refreshAct4() {
  if (staticMode || task.value !== 'act4') return
  const controller = new AbortController()
  act4Request = controller
  try {
    const res = await fetch('/api/act4', {cache: 'no-store', signal: controller.signal})
    const value = await res.json()
    if (controller.signal.aborted) return
    if (!res.ok) throw new Error(value.error || '同步失败')
    act4Live.value = value
    online.value = true
  } catch (e) {
    if (controller.signal.aborted) return
    online.value = false
  } finally {
    if (act4Request === controller) act4Request = null
  }
}
function stopAct4Sync() {
  clearInterval(act4Timer)
  act4Request?.abort()
}
function startAct4Sync() {
  stopAct4Sync()
  if (staticMode || task.value !== 'act4') return
  refreshAct4()
  act4Timer = setInterval(() => {
    if (!act4Request) refreshAct4()
  }, 5_000)
}
function startSync() {
  clearInterval(timer)
  request?.abort()
  refresh()
  timer = setInterval(() => {
    if (!loading.value) refresh()
  }, 30_000)
  startAct4Sync()
}
watch(liveBugs, startSync)
watch(task, next => {
  if (next === 'act4') startAct4Sync()
  else stopAct4Sync()
})
onMounted(() => {
  startSync()
  window.addEventListener('hashchange', onHashChange)
})
onBeforeUnmount(() => {
  clearInterval(timer)
  request?.abort()
  stopAct4Sync()
  window.removeEventListener('hashchange', onHashChange)
})
</script>

<template>
  <header><div><span class="eyebrow">XiangShanLab · ACT4</span><h1>ACT4 任务平台</h1><p>PR 评审、Bug 分析、TODO 与 ACT4 测试的规划和执行状态</p></div>
    <div class="sync">
      <span :class="['dot',online?'ok':'bad']"></span>{{syncLabel}}<template v-if="updated"> · {{date(updated)}}</template>
    </div>
  </header>
  <div class="app-shell">
  <nav class="task-nav" aria-label="ACT4 任务类型"><span>任务类型</span><button :class="{active:task==='review'}" @click="switchTask('review')"><GitPullRequest/><span><strong>PR Review</strong><small>上游评审任务</small></span><b>{{reviewStats.issues}}</b></button><button :class="{active:task==='bug'}" @click="switchTask('bug')"><Bug/><span><strong>Bug 分析</strong><small>复现与任务进度</small></span><b>{{bugStats.tasks}}</b></button><button :class="{active:task==='todo'}" @click="switchTask('todo')"><ListTodo/><span><strong>TODO</strong><small>社区与代码待办</small></span><b>{{todoStats.items}}</b></button><button :class="{active:task==='act4'}" @click="switchTask('act4')"><Cpu/><span><strong>ACT4 测试</strong><small>XiangShan kmhv2</small></span><b>{{act4Stats.total}}</b></button></nav>
    <main>
      <div v-if="error" class="notice"><CircleAlert/>数据刷新失败：{{error}}。当前保留最近快照。</div>
      <div v-else-if="liveBugs && staleBugTasks" class="notice"><CircleAlert/>源库已更新，{{ BUG_TASK_LABEL }} 任务查询失败，任务进度沿用上次结果。</div>
      <ReviewBoard v-if="task==='review'" :state="state"/>
      <BugBoard v-else-if="task==='bug'" :state="bugState"/>
      <TodoBoard v-else-if="task==='todo'" :state="state"/>
      <Act4Board v-else :state="act4State"/>
    </main>
  </div>
</template>
