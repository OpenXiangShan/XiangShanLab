# ACT4 社区贡献汇总 · Review 任务

[ACT4 社区参与指南](../XiangShanLab-user-guide/ACT4-user-guide/ACT4-社区参与指南/README.md) · [待认领任务](https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20is%3Aopen%20label%3Aact4%2Favailable) · [全部 Review 任务](https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20label%3Aact4%2Freview-task) · [三份交付物写作指南](../XiangShanLab-user-guide/ACT4-user-guide/templates/review/00-ACT4三份交付物写作指南.md) · [发布任务](https://github.com/OpenXiangShan/XiangShanLab/issues/new?template=act4_review.yml)

一张任务 Issue 可以对应整个 ACT4 上游 PR，也可以只包含其中一组测试。**只需评审任务指定的版本和范围，用一个 PR 提交三份材料。** 无需自行向上游发言或等待上游回复。香山社区统一向上游反馈时保留实际贡献者署名和 BOSC 归属。

## 认领与交付

认领和交付任务无需仓库写权限，可从个人 Fork 发起 PR。

1. **认领。** 阅读任务范围和交付清单，在任务 Issue 下单独评论 `/assign`。发布人评论 `/confirm` 后，机器人将贡献者设为 Assignee，认领生效。请按[社区治理规则](../XiangShanLab-user-guide/XiangShan-Community-Decentralized-Governance-Strategy.md)确认质押。交付前如需退领，可在任务下评论 `/unclaim`。
2. **提交。** 由认领人向 `OpenXiangShan/XiangShanLab` 的 `master` 分支发起非草稿 PR，按[下方示例](#交付-pr-正文示例)填写正文。只新增或修改本单的三份文档和可选的 `assets/` 证据文件。
3. **申请验收。** 回到任务 Issue，单独评论 `/complete #318`，把 `318` 换成刚提交的 **XiangShanLab 交付 PR 号**。若初检未通过，按提示修正后重新申请；已关联 PR 后，在原 PR 补充即可。可在任务下评论 `/sync` 刷新状态。

| 文件名（点击查看模板） | 交付内容 |
| --- | --- |
| [01-rtl-analysis.md](../XiangShanLab-user-guide/ACT4-user-guide/templates/review/01-香山RTL场景分析报告模板.md) | 香山 RTL 场景分析：把关键事件对应到源码、波形和信号变化。 |
| [02-test-description.md](../XiangShanLab-user-guide/ACT4-user-guide/templates/review/02-ACT4测试形式化描述模板.md) | ACT4 测试形式化描述：推导各用例的预期结果，说明实际检查能检出哪些错误。 |
| [03-review.md](../XiangShanLab-user-guide/ACT4-user-guide/templates/review/03-ACT4上游评审意见模板.md) | 上游评审意见：汇总七个方向的结论与依据，说明验证范围和局限。 |

请按任务下方机器人评论给出的**目录和文件名**保存三份材料。目录使用**上游 PR 号**，拆分任务再加上发布人分配的子任务编号（从 `0` 开始）。例如，上游 PR 为 `2618` 时：

- 未拆分：`ACT4-Contribution/Review/2618/`
- 子任务 `0`：`ACT4-Contribution/Review/2618/0/`

## 交付 PR 正文示例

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

## 发布与验收

机器人只认可对 `OpenXiangShan/XiangShanLab` 有写权限（Write、Maintain 或 Admin）的成员发布的任务和提交的验收意见。

使用专用表单发布任务，标题保留 `[ACT4 Review] ` 前缀。写明上游 PR、评审版本和范围；拆分时选择「指定部分」，每单分配一个不同的子任务编号。机器人自动维护任务 Issue 的 `act4/review-task` 类别标签及 `act4/available` 等进度标签。只有发布人可以确认认领。

由两位有写权限的成员审核交付 PR。**贡献者不得自批。** 01、02 各需至少一人通过，03 需两人通过。两位审核人分别在交付 PR 的最新提交上选择 **Approve**，在各自的评审正文中逐行填写审核结论，例如：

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

等任务 Issue 出现 `act4/ready`（待合并）标签后，维护者手动合并已验收的版本。机器人关闭任务，同一任务只记录一次验收结果。积分由社区按治理规则人工结算。若误在验收前合并，原 PR 不计入验收；认领人需提交修订 PR，重新评论 `/complete #新PR号`。
