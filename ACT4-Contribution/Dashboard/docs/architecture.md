# 架构与数据流

## 目的

Dashboard 用于集中展示 ACT4 各类贡献任务。左侧导航按任务类型扩展，当前实现 PR Review 与 Bug 分析。PR Review 将“上游发生了什么”“团队准备如何拆分”和“XiangshanLab 中任务进行到哪一步”分为三层，避免把外部状态与人工计划混在一起；Bug 分析把已交付的复现记录和任务单进度并列展示，并按香山 Issue 编号关联。

## 三层数据模型

1. **上游 PR**：`server/github.mjs` 通过 `gh api` 读取 `riscv/riscv-arch-test` 的开放 PR，并补取已规划或已发布任务所关联的关闭 PR。
2. **拆分规划**：`data/ACT4-PR评审任务拆分.md` 保存团队此前完成的 138 个 PR、346 个拆分项，`server/splits.mjs` 在构建时解析它。`data/plans/<PR号>.json` 记录当前发布决定：简单 PR 使用一个 `whole` 任务；需要独立发布时使用 `split`，子任务从 `0` 连续编号。两者都绑定评审版本，页面据此提示上游变化。
3. **任务进度**：同一读取器获取 `OpenXiangShan/XiangShanLab` 中带 `act4/review-task` 标签的 Issue。规划项和 Issue 通过“上游 PR 号 + 子任务编号”匹配。

## Bug 分析数据模型

1. **Bug 复现库**：`server/bugs.mjs` 读取仓库内 `xiangshan-bugs-library/xiangshan-bug-test-suites` 的分类目录和 `issue-<N>` 目录。只收录 `run/result.json` 通过交付校验（`verdict=reproduced`、`reproduced` / `is_rtl_bug` / `deliver` 均为 `true`、`issue_id` 与目录一致）的条目，并汇总配置、Commit、验证模型、波形一致性、规范判定、独立复跑状态和报告文本。无法解析的目录会被跳过并在快照日志中提示。
2. **Bug 任务进度**：`server/github.mjs` 读取 `OpenXiangShan/XiangShanLab` 中带 `act4/bug-task` 标签、标题以 `[ACT4 XiangShanBug] ` 开头的 Issue，解析“香山 Issue”“复现基线”“复现配置”“交付清单”“任务难度”“质押积分”“任务背景与目标”“补充信息”等表单字段。任务与 Bug 库通过香山 Issue 编号匹配。
3. **快照字段**：`state.json` 中新增 `bugs`、`bugDetails` 和 `bugTasks`。`bugDetails` 以 `<version>-<id>` 为键保存触发条件、运行记录、快速复跑和 Markdown 报告；前端不直接访问 GitHub 或本地文件。

`server/snapshot.mjs` 汇总数据并生成 `public/state.json` 和 `src/snapshot.json`。前者供 Pages 构建使用，后者是 Git 管理的离线基线。生成文件 `public/state.json` 和 `dist/` 不提交。

## 运行模式

- GitHub Pages：Actions 每 30 分钟生成一次快照并部署。页面刷新只重新读取最近一次快照。
- 本地服务：`server/index.mjs` 提供 `/api/state`，缓存数据并通过 `gh api` 实时刷新。Vue 开发服务器代理该接口。

## 扩展任务类型

新增任务类型时，应为其建立独立的数据读取、人工计划和视图组件，再把入口加入左侧导航。共享 GitHub 请求、更新时间和错误展示可以复用；不同任务类型的匹配键和状态转换应保持独立，并增加解析与校验测试。现有业务视图分别位于 `src/features/review/` 和 `src/features/bug/`，`App.vue` 只负责外壳、任务切换和同步状态。
