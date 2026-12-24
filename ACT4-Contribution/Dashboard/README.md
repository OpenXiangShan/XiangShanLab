# ACT4 Review 任务看板

这是 ACT4 任务平台中的 PR Review 模块。平台左侧按任务类型导航；当前只提供 PR Review，模块内部再分开呈现 ACT4 上游 PR、团队人工维护的拆分规划，以及 XiangShanLab 中实际发布的任务。GitHub Actions 每 30 分钟通过 `gh api` 更新上游 PR 和任务 Issue，然后构建 Vue 页面并发布到 GitHub Pages。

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

## 本地检查

```bash
npm ci
npm test
npm run snapshot
npm run build:pages
npm start
```

`npm start` 提供本地实时模式并监听 `0.0.0.0:4173`。Pages 使用构建时生成的 `state.json`，页面上的刷新按钮只读取最近一次 Actions 快照。
