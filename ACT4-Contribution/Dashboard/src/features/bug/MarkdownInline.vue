<script setup>
defineProps({tokens:{type:Array,default:()=>[]}})
</script>

<template>
  <template v-for="(token,index) in tokens" :key="index">
    <template v-if="token.type==='text'">{{token.value}}</template>
    <code v-else-if="token.type==='code'">{{token.value}}</code>
    <br v-else-if="token.type==='break'">
    <strong v-else-if="token.type==='strong'"><MarkdownInline :tokens="token.children"/></strong>
    <em v-else-if="token.type==='em'"><MarkdownInline :tokens="token.children"/></em>
    <del v-else-if="token.type==='strike'"><MarkdownInline :tokens="token.children"/></del>
    <a v-else-if="token.type==='link'&&token.href" :href="token.href" target="_blank" rel="noopener noreferrer"><template v-if="token.image">[图片] </template><MarkdownInline :tokens="token.children"/></a>
    <span v-else-if="token.type==='link'" class="md-link-plain"><template v-if="token.image">[图片] </template><MarkdownInline :tokens="token.children"/></span>
  </template>
</template>
