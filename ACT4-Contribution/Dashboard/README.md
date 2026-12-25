# ACT4 任务看板

这是 ACT4 任务平台，左侧按任务类型导航，当前包含 **PR Review**、**Bug 分析** 和 **TODO** 三类任务。PR Review 呈现 ACT4 上游 PR、团队人工维护的拆分规划，以及 XiangShanLab 中实际发布的任务；Bug 分析关联上游 Bug 源库和 XiangShanLab 任务；TODO 汇总社区维护清单、开放 Issue、源码标记和 XiangShanLab 已发布的 TODO 任务。同步按数据来源分层：XiangShanLab 自己的任务工作流在状态变化后生成任务快照，页面每 30 秒检查一次；ACT4 上游 PR、TODO 等外部数据由 GitHub Actions 每 30 分钟通过 `gh api` 更新。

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

TODO 页面分为三个来源，彼此可能重叠，不能把数量相加作为唯一任务数：

- **社区 TODO**：解析上游 [Issue #3040](https://github.com/riscv/riscv-arch-test/issues/3040) 正文和评论表格中状态字段明确包含 `todo` 的工作项，并保留编号、重要程度、原状态和来源链接。
- **开放 Issue**：读取 `riscv/riscv-arch-test` 的全部开放 Issue，按 `status: ready-to-work`、`in-progress`、`blocked` 等标签及负责人归类。`ready-to-work` 且未指派的 Issue 显示为“可开展”。
- **代码标记**：通过 GitHub Code Search 找出候选文件，再通过 `gh api` 读取 `act4` 当前提交的文件内容，记录源码中的 `TODO`、`FIXME` 和 `TBD`。生成测试、文档和第三方/构建目录不计入。
- **XiangShanLab 任务**：读取标题以 `[ACT4 TODO]` 开头且带 `act4/todo-task` 标签的 Issue。任务来源取自“任务来源”（兼容旧字段“TODO 位置”）；界面根据来源链接把上游 TODO 与任务单关联，并展示认领人、阶段、已交付的上游 Issue 和代码 PR。

`data/todos.json` 是 Git 管理的离线基线，记录扫描时间和上游 revision。运行 `npm run todos:update` 可更新它；完整快照会重新获取线上数据，失败时回退到该基线。#3040 明确说明它是维护者工作清单，页面因此将其条目标为“先验证/协调”，不表示可以直接提交逐项修复 PR。

## 本地检查

```bash
npm ci
npm test
npm run todos:update
npm run snapshot
npm run build:pages
npm start
```

`npm start` 提供本地实时模式并监听 `0.0.0.0:4173`。Pages 使用构建时生成的 `state.json`，页面会自动读取最近一次 Actions 快照。
