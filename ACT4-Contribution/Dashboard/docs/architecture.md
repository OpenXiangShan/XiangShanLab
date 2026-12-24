# 架构与数据流

## 目的

Dashboard 用于集中展示 ACT4 各类贡献任务。左侧导航按任务类型扩展；当前仅实现 PR Review。PR Review 将“上游发生了什么”“团队准备如何拆分”和“XiangshanLab 中任务进行到哪一步”分为三层，避免把外部状态与人工计划混在一起。

## 三层数据模型

1. **上游 PR**：`server/github.mjs` 通过 `gh api` 读取 `riscv/riscv-arch-test` 的开放 PR，并补取已规划或已发布任务所关联的关闭 PR。
2. **拆分规划**：`data/ACT4-PR评审任务拆分.md` 保存团队此前完成的 138 个 PR、346 个拆分项，`server/splits.mjs` 在构建时解析它。`data/plans/<PR号>.json` 记录当前发布决定：简单 PR 使用一个 `whole` 任务；需要独立发布时使用 `split`，子任务从 `0` 连续编号。两者都绑定评审版本，页面据此提示上游变化。
3. **任务进度**：同一读取器获取 `OpenXiangShan/XiangShanLab` 中带 `act4/review-task` 标签的 Issue。规划项和 Issue 通过“上游 PR 号 + 子任务编号”匹配。

`server/snapshot.mjs` 汇总三层数据并生成 `public/state.json` 和 `src/snapshot.json`。前者供 Pages 构建使用，后者是 Git 管理的离线基线。生成文件 `public/state.json` 和 `dist/` 不提交。

## 运行模式

- GitHub Pages：Actions 每 30 分钟生成一次快照并部署。页面刷新只重新读取最近一次快照。
- 本地服务：`server/index.mjs` 提供 `/api/state`，缓存数据并通过 `gh api` 实时刷新。Vue 开发服务器代理该接口。

## 扩展任务类型

新增任务类型时，应为其建立独立的数据读取、人工计划和视图组件，再把入口加入左侧导航。共享 GitHub 请求、更新时间和错误展示可以复用；不同任务类型的匹配键和状态转换应保持独立，并增加解析与校验测试。
