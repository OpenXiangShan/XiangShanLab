# ACT4 社区贡献

[ACT4 社区参与指南](../XiangShanLab-user-guide/ACT4-user-guide/ACT4-社区参与指南/README.md) · [待认领任务](https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20is%3Aopen%20label%3Aact4%2Favailable) · [Review 认领与交付](#认领与交付) · [TODO 认领与交付](#todo-认领与交付) · [发布任务与方向标签](#发布任务与方向标签)

**认领、交付和刷新进度，都在最初认领的 XiangShanLab 任务 Issue 下单独发评论。** Review 任务提交评审材料，TODO 任务先确认上游 Issue，再提交社区代码 PR，交付仓库也不同。

## Review 评审任务

一张任务 Issue 可以对应整个 ACT4 上游 PR，也可以只包含其中一组测试。贡献者只需评审任务指定的版本和范围。**只有 Review 报告（`03-review.md`）必交**，01、02 可按需附上，无需创建占位文件。具体写法见 [Review 报告写作指南](../XiangShanLab-user-guide/ACT4-user-guide/templates/review/00-ACT4三份交付物写作指南.md)。

香山社区统一向上游反馈，保留实际贡献者署名和 BOSC 归属。**交付 PR 合并后，认领人还需跟进上游回复和修改，在原任务单提交复核结论。**

### 认领与交付

认领和交付任务无需仓库写权限，可从个人 Fork 发起 PR。

1. **认领。** 阅读任务范围和交付清单，在任务 Issue 下单独评论 `/assign`。发布人评论 `/confirm` 后，机器人将贡献者设为 Assignee，认领生效。请按[社区治理规则](../XiangShanLab-user-guide/XiangShan-Community-Decentralized-Governance-Strategy.md)确认质押。交付前如需退领，可在任务下评论 `/unclaim`。
2. **提交。** 由认领人向 `OpenXiangShan/XiangShanLab` 的 `master` 分支发起非草稿 PR，按[下方示例](#交付-pr-正文示例)填写正文。在同一个 PR 中提交报告和可选材料。截图等证据放在本单的 `assets/` 子目录。
3. **申请验收。** 回到任务 Issue，单独评论 `/complete #318`，把 `318` 换成刚提交的 **XiangShanLab 交付 PR 号**。若初检未通过，按提示修正后重新申请；已关联 PR 后，在原 PR 补充即可。可在任务下评论 `/sync` 刷新状态。
4. **跟进上游。** 香山社区登记反馈链接后，认领人核对上游回复和新版本，在原任务单评论 `/followup <复核结论>`。具体见[上游跟进与结单](#上游跟进与结单)。

| 要求 | 文件名（点击查看模板） | 交付内容 |
| --- | --- | --- |
| **必交** | [03-review.md](../XiangShanLab-user-guide/ACT4-user-guide/templates/review/03-ACT4上游评审意见模板.md) | Review 报告：写清评审范围、验证依据、结论与局限，整理可反馈给上游的意见。 |
| 可选 | [01-rtl-analysis.md](../XiangShanLab-user-guide/ACT4-user-guide/templates/review/01-香山RTL场景分析报告模板.md) | 香山 RTL 场景分析：把关键事件对应到源码、波形和信号变化。 |
| 可选 | [02-test-description.md](../XiangShanLab-user-guide/ACT4-user-guide/templates/review/02-ACT4测试形式化描述模板.md) | ACT4 测试形式化描述：推导各用例的预期结果，说明实际检查能检出哪些错误。 |

请按任务单下机器人给出的**目录和文件名**保存材料。目录使用**上游 PR 号**，拆分任务再加上发布人分配的子任务编号（从 `0` 开始）。例如，上游 PR 为 `2618` 时：

- 未拆分：`ACT4-Contribution/Review/2618/`
- 子任务 `0`：`ACT4-Contribution/Review/2618/0/`

### 交付 PR 正文示例

复制下面的内容，用自己的任务信息替换示例值。`Refs #316` 中的 `316` 是 **XiangShanLab 任务 Issue 号**，请保留独立一行。下一行版本号从任务的「评审版本」复制，填写完整的 40 位上游提交 SHA。

```markdown
Refs #316

5e3c745b8fb490babcc964a83e594a90d0d41e29

上游 PR：https://github.com/riscv/riscv-arch-test/pull/2618
交付目录：ACT4-Contribution/Review/2618/0/
评审范围：【本单负责的测试和检查点】
贡献者：【GitHub 账号和对应工作】
验证依据：【香山版本、配置、实测结果和关键证据位置】
验证限制：【仅做静态分析或尚未验证的部分及原因】
```

### 发布与验收

发布人和审核人可查看[内部验收手册第一章：Review 评审任务](../XiangShanLab-user-guide/ACT4-user-guide/ACT4-内部验收手册/README.md#第一章-review-评审任务)，核对每次状态变化的触发条件。

机器人只认可对 `OpenXiangShan/XiangShanLab` 有写权限（Write、Maintain 或 Admin）的成员发布的任务和提交的验收意见。

使用 [Review 表单](https://github.com/OpenXiangShan/XiangShanLab/issues/new?template=act4_review.yml)发布任务，写明上游 PR、评审版本和范围；拆分时选择「指定部分」，每单分配一个不同的子任务编号。只有发布人可以确认认领。

最新版 Review 报告需经两位有写权限的审核人批准。**贡献者不得自批。** 两位审核人都需在最新提交上选择 **Approve**，并在各自的评审正文中单独写一行 `03: 通过`。如果只提交了 Review 报告，写这一行即可。

若附上 01 或 02，每份附加材料需至少一位审核人通过。未提交的材料无需填写审核结论。例如，同时提交 01 和 02 时，可以这样分工：

审核人 A：

```text
01: 通过
03: 通过
```

审核人 B：

```text
02: 通过
03: 通过
```

普通评论不计入批准。需要修改时选择 **Request changes**，写明对应项及原因，例如 `02: 补充异常条件的规范依据`。有新提交后需重新审核。

等任务 Issue 出现 `act4/ready`（待合并）标签后，维护者手动合并已验收的版本。机器人记录一次内部验收结果，保留原任务单和认领人，任务进入「待提交上游」。若误在验收前合并，原 PR 不计入验收；认领人需提交修订 PR，重新评论 `/complete #新PR号`。

### 上游跟进与结单

以下命令都在**原 XiangShanLab 任务单**下单独发评论。命令和链接或结论之间留一个空格。

| 当前状态 | 谁来操作 | 在原任务单回复什么 |
| --- | --- | --- |
| 待提交上游 `act4/awaiting-upstream` | 有仓库写权限的香山社区成员 | 首次向上游反馈后，评论 `/upstream <上游评审或评论完整链接>`，每单只登记一次。链接须指向本单指定的 `riscv/riscv-arch-test` PR 下的评审、普通评论或行内评论，不能只贴 PR 地址。 |
| 上游跟进中 `act4/followup` | 认领人 | 跟踪上游回复，必要时补充证据；复核修改后评论 `/followup <复核结论>`，在同一条评论中写清核对的版本、结果和遗留问题。后续有进展时继续用 `/followup` 更新，可附新的讨论链接。 |
| 上游跟进中 `act4/followup` | 原发布人 | 核对认领人的最新结论，确认各条意见均有处理结果、无待办后，评论 `/finish`。机器人关闭任务，无需等待整个上游 PR 合并。 |

两种特殊情况由原发布人处理：

- **无需反馈**：仅在「待提交上游」时，评论 `/finish 无需反馈 <理由>`，说明为何无需提交上游。
- **上游一直未回复**：首次登记上游反馈满 14 天后，认领人用 `/followup` 记录再次核查的结果。原发布人确认无需继续跟进后，评论 `/finish 暂无回复`。到期不会自动关闭任务。

**积分由香山社区按治理规则人工结算。** 第一阶段在内部验收通过并合并交付 PR 后结算。第二阶段须有上游明确认可评审意见或验证结果的依据，任务结单或上游 PR 合并本身都不代表获得认可。

## TODO 认领与交付

认领人只需认领一次。下面每条评论都发在**同一张 `[ACT4 TODO]` 任务单**下，链接中的 `<编号>` 请换成实际编号。每条命令都要单独发送，命令和完整链接之间留一个空格。普通评论或只贴链接不会推进任务。

| 环节 | 谁来回复 | 在任务单下单独评论什么 |
| --- | --- | --- |
| 申请认领 | 贡献者 | `/assign` |
| 确认认领 | 发布人 | `/confirm`。已预填有效上游 Issue 时直接进入「等待上游确认」，否则进入「调研中」。 |
| 未登记时补交上游 Issue | 认领人或原发布人 | `/issue https://github.com/riscv/riscv-arch-test/issues/<编号>` |
| 同步上游意见 | 认领人 | 上游同意后，用普通评论贴出回复链接即可开发，无需等待发布人确认。 |
| 核实上游回复 | 发布人 | 开发期间核实回复并评论 `/upstream-confirm`。核实后即可用 `/pr` 申请验收。 |
| 第二次交付 | 认领人 | `/pr https://github.com/XiangShanLab/riscv-arch-test/pull/<编号>` |

**核对或登记上游 Issue**：任务单已预填有效 Issue 时，无需再次发送 `/issue`。未预填时，先查找相同讨论；没有相同讨论，认领人参考[上游 Issue 模板](../XiangShanLab-user-guide/ACT4-user-guide/ACT4-社区参与指南/README.md#上游-issue-模板)提出方案，用 `/issue` 登记本人创建的 Issue。若已有其他人创建的 Issue，请原发布人用同一命令登记，保留原认领关系。机器人只接受实际存在的上游 Issue，不接受 PR。

登记不代表方案获批，也不单独结算积分。上游已有明确同意的回复时，原发布人核实后即可评论 `/upstream-confirm`，无需重复征求意见。上游建议调整时继续讨论；若不接受，贴出结论并联系发布人。登记前认领人可评论 `/unclaim` 退领；登记后、关联代码 PR 前，如需重新开放任务，由原发布人评论 `/unclaim`。

**交付社区代码 PR**：认领人 Fork [香山团队仓库](https://github.com/XiangShanLab/riscv-arch-test)，从本单的 `task-<XiangShanLab 任务单号>` 分支创建个人开发分支，再从个人 Fork 向同一团队任务分支（如 `XiangShanLab/riscv-arch-test:task-217`）提交非草稿 PR。正文附上原任务单和上游 Issue 的完整链接、改动说明和验证结果。用 `/pr <社区 PR 链接>` 申请验收，无需再发 `/complete`。初检未通过时，按提示修正后重新发送 `/pr <社区 PR 链接>`；已关联 PR 后，直接更新原 PR。

**验收**：由两位审核人在代码 PR 的最新版本上选择 **Approve**，有新提交时需重新审核。机器人约每 15 分钟同步一次，也可在原任务单下评论 `/sync` 刷新。审核通过并合并后，机器人关闭任务，香山社区结算第一阶段积分，保留实际贡献者署名并向上游提交代码。认领人继续跟进上游评审，香山社区核实上游合并后结算第二阶段积分。

发布人和审核人可查看[内部验收手册第二章：TODO 实现任务](../XiangShanLab-user-guide/ACT4-user-guide/ACT4-内部验收手册/README.md#第二章-todo-实现任务)，按 [ACT 上游要求审核社区代码 PR](../XiangShanLab-user-guide/ACT4-user-guide/ACT4-内部验收手册/README.md#23-如何审核社区代码-pr)。

## 发布任务与方向标签

有仓库写权限的发布人按下表选择标题前缀。ACT4 机器人根据前缀设置方向标签，点击标签可筛选任务。Bug 分析任务由 `bug-task` 标识，使用独立的 `bug-task/<状态>` 流程标签。`act4/available`（待认领）、`act4/ready`（待合并）等进度标签说明任务走到了哪一步。

| 贡献方向 | 标题前缀 | 方向标签 |
| --- | --- | --- |
| [发布 Review 评审任务](https://github.com/OpenXiangShan/XiangShanLab/issues/new?template=act4_review.yml) | `[ACT4 Review]` | [`act4/review-task`](https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20label%3Aact4%2Freview-task) |
| [发布 TODO 实现任务](https://github.com/OpenXiangShan/XiangShanLab/issues/new?template=act4_todo.yml) | `[ACT4 TODO]` | [`act4/todo-task`](https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20label%3Aact4%2Ftodo-task) |
| 把真实缺陷变成测试用例（Bug 分析） | `[TASK]` | [`bug-task`](https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20label%3Abug-task) |
| 针对测试缺口提出新计划 | `[ACT4 Test Plan]` | [`act4/test-plan-task`](https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20label%3Aact4%2Ftest-plan-task) |
| 改进 ACT4 依赖的上游项目 | `[ACT4 Dependency]` | [`act4/dependency-task`](https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20label%3Aact4%2Fdependency-task) |

**TODO 表单怎么填？** 先选「任务来源类型」，再按实际情况填写链接。

| 任务来源类型 | 前置 Bug 任务 | 上游 Issue |
| --- | --- | --- |
| 独立发起 | 留空。分别填写「任务背景」「任务目标」和「验收要求」，可附参考资料。 | 选填。已有相关上游讨论时附上 Issue 链接。 |
| 承接 Bug 分析 | 必填。填写已完成的 XiangShanLab Bug 分析单链接，或已合并的交付 PR 链接。PR 正文须用独立一行 `Refs #任务编号` 关联原单。 | 选填。没有对应的上游 Issue 时留空。 |

原 Bug 分析任务独立验收，不会自动转单或沿用原认领人。贡献者需在新 TODO 任务单上[认领并交付](#todo-认领与交付)。
