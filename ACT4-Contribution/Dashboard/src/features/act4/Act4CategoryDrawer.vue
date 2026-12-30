<script setup>
import {computed} from 'vue'
import {ChevronRight,X} from 'lucide-vue-next'
import Act4CategoryContent from './Act4CategoryContent.vue'

const props=defineProps({
  category:{type:Object,required:true},
  tests:{type:Array,default:()=>[]},
})
const emit=defineEmits(['close','open-test'])
const statusLabels={passed:'通过',failed:'失败',timeout:'超时',error:'异常',running:'运行中',pending:'待运行'}
const byId=computed(()=>new Map((props.tests||[]).map(t=>[t.id,t])))
const affected=computed(()=> (props.category.tests||[]).map(id=>({
  id,
  test: byId.value.get(id),
  hierarchy: id.split('/').slice(-2,-1)[0]||'',
})))
</script>

<template>
  <div class="overlay" @click.self="emit('close')"><aside class="act4-drawer act4-category-drawer">
    <div class="drawer-head">
      <div>
        <span class="eyebrow">{{category.statusTag}} · 分析分类</span>
        <h2>{{category.name}}</h2>
      </div>
      <button class="icon" aria-label="关闭分析分类" @click="emit('close')"><X/></button>
    </div>
    <div class="facts">
      <span><b><span :class="['tag','act4-resp-'+category.responsibilityKind]">{{category.responsibility}}</span></b>最终责任</span>
      <span><b>{{category.count ?? (category.tests||[]).length}} 例</b>数量</span>
      <span><b>{{category.confidence||'—'}}</b>置信度</span>
    </div>
    <p class="act4-summary-line">{{category.summary}}</p>
    <Act4CategoryContent :category="category"/>
    <section v-if="affected.length">
      <div class="section-title"><h3>涉及用例</h3><span>{{affected.length}} 项</span></div>
      <div class="act4-affected-list">
        <button v-for="item in affected" :key="item.id" class="act4-affected-item" @click="emit('open-test',item.id)">
          <span><strong>{{item.id.split('/').at(-1)}}</strong><small>{{item.id}}</small></span>
          <span v-if="item.test" :class="['tag','act4-status-'+item.test.status]">{{statusLabels[item.test.status]||item.test.status}}</span>
          <ChevronRight/>
        </button>
      </div>
    </section>
  </aside></div>
</template>
