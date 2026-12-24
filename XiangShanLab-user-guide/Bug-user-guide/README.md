# 香山 Bug 分析与 ACT4 覆盖调查指南

从[认领一张 `[ACT4 XiangShanBug]` 任务单](./Bug参与指南/README.md#认领任务)开始。你在同一张任务单下完成复现、RTL 根因分析和现有 ACT4 测试的覆盖调查，提交分析材料并跟进交付 PR 评审。若确认漏测、需要给 ACT4 补充测试，请按 [ACT4 社区参与指南「认领计划内的测试任务」](../ACT4-user-guide/ACT4-社区参与指南/README.md#2-认领计划内的测试任务)另行认领，本指南不涉及补测。

[Bug 参与指南](./Bug参与指南/README.md) · [流程图](./Bug参与指南/assets/xiangshanbug-act4-flow.png) · [实践示例](./examples/README.md) · [ACT4 用户指南](../ACT4-user-guide/README.md)

## 从认领到交付

| 参与指南 | 要回答的问题 | 交付材料 |
| --- | --- | --- |
| [1. 复现 Bug 并分析波形](./Bug参与指南/README.md#1-复现-bug-并分析波形) | 怎样复现同一错误？波形中哪个信号最先偏离预期？ | [01 第 1、2 节](./templates/bug-analysis/01-Bug复现与RTL根因分析模板.md#1-任务背景与问题描述) |
| [2. 分析 RTL 根因](./Bug参与指南/README.md#2-分析-rtl-根因) | 哪段逻辑在什么条件下出错？如何影响最终结果？ | [01 第 3 节](./templates/bug-analysis/01-Bug复现与RTL根因分析模板.md#3-rtl-根因分析) |
| [3. 调查 ACT4 测试覆盖](./Bug参与指南/README.md#3-调查-act4-测试覆盖) | 现有用例能否触发同一错误？自检能否检出？ | [02 第 4、5 节](./templates/bug-analysis/02-测试条件与ACT4覆盖调查模板.md#4-测试触发条件提取) |
| [4. 提交分析材料并申请验收](./Bug参与指南/README.md#4-提交分析材料并申请验收) | 分析材料在哪里提交？评审意见如何跟进？ | [03 第 6 节](./templates/bug-analysis/03-分析交付与PR提交模板.md#6-分析交付与-pr-提交) |

- **仅涉及内部实现、构建或工具**时，在 02 第 4 节写明影响范围和回归方法，直接交付。
- **已检出**时，附上用例、配置和失败位置，直接交付。
- **证据不足**时，继续核实实际输入、执行路径和自检结果。
- **确认漏测**后，[向 ACT4 上游提交 Issue](https://github.com/riscv/riscv-arch-test/issues/new)，说明规范依据、覆盖缺口和建议的补测方案，并把 Issue 链接贴回任务单。补测与新增测试不在本任务范围；如需给 ACT4 补充测试，请到 [ACT4 社区参与指南「认领计划内的测试任务」](../ACT4-user-guide/ACT4-社区参与指南/README.md#2-认领计划内的测试任务)另行认领。

## 提交材料

按 [00「Bug 分析三份交付物写作指南」](./templates/bug-analysis/00-Bug分析三份交付物写作指南.md)整理 01、02、03 三份材料，通过一个 XiangShanLab 交付 PR 提交。复现程序、配置、日志、波形截图和覆盖调查记录可放在 [xiangshan-course/docs/6-xiangshan-debug](https://github.com/OpenXiangShan/XiangShanLab/tree/master/xiangshan-course/docs/6-xiangshan-debug) 下的任务目录中。
