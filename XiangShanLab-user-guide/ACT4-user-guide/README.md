# ACT4 用户指南

本目录存放 [RISC-V 架构认证测试（ACT4）](https://github.com/riscv/riscv-arch-test) 的指南、规范说明、模板和参考资料。

## 从哪里开始

- [ACT4 环境搭建指南](./ACT4-环境搭建指南.md) 从安装 RISC-V 交叉工具链、Sail 和 ACT4 框架依赖开始，通过编译和运行 Hello ACT4 检查开发环境。
- [ACT4 测试运行指南](./ACT4-测试运行指南.md) 以浮点乘加指令 `fmadd.s` 为例，介绍如何生成自检程序、运行测试、查看覆盖报告、执行代码检查，并在香山仿真器上运行测试程序。
- [在自己的 ysyx NPC 上运行 ACT4 RV32I](./npc运行ACT4指南.md) 适合已经跑通 CPU-tests 的贡献者。按自己的 NPC 配置生成 RV32I 测试，先跑 `ADD`，再试其他指令。
- [《ACT4贡献闭环》（PPT，9 页）](./ACT4贡献闭环.pptx)：想为 ACT4 补一组测试，可以从这里开始。课件以 `fmadd.s` 等指令为例，介绍如何根据规范确定覆盖目标、编写测试计划、生成测试程序，再通过自检结果和覆盖率报告确认测试是否通过、目标场景是否命中。
- [ACT4 社区参与指南](./ACT4-社区参与指南/README.md)：了解五个贡献方向分别对应哪些 PR 实现或 Review 审查任务，以及如何认领任务、提交成果、申请验收和获得积分。
- [参与 ACT4 Review 任务](../../ACT4-Contribution/README.md#认领与交付)：在 XiangShanLab 认领一组上游测试，按[写作指南](./templates/review/00-ACT4三份交付物写作指南.md)提交 Review 报告，按需附上分析材料。
- [参与 ACT4 TODO 任务](../../ACT4-Contribution/README.md#todo-认领与交付)：查看每个环节的回复示例，先核对或登记上游 Issue，方案确认后再开发和提交社区代码 PR。
- [ACT4 内部验收手册](./ACT4-内部验收手册/README.md)：查看 Review 和 TODO 任务状态转换图、[社区代码 PR 审核要点](./ACT4-内部验收手册/README.md#23-如何审核社区代码-pr)、双人评审与异常处理方法。

## 示例文件

| 文件 | 用途 |
| --- | --- |
| [hello-act4.S](./examples/hello-act4/hello-act4.S) | 打印 `Hello ACT4!` 并退出 |
| [link.ld](./examples/hello-act4/link.ld) | 将程序入口放在 `0x80000000` |
| [Makefile](./examples/hello-act4/Makefile) | 在本目录执行 `make -C examples/hello-act4`，生成 `build/hello-act4/hello-act4.elf` |
| [fma-nv.patch](./examples/fma-nv.patch) | 为浮点乘加指令添加无效操作异常标志（NV）测试及对应覆盖点 |
