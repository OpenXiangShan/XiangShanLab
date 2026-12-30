<script setup>
import {computed,ref,watch} from 'vue'
import {X,ExternalLink,Download,FileText,BookOpen,FlaskConical,Cpu,Code2} from 'lucide-vue-next'
import Act4CategoryContent from './Act4CategoryContent.vue'
import {artifactUrl,fetchArtifactJson,fetchArtifactText,fetchGzipText,downloadGzipFile} from './source.js'

const props=defineProps({
  test:{type:Object,required:true},
  meta:{type:Object,default:()=>({})},
  catalog:{type:Object,default:null},
})
const emit=defineEmits(['close','open-category'])

const statusLabels={passed:'通过',failed:'失败',timeout:'超时',error:'异常',running:'运行中',pending:'待运行'}
const detail=ref(null)
const detailLoading=ref(false)
const detailError=ref('')
const tab=ref('analysis')
const sourceText=ref(''),disasmText=ref('')
const sourceLoading=ref(false),disasmLoading=ref(false)
const sourceError=ref(''),disasmError=ref('')
const reproText=ref(''),reproLoading=ref(false),reproError=ref('')
const reportName=ref(''),reportText=ref(''),reportLoading=ref(false),reportError=ref('')

const entry=computed(()=>props.catalog?.testIndex?.[props.test.id])
const detailPath=computed(()=>entry.value?.detailPath||'')
const category=computed(()=>{
  const id=detail.value?.categoryId||entry.value?.categoryId
  return props.catalog?.categories?.find(item=>item.id===id)||null
})
const hasEvidence=computed(()=>Boolean(detailPath.value))
const tabs=computed(()=>hasEvidence.value
  ?[
    {key:'analysis',label:'分析结论'},
    {key:'run',label:'执行结果'},
    {key:'artifacts',label:'程序与产物'},
    {key:'evidence',label:'波形与手册'},
    {key:'log',label:'日志'},
  ]
  :[{key:'run',label:'运行信息'},{key:'log',label:'日志片段'}])

function duration(sec){
  if(sec==null||!Number.isFinite(sec))return '—'
  if(sec<60)return `${sec.toFixed(1)}s`
  const m=Math.floor(sec/60),s=Math.round(sec%60)
  return s?`${m}m ${s}s`:`${m}m`
}
const numberFormat=new Intl.NumberFormat('zh-CN')
function count(value){return value==null?'—':numberFormat.format(value)}
function bytes(value){
  if(value==null||!Number.isFinite(value))return '—'
  if(value<1024)return `${value} B`
  if(value<1024*1024)return `${(value/1024).toFixed(1)} KB`
  return `${(value/1024/1024).toFixed(2)} MB`
}
const dateFormat=new Intl.DateTimeFormat('zh-CN',{month:'2-digit',day:'2-digit',hour:'2-digit',minute:'2-digit',second:'2-digit'})
function date(value){
  if(!value)return '—'
  const parsed=new Date(value)
  return Number.isNaN(parsed.getTime())?'—':dateFormat.format(parsed)
}
const revision=computed(()=>props.meta.revision||'')

const xs=computed(()=>detail.value?.results?.xs||{
  status:props.test.status,
  failureType:props.test.failureType,
  message:props.test.message,
  durationSec:props.test.durationSec,
  cycles:props.test.cycles,
  instructions:props.test.instructions,
  tool:'自建 XiangShan KMHv2 emu',
})
const spike=computed(()=>detail.value?.results?.spike||null)
const nemu=computed(()=>detail.value?.results?.nemu||null)
const spikeStatusLabel=computed(()=>{
  const s=spike.value?.status
  return {passed:'通过',failed:'失败',unsupported:'不支持',timeout:'超时',error:'异常',unavailable:'无数据'}[s]||s||'—'
})
const nemuStatusLabel=computed(()=>{
  const s=nemu.value?.status
  return {mismatch:'REF / DUT 不一致', 'match-dut':'与 DUT 一致', unknown:'未解析'}[s]||s||'—'
})

const artifactRows=computed(()=>{
  const arts=detail.value?.artifacts
  if(!arts)return []
  const base=props.test.id.split('/').at(-1)
  const rows=[]
  for(const [key,art] of [['source',arts.source],['disasm',arts.disasm],['elf',arts.elf],['bin',arts.bin],['repro',arts.repro]]){
    if(!art)continue
    const filename=key==='source'?`${base}.S`:key==='disasm'?`${base}.disasm.txt`:key==='elf'?`${base}.elf`:key==='bin'?`${base}.bin`:`repro-${base}.sh`
    rows.push({key,art,filename})
  }
  return rows
})

function resetDetailState(){
  detail.value=null
  detailError.value=''
  sourceText.value='';disasmText.value=''
  sourceError.value='';disasmError.value=''
  sourceLoading.value=false;disasmLoading.value=false
  reproText.value='';reproError.value=''
  reproLoading.value=false
  reportName.value='';reportText.value='';reportError.value=''
  reportLoading.value=false
}

watch(detailPath,async path=>{
  resetDetailState()
  tab.value='analysis'
  if(!path){
    if(category.value)tab.value='analysis'
    return
  }
  detailLoading.value=true
  try{
    detail.value=await fetchArtifactJson(path)
    if(tab.value==='artifacts'){ensureText('source');ensureRepro()}
  }catch(e){
    detailError.value=e.message
  }finally{
    detailLoading.value=false
  }
},{immediate:true})

async function ensureText(kind){
  if(!detail.value)return
  const art=detail.value.artifacts?.[kind]
  if(!art?.path)return
  if(kind==='source'){
    if(sourceText.value||sourceLoading.value)return
    sourceLoading.value=true;sourceError.value=''
    try{sourceText.value=await fetchGzipText(art.path)}catch(e){sourceError.value=e.message}finally{sourceLoading.value=false}
  }else if(kind==='disasm'){
    if(disasmText.value||disasmLoading.value)return
    disasmLoading.value=true;disasmError.value=''
    try{disasmText.value=await fetchGzipText(art.path)}catch(e){disasmError.value=e.message}finally{disasmLoading.value=false}
  }
}
async function ensureRepro(){
  if(!detail.value)return
  const art=detail.value.artifacts?.repro
  if(!art?.path||reproText.value||reproLoading.value)return
  reproLoading.value=true;reproError.value=''
  try{reproText.value=await fetchArtifactText(art.path)}catch(e){reproError.value=e.message}finally{reproLoading.value=false}
}
watch(tab,next=>{
  if(!detail.value)return
  if(next==='artifacts'){ensureText('source');ensureRepro()}
  if(next==='log'){/* no lazy load needed */}
})

async function downloadArtifact(row){
  try{
    if(row.key==='repro'){
      const text=await fetchArtifactText(row.art.path)
      const url=URL.createObjectURL(new Blob([text],{type:'text/x-shellscript;charset=utf-8'}))
      const link=document.createElement('a');link.href=url;link.download=row.filename;link.click();URL.revokeObjectURL(url)
    }else{
      await downloadGzipFile(row.art.path,row.filename)
    }
  }catch(e){
    window.open(artifactUrl(row.art.path),'_blank')
  }
}
async function downloadLog(){
  const text=(detail.value?.log ?? props.test.logTail ?? '')
  if(!text)return
  const url=URL.createObjectURL(new Blob([text],{type:'text/plain;charset=utf-8'}))
  const link=document.createElement('a');link.href=url;link.download=`${props.test.id.split('/').at(-1)}.log`;link.click();URL.revokeObjectURL(url)
}
async function openReport(rel){
  reportName.value=rel
  reportLoading.value=true;reportError.value='';reportText.value=''
  try{reportText.value=await fetchArtifactText(rel)}catch(e){reportError.value=e.message}finally{reportLoading.value=false}
}
</script>

<template>
  <div class="overlay" @click.self="emit('close')"><aside class="act4-drawer act4-test-drawer">
    <div class="drawer-head">
      <div><span class="eyebrow">{{test.suite}} · ACT4 测试用例</span><h2>{{test.id.split('/').at(-1)}}</h2></div>
      <button class="icon" aria-label="关闭测试详情" @click="emit('close')"><X/></button>
    </div>
    <div class="facts">
      <span><b><span :class="['tag','act4-status-'+test.status]">{{statusLabels[test.status]||test.status}}</span></b>状态</span>
      <span><b><span v-if="entry||detail" :class="['tag','act4-resp-'+(entry?.responsibilityKind||detail?.responsibilityKind)]">{{entry?.responsibility||detail?.responsibility}}</span><template v-else>—</template></b>最终责任</span>
      <span><b>{{duration(test.durationSec)}}</b>耗时</span>
    </div>

    <div v-if="hasEvidence" class="act4-category-banner">
      <div><span class="eyebrow">分类</span><strong>{{category?.name||entry?.categoryName||'—'}}</strong><small v-if="category?.confidence">置信度：{{category.confidence}}</small></div>
      <button v-if="category" class="act4-btn-small" @click="emit('open-category',category.id)">查看完整分类分析</button>
    </div>

    <nav v-if="hasEvidence" class="act4-subtabs" aria-label="测试详情视图">
      <button v-for="item in tabs" :key="item.key" :class="{active:tab===item.key}" @click="tab=item.key">{{item.label}}</button>
    </nav>

    <div v-if="detailLoading" class="muted panel">正在加载分析证据…</div>
    <div v-else-if="detailError" class="notice"><X/>分析详情加载失败：{{detailError}}</div>

    <!-- Evidence tabs for failed/error cases -->
    <template v-if="hasEvidence">
      <template v-if="tab==='analysis'">
        <div v-if="category"><Act4CategoryContent :category="category"/></div>
        <div v-else class="muted panel">分析分类未找到。</div>
      </template>

      <template v-else-if="tab==='run'">
        <section>
          <div class="section-title"><h3><Cpu/>XS / emu 执行结果</h3></div>
          <div class="act4-result-card">
            <div class="act4-result-head">
              <span :class="['tag','act4-status-'+xs.status]">{{statusLabels[xs.status]||xs.status}}</span>
              <strong>{{xs.message||'—'}}</strong>
            </div>
            <div class="act4-meta">
              <div><span>自检 / difftest</span><b>{{xs.failureType==='selfcheck'?'failed（自检）':xs.failureType==='difftest'?'error（difftest）':'—'}}</b></div>
              <div><span>周期数</span><b>{{count(xs.cycles)}}</b></div>
              <div><span>指令数</span><b>{{count(xs.instructions)}}</b></div>
              <div><span>耗时</span><b>{{duration(xs.durationSec)}}</b></div>
              <div><span>退出码</span><b>{{xs.returncode??'—'}}</b></div>
              <div><span>工具</span><b>{{xs.tool||'自建 emu'}}</b></div>
            </div>
          </div>
        </section>
        <section v-if="spike">
          <div class="section-title"><h3>Spike 执行结果</h3><span>官方 Spike</span></div>
          <div class="act4-result-card">
            <div class="act4-result-head">
              <span :class="['tag','act4-spike-'+spike.status]">{{spikeStatusLabel}}</span>
              <strong>{{spike.message||'—'}}</strong>
            </div>
            <p v-if="spike.note" class="act4-note">{{spike.note}}</p>
            <div class="act4-meta">
              <div><span>Spike 版本</span><b>{{(spike.commit||'').slice(0,12)||'—'}}</b></div>
              <div><span>耗时</span><b>{{duration(spike.durationSec)}}</b></div>
              <div><span>退出码</span><b>{{spike.returncode??'—'}}</b></div>
              <div><span>结果模式</span><b>{{spike.mode||'—'}}</b></div>
            </div>
          </div>
        </section>
        <section v-if="nemu">
          <div class="section-title"><h3>NEMU ref 执行结果</h3><span>difftest 锁步</span></div>
          <div class="act4-result-card">
            <div class="act4-result-head">
              <span :class="['tag','act4-nemu-'+nemu.status]">{{nemuStatusLabel}}</span>
              <strong>{{nemu.summary||'—'}}</strong>
            </div>
            <p class="act4-note">{{nemu.mode}}</p>
            <p v-if="nemu.categoryNote" class="act4-note"><strong>类别说明：</strong>{{nemu.categoryNote}}</p>
            <div class="act4-meta">
              <div v-if="nemu.abortedAtPc"><span>ABORT PC</span><b>{{nemu.abortedAtPc}}</b></div>
              <div v-if="nemu.instructions"><span>difftest 指令数</span><b>{{nemu.instructions}}</b></div>
              <div v-if="nemu.cycles"><span>difftest 周期</span><b>{{nemu.cycles}}</b></div>
            </div>
            <div v-if="nemu.diffs?.length" class="table-wrap act4-diff-table">
              <table><thead><tr><th>字段</th><th>PC</th><th>NEMU REF（right）</th><th>DUT（wrong）</th></tr></thead><tbody>
                <tr v-for="(d,index) in nemu.diffs" :key="index"><td><strong>{{d.field}}</strong></td><td><code>{{d.pc}}</code></td><td><code>{{d.ref}}</code></td><td><code>{{d.dut}}</code></td></tr>
              </tbody></table>
            </div>
            <pre v-if="nemu.storeMismatch?.length" class="act4-code act4-snippet">{{nemu.storeMismatch.join('\n')}}</pre>
          </div>
        </section>
      </template>

      <template v-else-if="tab==='artifacts'">
        <section>
          <div class="section-title"><h3>程序与产物</h3><span>gzip 压缩存储，点击下载解压后的原始文件</span></div>
          <div class="act4-artifact-list">
            <article v-for="row in artifactRows" :key="row.key" class="act4-artifact-card">
              <div><strong>{{row.art.label||row.key}}</strong><small>{{row.filename}}</small></div>
              <div class="act4-artifact-meta">
                <span>{{bytes(row.art.bytes)}}<template v-if="row.art.gzipBytes"> · gz {{bytes(row.art.gzipBytes)}}</template></span>
                <code v-if="row.art.sha256" :title="row.art.sha256">sha256 {{row.art.sha256.slice(0,16)}}…</code>
              </div>
              <div class="act4-artifact-actions">
                <button class="act4-btn-small" @click="downloadArtifact(row)"><Download/>下载原始文件</button>
                <a v-if="row.key==='repro'" class="act4-plain-link" :href="artifactUrl(row.art.path)" target="_blank" rel="noopener noreferrer">打开脚本</a>
              </div>
            </article>
          </div>
        </section>
        <section>
          <div class="section-title"><h3>复现脚本</h3><span v-if="reproLoading">加载中…</span></div>
          <p v-if="reproError" class="act4-note act4-error">{{reproError}}</p>
          <pre v-if="reproText" class="act4-code">{{reproText}}</pre>
          <p v-else-if="!reproLoading" class="muted panel">复现脚本未加载。</p>
        </section>
        <section>
          <div class="section-title"><h3>源代码 (.S)</h3><button class="act4-btn-small" @click="ensureText('source')"><Download/>{{sourceLoading?'加载中…':'重新加载'}}</button></div>
          <p v-if="sourceError" class="act4-note act4-error">{{sourceError}}</p>
          <pre v-if="sourceText" class="act4-code act4-code-tall">{{sourceText}}</pre>
          <p v-else-if="sourceLoading" class="muted panel">正在解压源代码…</p>
        </section>
        <section>
          <div class="section-title"><h3>反汇编 (objdump -d)</h3><button class="act4-btn-small" @click="ensureText('disasm')"><Code2/>{{disasmLoading?'加载中…':(disasmText?'已加载':'加载反汇编')}}</button></div>
          <p v-if="disasmError" class="act4-note act4-error">{{disasmError}}</p>
          <pre v-if="disasmText" class="act4-code act4-code-tall">{{disasmText}}</pre>
          <p v-else-if="disasmLoading" class="muted panel">正在解压反汇编…</p>
          <p v-else class="muted panel">反汇编约 0.1–3MB，按需加载。</p>
        </section>
      </template>

      <template v-else-if="tab==='evidence'">
        <section v-if="category?.manualCitations?.length">
          <div class="section-title"><h3><BookOpen/>手册引用</h3><span>{{category.manualCitations.length}} 项</span></div>
          <div class="act4-evidence-list">
            <article v-for="(item,index) in category.manualCitations" :key="index" class="act4-evidence-card">
              <div class="act4-evidence-head"><strong>{{item.manual}}</strong><span>{{item.section}}</span></div>
              <blockquote v-if="item.quote" class="act4-quote">{{item.quote}}</blockquote>
              <p v-if="item.note" class="act4-note">{{item.note}}</p>
            </article>
          </div>
        </section>
        <section>
          <div class="section-title"><h3><FlaskConical/>波形证据</h3><span v-if="detail?.wave">{{detail.wave.tag}}</span></div>
          <div v-if="category?.waveform" class="act4-callout">
            <p class="act4-text">{{category.waveform.summary}}</p>
            <ul v-if="category.waveform.keyCycles?.length" class="act4-timeline">
              <li v-for="(line,index) in category.waveform.keyCycles" :key="index"><code>{{line}}</code></li>
            </ul>
          </div>
          <div v-if="detail?.wave" class="act4-meta">
            <div><span>抓波主机</span><b>{{detail.wave.host||'—'}}</b></div>
            <div><span>FST 大小</span><b>{{bytes(detail.wave.size_bytes)}}</b></div>
            <div><span>时间窗口</span><b>{{detail.wave.wave_begin}}..{{detail.wave.wave_end}}</b></div>
            <div><span>周期上限</span><b>{{count(detail.wave.max_cycles)}}</b></div>
            <div><span>抓波耗时</span><b>{{detail.wave.elapsed_sec?detail.wave.elapsed_sec+'s':'—'}}</b></div>
            <div><span>模式</span><b>{{detail.wave.mode||'—'}}</b></div>
          </div>
          <p v-if="detail?.wave?.wave_cmd" class="act4-note">抓波命令：</p>
          <pre v-if="detail?.wave?.wave_cmd" class="act4-code">{{detail.wave.wave_cmd}}</pre>
          <div v-if="detail?.wave?.reports?.length" class="act4-report-links">
            <button v-for="report in detail.wave.reports" :key="report" class="act4-report-btn" @click="openReport(report)"><FileText/>{{report.split('/').at(-1)}}</button>
          </div>
          <div v-if="reportName" class="act4-report-viewer">
            <div class="section-title"><h3>{{reportName.split('/').at(-1)}}</h3><a :href="artifactUrl(reportName)" target="_blank" rel="noopener noreferrer">原始文本 <ExternalLink/></a></div>
            <p v-if="reportError" class="act4-note act4-error">{{reportError}}</p>
            <pre v-if="reportText" class="act4-code act4-code-tall">{{reportText}}</pre>
            <p v-else-if="reportLoading" class="muted panel">正在加载波形报告…</p>
          </div>
          <p v-if="!detail?.wave" class="muted panel">本例无对应原始波形抓取；分析结论基于日志、测试源码、RTL 与手册交叉核对。</p>
          <p class="act4-note">原始 FST 文件约 16–34MB/例，保留在抓波主机本地，未提交 Git；可按复现脚本中的 `--dump-wave-full` 命令重新生成。</p>
        </section>
      </template>

      <template v-else-if="tab==='log'">
        <section>
          <div class="section-title"><h3>完整运行日志</h3><button v-if="detail?.log||test.logTail" class="act4-btn-small" @click="downloadLog"><Download/>下载日志</button></div>
          <pre v-if="detail?.log||test.logTail" class="act4-log act4-log-full">{{detail?.log||test.logTail}}</pre>
          <p v-else class="muted panel">没有保存日志。</p>
        </section>
      </template>
    </template>

    <!-- Passed / cases without detailed analysis keep the concise view -->
    <template v-else>
      <section><div class="section-title"><h3>结果信息</h3></div><p class="todo-detail-text">{{test.message||'无附加信息'}}</p></section>
      <section><div class="section-title"><h3>运行信息</h3></div>
        <div class="act4-meta">
          <div><span>周期数</span><b>{{count(test.cycles)}}</b></div>
          <div><span>指令数</span><b>{{count(test.instructions)}}</b></div>
          <div><span>测试路径</span><b>{{test.path}}</b></div>
          <div><span>配置</span><b>{{meta.config||'xiangshan-kmhv2'}}</b></div>
          <div><span>emu 版本</span><b>{{meta.emulatorCommit?meta.emulatorCommit.slice(0,12):'—'}}</b></div>
          <div v-if="meta.nemuRefCommit"><span>NEMU (difftest)</span><b>{{meta.nemuRefCommit.slice(0,12)}}</b></div>
          <div v-if="meta.difftestCommit"><span>Difftest 版本</span><b>{{meta.difftestCommit.slice(0,12)}}</b></div>
          <div><span>周期上限</span><b>{{count(meta.cycleLimit)}}</b></div>
        </div>
      </section>
      <section><div class="section-title"><h3>日志片段</h3><span v-if="test.logTail">{{test.logTail.split('\n').length}} 行</span></div><pre v-if="test.logTail" class="act4-log">{{test.logTail}}</pre><p v-else class="muted panel">通过用例不保存日志片段。</p></section>
    </template>

    <footer><a v-if="revision" :href="`${meta.repository||'https://github.com/riscv/riscv-arch-test'}/tree/${revision}`" target="_blank">打开上游 riscv-arch-test <ExternalLink/></a></footer>
  </aside></div>
</template>
