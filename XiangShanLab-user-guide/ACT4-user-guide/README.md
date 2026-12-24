# ACT4 用户指南

本目录存放 [RISC-V 架构认证测试（ACT4）](https://github.com/riscv/riscv-arch-test) 的指南、规范说明、模板和参考资料。

## 从哪里开始

- [从香山 Bug 分析到 ACT4 覆盖调查](../Bug-user-guide/README.md) 认领一张 `[ACT4 XiangShanBug]` 任务单，复现问题、定位根因，并调查现有 ACT4 测试能否触发并检出同一错误。若确认漏测，向上游提交 Issue；需要补测时，按[认领计划内的测试任务](./ACT4-社区参与指南/README.md#2-认领计划内的测试任务)另行认领。
- [ACT4 环境搭建指南](./ACT4-环境搭建指南.md) 引导贡献者编译 Hello ACT4，分别用 Sail 的默认配置和 ACT4 的 RV64 配置运行，检查交叉工具链和模拟器能否配合工作。
- [在自己的 ysyx NPC 上运行 ACT4 RV32I](./npc运行ACT4指南.md) 适合已经跑通 CPU-tests 的贡献者。按自己的 NPC 配置生成 RV32I 测试，先跑 `ADD`，再试其他指令。
- [《ACT4贡献闭环》（PPT，9 页）](./ACT4贡献闭环.pptx)：想为 ACT4 补一组测试，可以从这里开始。课件以 `fmadd.s` 等指令为例，介绍如何根据规范确定覆盖目标、编写测试计划、生成测试程序，再通过自检结果和覆盖率报告确认测试是否通过、目标场景是否命中。
- [ACT4 社区参与指南](./ACT4-社区参与指南/README.md)：从五个贡献方向中选择感兴趣的工作，了解 Issue 调查、PR 实现和 Review 审查的分工，以及任务认领、验收和积分发放流程。
- [参与 ACT4 Review 任务](../../ACT4-Contribution/README.md)：在 XiangShanLab 认领一组上游测试，按[三份交付物写作指南](./templates/review/00-ACT4三份交付物写作指南.md)准备材料并提交 PR。

## Hello ACT4 示例文件

| 文件 | 用途 |
| --- | --- |
| [hello-act4.S](./examples/hello-act4/hello-act4.S) | 打印 `Hello ACT4!` 并退出 |
| [link.ld](./examples/hello-act4/link.ld) | 将程序入口放在 `0x80000000` |
| [Makefile](./examples/hello-act4/Makefile) | 在本目录执行 `make -C examples/hello-act4`，生成 `build/hello-act4/hello-act4.elf` |
