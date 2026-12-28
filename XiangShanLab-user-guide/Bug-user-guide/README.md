# 香山 Bug 分析与 ACT4 覆盖调查指南

从一条香山 Issue 出发，在缺陷版本上复现问题，分析 RTL 根因，再检查现有 ACT4 测试能否触发并检出同一错误。

**完整实战教程：[香山 Issue #5943：从认领任务到提交 Bug 分析 PR](./issue-5943/README.md)**，包含缺陷版本 emu 的编译、缺陷复现和 ACT4 覆盖调查的全部命令。

[查看待认领的 Bug 分析任务](<https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20is%3Aopen%20label%3Abug-task%2Favailable>) · [自己创建任务](./Bug参与指南/README.md#自己创建任务) · [香山 Bug 参与指南](./Bug参与指南/README.md)

## 从认领到验收

| 步骤 | 需要做什么 |
| --- | --- |
| [第 1 步：创建与认领 Bug 分析任务](./Bug参与指南/README.md#认领-bug) | 在任务单下评论 `/assign`。发布人用 `/confirm` 确认后，核对指派结果和截止时间，并在认领后 12 小时内确认质押。 |
| [第 2 步：复现缺陷](./Bug参与指南/README.md#第-2-步复现缺陷) | 在香山缺陷版本上运行复现用例。没有现成用例时，构造最小测试用例。 |
| [第 3 步：现有 ACT4 测试能检出这个缺陷吗？](./Bug参与指南/README.md#第-3-步现有-act4-测试能检出这个缺陷吗) | 运行对应的 ACT4 自检 ELF，分别判断能否触发、能否检出。确认漏测后，向上游提出[补测建议](./Bug参与指南/README.md#上游补测-issue-模板)。 |
| [第 4 步：提交 Bug 分析 PR](./Bug参与指南/README.md#第-4-步提交-bug-分析-pr) | 按任务单整理[三份分析材料](./Bug参与指南/README.md#41-整理-010203-三份材料)，提交一个非草稿 PR，正文单独一行写 `Refs #任务单号`。 |
| [第 5 步：申请验收并跟进评审](./Bug参与指南/README.md#第-5-步申请验收并跟进评审) | 在 PR 合并前回到原任务单，单独评论 `/complete #交付PR号`。跟进评审，PR 合并后机器人自动关闭任务单。 |

**Bug 分析和 ACT4 补测分别认领、独立验收。** 如需补测，香山团队会另发 `[ACT4 TODO]` 任务，请按[《ACT4 社区参与指南》第 2 部分](../ACT4-user-guide/ACT4-社区参与指南/README.md#2-认领计划内的测试任务)另行认领。
