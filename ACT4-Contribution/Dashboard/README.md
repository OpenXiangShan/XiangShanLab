# ACT4 任务看板

这是 ACT4 任务平台，左侧按任务类型导航，当前包含 **PR Review** 和 **Bug 分析** 两类任务。PR Review 内部呈现 ACT4 上游 PR、团队人工维护的拆分规划，以及 XiangShanLab 中实际发布的任务；Bug 分析内部呈现已交付的 XiangShan Bug 复现记录（Bug 库）和 XiangShanLab 中的 `[ACT4 XiangShanBug]` 任务进度。GitHub Actions 每 30 分钟通过 `gh api` 更新上游 PR 和任务 Issue，同时读取仓库内的 Bug 测试套件，然后构建 Vue 页面并发布到 GitHub Pages。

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

Bug 库在构建时直接读取仓库中的 `xiangshan-bugs-library/xiangshan-bug-test-suites/<分类>/issue-<N>/`，不依赖外部服务。每个条目以 `run/result.json` 为准，要求 `verdict` 为 `reproduced`、`reproduced` / `is_rtl_bug` / `deliver` 为 `true`，且 `issue_id` 与目录名一致；随后汇总 `manifest.json`、`case/issue.json`、`report/` 下的报告和 `validation/reproduce.json`。

Bug 任务读取 `OpenXiangShan/XiangShanLab` 中带 `act4/bug-task` 标签、标题以 `[ACT4 XiangShanBug] ` 开头的 Issue，沿用 `act4/available`、`act4/pending`、`act4/active`、`act4/review`、`act4/changes`、`act4/ready`、`act4/completed`、`act4/invalid` 状态标签。任务单中的“香山 Issue”字段用于和 Bug 库按 Issue 编号关联；字段约定见 [Bug 参与指南](../XiangShanLab-user-guide/Bug-user-guide/README.md)。

## 本地检查

```bash
npm ci
npm test
npm run snapshot
npm run build:pages
npm start
```

`npm start` 提供本地实时模式并监听 `0.0.0.0:4173`。Pages 使用构建时生成的 `state.json`，页面上的刷新按钮只读取最近一次 Actions 快照。
