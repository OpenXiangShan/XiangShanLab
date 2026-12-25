<script setup>
import { computed, ref } from 'vue'
import { ChevronRight, ExternalLink, Search, X } from 'lucide-vue-next'

const props = defineProps({ tasks: Array, loading: Boolean })
const issueList = 'https://github.com/OpenXiangShan/XiangShanLab/issues'
const todoList = `${issueList}?q=is%3Aissue%20is%3Aopen%20label%3Aact4%2Ftodo-task`
const upstream = 'https://github.com/riscv/riscv-arch-test/issues/'
const communityRepo = 'https://github.com/XiangShanLab/riscv-arch-test'
const delivery = `${communityRepo}/pull/`
const labels = {
  available: '待认领', pending: '待确认', research: '调研中', 'waiting-upstream': '等待上游确认',
  developing: '开发中', review: '待验收', changes: '待补充', ready: '待合并',
  completed: '已完成', invalid: '待修正', unknown: '状态未知',
}
const instructions = {
  available: '贡献者在任务单下单独评论 /assign，申请认领。',
  pending: '等待发布人评论 /confirm 确认认领。首次确认后，机器人从上游 act4 同步代码并创建独立的任务分支。',
  research: '贡献者查看任务来源，调研现有测试并向上游提交 Issue，然后回到本张 TODO 任务单，用 /issue 交付链接。',
  'waiting-upstream': '上游维护者明确同意方案后，贡献者在原任务单下用普通评论贴出回复链接，即可开始开发。原发布人核实并评论 /upstream-confirm 后，贡献者才能用 /pr 申请验收。',
  developing: '从下方任务分支创建个人开发分支，完成验证后向该任务分支提交 PR。正文附上任务单和上游 Issue 的完整链接，再回到原任务单用 /pr 申请验收。',
  review: '等待两位审核人验收最新提交。贡献者可在任务单下评论 /sync，同步交付 PR 进度。',
  changes: '贡献者根据评审意见更新原 PR，等待复审。',
  ready: '等待香山社区合并已通过审核的代码 PR。',
  completed: '社区代码 PR 已合并，香山社区跟进上游提交。',
  invalid: '查看任务单中的机器人提示，联系发布人处理。',
  unknown: '前往任务单查看最新进展。',
}
const metrics = ['all', 'available', 'research', 'waiting-upstream', 'developing', 'review', 'completed']
const views = [
  { name: '全部任务' },
  { name: '调研与沟通', statuses: ['research', 'waiting-upstream'] },
  { name: '开发与验收', statuses: ['developing', 'review', 'changes', 'ready'] },
]
const view = ref(views[0])
const status = ref('all')
const query = ref('')
const drawer = ref(null)
const selectedId = ref(null)
const selected = computed(() => props.tasks?.find(task => task.id === selectedId.value))
const taskBranch = computed(() => `task-${selectedId.value}`)
const showBranchLink = computed(() => ['research', 'waiting-upstream', 'developing', 'review', 'changes', 'ready', 'completed'].includes(selected.value?.status))
const tasks = computed(() => props.tasks || [])
const phaseMatches = (task, phase) => !phase.statuses || phase.statuses.includes(task.status)
const rows = computed(() => {
  const term = query.value.trim().toLowerCase().replace(/^[#@]/, '')
  return tasks.value.filter(task => phaseMatches(task, view.value) && (status.value === 'all' || task.status === status.value)
    && [task.id, task.title, task.claimant, task.sourceLabel, task.upstreamIssue, task.pr].join(' ').toLowerCase().includes(term))
})
function filter(phase, key = 'all') {
  view.value = phase
  status.value = key
  query.value = ''
}
function open(task) {
  selectedId.value = task.id
  drawer.value.showModal()
}
</script>

<template>
  <div class="task-heading">
    <div><span class="eyebrow">当前任务</span><h2>TODO</h2>
      <p>用 <code>/issue</code> 交付上游 Issue。上游明确同意后，在原任务单贴出回复链接即可开发；原发布人核实并评论 <code>/upstream-confirm</code> 后，再用 <code>/pr</code> 交付社区代码 PR。</p>
    </div>
  </div>
  <section class="metrics todo-metrics" aria-label="TODO 任务统计">
    <button v-for="key in metrics" :key="key" @click="filter(views[0], key)" :disabled="!props.tasks">
      <b>{{ props.tasks ? tasks.filter(task => key === 'all' || task.status === key).length : '—' }}</b>
      <span>{{ labels[key] || '已发布任务' }}</span>
    </button>
  </section>
  <nav class="view-tabs" aria-label="TODO 任务视图">
    <button v-for="phase in views" :key="phase.name" :class="{active:view.name === phase.name}"
            :aria-pressed="view.name === phase.name" @click="filter(phase)">
      {{ phase.name }} <span>{{ props.tasks ? tasks.filter(task => phaseMatches(task, phase)).length : '—' }}</span>
    </button>
  </nav>
  <section class="toolbar todo-toolbar">
    <label class="search"><Search/><input v-model="query" type="search" placeholder="任务、认领人、Issue 或 PR 编号" aria-label="搜索 TODO 任务"></label>
    <select v-model="status" aria-label="按环节筛选 TODO 任务">
      <option value="all">全部流程环节</option>
      <option v-for="key in view.statuses || Object.keys(labels)" :key="key" :value="key">{{ labels[key] }}</option>
    </select>
    <span class="count" aria-live="polite">{{ props.tasks ? `${rows.length} 项` : '—' }}</span>
  </section>
  <section v-if="rows.length" class="table-wrap todo-table">
    <table>
      <thead><tr><th>XiangShanLab 任务</th><th>任务来源</th><th>认领人</th><th>当前环节</th><th>上游 Issue</th><th>交付 PR</th><th>详情</th></tr></thead>
      <tbody>
        <tr v-for="task in rows" :key="task.id" @click="open(task)">
          <td>
            <a :href="`${issueList}/${task.id}`" target="_blank" @click.stop>#{{ task.id }}</a>
            <strong>{{ task.title }}</strong>
            <small v-if="task.difficulty && task.points">{{ task.difficulty }}难度 · {{ task.points }} 分</small>
          </td>
          <td><a v-if="task.source" :href="task.source" target="_blank" @click.stop>{{ task.sourceLabel }}</a><span v-else class="muted">—</span></td>
          <td><div v-if="task.claimant" class="owners"><span>@{{ task.claimant }}</span></div><span v-else class="muted">—</span></td>
          <td><span :class="['tag', 'task-' + task.status]">{{ labels[task.status] }}</span></td>
          <td><a v-if="task.upstreamIssue" :href="upstream + task.upstreamIssue" target="_blank" @click.stop>#{{ task.upstreamIssue }}</a><span v-else class="muted">—</span></td>
          <td><a v-if="task.pr" :href="delivery + task.pr" target="_blank" @click.stop>#{{ task.pr }}</a><span v-else class="muted">—</span></td>
          <td><button :aria-label="`查看任务 #${task.id} 详情`" @click.stop="open(task)"><ChevronRight/></button></td>
        </tr>
      </tbody>
    </table>
  </section>
  <section v-else class="table-wrap empty todo-empty">
    <template v-if="!props.tasks && loading">正在同步 TODO 任务…</template>
    <template v-else-if="!props.tasks">当前快照未包含 TODO 任务。<a :href="todoList" target="_blank">前往 GitHub 查看</a></template>
    <template v-else-if="!tasks.length">暂无已发布的 TODO 任务。<a :href="todoList" target="_blank">查看 GitHub 任务列表</a></template>
    <template v-else>没有符合条件的任务。<button @click="filter(views[0])">清除筛选</button></template>
  </section>
  <p class="flow-note">在原任务单下评论 <code>/assign</code> 申请认领。点击任务行查看当前环节和回复示例。</p>
  <dialog ref="drawer" aria-label="TODO 任务详情" @click.self="drawer.close()" @close="selectedId = null">
    <aside v-if="selected">
      <div class="drawer-head">
        <div><span class="eyebrow">TODO #{{ selected.id }}</span><h2>{{ selected.title }}</h2></div>
        <button class="icon" aria-label="关闭详情" @click="drawer.close()"><X/></button>
      </div>
      <div class="facts">
        <span><b>{{ labels[selected.status] }}</b>当前环节</span>
        <span><b>{{ selected.claimant ? '@' + selected.claimant : '—' }}</b>认领人</span>
        <span><b>{{ selected.difficulty || '—' }} · {{ selected.points || '—' }} 分</b>难度与积分</span>
      </div>
      <div class="section-title"><h3>任务目标</h3><a v-if="selected.source" :href="selected.source" target="_blank">来源：{{ selected.sourceLabel }} <ExternalLink/></a></div>
      <p class="goal">{{ selected.goal || '详见原任务单。' }}</p>
      <div class="section-title"><h3>当前进度</h3></div>
      <p>{{ instructions[selected.status] }}</p>
      <p v-if="!selected.pr" class="flow-note">在原任务单下单独评论，命令和链接之间留一个空格。请将 &lt;编号&gt; 换成实际的 Issue 或 PR 号。</p>
      <div class="checks">
        <article><code>交付 1</code><div>
          <h4>上游 Issue</h4>
          <p v-if="selected.upstreamConfirmedBy">发布人 @{{ selected.upstreamConfirmedBy }} 已核实上游同意方案。</p>
          <a v-if="selected.upstreamIssue" :href="upstream + selected.upstreamIssue" target="_blank">riscv/riscv-arch-test #{{ selected.upstreamIssue }} <ExternalLink/></a>
          <code v-else class="command">/issue {{ upstream }}&lt;编号&gt;</code>
        </div></article>
        <article><code>交付 2</code><div>
          <h4>社区代码 PR · 目标分支：<a v-if="showBranchLink" :href="`${communityRepo}/tree/${taskBranch}`" target="_blank">{{ taskBranch }} <ExternalLink/></a>
            <span v-else>{{ taskBranch }}<template v-if="['available', 'pending'].includes(selected.status)">（认领确认后创建）</template></span>
          </h4>
          <a v-if="selected.pr" :href="delivery + selected.pr" target="_blank">XiangShanLab/riscv-arch-test #{{ selected.pr }} <ExternalLink/></a>
          <code v-else class="command">/pr {{ delivery }}&lt;编号&gt;</code>
        </div></article>
      </div>
      <footer><a :href="`${issueList}/${selected.id}`" target="_blank">打开原任务单 <ExternalLink/></a></footer>
    </aside>
    <aside v-else>此任务已从列表移除。<button @click="drawer.close()">关闭</button></aside>
  </dialog>
</template>

<style scoped>
.todo-metrics button{display:block;text-align:left;padding:16px;border:1px solid #dce2e9;border-radius:8px;color:#172033}
.todo-metrics button:hover,.search:focus-within{border-color:#2b65b1}
.todo-toolbar{flex-wrap:wrap}
.todo-table table{min-width:940px}
.todo-table th:first-child{width:30%}
.todo-table strong,.owners span,aside{overflow-wrap:anywhere}
.todo-table a,.todo-empty a{color:#2b65b1;text-decoration:none;font-weight:600}
.todo-table a:hover,.todo-empty a:hover{text-decoration:underline}
.todo-table button{padding:4px;border:0;background:transparent}
.todo-empty{padding:32px 16px;font-size:14px}
.task-research,.task-developing{background:#edf4fc;color:#2b65b1}
.task-waiting-upstream{background:#fff4df;color:#916016}
dialog{height:100%;max-height:100%;max-width:100%;padding:0;border:0;margin:0 0 0 auto;color:#172033;font-size:14px}
dialog::backdrop{background:#1822315c}
aside p{line-height:1.6;color:#657184}
.goal{white-space:pre-line}
.checks .command{display:block;padding:8px;background:#edf4fc;border-radius:4px;font-size:13px;line-height:1.6;white-space:pre-wrap;user-select:all}
@media(max-width:560px){dialog{width:100%}aside footer{padding:16px;margin:24px -16px 0}}
</style>
