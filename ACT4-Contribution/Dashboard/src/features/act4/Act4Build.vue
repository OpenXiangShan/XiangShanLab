<script setup>
import {computed} from 'vue'
import {Download,FileText,Settings,GitBranch} from 'lucide-vue-next'
import {artifactUrl,downloadGzipFile} from './source.js'

const props=defineProps({
  analysis:{type:Object,default:null},
  meta:{type:Object,default:()=>({})},
})
const build=computed(()=>props.analysis?.build||null)
const configRows=computed(()=>{
  const c=build.value?.config
  if(!c)return []
  const rows=[
    ['DUT',c.dut],['ACT4 配置',c.act4Config],['emulator 配置',c.emulatorConfig],['分支',c.branch],
    ['XiangShan commit',c.commit],['emu SHA256',c.sha256],['构建时间',c.builtAt],
    ['波形支持',c.waveform===true?'是':c.waveform===false?'否':'—'],['波形 trace',c.trace],
    ['EMU_THREADS',c.emuThreads],['BUILD_JOBS',c.buildJobs],['CXX / LINK',`${c.cxx||'—'} / ${c.link||'—'}`],
    ['Difftest commit',c.difftestCommit],['NEMU ref commit',c.nemuRefCommit],['NEMU ref SHA256',c.nemuRefSha256],
    ['NEMU ref 配置',c.nemuRefConfig],['ready-to-run commit',c.readyToRunCommit],
    ['ACT4 commit',c.act4Commit],['周期上限',c.cycleLimit],['超时阈值 (s)',c.timeoutSeconds],
    ['Difftest',c.difftestEnabled===true?'启用':c.difftestEnabled===false?'关闭':'—'],
  ]
  return rows.filter(([,v])=>v!==undefined&&v!==null&&v!=='')
})
const submoduleRows=computed(()=>Object.entries(build.value?.submodules||{}).sort(([a],[b])=>a.localeCompare(b)))
const traceRows=computed(()=>Object.entries(build.value?.verilatorTrace||{}))
async function downloadBuildArtifact(key,art){
  if(!art?.path)return
  const name=art.path.split('/').at(-1).replace(/\.gz$/,'')
  try{
    if(art.path.endsWith('.gz'))await downloadGzipFile(art.path,name)
    else window.open(artifactUrl(art.path),'_blank')
  }catch(e){
    window.open(artifactUrl(art.path),'_blank')
  }
}
</script>

<template>
  <div v-if="!analysis" class="muted panel">编译配置随分析索引加载，当前尚未加载完成。</div>
  <template v-else-if="build">
    <section class="source-summary act4-source-summary">
      <span>配置 <b>{{build.config?.emulatorConfig}}</b></span>
      <span>emu <b>{{(build.config?.sha256||'').slice(0,12) || '—'}}</b></span>
      <span>trace <b>{{build.config?.trace}}</b></span>
      <span>difftest <b>{{build.config?.difftestEnabled?'启用':'关闭'}}</b></span>
      <span>NEMU ref <b>{{(build.config?.nemuRefCommit||'').slice(0,8) || '—'}}</b></span>
    </section>

    <section>
      <div class="section-title"><h3><Settings/>KMHv2 编译配置</h3><span>{{build.config?.builtAt||''}}</span></div>
      <div class="act4-build-grid">
        <div v-for="[label,value] in configRows" :key="label"><span>{{label}}</span><b>{{value}}</b></div>
      </div>
    </section>

    <section>
      <div class="section-title"><h3><GitBranch/>构建命令</h3></div>
      <div class="act4-evidence-list">
        <article class="act4-evidence-card">
          <div class="act4-evidence-head"><strong>每日增量构建脚本</strong><code>{{build.scriptInvocation}}</code></div>
        </article>
        <article class="act4-evidence-card">
          <div class="act4-evidence-head"><strong>make emu 参数</strong></div>
          <pre class="act4-code">{{build.command}}</pre>
        </article>
        <article v-if="build.millCommand" class="act4-evidence-card">
          <div class="act4-evidence-head"><strong>XiangShan 生成命令（CHIRRTL → SystemVerilog）</strong></div>
          <pre class="act4-code">{{build.millCommand}}</pre>
        </article>
        <article v-if="build.verilatorCommand" class="act4-evidence-card">
          <div class="act4-evidence-head"><strong>Verilator 调用</strong></div>
          <pre class="act4-code act4-code-mid">{{build.verilatorCommand}}</pre>
        </article>
      </div>
    </section>

    <section v-if="traceRows.length">
      <div class="section-title"><h3>Verilator 波形配置</h3><span>VSimTop_classes.mk</span></div>
      <div class="act4-build-grid">
        <div v-for="[key,value] in traceRows" :key="key"><span>{{key}}</span><b>{{value}}</b></div>
      </div>
    </section>

    <section v-if="submoduleRows.length">
      <div class="section-title"><h3>子模块版本</h3><span>{{submoduleRows.length}} 项</span></div>
      <div class="table-wrap act4-submodule-table"><table>
        <thead><tr><th>子模块</th><th>commit</th></tr></thead>
        <tbody>
          <tr v-for="[name,sha] in submoduleRows" :key="name"><td><strong>{{name}}</strong></td><td><code>{{sha}}</code></td></tr>
        </tbody>
      </table></div>
    </section>

    <section>
      <div class="section-title"><h3><FileText/>构建产物与日志</h3></div>
      <div class="act4-artifact-list">
        <article v-if="build.artifacts?.buildScript" class="act4-artifact-card">
          <div><strong>构建脚本</strong><small>{{build.artifacts.buildScript.path}}</small></div>
          <div class="act4-artifact-actions"><button class="act4-btn-small" @click="downloadBuildArtifact('script',build.artifacts.buildScript)"><Download/>打开</button></div>
        </article>
        <article v-if="build.artifacts?.buildLog" class="act4-artifact-card">
          <div><strong>完整构建日志</strong><small>{{build.artifacts.buildLog.path}} · {{(build.artifacts.buildLog.bytes/1024).toFixed(1)}} KB</small></div>
          <div class="act4-artifact-actions"><button class="act4-btn-small" @click="downloadBuildArtifact('log',build.artifacts.buildLog)"><Download/>下载日志</button></div>
        </article>
        <article v-if="build.artifacts?.emulatorJson" class="act4-artifact-card">
          <div><strong>emulator.json</strong><small>{{build.artifacts.emulatorJson.path}}</small></div>
          <div class="act4-artifact-actions"><a class="act4-plain-link" :href="artifactUrl(build.artifacts.emulatorJson.path)" target="_blank" rel="noopener noreferrer">打开</a></div>
        </article>
        <article v-if="build.artifacts?.nemuRefJson" class="act4-artifact-card">
          <div><strong>nemu-ref.json</strong><small>{{build.artifacts.nemuRefJson.path}}</small></div>
          <div class="act4-artifact-actions"><a class="act4-plain-link" :href="artifactUrl(build.artifacts.nemuRefJson.path)" target="_blank" rel="noopener noreferrer">打开</a></div>
        </article>
      </div>
    </section>

    <section v-if="build.notes?.length">
      <div class="section-title"><h3>说明</h3></div>
      <ul class="act4-build-notes"><li v-for="(note,index) in build.notes" :key="index">{{note}}</li></ul>
    </section>
  </template>
  <div v-else class="muted panel">尚无编译配置信息。</div>
</template>
