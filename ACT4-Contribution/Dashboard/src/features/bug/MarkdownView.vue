<script setup>
import {computed} from 'vue'
import {parseMarkdown} from './markdown.js'
import MarkdownBlocks from './MarkdownBlocks.vue'

const props=defineProps({source:{type:String,default:''}})
const blocks=computed(()=>parseMarkdown(props.source))
</script>

<template>
  <div class="md"><MarkdownBlocks :blocks="blocks"/></div>
</template>
