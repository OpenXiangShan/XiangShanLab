# ACT4 用户指南

本目录存放 [RISC-V 架构认证测试（ACT4）](https://github.com/riscv/riscv-arch-test) 的指南、规范说明、模板和参考资料。

## 从哪里开始

- [ACT4 环境搭建指南](./ACT4-环境搭建指南.md) 从安装 RISC-V 交叉工具链、Sail 和 ACT4 框架依赖开始，通过编译和运行 Hello ACT4 检查开发环境。
- [ACT4 测试运行指南](./ACT4-测试运行指南.md) 以浮点乘加指令 `fmadd.s` 为例，介绍如何生成自检程序、运行测试、查看覆盖报告、执行代码检查，并在香山仿真器上运行测试程序。
- [在自己的 ysyx NPC 上运行 ACT4 RV32I](./npc运行ACT4指南.md) 适合已经跑通 CPU-tests 的贡献者。按自己的 NPC 配置生成 RV32I 测试，先跑 `ADD`，再试其他指令。
- [《ACT4贡献闭环》](./ACT4贡献闭环.pptx)：初次接触 ACT4，可先通过 `fmadd.s` 等示例了解如何从规范条款确定覆盖目标、生成测试程序并验证结果。更多详细内容请参阅[DeveloperGuide.md](https://github.com/riscv/riscv-arch-test/blob/act4/docs/DeveloperGuide.md)。
- [ACT4 社区参与指南](./ACT4-社区参与指南/README.md)：了解五个贡献方向分别对应哪些 PR 实现或 Review 审查任务，以及如何认领任务、提交成果、申请验收和获得积分。
- [参与 ACT4 Review 任务](./ACT4-社区参与指南/README.md#认领-review)：评审上游 PR 中指定的测试、框架、文档或工具改动，按[写作指南](./templates/review/00-ACT4三份交付物写作指南.md)提交 Review 报告，按需附上分析材料。
- [参与 ACT4 TODO 任务](./ACT4-社区参与指南/README.md#认领-todo)：查看每个环节的回复示例，先核对或登记上游 Issue，方案确认后再开发和提交社区代码 PR。
- [ACT4 内部验收手册](./ACT4-内部验收手册/README.md)：查看 Review 和 TODO 任务状态转换图、[社区代码 PR 审核要点](./ACT4-内部验收手册/README.md#23-如何审核社区代码-pr)、双人评审与异常处理方法。

## 按任务查阅 ACT4 上游文档

第一次接触 ACT4，先看[项目说明（README）](https://github.com/riscv/riscv-arch-test/blob/act4/README.md)，了解如何从处理器配置生成并运行自检程序。认领任务后，按需要核实的问题查阅对应章节。

| 要核实的问题 | 上游文档 | 重点看什么 |
| --- | --- | --- |
| 这条规则应该测什么？ | [认证测试计划（CTP）](https://riscv.github.io/riscv-arch-test/ctp.html) · [规范条款与覆盖点的映射](https://github.com/riscv/riscv-arch-test/blob/act4/docs/DeveloperGuide.md#normative-rule---coverpoint-mapping) | 找到对应扩展的测试目标，核对规范条款、覆盖点和目标场景。 |
| 测试如何生成，覆盖点是否命中？ | 开发指南：[非特权测试](https://github.com/riscv/riscv-arch-test/blob/act4/docs/DeveloperGuide.md#table-driven-unprivileged-coverpoints-and-tests) · [特权测试](https://github.com/riscv/riscv-arch-test/blob/act4/docs/DeveloperGuide.md#spreadsheet-driven-privileged-tests) · [覆盖率调试](https://github.com/riscv/riscv-arch-test/blob/act4/docs/DeveloperGuide.md#debugging-coverage) | 从测试计划追到生成器和汇编用例，再检查目标覆盖项是否命中。 |
| 为什么某个用例没被选中，或构建结果与预期不同？ | [测试头字段](https://github.com/riscv/riscv-arch-test/blob/act4/docs/DeveloperGuide.md#test-yaml-header) · [DUT 配置](https://github.com/riscv/riscv-arch-test/blob/act4/README.md#configuration) · [自检程序生成](https://github.com/riscv/riscv-arch-test/blob/act4/README.md#generating-self-checking-elfs) | 对照字段默认值、扩展要求和实际配置，检查筛选结果与构建产物。 |
| 如何复现本地运行或 CI 检查？ | [运行认证测试](https://github.com/riscv/riscv-arch-test/blob/act4/README.md#running-certification-tests) · [模拟器与 DUT 接入](https://github.com/riscv/riscv-arch-test/blob/act4/docs/DeveloperGuide.md#adding-a-new-simulator-or-dut-config) · [模拟器 CI](https://github.com/riscv/riscv-arch-test/blob/act4/docs/DeveloperGuide.md#adding-ci-support-for-a-simulator) | 对齐配置、依赖和执行命令，确认本地与 CI 实际运行的测试范围。 |
| 提 Issue、开发和提交 PR 有哪些要求？ | [贡献指南（CONTRIBUTING）](https://github.com/riscv/riscv-arch-test/blob/act4/CONTRIBUTING.md) | 提方案前查已有讨论，开发前确认方案，提交前核对验证、署名和签名要求。 |

**Review 以任务指定的提交为准。** 上表链接指向上游 `act4` 分支或在线版 CTP。引用证据时，打开任务指定的提交，在该版本中复制文件和行号链接。若在线版与评审版本不同，请查该提交下的 `docs/ctp/src/`、`docs/DeveloperGuide.md` 和相关源码。

## 示例文件

| 文件 | 用途 |
| --- | --- |
| [hello-act4.S](./examples/hello-act4/hello-act4.S) | 打印 `Hello ACT4!` 并退出 |
| [link.ld](./examples/hello-act4/link.ld) | 将程序入口放在 `0x80000000` |
| [Makefile](./examples/hello-act4/Makefile) | 在本目录执行 `make -C examples/hello-act4`，生成 `build/hello-act4/hello-act4.elf` |
| [fma-nv.patch](./examples/fma-nv.patch) | 为浮点乘加指令添加无效操作异常标志（NV）测试及对应覆盖点 |
