# 看板数据

本目录保存需要 Git 版本管理和代码评审的数据。

- `ACT4-PR评审任务拆分.md` 是团队此前完成的拆分记录，保存每个 PR 的拆分项、核查范围和固定版本代码链接。
- `plans/<PR号>.json` 是当前发布规划的权威来源。一个 PR 对应一个文件，用于决定最终整单发布还是拆成多个 Issue。
- `plan.schema.json` 说明规划文件格式。服务端在测试和构建时还会执行更严格的跨字段校验。
- `todos.json` 保存 TODO 栏展示的社区 TODO、开放 Issue 和代码标记参考信息。该文件由团队手动维护，生成快照和本地服务只读取它，不调用上游仓库更新这些数据。编辑此文件即可调整对应列表；XiangShanLab TODO 任务状态仍通过 GitHub Issue 单独更新。
- `act4-xs.json` 保存 XiangShan KMHv2 执行 riscv-arch-test act4 自检程序的测试结果。该文件由测试运行脚本增量写入，页面和快照只读取它。

修改既有拆分内容时应更新 Markdown；决定发布方式时应提交对应 JSON 文件。已发布子任务的编号不可删除、改变或复用；上游 PR 更新后，应重新核对内容并更新版本。XiangShanLab Issue 状态和上游 PR 状态来自 GitHub，不在这里手工修改。

`public/act4-artifacts/` 保存由 `~/act4-xs/build_site_evidence.py` 生成的 ACT4 分析结果、证据报告与压缩产物，由发布脚本与 `data/act4-xs.json` 同步提交。`public/state.json` 和 `dist/` 是 Actions 生成的部署产物，不是数据源。
