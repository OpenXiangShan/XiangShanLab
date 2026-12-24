import { readFile } from 'node:fs/promises'

// The numbered checklist is the source for the team's existing PR split plans.
const topics = {
  '调试与触发器': [3254,3317,3259,3257,3102,3200,2944],
  '处理器配置': [3117,3281,3111,3110,3108,3107,3106,3105,3341,3166,2652,3093,3090,2442],
  'CSR 与中断': [3273,3256,3253,3244,3182,3181,3168,3033,3290,3280,3066,3289,3204,3359,3190,3096,3094,3092,3089,3082,3098,3097,3091],
  '异常与虚拟化': [3432,3475,3321,3320,3186,2409,3318,3316,3160,3100,3264,3095,3086,3085,3084,3079,3077,3076,3075,3038,2870,3486],
  '地址翻译': [3464,3445,3274,3170,3037,3064,2113,3161,2990,2650,3099,3329,3325],
  'PMP 与缓存': [3458,3026,2752,3255,2690,3326,3065,3005,2887,1166,3220,3080],
  '标量与原子操作': [3342,2338,3197,2250,3087,3083,3081,3343,3236,3478],
  '影子栈': [3473,3443,3061,2156],
  '向量与浮点': [3477,3394,3388,3387,3375,3294,3235,3234,3233,3228,3226,3206,2897,2620,1528,2931,2873,3389,3078,2169,2971,2970,2619,3489],
  '框架与文档': [3418,3439,3225,3042,3030,2818,1943,3156,2567,3367,3162,3403,3487,3485],
}
const byId = new Map(Object.entries(topics).flatMap(([topic,ids]) => ids.map(id => [id,topic])))
const link = /\[([^\]]+)\]\((https:\/\/[^)\s]+)\)/g
const clean = s => s.replace(link,'').replace(/(?:\s*·\s*)+$/,'').trim().replaceAll('`','')
export function parseMarkdown(text) {
  const catalog = {}
  for (const block of text.split(/^### PR /m).slice(1)) {
    const n = Number(block.split('\n')[0])
    const heading = block.split('\n')[2]
    const title = heading.match(/^\*\*\[(.*?)\]\(https:\/\/github.com\/riscv\/riscv-arch-test\/pull\//)?.[1]
    const sha = heading.match(/`([a-f0-9]{8,40})`/)?.[1]
    const caveat = heading.split(' · ').find(v=>/^(先|等规范)/.test(v)) || ''
    const tasks = block.split('\n').filter(l=>/^\| `\d+-\d+`/.test(l)).map(row=>{
      const [,key,scope,check] = row.split('|').map(s=>s.trim())
      const links = Array.from(`${scope} ${check}`.matchAll(link), m=>[m[1],m[2]])
      const id = clean(key)
      if(!id.startsWith(n+'-') || !links.length) throw Error(`Invalid checklist: ${id}`)
      return {id,name:clean(scope),description:clean(check),links}
    })
    if(!n || catalog[n] || !title || !sha || !tasks.length || new Set(tasks.map(t=>t.id)).size!==tasks.length) throw Error(`Invalid PR ${n}`)
    catalog[n] = {title,sha,topic:byId.get(n)||'其他',caveat,tasks}
  }
  return catalog
}
export async function buildSplits() {
  const source=await readFile(new URL('../data/ACT4-PR评审任务拆分.md',import.meta.url),'utf8')
  return parseMarkdown(source)
}
