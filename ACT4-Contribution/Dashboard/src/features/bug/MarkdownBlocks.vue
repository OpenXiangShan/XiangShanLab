<script setup>
import MarkdownInline from './MarkdownInline.vue'

defineProps({blocks:{type:Array,default:()=>[]}})
</script>

<template>
  <template v-for="(block,index) in blocks" :key="index">
    <h1 v-if="block.type==='heading'&&block.level===1"><MarkdownInline :tokens="block.inline"/></h1>
    <h2 v-else-if="block.type==='heading'&&block.level===2"><MarkdownInline :tokens="block.inline"/></h2>
    <h3 v-else-if="block.type==='heading'&&block.level===3"><MarkdownInline :tokens="block.inline"/></h3>
    <h4 v-else-if="block.type==='heading'&&block.level===4"><MarkdownInline :tokens="block.inline"/></h4>
    <h5 v-else-if="block.type==='heading'&&block.level===5"><MarkdownInline :tokens="block.inline"/></h5>
    <h6 v-else-if="block.type==='heading'&&block.level===6"><MarkdownInline :tokens="block.inline"/></h6>
    <p v-else-if="block.type==='paragraph'"><MarkdownInline :tokens="block.inline"/></p>
    <pre v-else-if="block.type==='code'" :data-lang="block.lang||undefined"><code>{{block.text}}</code></pre>
    <blockquote v-else-if="block.type==='quote'"><MarkdownBlocks :blocks="block.blocks"/></blockquote>
    <hr v-else-if="block.type==='hr'">
    <component :is="block.ordered?'ol':'ul'" v-else-if="block.type==='list'" :class="['md-list',{'md-list-ordered':block.ordered}]">
      <li v-for="(item,itemIndex) in block.items" :key="itemIndex" :class="`md-level-${item.level}`">
        <span v-if="item.checkbox!==null" class="md-check" :class="{checked:item.checkbox}">{{item.checkbox?'☑':'☐'}}</span>
        <MarkdownInline :tokens="item.inline"/>
      </li>
    </component>
    <div v-else-if="block.type==='table'" class="md-table-wrap">
      <table>
        <thead><tr><th v-for="(cell,cellIndex) in block.head" :key="cellIndex"><MarkdownInline :tokens="cell"/></th></tr></thead>
        <tbody><tr v-for="(row,rowIndex) in block.rows" :key="rowIndex"><td v-for="(cell,cellIndex) in row" :key="cellIndex"><MarkdownInline :tokens="cell"/></td></tr></tbody>
      </table>
    </div>
  </template>
</template>
