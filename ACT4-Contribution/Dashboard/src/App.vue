<script setup>
import {computed,onBeforeUnmount,onMounted,ref,watch} from 'vue'
import {RefreshCw,CircleAlert,GitPullRequest,Bug} from 'lucide-vue-next'
import fallback from './snapshot.json'
import ReviewBoard from './features/review/ReviewBoard.vue'
import BugBoard from './features/bug/BugBoard.vue'
import { BUG_TASK_LABEL } from './features/bug/source.js'

const staticMode=import.meta.env.VITE_STATIC_DATA==='true'
function hashTask(){return /^#bugtask-/.test(location.hash)?'bug':'review'}
const state=ref(fallback),task=ref(hashTask())
const loading=ref(false),online=ref(true),error=ref('')
const hasBugApi = ref(!staticMode)
const liveBugs = computed(() => task.value === 'bug' && hasBugApi.value)
const bugData = ref(null)
const bugState = computed(() => bugData.value || state.value)
const staleBugTasks = ref(false)
const updated = computed(() => task.value === 'bug' ? bugState.value.time?.bugs : state.value.time?.lab)
const syncLabel = computed(() => {
  if (!online.value) return '离线快照'
  if (liveBugs.value) return '每 20 秒检查源库'
  return staticMode ? '每 10 分钟更新' : '实时同步'
})
let timer, request
const reviewStats=computed(()=>({issues:(state.value.lab||[]).length}))
const bugStats=computed(()=>({tasks:(bugState.value.bugTasks||[]).length}))
function date(value){return new Intl.DateTimeFormat('zh-CN',{month:'2-digit',day:'2-digit',hour:'2-digit',minute:'2-digit'}).format(new Date(value))}
function switchTask(next){
  task.value=next
  if(location.hash)history.replaceState(null,'',location.pathname+location.search)
}
function onHashChange(){
  const next=hashTask()
  if(next!==task.value&&location.hash)task.value=next
}
async function refresh(force = false) {
  const bugsOnly = liveBugs.value
  const controller = new AbortController()
  request = controller
  loading.value = true
  try {
    const endpoint = bugsOnly
      ? '/api/state?scope=bugs' + (force ? '&refresh=1' : '')
      : staticMode ? `./state.json?v=${Date.now()}` : '/api/state' + (force ? '?refresh=1' : '')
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
function startSync() {
  clearInterval(timer)
  request?.abort()
  refresh()
  timer = setInterval(() => {
    if (!loading.value) refresh()
  }, staticMode && !liveBugs.value ? 300_000 : 20_000)
}
watch(liveBugs, startSync)
onMounted(() => {
  startSync()
  window.addEventListener('hashchange', onHashChange)
})
onBeforeUnmount(() => {
  clearInterval(timer)
  request?.abort()
  window.removeEventListener('hashchange', onHashChange)
})
</script>

<template>
  <header><div><span class="eyebrow">XiangShanLab · ACT4</span><h1>ACT4 任务平台</h1><p>PR 评审与 Bug 分析任务的规划与执行状态</p></div>
    <div class="sync">
      <span :class="['dot',online?'ok':'bad']"></span>{{syncLabel}}<template v-if="updated"> · {{date(updated)}}</template>
      <span class="sync-help">
        <button aria-describedby="sync-tip" @click="refresh(true)" :disabled="loading"><RefreshCw :class="{spin:loading}"/>刷新</button>
        <span id="sync-tip" role="tooltip">
          <template v-if="liveBugs">立即检查 XiangShanLab 的 master 分支和 {{ BUG_TASK_LABEL }} 任务。香山新 Issue 收录到 xiangshan-bugs-src 后才会显示。</template>
          <template v-else>{{staticMode?'读取 Actions 最近生成的快照。上游 PR、XiangShanLab 任务和上游源库每 10 分钟更新一次。':'立即通过服务端刷新上游 PR、XiangShanLab 任务和上游源库。'}}只读，不会修改 GitHub。</template>
        </span>
      </span>
    </div>
  </header>
  <div class="app-shell">
    <nav class="task-nav" aria-label="ACT4 任务类型"><span>任务类型</span><button :class="{active:task==='review'}" @click="switchTask('review')"><GitPullRequest/><span><strong>PR Review</strong><small>上游评审任务</small></span><b>{{reviewStats.issues}}</b></button><button :class="{active:task==='bug'}" @click="switchTask('bug')"><Bug/><span><strong>Bug 分析</strong><small>复现与任务进度</small></span><b>{{bugStats.tasks}}</b></button></nav>
    <main>
      <div v-if="error" class="notice"><CircleAlert/>数据刷新失败：{{error}}。当前保留最近快照。</div>
      <div v-else-if="liveBugs && staleBugTasks" class="notice"><CircleAlert/>源库已更新，{{ BUG_TASK_LABEL }} 任务查询失败，任务进度沿用上次结果。</div>
      <ReviewBoard v-if="task==='review'" :state="state"/>
      <BugBoard v-else :state="bugState"/>
    </main>
  </div>
</template>
