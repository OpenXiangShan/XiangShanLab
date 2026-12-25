# 架构与数据流

## 目的

Dashboard 用于集中展示 ACT4 各类贡献任务。左侧导航按任务类型扩展，当前实现 PR Review 与 Bug 分析。PR Review 将“上游发生了什么”“团队准备如何拆分”和“XiangshanLab 中任务进行到哪一步”分为三层，避免把外部状态与人工计划混在一起；Bug 分析把上游 Bug 源库统计和任务单进度并列展示，并按香山 Issue 编号关联。

## 三层数据模型

1. **上游 PR**：`server/github.mjs` 通过 `gh api` 读取 `riscv/riscv-arch-test` 的开放 PR，并补取已规划或已发布任务所关联的关闭 PR。
2. **拆分规划**：`data/ACT4-PR评审任务拆分.md` 保存团队此前完成的 138 个 PR、346 个拆分项，`server/splits.mjs` 在构建时解析它。`data/plans/<PR号>.json` 记录当前发布决定：简单 PR 使用一个 `whole` 任务；需要独立发布时使用 `split`，子任务从 `0` 连续编号。两者都绑定评审版本，页面据此提示上游变化。
3. **任务进度**：同一读取器获取 `OpenXiangShan/XiangShanLab` 中带 `act4/review-task` 标签的 Issue。规划项和 Issue 通过“上游 PR 号 + 子任务编号”匹配。

## Bug 分析数据模型

1. **上游源库**。以 GitHub 上 `OpenXiangShan/XiangShanLab` 的 `master` 分支为准。`server/bug-src.mjs` 通过 Git 稀疏检出 `xiangshan-bugs-library/xiangshan-bugs-src/issue-<N>/metadata.json`，解析后清理临时目录。实时服务核对远端提交号后可复用同一提交的内存缓存。服务端与前端通过 `src/features/bug/source.js` 共用筛选规则，只保留带有 `type: bug` 或其子标签的 Issue，排除 PR 以及带有 `type: bug/invalid` 的记录。多标签记录优先应用排除规则。无法解析或编号与目录不一致的目录会被跳过并在快照日志中提示。
2. **Bug 任务进度**由 `server/github.mjs` 按 `bug-task` 标签分页读取，涵盖 `OpenXiangShan/XiangShanLab` 的开放和已完成任务。带 `bug-task` 的 `[TASK]` 任务由独立的 Bug 机器人状态机维护 `bug-task/<状态>` 流程标签；看板优先读取这些标签，并兼容尚未迁移任务的旧 `act4/<状态>` 标签，在标签缺失时回退到负责人与关闭原因。看板排除 PR、无效、撤回和重复记录。任务优先通过「香山 Issue」字段关联上游，缺失时使用标题中明确标注的香山 Issue 编号或任务背景中的 XiangShan Issue 链接。未填写上游编号的任务仍列入任务进度。源库尚无元数据的 Issue 保留上游链接并显示“未收录”。
3. `src/features/bug/source.js` 按编号建立**双向关联**。任务保留 `bugIssue` 和 `bugUrl`，关联多个 Issue 时用 `bugIssues` 保存所有目标编号。源库统计关联到任务的不同 Issue 数，任务进度按 XiangShanLab 任务号计数。
4. **快照** `state.json` 中的 `bugTasks` 保存任务，`bugSrc` 保存筛选后的上游源库记录，`bugSrcStats` 保存统计、来源链接 `sourceUrl` 和提交号 `commit`。
5. **实时检查**。Node 服务通过 `state.json` 响应头 `X-Bug-Api: 1` 告知 Pages 构建可以使用实时接口。打开 Bug 分析时立即请求 `/api/state?scope=bugs`，随后每 20 秒检查一次。手动刷新附加 `refresh=1`，跳过 18 秒缓存。源库读取失败时保留上次结果，任务查询失败时单独保留任务数据并提示。GitHub Pages 静态托管时继续读取 Actions 快照。

`server/snapshot.mjs` 汇总数据并生成 `public/state.json` 和 `src/snapshot.json`。前者供 Pages 构建使用，后者是 Git 管理的离线基线。生成文件 `public/state.json` 和 `dist/` 不提交。

## 运行模式

- GitHub Pages：Actions 每 30 分钟生成一次快照并部署。页面刷新只重新读取最近一次快照。
- 本地服务：`server/index.mjs` 提供 `/api/state`，缓存数据并通过 `gh api` 实时刷新。Vue 开发服务器代理该接口。

## 扩展任务类型

新增任务类型时，应为其建立独立的数据读取、人工计划和视图组件，再把入口加入左侧导航。共享 GitHub 请求、更新时间和错误展示可以复用；不同任务类型的匹配键和状态转换应保持独立，并增加解析与校验测试。现有业务视图分别位于 `src/features/review/` 和 `src/features/bug/`，`App.vue` 只负责外壳、任务切换和同步状态。
