# 开发与运维

## 环境与启动

需要 Node.js 22.12 或更高版本、支持稀疏检出的 Git 和已完成认证的 GitHub CLI。在本目录运行以下命令。

```bash
npm ci
npm run dev
```

开发模式由 Node 服务监听 `0.0.0.0:4173`，Vite 提供前端资源。`npm start` 构建后以同一地址运行本地服务。`server/github.mjs` 通过 `gh api` 读取 PR 和任务，本机未设置 `HTTPS_PROXY` 时会读取 Git 的 GitHub 代理配置。`server/bug-src.mjs` 通过 Git HTTPS 读取 XiangShanLab 远端 `master` 分支的 Bug 源库。

## 更新 TODO 基线

TODO 数据通过认证后的 `gh api` 获取。更新 Git 管理的基线时运行：

```bash
npm run todos:update
git add data/todos.json
```

命令读取上游 `act4` 当前 revision、Issue #3040、全部开放 Issue，并通过 Code Search 定位候选源码后逐文件确认 `TODO`、`FIXME`、`TBD` 行。提交前检查输出的三类数量和 `data/todos.json` 中的 revision。完整快照也会执行同一查询；查询失败时使用已提交基线并在 `todos.meta.live` 中标明离线状态。

修改页面或新增任务类型前，先阅读[前端开发规范](frontend-guidelines.md)。新增界面必须沿用其中的页面结构、语义色、组件表现和响应式断点。

## 修改人工计划

既有拆分记录维护在 `data/ACT4-PR评审任务拆分.md`，格式由 `server/splits.mjs` 校验。确定实际发布方式后，在 `data/plans/` 新建或编辑 `<PR号>.json`，格式参见 `data/plan.schema.json`。提交前检查完整的 40 位 `reviewedSha`。已发布的子任务编号不可修改或复用；需要新增范围时，在原编号之后追加。

更新 Git 管理的离线基线：

```bash
npm run snapshot
git add data/ src/snapshot.json
```

该命令需要可用的 `gh` 登录和网络连接。不要提交 `public/state.json` 或 `dist/`。

## 验证

```bash
npm test
npm run todos:update
npm run snapshot
npm run snapshot:tasks
npm run build:pages
```

测试覆盖规划校验、上游 Bug 源库解析、Bug 任务字段解析、TODO 表格与代码标记解析，以及 Markdown 渲染。静态构建验证 Pages 模式能使用生成的快照。修改界面后还应检查桌面与窄屏布局、筛选、详情弹窗，以及各任务类型的内部视图。

## 部署与故障排查

`.github/workflows/act4-review-board.yml` 在 `master` 的 Dashboard 内容变化、手动触发或每 30 分钟定时触发时执行完整同步、构建和 Pages 部署。`.github/workflows/act4-review.yml` 与 `.github/workflows/bug-task.yml` 完成任务状态处理后，以 `scope=tasks` 触发同一看板工作流；任务模式先读取最近部署的 `state.json`，只通过 `gh api` 替换 XiangShanLab 的 Review 和 Bug 任务状态，外部数据保持不变。浏览器每 30 秒读取一次最新快照。

本地服务遵循相同边界：XiangShanLab 自己的任务状态缓存 30 秒，ACT4 上游 PR、TODO 和外部源数据缓存 30 分钟。线上 `gh api` 使用该次工作流自动生成的 `${{ github.token }}`，以 GitHub Actions 机器人身份读取数据，不依赖维护者的个人令牌。

正式仓库首次使用前，仓库管理员需要在 Settings → Pages 中将 Source 设为 **GitHub Actions**。未启用时，工作流仍会完成测试、同步和构建，并跳过部署；启用后的下一次定时任务会自动发布页面。

完整同步失败时检查 Actions 的 “Fetch external and XiangShanLab state” 日志；任务同步失败时检查 “Fetch XiangShanLab task state”。本地分别运行 `npm run snapshot` 或 `npm run snapshot:tasks` 复现。解析失败通常表示 Issue 表单字段或标签约定发生变化，应同步修改 `server/github.mjs` 及其测试。工作流只允许在 `OpenXiangShan/XiangShanLab` 中部署；在 Fork 中测试时应修改仓库条件并使用独立的 Pages 地址。
