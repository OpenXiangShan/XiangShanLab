# 架构与数据流

## 目的

Dashboard 用于集中展示 ACT4 各类贡献任务。左侧导航按任务类型扩展，当前实现 PR Review、Bug 分析与 TODO。PR Review 将“上游发生了什么”“团队准备如何拆分”和“XiangShanLab 中任务进行到哪一步”分为三层；Bug 分析把上游 Bug 源库统计和任务单进度并列展示，并按香山 Issue 编号关联；TODO 同时展示人工维护的参考信息和 XiangShanLab 内部任务。

## 三层数据模型

1. **上游 PR**：`server/github.mjs` 通过 `gh api` 读取 `riscv/riscv-arch-test` 的开放 PR，并补取已规划或已发布任务所关联的关闭 PR。
2. **拆分规划**：`data/ACT4-PR评审任务拆分.md` 保存团队此前完成的 138 个 PR、346 个拆分项，`server/splits.mjs` 在构建时解析它。`data/plans/<PR号>.json` 记录当前发布决定：简单 PR 使用一个 `whole` 任务；需要独立发布时使用 `split`，子任务从 `0` 连续编号。两者都绑定评审版本，页面据此提示上游变化。
3. **任务进度**：同一读取器获取 `OpenXiangShan/XiangShanLab` 中带 `act4/review-task` 标签的 Issue。规划项和 Issue 通过“上游 PR 号 + 子任务编号”匹配。

## Bug 分析数据模型

1. **上游源库**。以 GitHub 上 `OpenXiangShan/XiangShanLab` 的 `master` 分支为准。`server/bug-src.mjs` 通过 Git 稀疏检出 `xiangshan-bugs-library/xiangshan-bugs-src/issue-<N>/metadata.json`，解析后清理临时目录。实时服务核对远端提交号后可复用同一提交的内存缓存。服务端与前端通过 `src/features/bug/source.js` 共用筛选规则，只保留带有 `type: bug` 或其子标签的 Issue，排除 PR 以及带有 `type: bug/invalid` 的记录。多标签记录优先应用排除规则。无法解析或编号与目录不一致的目录会被跳过并在快照日志中提示。
2. **Bug 任务进度**由 `server/github.mjs` 按 `bug-task` 标签分页读取，涵盖 `OpenXiangShan/XiangShanLab` 的开放和已完成任务。带 `bug-task` 的 `[TASK]` 任务由独立的 Bug 机器人状态机维护 `bug-task/<状态>` 流程标签；看板优先读取这些标签，并兼容尚未迁移任务的旧 `act4/<状态>` 标签，在标签缺失时回退到负责人与关闭原因。看板排除 PR、无效、撤回和重复记录。任务优先通过「香山 Issue」字段关联上游，缺失时使用标题中明确标注的香山 Issue 编号或任务背景中的 XiangShan Issue 链接。未填写上游编号的任务仍列入任务进度。源库尚无元数据的 Issue 保留上游链接并显示“未收录”。
3. `src/features/bug/source.js` 按编号建立**双向关联**。任务保留 `bugIssue` 和 `bugUrl`，关联多个 Issue 时用 `bugIssues` 保存所有目标编号。源库统计关联到任务的不同 Issue 数，任务进度按 XiangShanLab 任务号计数。
4. **快照** `state.json` 中的 `bugTasks` 保存任务，`bugSrc` 保存筛选后的上游源库记录，`bugSrcStats` 保存统计、来源链接 `sourceUrl` 和提交号 `commit`。
5. **分层同步**。`act4/review-task` 和 `bug-task` 都属于 XiangShanLab 自己的任务状态。对应任务工作流处理完 Issue 事件后，以 `scope=tasks` 触发看板工作流；该运行只更新 `lab` 和 `bugTasks`，保留已部署快照中的外部数据。页面每 30 秒重新读取状态。本地 Node 服务同样以 30 秒缓存读取这两类任务。ACT4 上游 PR 和其他外部数据使用 30 分钟缓存，并由定时工作流每 30 分钟生成完整快照。这样高频检查不会连带访问外部仓库。

## TODO 数据模型

TODO 的社区清单、开放 Issue 和源码标记保存在 `data/todos.json`，团队直接维护该文件；快照和服务只读取 Git 管理的数据，不查询上游仓库更新这些列表。XiangShanLab 任务由 `server/github.mjs` 通过 `[ACT4 TODO]` 标题前缀和 `act4/todo-task` 标签识别。`任务来源`（兼容旧字段 `TODO 位置`）由维护者在 Issue 中手动填写，页面按该来源链接展示关联项，并显示负责人、流程状态、上游 Issue 和代码 PR。内部任务状态随 XiangShanLab 任务快照每 30 秒更新。

`server/snapshot.mjs` 汇总数据并生成 `public/state.json` 和 `src/snapshot.json`。前者供 Pages 构建使用，后者是 Git 管理的离线基线。生成文件 `public/state.json` 和 `dist/` 不提交。PR Review 和 Bug 分析使用的外部数据仍按原有 30 分钟节奏更新；XiangShanLab 内部任务每 30 秒检查一次。

## ACT4 测试数据模型

ACT4 测试页展示 XiangShan KMHv2 运行 riscv-arch-test act4 自检 ELF 的结果。测试运行脚本增量写入 `data/act4-xs.json`，包含 `meta`（配置、模拟器版本、上游提交、运行阶段与周期上限）、`summary`（各状态计数）和 `tests`（逐用例状态、耗时、周期、结果信息、失败类型与失败日志片段）。本地服务通过 `/api/act4` 读取该文件（2 秒缓存），页面每 5 秒刷新；完整快照和 Pages 构建通过 `server/act4.mjs` 读取同一文件。

分析结果与证据以静态文件保存在 `public/act4-artifacts/`：`act4-analysis.json` 保存分类分析、初步/最终结论、手册引用、波形摘要、编译配置与 `testIndex`；`tests/<slug>.json` 保存逐用例的 XS/Spike/NEMU 执行结果与产物索引；`tests/<slug>/` 保存 gzip 压缩的 `source.S.gz`、`disasm.txt.gz`、`program.elf.gz`、`program.bin.gz` 与 `repro.sh`；`wave/` 保存波形报告、脚本与 manifest；`kmh-build/` 保存构建脚本、构建日志与元数据。该目录由 `~/act4-xs/build_site_evidence.py` 生成；`publish_act4.py` 在结果语义变化时把 `data/act4-xs.json` 与该目录一并提交到官方 master。页面按需解压查看/下载，不在浏览器中触发模拟器运行。

## 运行模式

- GitHub Pages：PR Review 和 Bug 分析所需外部数据每 30 分钟生成完整快照；XiangShanLab 任务状态变化后生成任务快照。页面每 30 秒检查最新快照。
- 本地服务：`server/index.mjs` 提供 `/api/state`。XiangShanLab 任务缓存 30 秒，PR Review 和 Bug 分析所需外部数据缓存 30 分钟；Vue 开发服务器代理该接口。

## 扩展任务类型

新增任务类型时，应为其建立独立的数据读取、人工计划和视图组件，再把入口加入左侧导航。共享 GitHub 请求、更新时间和错误展示可以复用；不同任务类型的匹配键和状态转换应保持独立，并增加解析与校验测试。现有业务视图分别位于 `src/features/review/`、`src/features/bug/` 和 `src/features/todo/`，`App.vue` 只负责外壳、任务切换和同步状态。
