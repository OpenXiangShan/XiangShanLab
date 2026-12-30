<script setup>
import {computed} from 'vue'
import {BookOpen,Code2,FileText,FlaskConical} from 'lucide-vue-next'
import MarkdownView from '../bug/MarkdownView.vue'
import {artifactUrl} from './source.js'

const props=defineProps({category:{type:Object,required:true}})
const waveform=computed(()=>props.category.waveform||{})
const reports=computed(()=>waveform.value.reports||[])
</script>

<template>
  <div class="act4-category">
    <section>
      <div class="section-title"><h3>现象</h3></div>
      <p class="todo-detail-text act4-text">{{category.phenomenon||'无描述'}}</p>
    </section>

    <section>
      <div class="section-title"><h3>初步分析结果</h3></div>
      <div class="act4-callout"><MarkdownView :source="category.preliminary||'暂无初步分析。'"/></div>
    </section>

    <section>
      <div class="section-title"><h3>最终分析结论</h3></div>
      <div class="act4-callout act4-callout-final"><MarkdownView :source="category.finalAnalysis||category.summary||'暂无最终分析。'"/></div>
    </section>

    <section v-if="category.rtlEvidence?.length">
      <div class="section-title"><h3><Code2/>源码 / RTL 证据</h3><span>{{category.rtlEvidence.length}} 项</span></div>
      <div class="act4-evidence-list">
        <article v-for="(item,index) in category.rtlEvidence" :key="index" class="act4-evidence-card">
          <div class="act4-evidence-head"><code>{{item.file}}</code><span v-if="item.lines">L{{item.lines}}</span></div>
          <pre v-if="item.snippet" class="act4-code act4-snippet">{{item.snippet}}</pre>
          <p v-if="item.note" class="act4-note">{{item.note}}</p>
        </article>
      </div>
    </section>

    <section v-if="category.manualCitations?.length">
      <div class="section-title"><h3><BookOpen/>手册引用</h3><span>{{category.manualCitations.length}} 项</span></div>
      <div class="act4-evidence-list">
        <article v-for="(item,index) in category.manualCitations" :key="index" class="act4-evidence-card">
          <div class="act4-evidence-head"><strong>{{item.manual}}</strong><span>{{item.section}}</span></div>
          <blockquote v-if="item.quote" class="act4-quote">{{item.quote}}</blockquote>
          <p v-if="item.note" class="act4-note">{{item.note}}</p>
        </article>
      </div>
    </section>

    <section v-if="category.waveform">
      <div class="section-title"><h3><FlaskConical/>波形证据</h3><span v-if="waveform.available!==false">{{reports.length}} 份报告</span></div>
      <div class="act4-callout">
        <p class="act4-text">{{waveform.summary||'暂无波形说明。'}}</p>
        <ul v-if="waveform.keyCycles?.length" class="act4-timeline">
          <li v-for="(line,index) in waveform.keyCycles" :key="index"><code>{{line}}</code></li>
        </ul>
        <div v-if="reports.length" class="act4-report-links">
          <a v-for="report in reports" :key="report" :href="artifactUrl(report)" target="_blank" rel="noopener noreferrer"><FileText/>{{report.split('/').at(-1)}}</a>
        </div>
        <p class="act4-note">原始 FST 约 16–34MB/例，保留在各抓波主机本地，未提交 Git；原始波形报告与复现命令已同步到站点。</p>
      </div>
    </section>

    <section v-if="category.act4Evidence">
      <div class="section-title"><h3>ACT4 / 上游证据</h3></div>
      <div class="act4-callout"><p class="act4-text">{{category.act4Evidence}}</p></div>
    </section>

    <section v-if="category.notes">
      <div class="section-title"><h3>备注</h3></div>
      <p class="act4-note act4-notes">{{category.notes}}</p>
    </section>
  </div>
</template>
