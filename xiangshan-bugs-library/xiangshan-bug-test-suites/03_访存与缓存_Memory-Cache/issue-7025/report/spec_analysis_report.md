# #7025 RISC-V 规范分析报告

## 规范版本与核验

- 规范：The RISC-V Instruction Set Manual, Volume I: Unprivileged ISA
- 版本：官方正式版 `v20260120`（经 `/xs-riscv-manual` 的 `scripts/lookup.py --check-update` 核验为最新正式版，来源 `https://docs.riscv.org/reference/isa/`）
- 官方 PDF：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf`
- 说明：issue 描述引用的是 manual revision `6ee57d8997021aaa8025e208164763fe12e03c19`；本报告不跨版本沿用页码，而是以核验过的最新正式版 `v20260120` 的印刷页和 PDF 页分别记录。

## 总体判定

- `overall_verdict`: `violation`
- `confidence`: `high`
- 结论：标量 FSD 在已完成异常处理的后续路径中被 StoreQueue 以错误的 `vecValid=0` 静默丢弃，违反 D 扩展 FSD 的存储语义与 RVWMO Load Value Axiom。

## F1：FSD 必须把双精度寄存器值写入内存

- 规范位置：卷 I，`v20260120`，§22.3 **Double-Precision Load and Store Instructions**，印刷第 **122** 页，PDF 第 **141** 页
- 链接：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=141`
- 规范原文：

> The FLD instruction loads a double-precision floating-point value from memory into floating-point register rd. FSD stores a double-precision value from the floating-point registers to memory. ... FLD and FSD are only guaranteed to execute atomically if the effective address is naturally aligned and XLEN≥64. ... FLD and FSD do not modify the bits being transferred; in particular, the payloads of non-canonical NaNs are preserved.

- 架构要求：本程序为 RV64，S trap 入口 PC `0x80000240` 首条指令是 `fsd ft0,0(sp)`；执行时 `sp=0x80040000`（自然 8 字节对齐）、`ft0=0x123456789abcdef0`，该 FSD 必须把这 64 位写入 `0x80040000`。
- 实测行为：`run/runs/SQ6976D01_repro-selfcheck/emu.log` 与 `run/runs/SQ6976D01_repro-selfcheck/result.json` 显示程序在 `0x800003dc` 读取 `0x80040000`、在 `0x80000404` 比较失败并跳到失败循环 `0x80002578`（`limit`，`instrCnt=4000`，`cycleCnt=9245`）。波形与 issue 被动观测均显示该标量 FSD 的地址、FP64 数据和字节掩码 `0x00ff` 正确，但出队输出 `vecValid=0`，Sbuffer 未写入目标地址，内存保持旧哨兵 `0x8877665544332211`。
- RTL 关联：`src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:1203-1205,1208,1250 @ 1fd6f257469ba99a00004595c92a3e5d482e9619`。
- 判定：`violation`。标量 FSD 不因先前向量异常被处理而失去写入效果；RTL 却因跨指令 ROB tag 相等误继承 `exceptionValid` 而阻断该写入。

## F2：RVWMO Load Value Axiom 要求后续 load 读取该 FSD 写入值

- 规范位置：卷 I，`v20260120`，§18.1.4.1 **Load Value Axiom**（隶属 §18.1.4 Memory Model Axioms），印刷第 **89** 页，PDF 第 **108** 页
- 链接：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=108`
- 规范原文：

> Each byte of each load i returns the value written to that byte by the store that is the latest in global memory order among the following stores: 1. Stores that write that byte and that precede i in the global memory order 2. Stores that write that byte and that precede i in program order

- 架构要求：单 hart 程序中，trap 入口 FSD 在程序序上先于后续检查 load；FENCE `rw,rw` 位于两者之间，且其间没有其他对该地址的 store/AMO。该 FSD 是对这些字节最新的程序序写入，load 必须返回 `0x123456789abcdef0`，程序应通过检查并进入成功循环 `0x80002534`。
- 实测行为：构造复现运行在 FSD 与 FENCE 后仍从 `0x80040000` 读到旧哨兵 `0x8877665544332211`，在 `0x80000404` 比较失败并进入 `0x80002578` 失败循环；未修改的原始 ELF 对照运行到达成功循环 `0x80002538`（`limit`，`instrCnt=4001`，`cycleCnt=15146`）。
- 判定：`violation`。在不存在其他写者的前提下返回旧哨兵不属于允许的弱内存结果，直接违反 Load Value Axiom；根因是标量 FSD 未实际写入内存。

## 证据引用

- `run/runs/SQ6976D01_repro-selfcheck/emu.log`
- `run/runs/SQ6976D01-selfcheck/emu.log`
- `case/programs/disasm/SQ6976D01_repro.disasm`
- `report/wave_analysis_report.md`
- `report/wave_analysis.json`
- `src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:1203-1205,1208,1250@1fd6f257469ba99a00004595c92a3e5d482e9619`

## 未验证项与边界

- 未编译或执行上游修复 `86dbad9bf4306449ae9069baff3c58a47af0b8e4`，仅将其作为源码级根因交叉引用。
- 未使用外部参考模型差分（`--no-diff`）；判定基于程序内哨兵/期望值自检、终止 PC、波形与官方规范文本。
- 运行受 4,000 指令上限限制；结论限于当前单核 `KunminghuV2Config` 以及实测捕获的 ROB tag 复用、双出队端口配对路径。
