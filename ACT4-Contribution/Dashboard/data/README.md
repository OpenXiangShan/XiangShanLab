# 看板数据

本目录保存需要 Git 版本管理和代码评审的数据。

- `ACT4-PR评审任务拆分.md` 是团队此前完成的拆分记录，保存每个 PR 的拆分项、核查范围和固定版本代码链接。
- `plans/<PR号>.json` 是当前发布规划的权威来源。一个 PR 对应一个文件，用于决定最终整单发布还是拆成多个 Issue。
- `plan.schema.json` 说明规划文件格式。服务端在测试和构建时还会执行更严格的跨字段校验。
- `todos.json` 保存 ACT4 上游 TODO 的离线基线，包括 #3040 工作项、开放 Issue 与固定 revision 的源码标记。使用 `npm run todos:update` 通过 `gh api` 重新生成，并在提交前检查 revision 和三类记录数。三类来源可能重叠，不应相加为唯一任务数。

修改既有拆分内容时应更新 Markdown；决定发布方式时应提交对应 JSON 文件。已发布子任务的编号不可删除、改变或复用；上游 PR 更新后，应重新核对内容并更新版本。XiangShanLab Issue 状态和上游 PR 状态来自 GitHub，不在这里手工修改。

`public/state.json` 和 `dist/` 是 Actions 生成的部署产物，不是数据源。
