<script setup>
import {computed,onBeforeUnmount,onMounted,ref} from 'vue'
import {RefreshCw,CircleAlert,GitPullRequest,Bug} from 'lucide-vue-next'
import fallback from './snapshot.json'
import ReviewBoard from './features/review/ReviewBoard.vue'
import BugBoard from './features/bug/BugBoard.vue'

const staticMode=import.meta.env.VITE_STATIC_DATA==='true'
function hashTask(){return /^#(bug-|bugtask-)/.test(location.hash)?'bug':'review'}
const state=ref(fallback),task=ref(hashTask())
const loading=ref(false),online=ref(true),error=ref(''),updated=ref(new Date(fallback.time?.lab||fallback.time?.bugs||Date.now()))
let timer
const reviewStats=computed(()=>({issues:(state.value.lab||[]).length}))
const bugStats=computed(()=>({bugs:(state.value.bugs||[]).length,tasks:(state.value.bugTasks||[]).length}))
function date(value){return new Intl.DateTimeFormat('zh-CN',{month:'2-digit',day:'2-digit',hour:'2-digit',minute:'2-digit'}).format(new Date(value))}
function switchTask(next){
  task.value=next
  if(location.hash)history.replaceState(null,'',location.pathname+location.search)
}
function onHashChange(){
  const next=hashTask()
  if(next!==task.value&&location.hash)task.value=next
}
async function refresh(force=false){
  loading.value=true
  try{
    const endpoint=staticMode?`./state.json?v=${Date.now()}`:'/api/state'+(force?'?refresh=1':'')
    const res=await fetch(endpoint,{cache:'no-store'}),value=await res.json()
    if(!res.ok)throw new Error(value.error||'同步失败')
    state.value=value;updated.value=new Date(value.time?.lab||value.time?.bugs||Date.now());online.value=true;error.value=''
  }catch(e){online.value=false;error.value=e.message}
  finally{loading.value=false}
}
onMounted(async()=>{await refresh();timer=setInterval(()=>refresh(),staticMode?300_000:20_000);window.addEventListener('hashchange',onHashChange)})
onBeforeUnmount(()=>{clearInterval(timer);window.removeEventListener('hashchange',onHashChange)})
</script>

<template>
  <header><div><span class="eyebrow">XiangShanLab · ACT4</span><h1>ACT4 任务平台</h1><p>PR 评审与 Bug 分析任务的规划与执行状态</p></div><div class="sync"><span :class="['dot',online?'ok':'bad']"></span>{{online?(staticMode?'每 30 分钟更新':'实时同步'):'离线快照'}} · {{date(updated)}}<span class="sync-help"><button aria-describedby="sync-tip" @click="refresh(true)" :disabled="loading"><RefreshCw :class="{spin:loading}"/>刷新</button><span id="sync-tip" role="tooltip">{{staticMode?'读取 Actions 最近生成的快照。上游 PR、XiangShanLab 任务和 Bug 记录每 30 分钟更新一次。':'立即通过服务端刷新上游 PR、XiangShanLab 任务和 Bug 记录。'}}只读，不会修改 GitHub。</span></span></div></header>
  <div class="app-shell">
    <nav class="task-nav" aria-label="ACT4 任务类型"><span>任务类型</span><button :class="{active:task==='review'}" @click="switchTask('review')"><GitPullRequest/><span><strong>PR Review</strong><small>上游评审任务</small></span><b>{{reviewStats.issues}}</b></button><button :class="{active:task==='bug'}" @click="switchTask('bug')"><Bug/><span><strong>Bug 分析</strong><small>复现与任务进度</small></span><b>{{bugStats.tasks}}</b></button></nav>
    <main>
      <div v-if="error" class="notice"><CircleAlert/>数据刷新失败：{{error}}。当前保留最近快照。</div>
      <ReviewBoard v-if="task==='review'" :state="state"/>
      <BugBoard v-else :state="state"/>
    </main>
  </div>
</template>
