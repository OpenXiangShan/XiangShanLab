<script setup>
import {computed,onBeforeUnmount,onMounted,ref,watch} from 'vue'
import {Search,ChevronRight,ExternalLink,Cpu,ClipboardList,Database,BarChart3,Settings} from 'lucide-vue-next'
import Act4Pager from './Act4Pager.vue'
import Act4Analysis from './Act4Analysis.vue'
import Act4Build from './Act4Build.vue'
import Act4TestDrawer from './Act4TestDrawer.vue'
import Act4CategoryDrawer from './Act4CategoryDrawer.vue'
import {fetchAct4Analysis} from './source.js'

const props=defineProps({state:{type:Object,required:true}})
const meta=computed(()=>props.state.meta||{})
const tests=computed(()=>props.state.tests||[])
const summary=computed(()=>props.state.summary||{total:tests.value.length,passed:0,failed:0,timeout:0,error:0,running:0,pending:0,finished:0})
const compare=new Intl.Collator('en').compare
const suites=computed(()=>[...new Set(tests.value.map(item=>item.suite))].sort(compare))

const statusLabels={passed:'通过',failed:'失败',timeout:'超时',error:'异常',running:'运行中',pending:'待运行'}
const statusRank={failed:0,timeout:1,error:2,running:3,pending:4,passed:5}
const staticMode=import.meta.env.VITE_STATIC_DATA==='true'
const view=ref('tests')
const query=ref(''),statusFilter=ref('all'),suiteFilter=ref('all')
const selectedId=ref(null),selectedCategoryId=ref(null)
const analysis=ref(null),analysisLoading=ref(false),analysisError=ref('')

const selected=computed(()=>selectedId.value ? tests.value.find(test=>test.id===selectedId.value) : null)
const selectedCategory=computed(()=>selectedCategoryId.value ? (analysis.value?.categories||[]).find(c=>c.id===selectedCategoryId.value) : null)
const testIndexById=computed(()=>new Map(Object.entries(analysis.value?.testIndex||{})))

function entryFor(test){return testIndexById.value.get(test.id)}

async function loadAnalysis(){
  analysisLoading.value=true;analysisError.value=''
  try{analysis.value=await fetchAct4Analysis()}catch(e){analysisError.value=e.message}
  finally{analysisLoading.value=false}
}

const suiteRows=computed(()=>{
  const map=new Map()
  for(const test of tests.value){
    const suite=test.suite||'root'
    if(!map.has(suite))map.set(suite,{suite,total:0,passed:0,failed:0,timeout:0,error:0,running:0,pending:0})
    const row=map.get(suite)
    row.total+=1
    row[Object.hasOwn(row,test.status)?test.status:'error']+=1
  }
  return [...map.values()]
    .map(row=>({...row,passRate:row.total?row.passed/row.total:0}))
    .sort((a,b)=>compare(a.suite,b.suite))
})
const sortedTests=computed(()=>tests.value.slice().sort((a,b)=>
  (statusRank[a.status]??9)-(statusRank[b.status]??9)||compare(a.path,b.path)))
const testRows=computed(()=>{
  const q=query.value.trim().toLowerCase()
  const status=statusFilter.value,suite=suiteFilter.value
  if(!q&&status==='all'&&suite==='all')return sortedTests.value
  return sortedTests.value.filter(test=>{
    if(status!=='all'&&test.status!==status)return false
    if(suite!=='all'&&test.suite!==suite)return false
    if(!q)return true
    const entry=entryFor(test)
    return `${test.id} ${test.path} ${test.suite} ${test.message||''} ${entry?.categoryName||''} ${entry?.responsibility||''}`.toLowerCase().includes(q)
  })
})
const pageSize=200
const page=ref(1),toolbar=ref(null)
const pages=computed(()=>Math.max(1,Math.ceil(testRows.value.length/pageSize)))
const visibleRows=computed(()=>testRows.value.slice((page.value-1)*pageSize,page.value*pageSize))
watch([query,statusFilter,suiteFilter],()=>{page.value=1})
watch(()=>view.value==='tests'?pages.value:null,total=>{if(total&&page.value>total)page.value=total})
const stats=computed(()=>({
  total:summary.value.total??tests.value.length,
  passed:summary.value.passed??0,
  failed:summary.value.failed??0,
  timeout:summary.value.timeout??0,
  error:summary.value.error??0,
  running:summary.value.running??0,
  pending:summary.value.pending??0,
  finished:summary.value.finished??0,
  passRate:summary.value.total?summary.value.passed/summary.value.total:0,
  finishedPassRate:summary.value.finished?summary.value.passed/summary.value.finished:0,
}))
const running=computed(()=>['running','building'].includes(meta.value.phase))
const revision=computed(()=>meta.value.revision||'')

function percent(value){return `${(value*100).toFixed(1)}%`}
function duration(sec){
  if(sec==null||!Number.isFinite(sec))return '—'
  if(sec<60)return `${sec.toFixed(1)}s`
  const m=Math.floor(sec/60),s=Math.round(sec%60)
  return s?`${m}m ${s}s`:`${m}m`
}
const numberFormat=new Intl.NumberFormat('zh-CN')
function count(value){return value==null?'—':numberFormat.format(value)}
const dateFormat=new Intl.DateTimeFormat('zh-CN',{month:'2-digit',day:'2-digit',hour:'2-digit',minute:'2-digit',second:'2-digit'})
function date(value){
  if(!value)return '—'
  const parsed=new Date(value)
  return Number.isNaN(parsed.getTime())?'—':dateFormat.format(parsed)
}
const viewHashes={tests:'#act4-tests',suites:'#act4-suites',analysis:'#act4-analysis',build:'#act4-build'}
function currentViewHash(){return viewHashes[view.value]||'#act4-tests'}
function readHash(){
  const hash=location.hash
  const testId=hash.match(/^#act4-test-(.+)$/)?.[1]
  const categoryId=hash.match(/^#act4-category-(.+)$/)?.[1]
  if(testId){
    try{selectedId.value=decodeURIComponent(testId)}catch{selectedId.value=null}
    selectedCategoryId.value=null
    view.value='tests'
    return
  }
  if(categoryId){
    try{selectedCategoryId.value=decodeURIComponent(categoryId)}catch{selectedCategoryId.value=null}
    selectedId.value=null
    view.value='analysis'
    return
  }
  selectedId.value=null;selectedCategoryId.value=null
  view.value=hash.startsWith('#act4-suites')?'suites':hash.startsWith('#act4-analysis')?'analysis':hash.startsWith('#act4-build')?'build':'tests'
}
readHash()
onMounted(()=>{window.addEventListener('hashchange',readHash);loadAnalysis()})
onBeforeUnmount(()=>window.removeEventListener('hashchange',readHash))
function switchView(next){
  view.value=next;selectedId.value=null;selectedCategoryId.value=null
  history.replaceState(null,'',viewHashes[next]||'#act4-tests')
}
function openSuite(name){
  suiteFilter.value=name;statusFilter.value='all';query.value='';page.value=1
  switchView('tests')
}
function open(test){
  selectedCategoryId.value=null
  selectedId.value=test.id
  history.replaceState(null,'',`#act4-test-${encodeURIComponent(test.id)}`)
}
function openTestById(id){
  const test=tests.value.find(t=>t.id===id)
  if(test)open(test)
}
function close(){
  selectedId.value=null
  history.replaceState(null,'',currentViewHash())
}
function openCategory(catOrId){
  const id=typeof catOrId==='string'?catOrId:catOrId?.id
  if(!id)return
  selectedId.value=null
  selectedCategoryId.value=id
  history.replaceState(null,'',`#act4-category-${encodeURIComponent(id)}`)
}
function closeCategory(){
  selectedCategoryId.value=null
  history.replaceState(null,'',currentViewHash())
}
</script>

<template>
  <div class="task-heading"><div><span class="eyebrow">当前任务</span><h2>ACT4 测试</h2><p>用 XiangShan KMHv2 运行 riscv-arch-test act4 的自检程序，实时跟踪是否通过 ACT 测试，并查看失败/异常用例的分析与证据。</p></div></div>
  <div v-if="running" class="notice act4-running-notice"><Cpu/>{{staticMode?'快照中的测试正在运行':'测试正在运行'}}（{{meta.phase}}），{{staticMode?'当前为 Git 快照，不是实时状态':'结果每 5 秒刷新'}}；已完成 {{stats.finished}} / {{stats.total}}。</div>
  <section class="metrics act4-metrics">
    <article><b>{{stats.total}}</b><span>ACT4 用例</span></article>
    <article><b>{{stats.passed}}</b><span>通过</span></article>
    <article><b>{{stats.failed}}</b><span>失败</span></article>
    <article><b>{{stats.timeout}}</b><span>超时</span></article>
    <article><b>{{stats.error}}</b><span>异常</span></article>
    <article><b>{{stats.running+stats.pending}}</b><span>待完成</span></article>
  </section>
  <section class="source-summary act4-source-summary">
    <span>配置 <b>{{meta.config||'xiangshan-kmhv2'}}</b></span>
    <span>已完成通过率 <b>{{stats.finished?percent(stats.finishedPassRate):'—'}}</b></span>
    <span>全量通过率 <b>{{stats.total?percent(stats.passRate):'—'}}</b></span>
    <span>emu <b>{{meta.emulatorCommit?meta.emulatorCommit.slice(0,8):'—'}}</b></span>
    <span v-if="meta.nemuRefCommit">NEMU (difftest) <b>{{meta.nemuRefCommit.slice(0,8)}}</b></span>
    <span v-if="meta.difftestCommit">Difftest <b>{{meta.difftestCommit.slice(0,8)}}</b></span>
    <span>构建时间 <b>{{date(meta.emulatorBuiltAt)}}</b></span>
    <span>更新时间 <b>{{date(meta.updatedAt)}}</b></span>
    <a v-if="revision" class="source-link" :href="`${meta.repository||'https://github.com/riscv/riscv-arch-test'}/tree/${revision}`" target="_blank" :title="'查看 riscv-arch-test 提交 ' + revision">act4 · {{revision.slice(0,8)}} <ExternalLink/></a>
  </section>
  <nav class="view-tabs" aria-label="ACT4 测试视图">
    <button :class="{active:view==='tests'}" @click="switchView('tests')"><ClipboardList/>测试用例 <span>{{tests.length}}</span></button>
    <button :class="{active:view==='suites'}" @click="switchView('suites')"><Database/>套件汇总 <span>{{suites.length}}</span></button>
    <button :class="{active:view==='analysis'}" @click="switchView('analysis')"><BarChart3/>分析结果 <span>{{analysis?.failOrErrorCount??(stats.failed+stats.error)}}</span></button>
    <button :class="{active:view==='build'}" @click="switchView('build')"><Settings/>编译配置</button>
  </nav>

  <template v-if="view==='tests'">
    <section ref="toolbar" class="toolbar act4-toolbar">
      <label class="search"><Search/><input v-model="query" placeholder="搜索用例名、路径、套件、结果信息或分析分类"></label>
      <select v-model="statusFilter" aria-label="测试状态"><option value="all">全部状态</option><option v-for="(label,key) in statusLabels" :key="key" :value="key">{{label}}</option></select>
      <select v-model="suiteFilter" aria-label="套件"><option value="all">全部套件</option><option v-for="name in suites" :key="name" :value="name">{{name}}</option></select>
      <span class="count"><template v-if="pages>1">{{(page-1)*pageSize+1}}–{{Math.min(page*pageSize,testRows.length)}} / </template>{{testRows.length}} 项</span>
      <Act4Pager v-if="pages>1" v-model="page" :pages="pages"/>
    </section>
    <section v-if="testRows.length" class="table-wrap act4-test-table"><table><thead><tr><th>测试用例</th><th>状态</th><th>分析</th><th>套件</th><th>耗时</th><th>周期</th><th>结果信息</th><th></th></tr></thead><tbody>
      <tr v-for="test in visibleRows" :key="test.id" v-memo="[test,entryFor(test)]" @click="open(test)">
        <td><strong>{{test.id.split('/').at(-1)}}</strong><small>{{test.path}}</small></td>
        <td><span :class="['tag','act4-status-'+test.status]">{{statusLabels[test.status]||test.status}}</span></td>
        <td>
          <template v-if="entryFor(test)">
            <span :class="['tag','act4-resp-'+(entryFor(test).responsibilityKind)]">{{entryFor(test).responsibility}}</span>
            <small>{{entryFor(test).categoryName}}</small>
          </template>
          <span v-else class="muted">—</span>
        </td>
        <td>{{test.suite}}</td>
        <td>{{duration(test.durationSec)}}</td>
        <td>{{count(test.cycles)}}</td>
        <td><small class="act4-message">{{test.message||'—'}}</small></td>
        <td><ChevronRight/></td>
      </tr>
    </tbody></table></section>
    <p v-else class="empty">{{tests.length?'没有符合条件的测试用例':'尚无 ACT4 测试结果。运行 ~/act4-xs/run_act4.py 后会在此显示。'}}</p>
    <Act4Pager v-if="pages>1" v-model="page" :pages="pages" @update:model-value="toolbar.scrollIntoView()"/>
  </template>

  <template v-else-if="view==='suites'">
    <section v-if="suiteRows.length" class="table-wrap act4-summary-table"><table><thead><tr><th>套件</th><th>总数</th><th>通过</th><th>失败</th><th>超时</th><th>异常</th><th>待完成</th><th>通过率</th><th></th></tr></thead><tbody>
      <tr v-for="row in suiteRows" :key="row.suite" @click="openSuite(row.suite)">
        <td><strong>{{row.suite}}</strong></td>
        <td>{{row.total}}</td>
        <td>{{row.passed}}</td>
        <td>{{row.failed}}</td>
        <td>{{row.timeout}}</td>
        <td>{{row.error}}</td>
        <td>{{row.running+row.pending}}</td>
        <td>{{row.total?percent(row.passRate):'—'}}</td>
        <td><ChevronRight/></td>
      </tr>
    </tbody></table></section>
    <p v-else class="empty">尚无 ACT4 测试结果。运行测试脚本后可按套件查看通过率。</p>
    <p class="flow-note">点击套件可筛选并查看该套件下的全部测试用例。</p>
  </template>

  <template v-else-if="view==='analysis'">
    <Act4Analysis :analysis="analysis" :loading="analysisLoading" :error="analysisError" @open-category="openCategory"/>
  </template>

  <template v-else>
    <Act4Build :analysis="analysis" :meta="meta"/>
  </template>

  <Act4TestDrawer v-if="selected" :test="selected" :meta="meta" :catalog="analysis" @close="close" @open-category="openCategory"/>
  <Act4CategoryDrawer v-if="selectedCategory" :category="selectedCategory" :tests="tests" @close="closeCategory" @open-test="openTestById"/>
</template>
