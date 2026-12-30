<script setup>
import {computed,ref} from 'vue'
import {Search,ChevronRight,FlaskConical,BookOpen} from 'lucide-vue-next'
import MarkdownView from '../bug/MarkdownView.vue'

const props=defineProps({
  analysis:{type:Object,default:null},
  loading:{type:Boolean,default:false},
  error:{type:String,default:''},
})
const emit=defineEmits(['open-category'])
const query=ref(''),kindFilter=ref('all')
const kindLabels={dut:'确认 DUT',nemu:'确认 NEMU ref',difftest:'Difftest 同步缺陷','act4-config':'ACT4 配置错误',unknown:'待分类'}
const categories=computed(()=>props.analysis?.categories||[])
const kindRows=computed(()=>{
  const map=new Map()
  for(const c of categories.value){
    const kind=c.responsibilityKind||'unknown'
    if(!map.has(kind))map.set(kind,{kind,label:kindLabels[kind]||c.responsibility||kind,count:0,failed:0,error:0})
    const row=map.get(kind)
    row.count+=c.count||0
    if(c.status==='failed')row.failed+=c.count||0
    if(c.status==='error')row.error+=c.count||0
  }
  const order=['dut','nemu','difftest','act4-config','unknown']
  return [...map.values()].sort((a,b)=>(order.indexOf(a.kind)+1||99)-(order.indexOf(b.kind)+1||99))
})
const filtered=computed(()=>{
  const q=query.value.trim().toLowerCase()
  return categories.value.filter(c=>{
    if(kindFilter.value!=='all'&&(c.responsibilityKind||'unknown')!==kindFilter.value)return false
    if(!q)return true
    return `${c.name} ${c.summary} ${c.responsibility} ${c.tests?.join(' ')}`.toLowerCase().includes(q)
  })
})
function waveformCount(c){return c.waveform?.available===false?0:(c.waveform?.reports?.length||0)}
</script>

<template>
  <div v-if="loading" class="muted panel">正在加载分析与证据索引…</div>
  <div v-else-if="error" class="notice">分析结果加载失败：{{error}}</div>
  <template v-else-if="analysis">
    <section class="act4-analysis-overview">
      <div class="section-title"><h3>分析总览</h3><span>{{analysis.act4Revision?.slice(0,12)}} · {{analysis.failOrErrorCount}} 例 failed / error</span></div>
      <div class="act4-callout"><MarkdownView :source="analysis.report?.overviewMarkdown||''"/></div>
    </section>
    <section class="act4-kind-metrics">
      <article v-for="row in kindRows" :key="row.kind" :class="'act4-kind-'+row.kind">
        <b>{{row.count}}</b><span>{{row.label}}</span><small>failed {{row.failed}} · error {{row.error}}</small>
      </article>
    </section>
    <div v-if="analysis.report?.strictNote" class="notice act4-strict-note"><BookOpen/>{{analysis.report.strictNote}}</div>
    <section class="toolbar act4-toolbar">
      <label class="search"><Search/><input v-model="query" placeholder="搜索分类、责任、根因或用例 ID"></label>
      <select v-model="kindFilter" aria-label="责任分类">
        <option value="all">全部责任</option>
        <option v-for="row in kindRows" :key="row.kind" :value="row.kind">{{row.label}}</option>
      </select>
      <span class="count">{{filtered.length}} 类 / {{filtered.reduce((sum,c)=>sum+(c.count||0),0)}} 例</span>
    </section>
    <section class="table-wrap act4-analysis-table"><table>
      <thead><tr><th>状态</th><th>分析分类</th><th>数量</th><th>最终责任</th><th>置信度</th><th>根因摘要</th><th>波形</th><th></th></tr></thead>
      <tbody>
        <tr v-for="cat in filtered" :key="cat.id" @click="emit('open-category',cat.id)">
          <td><span :class="['tag','act4-status-'+cat.status]">{{cat.statusTag}}</span></td>
          <td><strong>{{cat.name}}</strong><small>{{cat.id}}</small></td>
          <td><b class="act4-count">{{cat.count}}</b></td>
          <td><span :class="['tag','act4-resp-'+cat.responsibilityKind]">{{cat.responsibility}}</span></td>
          <td><small>{{cat.confidence}}</small></td>
          <td><small class="act4-analysis-summary">{{cat.summary}}</small></td>
          <td><span v-if="waveformCount(cat)" class="tag act4-wave-tag"><FlaskConical/>{{waveformCount(cat)}} 份</span><span v-else class="muted">—</span></td>
          <td><ChevronRight/></td>
        </tr>
      </tbody>
    </table></section>
    <p v-if="!filtered.length" class="empty">没有符合条件的分析分类。</p>
    <details class="act4-methodology"><summary>分析方法与证据约定</summary><div class="act4-callout"><MarkdownView :source="analysis.report?.methodologyMarkdown||''"/></div></details>
    <p class="flow-note">{{analysis.report?.sourceNote}} 点击分类查看完整分析、手册引用与波形证据；在“测试用例”中点击失败/异常用例可查看源代码、反汇编、ELF/BIN、Spike/XS/NEMU 执行结果与复现脚本。</p>
  </template>
</template>
