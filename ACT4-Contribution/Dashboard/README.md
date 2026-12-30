# ACT4 任务看板

这是 ACT4 任务平台，左侧按任务类型导航，当前包含 **PR Review**、**Bug 分析**、**TODO** 和 **ACT4 测试** 四类任务。PR Review 呈现 ACT4 上游 PR、团队人工维护的拆分规划，以及 XiangShanLab 中实际发布的任务；Bug 分析关联上游 Bug 源库和 XiangShanLab 任务；TODO 展示社区 TODO、开放 Issue、代码标记和 XiangShanLab 已发布任务；ACT4 测试展示用 XiangShan KMHv2 运行 riscv-arch-test act4 自检程序的结果、失败/异常用例的分类分析、源码/反汇编/ELF/BIN、Spike/XS/NEMU 执行结果、手册引用、波形证据与 KMHv2 编译配置。TODO 参考信息由团队维护在 Git 管理的数据文件中，不会自动从上游获取；XiangShanLab 任务状态每 30 秒检查一次。ACT4 测试结果由 `data/act4-xs.json` 提供，本地服务每 2 秒读取最新文件，页面每 5 秒刷新。

## 维护文档

- [架构与数据流](docs/architecture.md)：说明三层数据模型、同步边界和扩展方式。
- [开发与运维](docs/development.md)：说明本地开发、数据更新、测试和 Pages 部署。
- [前端开发规范](docs/frontend-guidelines.md)：统一页面结构、视觉、组件、文案和响应式行为。
- [数据维护规则](data/README.md)：说明规划文件和子任务编号的约束。
- [Agent 贡献指南](AGENTS.md)：约束在本目录内进行自动化开发和审查的方式。

## 手动规划一个 PR

已有的人工拆分记录保存在 [`data/ACT4-PR评审任务拆分.md`](data/ACT4-PR评审任务拆分.md)，页面会将其中 138 个 PR、346 个拆分项直接归入“拆分规划”。需要决定实际如何发布时，在 `data/plans/` 新建 `<PR号>.json`。简单 PR 使用整单计划：

```json
{
  "pr": 3458,
  "reviewedSha": "完整的 40 位上游提交 SHA",
  "title": "任务标题",
  "mode": "whole",
  "tasks": [{
    "subtask": null,
    "title": "任务标题",
    "goal": "评审目标",
    "difficulty": "中",
    "points": 30,
    "acceptance": ["验收点一", "验收点二"]
  }]
}
```

需要拆分时将 `mode` 改为 `split`，至少提供两个任务，`subtask` 从 `0` 连续编号。编号一经发布不得复用。计划绑定 `reviewedSha`；已拆分 PR 的上游提交变化后，页面会标记“版本已变化”。

计划项通过“上游 PR + 子任务编号”关联 XiangShanLab Issue。整单任务的子任务编号为 `null`。

## Bug 分析数据

生成快照或实时同步时，看板通过 Git 从 [XiangShanLab 的 master 分支](https://github.com/OpenXiangShan/XiangShanLab/tree/master/xiangshan-bugs-library/xiangshan-bugs-src) 获取同一次提交的 `issue-<N>/metadata.json`。上游源库页显示来源链接和提交号。本地工作区的修改不会进入统计。

看板只收录带有 `type: bug` 或其子标签的 Issue。所有 PR 和带有 `type: bug/invalid` 的记录都会被排除，包括同时带有其他 Bug 标签的记录。无法解析或编号与目录不一致的目录会被跳过，并在快照日志中提示。

在「上游源库」按发布情况筛选，点击一行可查看该 Issue 对应的 XiangShanLab 任务和负责人。在「任务进度」按任务号、香山 Issue 号或负责人搜索，可查看任务背景、交付清单和上游记录。一张任务关联多个 Issue 时，任务总数只计一次。

发布 Bug 分析任务时，给 `OpenXiangShan/XiangShanLab` Issue 添加 `bug-task` 标签，在「香山 Issue」字段填写上游编号或链接。看板只跟踪带该标签的任务，标题格式不限。Bug 分析任务由独立的机器人状态机维护 `bug-task/<状态>` 流程标签；看板优先采用这些标签，并兼容尚未迁移任务的旧 `act4/<状态>` 标签。缺少流程标签时，以完成为由关闭的任务显示为已完成，开放且有负责人的任务显示为进行中，其余开放任务显示为待认领。交付要求见 [Bug 参与指南](../../XiangShanLab-user-guide/Bug-user-guide/README.md)。

## TODO 数据

TODO 页面展示 `data/todos.json` 中团队手动维护的社区 TODO、开放 Issue 和代码标记，以及 XiangShanLab 中标题以 `[ACT4 TODO]` 开头且带 `act4/todo-task` 标签的任务。参考清单不会自动从上游获取；更新内容时直接编辑并提交 `data/todos.json`。任务来源由维护者在 XiangShanLab Issue 的“任务来源”字段（兼容旧字段“TODO 位置”）中手动填写，页面据此关联并展示认领人、当前阶段、上游 Issue 和交付 PR。XiangShanLab 任务状态每 30 秒更新。

## ACT4 测试数据

ACT4 测试页读取 `data/act4-xs.json`。该文件由测试运行脚本增量写入，记录 XiangShan KMHv2 对 `riscv/riscv-arch-test` 官方 `act4` 分支最新提交生成的全部 4647 个自检 ELF（89 个套件）的执行状态（通过、失败、超时、异常、运行中、待运行）、周期数、耗时和失败日志片段。运行脚本位于 `~/act4-xs/run_act4.py`，使用本目录自行构建的 `~/act4-xs/bin/emu`（由 `~/act4-xs/build_kmhv2.sh` 每天 00:00 从 `OpenXiangShan/XiangShan` 的 `kunminghu-v2` 分支增量构建，并启用本目录自建 NEMU difftest 参考库）。每日任务同时跟踪官方 `upstream/act4` 测试相关文件变化，无更新不重跑；运行期间每小时按结果变化推送快照，结果语义不变不 commit/push。本地服务通过 `/api/act4` 优先读取 `~/act4-xs/live.json`（不存在时回退到 `data/act4-xs.json`）返回最新结果；`data/act4-xs.json` 只由每小时/完成发布脚本在结果语义变化时更新，Pages 构建时将同一份数据写入快照。`data/act4-xs.json` 由 Git 管理，页面只读展示。ACT4 测试页还读取 `public/act4-artifacts/act4-analysis.json`、逐用例 `tests/<id>.json` 与压缩产物（源代码、反汇编、ELF、BIN、复现脚本、波形报告、构建日志），页面提供“测试用例 / 套件汇总 / 分析结果 / 编译配置”四个视图，失败/异常用例详情包含分析结论、初步分析、最终结论、手册引用、波形证据、Spike/XS/NEMU 结果、源代码、反汇编、ELF、BIN 与复现脚本。这些静态证据由 `~/act4-xs/build_site_evidence.py` 生成并在发布 ACT4 结果时同步到官方 master。

## 本地检查

```bash
npm ci
npm test
npm run snapshot
npm run build:pages
npm start
```

`npm start` 提供本地实时模式并监听 `0.0.0.0:4173`。Pages 使用构建时生成的 `state.json`，页面会自动读取最近一次 Actions 快照。
