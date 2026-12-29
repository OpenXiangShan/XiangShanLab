<script setup>
defineProps({pages:{type:Number,required:true}})
const page=defineModel({type:Number,required:true})
</script>

<template>
  <nav class="act4-pager" aria-label="测试用例分页">
    <button :disabled="page<=1" @click="page--">上一页</button>
    <select v-model="page" aria-label="跳转到测试用例页">
      <option v-for="n in pages" :key="n" :value="n">第 {{n}} / {{pages}} 页</option>
    </select>
    <button :disabled="page>=pages" @click="page++">下一页</button>
  </nav>
</template>
