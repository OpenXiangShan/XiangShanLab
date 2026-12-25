# 参与香山 Bug 分析与 ACT4 覆盖调查

[认领任务](#认领任务) · [工作流程](#工作流程) · [复现与波形](#1-复现-bug-并分析波形) · [RTL 根因](#2-分析-rtl-根因) · [ACT4 覆盖](#3-调查-act4-测试覆盖) · [交付与验收](#4-提交分析材料并申请验收) · [案例索引](#延伸阅读第-6-章案例索引)

本指南面向标题以 `[TASK]` 开头、带 `bug-task` 标签的 Bug 分析任务：在香山缺陷版本上复现问题、分析 RTL 根因，并判断现有 ACT4 测试能否触发并检出同一错误。确认漏测后，补测按 [ACT4 社区参与指南「认领计划内的测试任务」](../../ACT4-user-guide/ACT4-社区参与指南/README.md#2-认领计划内的测试任务)另行认领。

复现、波形和根因分析的具体写法参考香山课程[第 6 章 香山调试](../../../xiangshan-course/docs/6-xiangshan-debug/VERSIONS.md)中的真实案例，文末[案例索引](#延伸阅读第-6-章案例索引)列出了各案例对应的分析方法。

## 认领任务

在 [XiangShanLab 任务列表](https://github.com/OpenXiangShan/XiangShanLab/issues)中选择一张标题以 `[TASK]` 开头、带 `bug-task` 标签的任务单（也可以直接筛选 `bug-task/available`），按[社区任务参与指南](../../task-participation.md#2-在任务下申请认领)申请认领，等待发布者确认分配。任务流程由独立的 `bug-task/<状态>` 标签维护，认领、确认质押、退领和提交命令与[社区任务参与指南](../../task-participation.md#4-回到原任务单提交)一致。

认领后，你负责三件事：复现 Bug、分析 RTL 根因、调查现有 ACT4 测试能否触发并检出同一错误。完成后把结论和证据整理为 01、02、03 三份材料，通过 XiangShanLab 交付 PR 提交并跟进评审。

如果调查确认漏测，需要给 ACT4 补充测试时，请到 [ACT4 社区参与指南「认领计划内的测试任务」](../../ACT4-user-guide/ACT4-社区参与指南/README.md#2-认领计划内的测试任务)另行认领。

## 工作流程

| 阶段                                                  | 要回答的问题                                   | 写入材料                                                                                      |
| ----------------------------------------------------- | ---------------------------------------------- | --------------------------------------------------------------------------------------------- |
| [1. 复现 Bug 并分析波形](#1-复现-bug-并分析波形)       | 怎样复现同一错误？波形中哪个信号最先偏离预期？ | [01 第 1、2 节](../templates/bug-analysis/01-Bug复现与RTL根因分析模板.md#1-任务背景与问题描述) |
| [2. 分析 RTL 根因](#2-分析-rtl-根因)                   | 哪段逻辑在什么条件下出错？如何影响最终结果？   | [01 第 3 节](../templates/bug-analysis/01-Bug复现与RTL根因分析模板.md#3-rtl-根因分析)          |
| [3. 调查 ACT4 测试覆盖](#3-调查-act4-测试覆盖)         | 现有用例能否触发同一错误？自检能否检出？       | [02 第 4、5 节](../templates/bug-analysis/02-测试条件与ACT4覆盖调查模板.md#4-测试触发条件提取) |
| [4. 提交分析材料并申请验收](#4-提交分析材料并申请验收) | 材料怎样组织？评审意见怎样跟进？               | [03 第 6 节](../templates/bug-analysis/03-分析交付与PR提交模板.md#6-分析交付与-pr-提交)        |

![香山 Bug 分析与 ACT4 覆盖调查流程，涵盖任务认领、复现、根因分析、现有测试覆盖调查和交付验收](./assets/xiangshanbug-act4-flow.png)

## 1. 复现 Bug 并分析波形

在缺陷版本上稳定复现任务描述的问题，用同一次运行的日志和波形指出：哪条动态指令或请求、在哪个周期、哪个信号最先偏离预期，以及异常如何传播到最终可见结果。可借助 [xiangshanlab/tools](../../../tools/) 的工具。

### 1.1 固定基线

结论只在声明的提交上成立。香山按代演进，昆明湖 V2 与 V3 目前都是活跃分支，同一模块在不同代之间的实现、参数和流水线时序并不通用，不要把 V2 的结论套到 V3，或反过来。

| 项目       | 需要记录的内容                                                                                                           |
| ---------- | ------------------------------------------------------------------------------------------------------------------------ |
| 香山源码   | 分支与完整提交号，必要时记录子模块提交（`difftest`、`ready-to-run`、`yunsuan` 等）                                 |
| 配置与构建 | 配置类、核数、关键参数、构建命令与工具版本（Mill、Verilator、JDK、GCC）                                                  |
| 参考模型   | NEMU/Spike 的来源与版本；使用预编译 `riscv64-nemu-interpreter-so` 时记录其实际哈希，不要用本地 NEMU 工作树的 HEAD 代替 |
| 输入与运行 | 程序或 ELF、SHA-256、运行参数、随机种子、运行次数与触发次数                                                              |

示例见 [Issue #6650 的基线与材料](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6650/analysis.md)、[Issue #6467 的复现环境](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6467/report.md)和 [Issue #6851 的版本边界](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6851/analysis.md)。

### 1.2 写清复现判据，缩小复现

- **先写判据。** 写清楚在什么条件下执行哪个操作、观察到什么结果，就能确认复现了同一问题。判据必须来自实际结果，例如 CSR、内存回读或签名。不要只看退出标志：`HIT GOOD TRAP` 不等于结果正确（[#6650](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6650/analysis.md)、[#4724](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-4724/analysis.md)）。
- **缩小到必要条件。** 从原始 seed 或随机程序出发，尽量构造只保留必要条件的程序。例如只设置一条权限规则（[#4702](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-4702/analysis.md) 中只读 PMP）、一个 PMA 属性（[#4724](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-4724/analysis.md) 中 `atomic=0`），或把长程序缩成几条指令（[#6265](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6265/report.md) 的 `ld x1,1(x0)`）。
- **保留对照。** 改变单一变量做对照，例如 [#6851](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6851/analysis.md) 的 A～G 用例分别改变元素位置、掩码和标量路径；#6650 用 NOP 间隔扫描确定触发窗口。同时逐项确认地址对齐、跨页、TLB miss、重放、redirect 等条件是否参与（[#4724 第 10 节](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-4724/analysis.md)、[#4702 第 4 节](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-4702/analysis.md)）。

### 1.3 用波形定位首次异常

1. **确定采样与窗口。** 写明时钟（常见为 `TOP.clock`）、上升沿采样、窗口的绝对周期编号和复位状态，并保存输入文件的哈希。重新生成波形后不能沿用旧周期编号（[#6265 第 8 节](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6265/report.md)）。
2. **用握手确认事务。** `valid=1` 不代表传输发生，要看 `valid && ready` 的 fire 周期。[#4724](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-4724/analysis.md) 中 Dispatch 有 416 个周期 `valid=1、ready=0`，只有 fire 那一拍才真正进入执行单元。
3. **闭合动态身份。** 用 PC、指令编码、ROB、FTQ、SQ 索引等，把日志、反汇编和波形中的同一条动态指令对应起来，不能仅凭地址或 PC 猜测（[#4702 第 7 节](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-4702/analysis.md)、[#6265 第 8.1 节](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6265/report.md)）。
4. **区分同名信号与真实语义。** 检查信号是否被常量传播、是否只是内部组合项、是否被更老指令的 redirect 冲刷。[#6132 的调试方法小结](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6132/analysis.md)强调内部接口数据只是事实链起点。
5. **检查未知值。** 对关键控制信号和数据查询 X/Z 掩码，避免把未知值当作 0 得出假结论（[#4702 第 7.2 节](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-4702/analysis.md)）。

把关键事件按时间顺序记入 01 第 2 节，至少覆盖三类节点：

| 关键事件         | 日志周期与波形时间 | 信号全名与有效条件 | 预期值 | 实测值及未知位 |
| ---------------- | ------------------ | ------------------ | ------ | -------------- |
| 最后一次正常传输 | 【】               | 【】               | 【】   | 【】           |
| 首次异常         | 【】               | 【】               | 【】   | 【】           |
| 最终报错         | 【】               | 【】               | 【】   | 【】           |

### 1.4 区分证据来源

写结论时标明证据来自哪里，避免把推导写成实测。可参考 [#4636 的证据标签](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-4636/analysis.md)和 [#6265 的证据阅读约定](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6265/report.md)：

- **直接观测。** 日志字段，或注明快照、采样沿和有效周期的波形值；无效周期保持的值不能当作事务证据。
- **源码推导。** 由所声明版本的公式、枚举或连线得出，不等同于采样了同名内部节点；被常量传播删除的信号也属于此类。
- **条件性推断。** 依赖尚未验证的配置或路径，写明成立条件。
- **待验证。** 只依据源码或修复补丁推断的结论，写明需要观察的信号及其预期值。

### 1.5 记录与分流

把复现环境、判据、运行记录、波形和异常传播过程写入 [01 第 1、2 节](../templates/bug-analysis/01-Bug复现与RTL根因分析模板.md#1-任务背景与问题描述)。01 第 2 节需要能让读者核对：复现环境与原始记录的差异、触发次数与运行次数、首次异常与最终报错的信号值和日志行号。

第 1 节要说明**错误最早出现在哪里**。例如，波形显示无符号字节加载指令（`LBU`）读回了正确的字节 `0x80`，数据扩展时高位本应补 `0` 却补了 `1`，导致目的寄存器写入了错误值；至于为什么扩展方式选错，留到[第 2 节](#2-分析-rtl-根因)分析。

如果分歧出现在 DUT 与参考模型之间，先判断哪一侧偏离预期，不要默认 RTL 有错：[#3844](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-3844/report.md) 的根因在旧 NEMU 的 MMIO 分类；[#6265](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6265/report.md) 中香山的 cause 5 是平台对非对齐 MMIO 访问的实现选择，需要核对规范与平台配置后再定性。

完成本节后，继续[第 2 节分析 RTL 根因](#2-分析-rtl-根因)。第 2 节完成后再按问题类型决定是否进入 ACT4 覆盖调查。

## 2. 分析 RTL 根因

结合第 1 节的波形和复现版本的 RTL、Chisel 源码，说明**哪条判断或赋值在什么条件下出错，以及它如何影响最终结果**。

以 `LBU` 为例。如果译码阶段就选择了符号扩展，分析重点是译码条件。如果执行单元收到的控制信号要求零扩展，输出的高位却全为 `1`，分析重点是执行单元如何扩展和选择数据。这个错误能否暴露还取决于输入值：对于 `0x7f`，两种扩展方式的结果相同；对于 `0x80`，符号扩展在高位补 `1`，零扩展在高位补 `0`。

### 2.1 从断言和不变量入手

- **断言给出的通常是被破坏的不变量。** [#6467](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6467/report.md) 从 `double deq` 断言追到“`deqPtr` 不能越过 `rdataPtr`”，再检查每个 entry 对出队计数的贡献是否重复。
- **先定义状态和生命周期。** 区分寄存器初值、槽位复用时的初始化、完成响应和消费点，不能把“复位时为 0”当成每次复用都为 0（#6467 中残留的 `handleFinish`）。
- **不变量要写清适用范围。** 例如 #6467 的结论是同一 entry 的多个出队来源必须互斥，而不是去改两个 pointer 的 gate 写法。

### 2.2 沿数据通路串链

把请求、状态、消费和最终结果按周期串起来，可参考 [#4636 的 Who/Why/How/From/To 映射](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-4636/analysis.md)：

| 环节         | 要回答的问题                               | 案例                                                                                                         |
| ------------ | ------------------------------------------ | ------------------------------------------------------------------------------------------------------------ |
| 请求来源     | 哪条指令、哪个 uop、以什么命令进入模块     | #4702 中 CBO.INVAL 进入 StoreUnit；#4724 中 AMO 进入 PMA checker                                             |
| 状态与判断   | 哪条赋值把合法输入映射成错误结果           | #4724 中 `resp.st` 把 `atomic=0` 算成 0；#6650 中 Dispatch 将向量第三源改成 `SrcType.no`               |
| 消费与传播   | 下游如何据此产生副作用或异常               | #4702 中 `pmp.st` 到 `exceptionVec[7]` 再到 `scause`；#6851 中 `mask` 与 `vecTriggerMask` 选错地址 |
| 控制位或使能 | 配置位是否同时约束接线、状态更新和最终消费 | #6135、#6137、#6149 中预测器 disable 的三层 gate                                                             |

- **不要只追同名信号。** [#6132](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6132/analysis.md) 说明 `fence.i` 的语义可由专用 ICache 失效和通用流水 redirect 共同完成；静态 PC 无法区分被清除和重取的动态副本。
- **区分“分类错误”和“优先级错误”。** [#3844](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-3844/report.md) 和 [#6265](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6265/report.md) 都要求先确认地址属性分类（MMIO、NC、PMA/PMP 权限），再看异常合成。

### 2.3 用修复补丁交叉验证

有上游 PR 或修复提交时，对比修复前后各改了什么，确认补丁覆盖的是根因而非表象，并说明它没有改变哪些行为：

- [#4702](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-4702/analysis.md)：不仅把权限检查改成 read，还在返回端把 load 权限失败归一化为 store 类异常，并排除 `CBO.ZERO`。
- [#4724](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-4724/analysis.md)：把 AMO/SC 从普通写命令中分离，要求 `atomic && w` 同时成立。
- [#6467](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6467/report.md)：在 `uncacheMove` 条件中加入 `!vecInactive`，让多个出队来源互斥。
- [#6851](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6851/analysis.md)：触发器异常选择 `vecTriggerMask`，普通异常仍用原 `mask`。

### 2.4 记录与分流

把出错位置、数据路径、根因与影响、验证结果写入 [01 第 3 节](../templates/bug-analysis/01-Bug复现与RTL根因分析模板.md#3-rtl-根因分析)。需要给出复现版本中关键判断或赋值的永久链接，以及模块实例、流水级和相关端口。

- 沿用[1.4 的证据来源](#14-区分证据来源)标注结论：由源码或修复补丁推断得出、尚未用波形或实验验证的，标注“待验证”，并写明需要观察的信号及其预期值。
- 分析昆明湖相关模块时，可用 [analyze-xiangshan-kunminghu](../../../tools/xiangshan-code-analyzer/skills/analyze-xiangshan-kunminghu/SKILL.md) 查找信号的来源和去向；涉及安全或瞬态执行问题时，注意区分“架构结果正确”和“微架构隔离失效”（#6135、#6137、#6149）。

第 2 节完成后，继续[调查 ACT4 测试覆盖](#3-调查-act4-测试覆盖)。如果问题仅涉及处理器内部实现、构建或工具，则在 [02 第 4 节](../templates/bug-analysis/02-测试条件与ACT4覆盖调查模板.md#4-测试触发条件提取)说明影响范围和回归方法，直接进入[第 4 节](#4-提交分析材料并申请验收)交付。

## 3. 调查 ACT4 测试覆盖

第 1 节用复现程序确认了错误现象。本节在**香山缺陷版本**上运行现有用例的 **ACT4 自检 ELF**，判断它能否触发并检出同一错误。

[ACT4](../../ACT4-user-guide/README.md) 按目标平台配置选取自动生成或手写的用例。构建时，框架调用 Sail 运行签名版程序（`.sig.elf`），再把参考签名（`.sig`）中的预期结果编入最终的自检 ELF。香山运行这个 ELF 时，程序会自行比较实际结果和预期结果。[ACT4 自检 ELF 生成说明](https://github.com/riscv/riscv-arch-test/blob/act4/README.md#generate-tests-and-compile-elfs)

调查要分别回答两个问题：

- **能否触发？** 用例在缺陷版本上运行时，是否满足第 2 节确认的触发条件，并出现同一错误？
- **能否检出？** 错误出现后，ACT4 自检 ELF 是否检查了出错的结果，并因此报告失败？

例如，`LBU` 加载 `0x80` 后，写回值的高位错误，低 8 位仍为 `0x80`。如果自检程序只比较低 8 位，用例就会通过。这种情况属于**已触发、未检出**。

### 3.1 提取测试条件

从第 1、2 节提取出可以写成架构测试的条件，填入 [02 第 4 节](../templates/bug-analysis/02-测试条件与ACT4覆盖调查模板.md#4-测试触发条件提取)：

| 测试要素   | 需要写清的内容                           |
| ---------- | ---------------------------------------- |
| 规范依据   | 手册版本、章节、适用规则和平台允许的选择 |
| 初始状态   | 扩展、特权级、必要配置和关键输入         |
| 关键操作   | 指令、执行顺序和数据依赖                 |
| 允许的结果 | 软件可观察的位置和允许的结果集合         |
| 错误判据   | 错误值、检查点及应触发的失败分支         |

### 3.2 查现有测试能否触发

先确定调查范围：ACT4 提交号、平台配置、测试组、具体用例及尚未检查的范围。然后逐层核对现有测试是否具备触发条件：

| 检查对象           | 需要核对的证据                                     |
| ------------------ | -------------------------------------------------- |
| 测试计划与覆盖模型 | 规范映射、覆盖点和采样条件                         |
| 生成器或手写用例   | 输入、操作顺序和跳过条件                           |
| ACT4 自检 ELF      | 平台选中的用例、实际执行的指令和输入               |
| 自检逻辑           | 预期值、实测值、实际比较的字段、判定分支和失败位置 |

在缺陷版本上运行目标配置选中的 ACT4 自检 ELF，记录实际输入、执行路径、结果、自检失败位置和日志。生成、编译和运行命令写在 02 第 5 节的“运行方式”中，并注明实际配置和 ELF。调查过程可参考[实践示例 issue-5943 的覆盖调查](../examples/issue-5943/ACT4.md)。

### 3.3 判断能否检出

确认用例确实触发了同一错误后，再判断自检程序能否发现它：

- 找到自检逻辑中比较预期值与实测值的字段和分支，确认出错的结果是否在比较范围内。
- 说明自检是在哪个检查点报告失败，或者为什么错误发生后仍然通过。
- 沿用[1.4 的证据来源](#14-区分证据来源)标注，区分证据来自源码或反汇编推断、人工注入错误值，还是在缺陷版本上实际运行得到。只有实际运行观察到错误值且自检仍然通过，才能判定“已触发、未检出”。

把调查范围、触发证据和检出证据写入 [02 第 5 节](../templates/bug-analysis/02-测试条件与ACT4覆盖调查模板.md#5-act4-现有测试覆盖调查)：

| 材料     | 需要记录的内容                                                                   |
| -------- | -------------------------------------------------------------------------------- |
| 调查范围 | ACT4 提交号、平台配置、调查过的测试组和用例、对应的 ACT4 自检 ELF                |
| 触发证据 | 规范依据、初始状态、关键输入、实际执行的操作、允许的结果和实测结果               |
| 检出证据 | 香山缺陷版本的运行日志、自检程序比较的预期值和实测值、判定结果及失败位置（如有） |

### 3.4 写出结论

覆盖结论只适用于已调查的版本、配置和用例。在 02 第 5 节写明“已检出”“证据不足”或“确认漏测”，并按下表处理：

- **已检出。** 现有用例在香山缺陷版本上触发同一错误，自检程序因此在对应的检查点报告失败。附上用例、配置、失败位置和关键日志，直接进入[第 4 节](#4-提交分析材料并申请验收)交付。
- **证据不足。** 只有覆盖点命中记录，或仅发现个别用例未触发错误时，继续核实关键输入、实际执行路径和自检结果。
- **确认漏测。** 相关用例均缺少必要的触发条件，或所有能触发错误的用例都未能检出。请[向 ACT4 上游提交 Issue](https://github.com/riscv/riscv-arch-test/issues/new)，说明规范依据、覆盖缺口和建议的补测方案。将 Issue 链接贴回任务单，并在 02 第 5 节记录维护者的回复。**补测和新增测试不在本任务范围**；如需给 ACT4 补充测试，请按 [ACT4 社区参与指南「认领计划内的测试任务」](../../ACT4-user-guide/ACT4-社区参与指南/README.md#2-认领计划内的测试任务)另行认领。

## 4. 提交分析材料并申请验收

### 4.1 整理 01、02、03 三份材料

按 [00「Bug 分析三份交付物写作指南」](../templates/bug-analysis/00-Bug分析三份交付物写作指南.md)整理材料，并放到任务指定目录。提交前对照以下清单逐项确认：

- [ ] **01 复现与 RTL 根因分析**：第 1、2 节写复现判据、运行结果和首次异常的波形；第 3 节解释哪段 RTL 在什么条件下出错，以及如何影响最终结果。
- [ ] **02 测试条件与 ACT4 覆盖调查**：第 4 节写规范依据、触发条件和允许的结果；第 5 节分别说明现有用例能否触发错误、ACT4 自检 ELF 能否检出错误。
- [ ] **03 分析交付与 PR 提交**：第 6 节汇总交付结论、上游 Issue 和补测交接情况、交付 PR 链接及评审进展。
- [ ] **支撑材料**：复现材料、日志与波形、重跑脚本，并写明证据边界。
- [ ] **确认漏测时**：上游 Issue 链接与维护者回复记入 02 第 5 节。

复现程序、配置、日志、波形截图和覆盖调查记录可放在[xiangshan-course/docs/6-xiangshan-debug](https://github.com/OpenXiangShan/XiangShanLab/tree/master/xiangshan-course/docs/6-xiangshan-debug)下的任务目录中，在对应章节用相对链接引用。材料应能让审核人复核结论，建议参考 [#6851 的文件组织](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6851/analysis.md)和 [#6467 的证据清单](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6467/report.md)：

| 内容       | 要求                                                                                                                                             |
| ---------- | ------------------------------------------------------------------------------------------------------------------------------------------------ |
| 分析文档   | 结论、基线、触发条件、根因、修复对照和验证限制分开写清                                                                                           |
| 复现材料   | 源码、链接脚本、Makefile、已验证的 ELF 与反汇编，并记录 SHA-256                                                                                  |
| 日志与波形 | 完整日志或摘要与原始日志行号对应；波形注明采样时钟、窗口、信号路径和输入哈希                                                                     |
| 脚本       | 重跑脚本尽量自包含；会覆盖已有产物的脚本先说明，并在运行前归档现有证据                                                                           |
| 证据边界   | 明确哪些是实测、哪些是源码推导、哪些尚未验证（[#6265 第 11 节](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6265/report.md)） |

### 4.2 提交 XiangShanLab 交付 PR

从个人 `XiangShanLab` Fork 向 [OpenXiangShan/XiangShanLab](https://github.com/OpenXiangShan/XiangShanLab) 的 `master` 分支提交**一个交付 PR**。在正文中关联任务单，说明复现方法、根因和覆盖调查结论。将交付 PR 链接和评审进展记入 [03 第 6 节](../templates/bug-analysis/03-分析交付与PR提交模板.md#6-分析交付与-pr-提交)。

### 4.3 申请验收并跟进评审

回到任务单，对照交付清单逐项说明完成情况，附上交付 PR 和覆盖调查结论，再[单独评论 `/complete #交付PR号` 申请验收](../../task-participation.md#4-回到原任务单提交)。

你负责回应 XiangShanLab 交付 PR 的评审意见，并跟进至合并。按评审意见补充或修正分析结论后，在同一分支更新 01、02、03 和对应证据。

如果确认漏测，02 第 5 节应保留上游 Issue 链接和维护者回复。后续补测由另行认领的测试任务负责，不在本交付 PR 中处理。

## 延伸阅读：第 6 章案例索引

香山课程第 6 章按[ Bug 分析类别](../../../xiangshan-course/docs/6-xiangshan-debug/Upper_Beginner_Level/Bug_Analysis_Categories.md)整理了 Fuzz 工具、NEMU、RTL（异常、执行结果、CSR、PMP/PMA、未初始化、X-state 等）案例。各案例的基线、证据类型和适用版本见[章节版本索引](../../../xiangshan-course/docs/6-xiangshan-debug/VERSIONS.md)。

| 案例                                                                                                                                                                                                                                                                            | 问题类型                 | 可参考的方法                                                                 |
| ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------ | ---------------------------------------------------------------------------- |
| [#4702](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-4702/analysis.md)                                                                                                                                                                                       | 权限检查与异常类型       | 最小只读 PMP 程序、指令身份闭合、逐周期波形时间线、修复双方向检查            |
| [#4724](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-4724/analysis.md)                                                                                                                                                                                       | PMA 原子权限遗漏         | `valid && ready` 事务定位、前后行为对照、回归矩阵                          |
| [#3844](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-3844/report.md)                                                                                                                                                                                         | DUT/REF 异常码不一致     | 两侧路径分别取证，区分平台实现与规范要求                                     |
| [#6265](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6265/report.md)                                                                                                                                                                                         | 非对齐 MMIO 分类         | 证据阅读约定、历史波形快照限定、最小用例、产物哈希                           |
| [#6267](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6267/report.md)                                                                                                                                                                                         | 异常向量存储导致死锁     | 从提交停滞定位队列头状态、虚拟/物理队列指针、流程图解                        |
| [#6467](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6467/report.md)                                                                                                                                                                                         | SQ 残留状态重复出队      | 断言→不变量、状态生命周期、最小 RTL 测试平台、全核修复前后 ELF              |
| [#6650](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6650/analysis.md)                                                                                                                                                                                       | 向量乘加结果错误         | 基线与子模块固定、NOP 间隔扫描、结果回读判定、根因总图                       |
| [#6851](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6851/analysis.md)                                                                                                                                                                                       | 向量 trigger 异常地址    | A～G 对照用例、单一补丁修复对照、远程复现脚本、交付目录组织                  |
| [#4636](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-4636/analysis.md)                                                                                                                                                                                       | 软件预取与 NC 路径       | 证据分级、Theory-to-Code 映射、逐级行为分析                                  |
| [#6132](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6132/analysis.md)                                                                                                                                                                                       | 自修改代码与 `fence.i` | 动态副本身份、冲刷路径、调试方法小结                                         |
| [#6135](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6135/analysis.md)、[#6137](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6137/analysis.md)、[#6149](../../../xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-6149/analysis.md) | 预测器禁用不生效与侧信道 | 控制位需贯穿接线、状态更新和消费点；V2/V3 对照；区分架构正确与微架构隔离失效 |

[指南首页](../README.md) · [00「Bug 分析三份交付物写作指南」](../templates/bug-analysis/00-Bug分析三份交付物写作指南.md) · [实践示例](../examples/README.md)
