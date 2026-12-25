# 如何参与 XiangShanLab 社区任务

[查看未分配的普通任务](https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20is%3Aopen%20no%3Aassignee%20in%3Atitle%20%22%5BTASK%5D%22) · [查看待认领的 ACT4 评审任务](https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20is%3Aopen%20label%3Aact4%2Favailable) · [查看待认领的 Bug 分析任务](https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20is%3Aopen%20label%3Abug-task%2Favailable) · [查看我认领的任务](https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20is%3Aopen%20assignee%3A%40me)

XiangShanLab 把课程、开发和验证中需要协作的工作发布在 GitHub Issues 里。每条任务 Issue 就是一张任务单，写明要解决的问题、需要提交的成果和验收要求。你可以用自己的 GitHub 账号申请认领，完成后回到原任务单提交。

**参与流程**：选择任务 → 申请认领 → 发布人确认 → 确认质押 → 提交成果 → 跟进审核与结算。

## 1. 选一张适合自己的任务单

先看任务标题前缀和标签，它们决定了最后怎么提交。即使标题里有 ACT4，开头是 `[TASK]` 且不带 `bug-task` 标签时也按普通任务处理。

| 任务类型 | 可以做什么 | 提交时在原任务下评论 |
| --- | --- | --- |
| `[TASK]` 普通任务（不带 `bug-task` 标签） | 编写教程、完善实验等。例如[排查一条已取消的向量除法指令为什么会阻塞后续除法](https://github.com/OpenXiangShan/XiangShanLab/issues/182)。 | `/complete` |
| `[TASK]` + `bug-task` 标签：Bug 分析任务 | 复现并分析香山 Issue，提交分析文档、复现程序和日志。 | `/complete #交付PR号` |
| `[ACT4 Review]` 评审任务 | 评审 RISC-V 架构测试（ACT4）的改动。例如，处理器支持某项扩展，却没选中任何相关测试，[框架会发出提醒吗？](https://github.com/OpenXiangShan/XiangShanLab/issues/225) | `/complete #交付PR号` |

打开任务单，先读「任务背景与目标」「交付清单」和「补充信息」。确认自己能搭好所需环境、有时间完成清单，再看任务难度和质押积分。普通任务还要看预估工时。范围不清楚、缺少运行环境或不确定积分是否够用，都可以先在任务下问发布人。

普通任务的 **Assignees（负责人）** 为空时，也要翻一下最新评论，看是否有人正在等确认。ACT4 评审任务可以直接找带 `act4/available` 标签的任务，Bug 分析任务可以直接找带 `bug-task/available` 标签的任务。

## 2. 在任务下申请认领

在选中的 **XiangShanLab 任务 Issue** 底部，单独发一条评论：

```text
/assign
```

机器人会提醒发布人。发布人回复 `/confirm` 后，等机器人确认分配成功，并检查右侧 **Assignees** 里是否有你的账号。**这时认领才生效。** 普通任务的截止时间从确认成功后开始计算，具体时间看机器人给出的北京时间。

认领后 **12 小时内**，在同一条 Issue 下确认质押。例如任务要求质押 10 分且有截止时间，可以回复：

> 确认质押 10 积分，承诺在截止时间前交付。

请把分值换成任务单上的数字。质押是认领时暂时冻结的积分。任务通过验收后，社区按规则返还质押，另行结算奖励。返还、奖励和延期规则见[社区治理规则](./XiangShan-Community-Decentralized-Governance-Strategy.md)。

## 3. 完成任务，准备可复核的成果

把交付清单当作检查表。写教程时，让别人能照着命令得到同样的结果；分析 Bug 时，给出代码版本、复现步骤和关键日志或波形。如果遇到困难，可以在任务下说明卡在哪一步、已经试过什么，附上相关报错。

如果需要向仓库提交文件，先 **Fork** 一份 [XiangShanLab](https://github.com/OpenXiangShan/XiangShanLab)，从最新的 `master` 创建分支。提交并推送修改后，向 `OpenXiangShan/XiangShanLab` 的 `master` 发起合并请求（Pull Request，简称 PR），说明改动、验证结果和仍未验证的部分。

## 4. 回到原任务单提交

以下两种方式只选一种。**命令要单独发一条评论**，不要和交付说明写在一起，也不要发在 PR 讨论区。

### 普通任务 `[TASK]`（不带 `bug-task` 标签）

按任务要求提交成果，在原任务单逐项说明完成情况，附上 PR、提交记录或验证结果的链接。比如，调试任务的交付说明可以这样写：

```text
复现环境：使用的香山版本、配置和运行命令
分析结论：问题出现的条件、原因及修复前后的差异
交付材料：分析文档、复现程序和关键日志的链接
验证范围：已验证的场景、尚未验证的部分及原因
```

确认已满足交付要求后，由认领人另发一条评论：

```text
/complete
```

机器人会回复「已提交任务」并关闭 Issue。如果交付内容包含 PR，请继续关注 PR 的评审意见。任务单关闭不会自动合并代码。

### 评审任务 `[ACT4 Review]`

只评审任务指定的版本和范围。围绕同一组测试，按[写作指南](./ACT4-user-guide/templates/review/00-ACT4三份交付物写作指南.md)准备三份材料：**香山 RTL 场景分析、ACT4 测试形式化描述、上游评审意见**。没有发现问题也可以提交，写明检查范围、证据和限制即可。

由认领人按机器人给出的目录，用**一个非草稿 PR** 提交三份材料。以[任务 #217](https://github.com/OpenXiangShan/XiangShanLab/issues/217) 为例，假设你提交的 PR 是 `#318`：

| 在哪里填写 | 本例怎么填 |
| --- | --- |
| 提交目录 | 上游 PR 是 `#3458`，材料放在 `ACT4-Contribution/Review/3458/`。有子任务编号时，复制机器人给出的完整路径。 |
| 交付 PR 正文 | 单独一行写 `Refs #217`，再附上任务单里的 40 位上游评审版本号（SHA）。 |
| 原任务 Issue 的评论 | 回到 `#217`，单独评论 `/complete #318`。把 `318` 换成你自己的 XiangShanLab 交付 PR 号。 |

机器人初检未通过时，按提示修正后重新申请。PR 关联成功后，如需补充，在原分支继续提交并回复审核意见。两位审核人通过、维护者合并后，机器人记录验收结果并关闭任务，管理员核对积分后结算。

文件名、PR 正文示例和验收要求见 [ACT4 Review 交付说明](../ACT4-Contribution/README.md)。

### Bug 分析任务 `[TASK]` + `bug-task`

Bug 分析任务有独立的机器人状态机和流程标签 `bug-task/<状态>`：**待认领（`bug-task/available`）→ 待确认（`bug-task/pending`）→ 进行中（`bug-task/active`）→ 待验收（`bug-task/review`）→ 待补充（`bug-task/changes`）/ 待合并（`bug-task/ready`）→ 已完成（`bug-task/completed`）**；不符合要求的任务会标为 `bug-task/invalid`。`bug-task` 标签本身用于标识任务类型，不要手动修改 `bug-task/*` 流程标签。认领、确认质押和退领命令与评审任务相同。

1. **准备材料**：按任务单的「交付清单」完成复现和分析，把分析文档、复现程序、运行脚本和关键日志整理到机器人给出的目录 `xiangshan-course/docs/<所属目录>/xiangshan-issue-<香山 Issue 号>/`，并更新所属章节的 `VERSIONS.md`。
2. **提交交付 PR**：用**一个非草稿 PR** 提交到 `OpenXiangShan/XiangShanLab` 的 `master`，正文单独一行写 `Refs #任务号`。
3. **申请验收**：回到原任务 Issue，单独评论 `/complete #交付PR号`。机器人会初检提交目录、文档和 PR 关联；未通过时按提示修改后重新申请。
4. **跟进审核**：PR 关联成功后，在原分支继续提交补充材料并回复审核意见。两位维护者在当前版本批准后任务进入「待合并」；有修改意见时进入「待补充」。新提交会使旧批准失效，需要重新确认。
5. **合并完成**：维护者合并 PR 后，机器人记录验收结果并以「已完成」关闭任务，管理员核对积分后结算。

Bug 分析任务的预估工时决定认领后的截止时间（DDL），与普通任务一致。交付文件和验收要求以任务单及机器人提示为准。

团队负责向 ACT4 上游反馈，并保留实际贡献者署名。**交付 PR 在 XiangShanLab 通过验收并合并后，任务就完成了**，无需自行向上游提交或等待回复。

**分两阶段发放奖励的任务**：内部验收通过后结算第一笔。上游作者确认了你指出的问题，或根据你的建议修改了测试，团队核实后再结算第二笔。

## 常见问题

- **认领后无法继续怎么办？** 请尽早在任务下告知发布人。ACT4 评审任务和 Bug 分析任务在关联交付 PR 前，还可以单独评论 `/unclaim` 退领。
- **找不到认领的任务怎么办？** 登录 GitHub 后打开[我认领的任务](https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20is%3Aopen%20assignee%3A%40me)。如果还在等确认，请查看原任务的评论。
- **没有合适的任务，可以直接贡献吗？** 可以。发现文档问题、想讨论技术细节或发起协作项目，可以[选择对应的 Issue 模板](https://github.com/OpenXiangShan/XiangShanLab/issues/new/choose)。已有明确的修改，也可以直接[提交 PR](../README.md#参与贡献)。
