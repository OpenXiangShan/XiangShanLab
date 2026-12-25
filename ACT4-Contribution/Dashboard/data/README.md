# 看板数据

本目录保存需要 Git 版本管理和代码评审的数据。

- `ACT4-PR评审任务拆分.md` 是团队此前完成的拆分记录，保存每个 PR 的拆分项、核查范围和固定版本代码链接。
- `plans/<PR号>.json` 是当前发布规划的权威来源。一个 PR 对应一个文件，用于决定最终整单发布还是拆成多个 Issue。
- `plan.schema.json` 说明规划文件格式。服务端在测试和构建时还会执行更严格的跨字段校验。
- TODO 不维护独立的上游数据文件。看板从 XiangShanLab Issue 实时读取 `[ACT4 TODO]` 且带 `act4/todo-task` 标签的内部任务；任务来源由任务发布者在 Issue 中手动填写。

修改既有拆分内容时应更新 Markdown；决定发布方式时应提交对应 JSON 文件。已发布子任务的编号不可删除、改变或复用；上游 PR 更新后，应重新核对内容并更新版本。XiangShanLab Issue 状态和上游 PR 状态来自 GitHub，不在这里手工修改。

`public/state.json` 和 `dist/` 是 Actions 生成的部署产物，不是数据源。
