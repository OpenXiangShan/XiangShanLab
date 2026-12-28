# 香山 Bug 参与指南

在 XiangShanLab 中，Bug 分析任务以 `[TASK]` 开头，带有 `bug-task` 标签。认领后，你需要在香山缺陷版本上复现问题，分析 RTL 根因，并调查现有 ACT4 测试能否检出同一错误。

> 完整走一遍流程可参考实战教程：[香山 Issue #5943：从认领任务到提交 Bug 分析 PR](../issue-5943/README.md)。

[指南首页](../README.md) · [三份分析材料](#41-整理-010203-三份材料) · [ACT4 社区参与指南「把真实缺陷变成测试用例」](../../ACT4-user-guide/ACT4-社区参与指南/README.md#3-把真实缺陷变成测试用例)

<a id="工作流程"></a>

![Bug 分析流程：认领任务、复现缺陷、调查 ACT4 覆盖、提交分析 PR，再用 /complete #交付PR号 申请验收。PR 通过验收并合并后，机器人关闭任务单。如需补测，香山团队另发 TODO 任务。](../../ACT4-user-guide/ACT4-社区参与指南/assets/act4-bug-flow.png)

<a id="认领-bug"></a>

## 第 1 步：创建与认领 Bug 分析任务

[查看待认领的 Bug 分析任务](<https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20is%3Aopen%20label%3Abug-task%2Favailable>) · [查看我已认领的 Bug 分析任务](<https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20is%3Aopen%20label%3Abug-task%20assignee%3A%40me>)

你可以认领已有任务，也可以自己选题。自选题时，先用香山 Issue 编号搜索[已有的 Bug 分析任务](<https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20label%3Abug-task>)，确认没有对应任务后再创建。

### 自己创建任务

有 XiangShanLab 仓库写权限的贡献者可以自己发布并认领任务。若没有写权限，可将香山 Issue 链接和分析计划发给香山团队，请团队代为发布，再由你认领。

1. 在 XiangShanLab 的 **Issues → New issue** 中选择[创建 Bug 分析任务](https://github.com/OpenXiangShan/XiangShanLab/issues/new?template=bug_task.yml)，保留标题前缀 `[TASK]`，例如 `[TASK] 香山 Issue #5943`。
2. 选择所属目录，在「香山 Issue」中填写缺陷链接或编号（如 [5943](https://github.com/OpenXiangShan/XiangShan/issues/5943)），写清复现目标和分析范围。
3. 按需调整预填的交付清单，填写难度、预估工时和质押积分后提交。表单会自动添加 `bug-task` 标签。

### 认领任务

1. 看到 `bug-task/available` 标签后，在 XiangShanLab 任务单下单独评论 `/assign`。
2. 由原发布人单独评论 `/confirm`。**自己发布、自己认领时**，等机器人列出你的账号为申请人后，再由你发送这条评论。
3. 确认 **Assignees** 中有你的账号，查看机器人给出的截止时间，并在认领后 **12 小时内**[确认质押](../../task-participation.md#2-在任务下申请认领)。接下来按第 2–5 步复现缺陷、分析覆盖情况、提交 PR 并申请验收。

**Bug 分析和 ACT4 补测分别认领、独立验收。** 想直接参与补测，可[认领已有的 TODO 任务](../../ACT4-user-guide/ACT4-社区参与指南/README.md#认领-todo)。

### 退领与取消任务

- **尚未关联交付 PR**：如需退领，在原任务单下单独评论 `/unclaim`。机器人确认退领后，任务重新开放认领。
- **已关联交付 PR**：如需退领，先关闭尚未合并的交付 PR，等机器人解除关联后，再在原任务单下单独评论 `/unclaim`。
- **取消任务**：如果任务创建有误或决定终止，发布人可在任务显示 `bug-task/available`（待认领）时，点击 **Close issue** 旁的下拉箭头，选择 **Close as not planned** 并确认关闭。

> 已有人申请或认领时，请先退领。直接关闭任务单，机器人会自动重新打开。

<a id="1-复现-bug-并分析波形"></a>
<a id="2-分析-rtl-根因"></a>

## 第 2 步：复现缺陷

查看任务单或相关 Issue 中的复现用例。**如果没有现成的复现用例，请根据问题描述构造一个最小测试用例。** 编译缺陷版本 emu 和复现缺陷的完整命令见 [#5943 实战教程第 2 步](../issue-5943/README.md#第-2-步复现缺陷)；没有现成用例时，第 2 步也给出构造最小测试用例的方法。

在对应的香山版本上运行用例，记录所用的提交号、配置和实际现象。结合已有证据分析可能的原因和触发条件，注明哪些结论仍需验证。

<a id="3-调查-act4-测试覆盖"></a>

## 第 3 步：现有 ACT4 测试能检出这个缺陷吗？

根据第 2 步的复现条件，查找 ACT4 中已有的相关测试用例，在 XiangShan 缺陷版本上[运行对应的自检 ELF](../../ACT4-user-guide/ACT4-测试运行指南.md#xiangshan)。运行命令和调查记录见 [#5943 实战教程第 3 步](../issue-5943/README.md#第-3-步现有-act4-测试能检出这个缺陷吗)。

- **能否触发？** 运行用例时，是否出现了第 2 步复现的同一错误？
- **能否检出？** 出现该错误时，自检程序是否因此报告失败？

记录 ACT4 版本、配置、已检查的用例和运行结果。根据调查范围给出以下三种结论之一。

- **已检出**：已有用例触发了同一错误，自检程序因此报告失败。附上失败位置和关键日志，进入第 4 步。
- **证据不足**：例如，抽查的用例均通过，但尚未确认是否触发了同一错误。写明还需验证的条件，继续调查。
- **确认漏测**：调查范围内的相关用例都缺少必要的触发条件，或所有触发同一错误的用例都通过了自检。写明缺少的输入条件或检查项。可参考第 4 步的香山 #5943 示例。

**确认漏测后**，先查找[上游已有的 Issue](https://github.com/riscv/riscv-arch-test/issues)。已有相关讨论时，直接在原 Issue 补充证据和补测建议。需要新建 Issue 时，可参考下方模板。请将上游 Issue 链接贴回 Bug 任务单。

### 上游补测 Issue 模板

向上游提出补测建议时，请打开 [Feature request](https://github.com/riscv/riscv-arch-test/issues/new?template=feature.yml) 表单，将 **Affected area** 设为 **Tests**，并保留标题前缀 `[Feature]`。

下方模板仅供参考，你可以根据实际情况自行组织正文。若直接套用模板，请替换其余方括号中的占位内容，并删去不适用的句子。

**署名为必填项。** 请在 Issue 正文末尾另起一行，填写 `--BOSC(Beijing Institute of Open Source Chip)`。

```text
Title: [Feature] Extend coverage for [instruction or extension] when [trigger condition]

Problem or motivation:
I reproduced the bug reported in [XiangShan issue link] on XiangShan [commit and configuration].
When [trigger condition], [instruction] produced [observed result].
According to [specification section and link], [expected behavior under these conditions].

I ran [test names] from ACT4 [commit] on the same XiangShan revision.
The original tests [did / did not] trigger the same error. The self-check reported [PASS / FAIL].
In [link to the test or generator], I found that [missing condition or check].

After changing [input or setting] to [value], I observed [result].
The self-check reported [PASS / FAIL].

Proposed solution:
Would it make sense to extend [test suite or test plan] to cover [scenario]
and check [observable result] against [expected value or allowed outcomes]?
Is this scenario already covered or planned elsewhere?

Additional context:
[Link to the reproducer, relevant logs, or related test plan.]

--BOSC(Beijing Institute of Open Source Chip)
```

<a id="4-提交分析材料并申请验收"></a>

## 第 4 步：提交 Bug 分析 PR

### 4.1 整理 01、02、03 三份材料

对照 Bug 任务单的「交付清单」，整理以下三份材料。

- [ ] **01 复现与 RTL 根因分析**　记录香山版本、配置和复现结果，分析 RTL 根因。附复现用例、运行脚本、关键日志和波形分析。没有现成用例时，构造最小测试用例。
- [ ] **02 测试条件与 ACT4 覆盖调查**　写明触发条件，在香山缺陷版本上运行对应的 ACT4 自检 ELF，分别说明能否触发、能否检出同一错误。确认漏测时，附上游 Issue 链接和已有回复。
- [ ] **03 分析交付与 PR 提交**　汇总分析结论、证据和待验证项，记录交付 PR 链接及评审进展。

将分析材料、复现程序、运行脚本、关键日志和波形分析放入机器人给出的「本单提交目录」。**本次 PR 仅限在该目录内新增或修改文件，并更新所属章节的 `VERSIONS.md`。**

### 4.2 提交 XiangShanLab 交付 PR

由认领人从个人 Fork 向 [OpenXiangShan/XiangShanLab](https://github.com/OpenXiangShan/XiangShanLab) 的 `master` 分支提交**一个非草稿 PR**。每个 PR 只关联一个任务。在 PR 正文中单独一行写 `Refs #任务单号`，再简述复现方法、根因分析、ACT4 覆盖结论和待验证项。

以香山 #5943 为例，假设你在 XiangShanLab 认领的 Bug 任务单是 `#320`，PR 正文可以这样写。

```text
Refs #320

在香山缺陷版本 f3cc750 的单核 MinimalConfig（StoreQueueSize=20、VSMergeBufferSize=8）上运行 vsse16.v，保持基址 0x19 和步长 1 不变。vl=1 时 mtval 为首元素地址 0x19；改为 vl=25 后首元素仍触发访问错误，mtval 却记录了末元素地址 0x31。
根因指向 StoreExceptionBuffer.selectOldest 用环形 sqIdx 比较异常先后，跨 20 项队列回绕后选错最早异常；上游 PR #6108 已改为按 (robIdx, uopIdx) 比较。
抽查的两个 ACT4 自检 ELF 均通过，但相关片段只访问单个元素（vl=1）；生成器 cp_exceptionsv_address_fault 固定 vl=1，Sv/PMP 测试计划和用例中也只有标量访存指令，现有 ACT4 无法触发多元素向量存储访问错误，结论为确认漏测。已提交上游 Issue #3497，上游回复计划在 Sv/PMP 中补充多元素用例，目前尚未实现。
```

## 第 5 步：申请验收并跟进评审

在 PR 合并前，回到**原 Bug 任务单**，贴出交付 PR 链接并对照交付清单说明完成情况。再单独评论 `/complete #交付PR号` 申请验收。

沿用上例，假设交付 PR 是 `#326`，请在任务单 `#320` 下单独发送这条评论。

```text
/complete #326
```

- **初检未通过时**，按机器人提示修正后，重新发送 `/complete #交付PR号`。
- **PR 关联成功后**，请回复评审意见，在原分支补充材料，并在 03「分析交付与 PR 提交」中记录 PR 链接和评审进展。更新原 PR 后，机器人会自动复检。

两位维护者批准当前版本后，任务进入「待合并」状态（`bug-task/ready`）。**PR 合并后，机器人会将任务标记为「已完成」（`bug-task/completed`）并自动关闭任务单。** 详见[Bug 分析任务验收规则](../../task-participation.md#bug-分析任务-task--bug-task)。

如需提前终止，请按[退领与取消任务](#退领与取消任务)操作。

如需补测，香山团队会另发 `[ACT4 TODO]` 任务。请按[《ACT4 社区参与指南》第 2 部分的 TODO 流程](../../ACT4-user-guide/ACT4-社区参与指南/README.md#2-认领计划内的测试任务)在新任务单上另行认领并完成补测。
