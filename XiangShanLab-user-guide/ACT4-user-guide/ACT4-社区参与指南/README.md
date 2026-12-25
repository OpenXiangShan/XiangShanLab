# 如何通过 XiangShanLab 参与 ACT4 社区贡献

![贡献者参与 ACT4 的五个方向：评审已有 PR 对应 Review 审查，其余四个方向对应 PR 实现。两类任务的成果通过审核后，由香山团队统一提交上游，并保留贡献者个人署名。](./assets/act4-paths.png)

香山团队将图中的五个贡献方向整理成两类任务，在 [XiangShanLab Issues](https://github.com/OpenXiangShan/XiangShanLab/issues) 发布。贡献者可以从熟悉的一条指令、一组测试或一个处理器问题入手，按任务目标选择参与方式。

## 一、如何选择任务？

点击方向标签可查看对应的 GitHub 任务。想直接认领，可先看[待认领任务](https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20is%3Aopen%20label%3Aact4%2Favailable)。

| 贡献方向 | 方向标签 | 任务类型 | 主要交付内容 |
| --- | --- | --- | --- |
| 评审已有 PR | [`act4/review-task`](https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20label%3Aact4%2Freview-task) | Review 审查 | 提交 Review 报告，跟进上游回复并记录复核结论 |
| 认领计划内的 TODO | [`act4/todo-task`](https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20label%3Aact4%2Ftodo-task) | PR 实现 | 核对或登记上游 Issue，提交社区代码 PR 链接，跟进上游评审，按需补交补丁 |
| 把真实缺陷变成测试用例 | [`bug-task`](https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20label%3Abug-task) | Bug 分析 → PR 实现 | 先复现并分析缺陷；如需补测，再认领独立的 TODO 任务 |
| 针对测试缺口提出新计划 | [`act4/test-plan-task`](https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20label%3Aact4%2Ftest-plan-task) | PR 实现 | 测试计划、测试或覆盖点及验证结果 |
| 改进 ACT4 依赖的上游项目 | [`act4/dependency-task`](https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20label%3Aact4%2Fdependency-task) | PR 实现 | 依赖项目的改动和前后对比结果 |

## 二、五个贡献方向，分别怎么参与？

### 1. 评审已有 PR（Review）

![Review 流程：贡献者用 /assign 认领，香山团队确认后，贡献者验证并提交报告 PR，用 /complete 申请验收。香山团队向上游反馈后，贡献者用 /followup 记录复核结论，香山团队核对后结单。](./assets/act4-review-flow.png)

#### 第 1–2 步：认领范围与报告要求

[查看待认领的 Review 任务](https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20is%3Aopen%20label%3Aact4%2Freview-task%20label%3Aact4%2Favailable) · [查看我已认领的任务](https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20is%3Aopen%20label%3Aact4%2Freview-task%20assignee%3A%40me)

一个上游 PR 可能拆成多张 `[ACT4 Review]` 任务单。只需验证本单指定的版本和范围。关联交付 PR 前如需退领，在原任务单下单独评论 `/unclaim`。

**只有 Review 报告（`03-review.md`）必交。** 报告应写清评审范围、验证依据和结论。需要展开说明时，可在同一个 PR 中附上 01、02 中的一份或两份，无需创建空文件。具体写法见[模板和示例](../templates/review/00-ACT4三份交付物写作指南.md)。

| 要求 | 交付材料 | 需要回答的问题 |
| --- | --- | --- |
| **必交** | Review 报告 `03-review.md` | 独立验证了哪些改动？结论和依据是什么？有哪些限制？发现问题时，影响和修改建议是什么？ |
| 可选 | 香山 RTL 场景分析 `01-rtl-analysis.md` | 香山实际执行了什么？哪些源码、信号和波形能证明目标场景发生了？ |
| 可选 | ACT4 测试形式化描述 `02-test-description.md` | 给定输入和运行条件，规范要求的结果是什么？测试检查了什么，能否发现错误？ |

**没有发现缺陷也可以通过验收。** 写清检查了哪些场景，哪些结论来自实际运行、哪些来自代码分析，还有哪些限制。发现问题时，请附上代码位置、预期与实际结果、影响和修改建议。

#### 第 3–4 步：交付目录和 PR 编号

将报告和可选材料放在任务单指定的 `ACT4-Contribution/Review/` 子目录，从个人 Fork 向 `OpenXiangShan/XiangShanLab` 的 `master` 分支提交一个非草稿 PR。以 [XiangShanLab 任务 #217](https://github.com/OpenXiangShan/XiangShanLab/issues/217) 为例，假设贡献者的交付 PR 是 `#318`：

| 哪个编号 | 用在哪里 |
| --- | --- |
| 上游 PR `#3458` | 材料放在 `ACT4-Contribution/Review/3458/`。如果评审范围已拆分，请复制机器人给出的含子任务编号的完整路径。 |
| 任务 Issue `#217` | 交付 PR 正文单独一行写 `Refs #217`，另附任务单指定的完整 40 位上游提交 SHA（评审版本号）。 |
| 交付 PR `#318` | 回到任务 **#217**，单独评论 `/complete #318` 申请验收。这里填写贡献者在 XiangShanLab 的交付 PR 号。 |

#### 第 5 步：初检失败或需要补充材料时怎么办？

- **初检未通过**：按提示修正后，在任务单下重新评论 `/complete #交付PR号`。
- **待补充**：交付 PR 已关联，直接更新原 PR，等待复审，无需重复申请。
- **待合并**：香山团队将合并通过审核的交付 PR。此时如有新提交，需要重新审核。
- **待提交上游**：交付 PR 已合并，请继续关注原任务单，等待香山团队贴出上游评审链接。

需要刷新进度时，在原任务单下单独评论 `/sync`。如果任务显示「待修正」，请查看任务单提示，联系香山团队处理。详见 [Review 交付与验收规则](../../../ACT4-Contribution/README.md#认领与交付)。

#### 第 6–7 步：复核结论怎么写？

上游提出疑问时，补充验证依据；上游修改测试后，用原场景检查问题是否解决；如果上游未采纳，记录原因。每次有新进展时，在原任务单单独评论，写清复核版本、结果和遗留问题。例如：

```text
/followup 已复核上游提交 a1b2c3d。用报告中的输入复测后，新增用例已能检出原问题，无需再补充材料。
```

各条意见都有处理结果且没有待办后，香山团队会关闭任务单，无需等待整个上游 PR 合并。

两种特殊情况：

- **无需单独向上游反馈**：例如，同组任务已统一提交本单的验证结果。香山团队在原任务单说明原因后即可结单，贡献者无需重复提交。
- **上游一直未回复**：香山团队贴出评审链接满 **14 天**后，贡献者再次核对最新版本，用 `/followup` 记录结果。香山团队根据复核结果判断是否结单。

### 2. 认领计划内的测试任务（TODO）

![TODO 流程：认领后核对已登记的上游 Issue，未登记时用 /issue 提交。上游同意后贴回回复链接即可开发。Fork 香山团队仓库，从对应任务分支开发并向该分支提交 PR；香山团队核实回复后，贡献者用 /pr 交付。香山团队提交上游后，贡献者继续跟进。](./assets/act4-todo-flow.png)

<a id="认领-todo"></a>

#### 第 1 步：认领 TODO

[查看待认领的 TODO 任务](https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20is%3Aopen%20label%3Aact4%2Ftodo-task%20label%3Aact4%2Favailable) · [查看我已认领的 TODO 任务](https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20is%3Aopen%20label%3Aact4%2Ftodo-task%20assignee%3A%40me)

在任务单下评论 `/assign`。香山团队回复 `/confirm` 并成功指派后，先看任务单中是否已有「上游 Issue」。

香山团队仓库的 `act4` 分支自动跟随上游。首次创建任务分支前，机器人会再同步一次，再从最新的 `act4` 切出 `task-<XiangShanLab 任务单号>`。例如，任务单 **#217** 对应 **`task-217`**。每个分支只放本单的改动，后续同步不改动已有任务分支。若任务单提示分支尚未就绪，可评论 `/sync` 重试，仍未就绪请联系发布人。

**一次认领，先确认方案，再提交代码。** `/issue` 和 `/pr` 在同一张 `[ACT4 TODO]` 任务单下单独评论，命令与完整链接之间留一个空格。无需再发 `/complete`。登记上游 Issue 前可评论 `/unclaim` 退领；登记后如需退领，请联系香山团队。

#### 第 2–3 步：核对或登记上游 Issue

任务可以独立发起，也可以承接已完成的 Bug 分析。**前置 Bug 任务**用于了解复现条件和已有结论；**上游 Issue**用于与 ACT4 维护者讨论方案。两者不能互相替代。

| 任务单上的情况 | 贡献者怎么做 |
| --- | --- |
| 已预填上游 Issue，认领后显示「等待上游确认」 | 打开原讨论，核对问题和方案。无需另开 Issue，也无需发送 `/issue`。已有明确同意的回复时，直接看第 4 步。 |
| 尚未登记，已有本人创建的 Issue | 在原讨论补充依据和方案，用下方 `/issue` 命令登记。 |
| 尚未登记，已有其他人创建的 Issue | 在原任务单贴出讨论链接，请香山团队用 `/issue` 登记。保留当前认领，无需重复开单。 |
| 没有相同 Issue | 按下面的模板向上游提出方案，再用 `/issue` 登记本人提交的链接。 |

按[上游贡献指南](https://github.com/riscv/riscv-arch-test/blob/act4/CONTRIBUTING.md#pull-requests)，先搜索[已有 Issue](https://github.com/riscv/riscv-arch-test/issues) 和[相关 PR](https://github.com/riscv/riscv-arch-test/pulls?q=is%3Apr)。如果类似 PR 已关闭，先看关闭原因，避免重复提交。

##### 上游 Issue 写什么？

**一条 Issue 聚焦一个问题。** 写清遇到的失败或覆盖缺口，附上对应的规范条款、代码位置或复现依据，提出方案，请上游确认是否需要改、怎么改。

| 贡献目的 | 在 Issue 里写清楚什么 | [上游表单](https://github.com/riscv/riscv-arch-test/issues/new/choose) |
| --- | --- | --- |
| 报告缺陷 | 使用的 ACT 版本、测试和运行配置，如何复现，预期与实际结果有何差异。能复现时附上命令和关键日志。 | Bug report |
| 讨论现有代码 | 链接到具体代码或 TODO，说明当前行为、自己的理解，以及希望上游确认的问题。 | Question |
| 提出修复方案 | 说明问题的影响、拟修改的位置和理由，以及如何对比修复前后的结果。已有缺陷报告时，直接在原 Issue 下讨论方案。 | 对应的 Bug report |
| 补充测试或覆盖点 | 说明现有测试漏掉的场景、对应的规范依据、准备增加的测试或覆盖点，以及如何验证该场景确实被覆盖。 | Feature request |

例如，某个处理器在一组特殊输入下出错，而 ACT 还没有覆盖这组输入，适合从**补充测试或覆盖点**入手。可以附上处理器配置、触发问题的输入和规范规定的预期结果，说明新增测试的价值。

##### 上游 Issue 模板

以新增测试为例，贡献者用自己的 GitHub 账号在上游选择 **Feature request**，将 **Affected area** 选为 **Tests**（新增覆盖点则选 **Coverpoints**），参考以下示例填写其余字段：

```text
Title: [Feature] Add coverage for [scenario] in [instruction or extension]

Problem or motivation:
The current tests cover [existing cases] but miss [specific input or condition].
According to [specification section and link], [expected behavior].

Proposed solution:
I propose adding [test or coverpoint]. I would verify it by [validation method].
Would this approach fit the test plan? I'd be happy to implement it. Thank you!

Additional context:
[Link to the TODO, test plan, or a reproducible example.]

--BOSC(Beijing Institute of Open Source Chip)
```

需要登记本人创建的 Issue 时，复制 Issue 的完整链接，回到**原 XiangShanLab 任务单**下评论：

```text
/issue https://github.com/riscv/riscv-arch-test/issues/<编号>
```

校验未通过时，按提示修正后重新发送 `/issue`。校验通过后，任务进入「等待上游确认」。**链接登记成功不代表方案获批。**

#### 第 4 步：如何同步上游意见？

上游维护者已明确同意方案时，无需重复征求意见。贡献者复制**同意方案的那条回复**的链接，在原任务单下用普通评论贴出链接，例如：

```text
上游已同意方案，回复见：https://github.com/riscv/riscv-arch-test/issues/<编号>#issuecomment-<回复编号>
```

**上游明确同意方案后，贴出回复链接即可开始开发和验证，无需等待香山团队确认。** 香山团队会在开发期间核实回复。核实结果用于第 7 步的 `/pr` 交付。

如果上游建议调整方案，在原 Issue 中继续讨论。如果上游明确不接受当前方案，将回复链接贴回原任务单，与香山团队商量下一步：有其他可行方案就重新调研，无需重新认领；如果不再继续，由香山团队说明原因并终止任务。

#### 第 5 步：开发、验证与签名

打开 **[XiangShanLab/riscv-arch-test](https://github.com/XiangShanLab/riscv-arch-test)**，点击 **Fork**，将香山团队的仓库 Fork 到个人账号，再将个人 Fork 克隆到本地。若已有同一项目的个人 Fork，可以直接复用。

在本地仓库中，`origin` 指向个人 Fork，`xiangshan` 指向香山团队仓库。即使个人 Fork 只包含默认分支，也能从香山团队拉取本单的任务分支。以任务单 **#217** 为例，将 `217` 换成实际的 XiangShanLab 任务单号：

```bash
# 只需添加一次
git remote add xiangshan https://github.com/XiangShanLab/riscv-arch-test.git

# 从团队任务分支创建个人开发分支
git fetch xiangshan task-217
git switch --no-track -c add-missing-tests-217 xiangshan/task-217
```

按[上游环境说明](https://github.com/riscv/riscv-arch-test/blob/act4/README.md#getting-started)安装依赖，然后运行 `mise run prek-install` 安装提交前检查。

`add-missing-tests-217` 是示例分支名。源文件应包含适用的 SPDX 许可证标识。修改 Python 代码时补全类型标注，通过 Ruff 和 Pyright 检查。提交前运行 `mise run prek`，并按改动类型验证实际效果：

| 改了什么 | 如何验证 |
| --- | --- |
| 测试用例 | 选择适合目标指令的 DUT 配置，编译并运行相关测试，例如 `make spike EXTENSIONS=I`。将 `I` 换成实际套件。鼓励有条件的贡献者在[香山（XiangShan）上复测](../ACT4-测试运行指南.md#xiangshan)，并在 PR 中附上香山版本、运行配置和实测结果。香山复测为可选项。 |
| 测试生成器或覆盖点 | 参考[上游开发指南](https://github.com/riscv/riscv-arch-test/blob/act4/docs/DeveloperGuide.md)，用 `make tests EXTENSIONS=I` 重新生成测试和覆盖点，再编译运行。有覆盖环境时，用 `make coverage EXTENSIONS=I` 核对目标 bin 是否命中。 |
| 测试框架 | 用同一条命令或同一个示例，对比修改前的失败和修改后的通过结果。 |
| 文档 | 按实际使用过程核对步骤，并检查最终渲染效果。 |

**使用 AI 辅助修改测试时**，按[上游 AI 辅助贡献要求](https://github.com/riscv/riscv-arch-test/blob/act4/CONTRIBUTING.md#ai-assisted-contributions)重新生成 `tests/` 和 `coverpoints/`，在 Sail 和至少一个其他模型上编译并跑通。例如，针对 `I` 套件：

```bash
make tests EXTENSIONS=I
make sail spike EXTENSIONS=I
```

有覆盖环境时附上目标 bin 的命中结果。贡献者应理解每一处改动，能独立回答评审问题。

##### 提交代码：署名与签名

**每个 commit 都要同时满足两项要求，包括评审后追加的修改。** 先核对 `git config user.name` 和 `git config user.email`，使用真实姓名和 GitHub 已验证的邮箱，按 [GitHub 提交签名说明](https://docs.github.com/en/authentication/managing-commit-signature-verification)配置 SSH 或 GPG 签名。

- 小写 `-s`：在提交信息末尾添加 `Signed-off-by`，声明有权按项目许可提交这份改动（[DCO](https://github.com/riscv/riscv-arch-test/blob/act4/CONTRIBUTING.md#developer-certificate-of-origin-dco)）。
- 大写 `-S`：为 commit 添加[数字签名](https://github.com/riscv/riscv-arch-test/blob/act4/CONTRIBUTING.md#commit-signing)。推送后，在 GitHub 的 Commits 页面确认每个提交都显示 `Verified`。

提交标题建议用一句英文写清改动和适用场景，必要时在正文补充修改依据。例如，为 `ADD` 补充源寄存器与目标寄存器重叠的测试，可在暂存相关文件后执行：

```bash
git diff --cached
git commit -s -S -m "Test ADD with overlapping source and destination registers"
git log --show-signature -1
git push -u origin HEAD
```

#### 第 6–7 步：社区 PR 正文与第二次交付

将开发分支推送到个人 Fork 后，打开[香山团队仓库的 PR 页面](https://github.com/XiangShanLab/riscv-arch-test/pulls)，点击 **New pull request → compare across forks**。创建非草稿 PR 前，核对两侧的仓库和分支：

| GitHub 选项 | 仓库 | 分支 |
| --- | --- | --- |
| 目标（base repository / base） | `XiangShanLab/riscv-arch-test` | 本单的任务分支，如 `task-217` |
| 来源（head repository / compare） | 贡献者的个人 Fork | 本次任务的开发分支，如 `add-missing-tests-217` |

**贡献者先向香山团队提 PR，验收后由香山团队统一向上游提交。** 一份社区 PR 对应一个已确认的上游 Issue。正文请保留以下两个完整链接，替换示例中的编号和说明：

```text
任务单：https://github.com/OpenXiangShan/XiangShanLab/issues/<任务编号>
上游 Issue：https://github.com/riscv/riscv-arch-test/issues/<上游编号>

改动原因：原测试遗漏了什么？如修改预期结果，附上对应规范条款。
具体改动：补充了哪些场景，或修改了哪些生成逻辑？
验证结果：列出实际运行的命令、配置、结果和覆盖证据，注明未验证的部分。
AI 使用情况：未使用，或列出使用的工具及用途。
```

香山团队核实上游回复后，任务会显示「开发中」。此时可在**原 XiangShanLab 任务单**下单独评论以下命令申请验收。请在社区 PR 合并前完成这一步：

```text
/pr https://github.com/XiangShanLab/riscv-arch-test/pull/<编号>
```

#### 第 8 步：社区验收时如何修改？

- **链接初检未通过**：按提示修正后，重新评论 `/pr <社区 PR 链接>`。
- **需要修改**：直接更新已关联的社区 PR，等待香山团队复审最新版本，无需再发 `/pr`。需要刷新进度时，可在原任务单评论 `/sync`。

验收通过后，香山团队将社区 PR 合入对应任务分支，机器人随即关闭任务单。香山团队保留贡献者署名，从该分支向上游提交 PR。`Fixes #<上游编号>` 用在**上游 PR** 中，社区 PR 请保留两个完整链接。香山团队会将上游 PR 链接贴回原任务单。**即使任务单已关闭，贡献者仍需跟进上游评审。**

#### 第 9 步：上游要求修改时，如何提交补丁？

从原任务单打开上游 PR，关注维护者的评审意见。有新进展时，在原任务单用普通评论同步处理结果。

- **需要补充说明**：贴出上游意见的链接，说明判断依据，必要时附上复现步骤或验证结果。
- **需要修改代码**：按上游意见修改并重新验证，新增 commit 同样使用 `-s -S`。向同一团队任务分支提交补丁 PR，在原任务单贴出补丁 PR 链接，附上对应的评审意见、修改说明和验证结果。香山团队审核后更新原上游 PR，贡献者继续跟进，无需另开上游 PR。
- **上游给出最终结果**：上游 PR 合并后，香山团队核实合并结果，结算第二阶段积分。如果上游明确不采纳，贡献者将讨论链接和原因贴回原任务单。

### 3. 把真实缺陷变成测试用例

![从缺陷到测试的流程：贡献者认领 Bug 分析任务，复现缺陷、调查 ACT4 覆盖，提交分析 PR 后用 /complete 申请验收。如需补测，香山团队另发 TODO。贡献者在新单认领，向上游确认方案，开发并验证回归测试，用 /pr 交付社区 PR，继续跟进上游评审。](./assets/act4-bug-flow.png)

#### 第 1 步：认领 Bug 分析任务

[查看待认领的 Bug 分析任务](https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20is%3Aopen%20label%3Abug-task%2Favailable) · [查看我已认领的 Bug 分析任务](https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20is%3Aopen%20label%3Abug-task%20assignee%3A%40me)

**Bug 分析和 ACT4 补测分别认领、独立验收。** 想从复现缺陷开始，选择标题以 `[TASK]` 开头、带 `bug-task` 标签的任务。如果已有分析结论，想直接参与补测，可从第 6 步开始，查找承接该分析的 TODO。

在 Bug 任务单下单独评论 `/assign`。发布人回复 `/confirm` 后，核对 **Assignees** 中是否有自己的账号，查看机器人给出的截止时间，并在认领后 **12 小时内**[确认质押](../../task-participation.md#2-在任务下申请认领)。关联交付 PR 前如需退领，在原任务单下单独评论 `/unclaim`。

#### 第 2 步：复现缺陷，提取测试条件

在任务指定的香山缺陷版本上复现问题。固定配置和输入，每次只改变一个条件做对照，找出触发错误所需的最小指令序列。结合日志和波形，从最早出现异常的信号追到软件能读到的错误结果。具体方法见[香山 Bug 参与指南](../../Bug-user-guide/Bug参与指南/README.md)。

按[三份交付物写作指南](../../Bug-user-guide/templates/bug-analysis/00-Bug分析三份交付物写作指南.md)整理分析过程和结果。

| 交付材料 | 需要回答的问题 |
| --- | --- |
| [01 复现与 RTL 根因分析](../../Bug-user-guide/templates/bug-analysis/01-Bug复现与RTL根因分析模板.md) | 哪个提交、配置和输入能复现？哪个周期首次出错？哪段 RTL 在什么条件下导致了最终错误？ |
| [02 测试条件与 ACT4 覆盖调查](../../Bug-user-guide/templates/bug-analysis/02-测试条件与ACT4覆盖调查模板.md) | 在什么初始状态下执行哪些指令？规范和平台允许哪些结果？现有用例能否触发并检出同一错误？ |
| [03 分析交付与 PR 提交](../../Bug-user-guide/templates/bug-analysis/03-分析交付与PR提交模板.md) | 结论和证据在哪里？还有哪些待验证项？如需补测，上游讨论和建议的测试方案在哪里？ |

如果问题只涉及内部实现、构建或工具，在 02 第 4 节写明影响范围和适用的回归方法，直接汇总到 03，进入第 4 步。

#### 第 3 步：现有 ACT4 测试能检出这个缺陷吗？

先查测试计划、生成器和手写用例，再把目标配置选中的 ACT4 自检 ELF 放到[香山缺陷版本上运行](../ACT4-测试运行指南.md#xiangshan)。记录 ACT4 提交号、配置和用例，按[覆盖调查指南](../../Bug-user-guide/Bug参与指南/README.md#3-调查-act4-测试覆盖)分别核对两件事。

- **能否触发？** 实际执行的指令和输入是否满足复现条件？运行时是否出现了同一错误值？
- **能否检出？** 自检程序比较了哪些字段？错误值是否让程序在对应的检查点报告失败？

以[香山 #5943 的手写自检程序](../../Bug-user-guide/examples/issue-5943/README.md#只改变向量长度做对照)为例，在缺陷版本 `f3cc750` 的单核 `MinimalConfig` 上执行 `vsse16.v`，固定基址为 `0x19`、步长为 1。`vl=1` 时，异常地址寄存器 `mtval` 记录了预期的 `0x19`。改成 `vl=25` 后，首元素仍然触发访问错误，`mtval` 却记录了末元素地址 `0x31`。

[实际调查的两个 ACT4 自检 ELF](../../Bug-user-guide/examples/issue-5943/ACT4.md#覆盖结论) 都通过了，但查到的四处存储访问错误片段均为 `vl=1`，只访问一个元素。因此结论是**证据不足**，还要查其他用例有没有多元素访问，以及出现错误地址时自检走哪条分支。

| 02 第 5 节的结论 | 判断依据 | 接下来怎么做 |
| --- | --- | --- |
| **已检出** | 现有用例触发了同一错误，自检因此失败。 | 附上用例、失败 PC 和关键日志，进入第 4 步。 |
| **证据不足** | 只有覆盖点命中记录，或只查到个别用例未触发。 | 列出已查范围，继续核对其他用例的输入、执行路径和自检结果。 |
| **确认漏测** | 调查范围内的相关用例均缺少必要的触发条件，或所有实测出现同一错误值的用例都通过了自检。 | 写明缺少的输入或检查项，向 ACT4 上游提出补测方案。 |

确认漏测后，先查[已有 Issue](https://github.com/riscv/riscv-arch-test/issues) 和[相关 PR](https://github.com/riscv/riscv-arch-test/pulls?q=is%3Apr)。已有讨论时在原 Issue 补充证据，首次提出时可参考[上游 Issue 模板](#上游-issue-模板)。用普通评论将链接贴回 **Bug 任务单**，在 02 第 5 节记录链接和维护者的回复。

#### 第 4–5 步：提交分析材料，申请验收

将 01、02、03、复现程序、重跑脚本、关键日志和波形证据放到机器人给出的「本单提交目录」，更新所属章节的 `VERSIONS.md`。从个人 Fork 向 `OpenXiangShan/XiangShanLab` 的 `master` 分支提交一个非草稿 PR。

假设分析的是香山 **#5943**，XiangShanLab 的 Bug 任务单是 **#320**，交付 PR 是 **#326**，三个编号分别用在以下位置。

| 哪个编号 | 用在哪里 |
| --- | --- |
| 香山 Issue `#5943` | 对应目录 `xiangshan-course/docs/<所属目录>/xiangshan-issue-5943/`，完整路径以机器人提示为准。 |
| Bug 任务单 `#320` | 交付 PR 正文单独一行写 `Refs #320`，另附复现方法、根因和覆盖结论。 |
| 交付 PR `#326` | 回到任务 **#320**，单独评论 `/complete #326` 申请验收。 |

初检未通过时，按提示修正后重新申请。已关联 PR 后，直接更新原 PR，回复评审意见，并在 03 中记录交付链接和进展。两位维护者批准当前版本、交付 PR 合并后，机器人关闭 Bug 任务单。详见[Bug 分析任务验收规则](../../task-participation.md#bug-分析任务-task--bug-task)。

#### 第 6–7 步：另行认领补测任务，确认上游方案

如需补测，香山团队会另发 `[ACT4 TODO]` 任务。打开[待认领的 TODO 任务](https://github.com/OpenXiangShan/XiangShanLab/issues?q=is%3Aissue%20is%3Aopen%20label%3Aact4%2Ftodo-task%20label%3Aact4%2Favailable)，从「前置 Bug 任务」查看分析单或已合并的交付 PR。**即使原分析由你完成，也要在新任务单下评论 `/assign`，等待发布人确认指派。**

按[认领 TODO](#认领-todo)的第 2–4 步核对「上游 Issue」。已预填时沿用原讨论。尚未登记时，在 TODO 任务单下用 `/issue <上游 Issue 链接>` 登记本人创建的 Issue。如果 Issue 由其他人创建，贴出链接请任务发布人登记。上游明确同意方案后，将**同意方案的那条回复**的链接贴回 TODO 任务单，即可开始开发。

#### 第 8 步：怎样把复现条件写成回归测试？

Fork [XiangShanLab/riscv-arch-test](https://github.com/XiangShanLab/riscv-arch-test)，从团队的 `task-<TODO 任务单号>` 创建个人开发分支。根据 02 中的调查结论选择改动位置。

- **缺少触发条件**时，调整生成器的输入或补充手写用例，核对生成的 ELF 实际执行了哪些指令、使用了哪些输入。
- **已触发、未检出**时，沿着自检分支找出错误值为什么能通过，补上遗漏的字段比较，或修正跳过检查的条件。

以 #5943 为例，若后续调查确认漏测、上游同意补测，可以把手写程序中的两组输入设计成一对测试。根据目标平台选择故障地址，保留能区分首元素和后续元素的条件。

```text
适用条件：平台支持精确向量异常，并为该存储访问错误报告故障地址。
对照用例：设置 vl=1，让首元素触发存储访问错误。
目标用例：保持基址和步长，增加向量长度，使首元素和后续元素的地址不同且都落在不可写区域。
自检判据：确认异常来自目标指令、异常类型正确，再检查异常地址是否为首元素的故障地址。
```

**检查哪个寄存器取决于异常进入的特权级。** 手写程序在 M 模式读取 `mtval`，而上述两个 ACT4 用例在 S/HS 模式读取 `stval`。要跟到[地址比较后的分支](../../Bug-user-guide/examples/issue-5943/ACT4.md#自检-elf-和参考签名)，确认错误地址确实会让自检失败。

按 TODO 的[开发、验证与签名](#第-5-步开发验证与签名)要求运行测试。有条件时，用同一份自检 ELF 对比香山缺陷版本和修复版本。预期对照用例在两边都通过，目标用例在缺陷版本上因**地址比较失败**而报错，在修复版本上通过。记录实测值、失败位置和日志，注明尚未验证的部分。

#### 第 9–10 步：交付测试，跟进上游评审

向同一团队任务分支提交非草稿社区 PR，正文附上 TODO 任务单和上游 Issue 的完整链接、改动说明及验证结果。香山团队核实上游回复、任务显示「开发中」后，在 **TODO 任务单**下单独评论以下命令。请在社区 PR 合并前完成这一步。

```text
/pr https://github.com/XiangShanLab/riscv-arch-test/pull/<编号>
```

验收通过后，香山团队合并社区 PR，保留贡献者署名并向上游提交。任务单关闭后，贡献者继续跟进上游评审。如需修改，向同一团队任务分支[提交补丁 PR](#第-9-步上游要求修改时如何提交补丁)，在 TODO 任务单贴出补丁链接和复测结果。

### 4. 针对测试缺口提出新计划

认领 **PR 实现** 任务后，对照规范和现有测试计划，在上游 Issue 中列出遗漏的场景、触发条件和预期结果，说明准备如何验证。上游确认后，按任务单范围更新测试计划、补充测试或覆盖点，在交付 PR 中说明如何确认目标场景已被覆盖。

### 5. 改进 ACT4 依赖的上游项目

认领 **PR 实现** 任务后，先核对任务单指定的依赖项目和版本。在对应项目的上游 Issue 中附上复现或对比结果，说明问题如何影响 ACT4，并提出改进方案。

上游确认后，按约定为 UDB 补充配置、改进 Sail 参考模型，或为 cover-float 补充浮点用例。向任务单指定的社区仓库提交 PR，附上改动前后的验证结果。

## 三、积分和署名

积分按内部验收和上游认可两个节点发放。提交 TODO 的上游 Issue 链接只记录进度，不单独发放积分。

- **第一阶段：内部验收。** 交付 PR 通过审核并合并归档后结算。
- **第二阶段：上游认可。** 香山团队核实上游合并了实现 PR，或明确认可了评审意见或验证结果后结算。Review 任务结单和第二阶段积分分开判断。仅凭任务已关闭或被评审的上游 PR 已合并，无法判断评审意见是否被采纳。

香山团队对外提交时会注明每位实际贡献者的 GitHub 账号和具体工作。代码提交保留实际开发者的作者署名，组织贡献计入 BOSC。
