# #7230 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/IFUNCTV01-kv2/emu.log:67-69,78-79`、`run/runs/IFUNCTV03-kv2/emu.log:67-69,78-79`、`run/runs/IFUNCTV02-kv2/emu.log:67-69,78`、`report/wave_analysis.json`；RTL 归因 `src/main/scala/xiangshan/frontend/IFU.scala:752-771,1072-1075`（RTL commit `1fd6f257469ba99a00004595c92a3e5d482e9619`）。

## 规范依据

- 手册版本：RISC-V Instruction Set Manual, Volume II: Privileged Architecture，`v20260120` Official Release（`edition_status=latest_verified`，经 `/xs-riscv-manual` 校验为当前最新正式版；校验时间 2026-12-23T00:09:53+08:00）
- 卷/章节：Volume II §3.1.16 Machine Trap Value (`mtval`) Register
- 页码：手册第 52 页 / PDF 第 59 页
- 规范原文：
  > If mtval is written with a nonzero value when an instruction access-fault, page-fault, or hardware-error exception occurs on a hart with variable-length instructions, then mtval will contain the virtual address of the portion of the instruction that caused the fault, while mepc will point to the beginning of the instruction.
- 规范要求：在支持可变长指令的 hart 上，若指令访问故障、页故障或硬件错误异常发生且 `mtval` 写入非零值，`mtval` 必须包含导致故障的指令部分虚拟地址，`mepc` 指向指令起始地址。

## 行为对比

- Issue/架构期望：32 位 `addi s5,s5,1`（编码 `0x001a8a93`）起始于 VA `0x40000ffe`、跨越到页 `0x40001000`；第二半字发生 Instruction Page Fault 时，`mcause=12`、`mepc=0x40000ffe`、`mtval=0x40001000`（PBMT=NC 与 PBMT=PMA 均应如此）。
- 实际 RTL 行为：
  - `IFUNCTV01`（PBMT=NC，Page1 V=0）：trap handler 在 `0x80000144/0x80000148/0x8000014c` 依次读回 `mcause=12`、`mepc=0x40000ffe`、`mtval=0x40000ffe`（错误）；`0x80000180` 分支到失败循环 `0x800001a0`。
  - `IFUNCTV03`（PBMT=NC，Page1 X=0）：同样 `mcause=12`、`mepc=0x40000ffe`、`mtval=0x40000ffe`（错误），进入失败循环 `0x800001a0`。
  - `IFUNCTV02`（PBMT=PMA，Page1 V=0 对照）：`mcause=12`、`mepc=0x40000ffe`、`mtval=0x40001000`（正确），经 `0x80000184` 到达成功循环 `0x80000188/0x8000018c`。
- 偏差与证据：`run/runs/IFUNCTV01-kv2/emu.log:68-69` 提交 `mepc=0x40000ffe`、`mtval=0x40000ffe`；`run/runs/IFUNCTV02-kv2/emu.log:69` 提交 `mtval=0x40001000`；`run/runs/IFUNCTV03-kv2/emu.log:68-69` 提交 `mtval=0x40000ffe`。波形 CSR 快照在 `IFUNCTV01`/`IFUNCTV03` cycle 4900 为 `mtval=0x40000ffe`，`IFUNCTV02` cycle 4910 为 `mtval=0x40001000`（见 `report/wave_analysis.json` W_MANUAL_1）。`case/programs/disasm/IFUNCTV01.disasm` 显示 `0x80300ffe: 001a8a93 addi s5,s5,1`，与故障 VA 经 Sv39 映射到 PA `0x80300ffe` 一致。

## 判定与推理

- 为什么构成或不构成规范违背：该指令是 32 位可变长指令，故障由第二半字 `0x40001000` 触发，且 `mtval` 写入非零值 `0x40000ffe`；按 §3.1.16 应写 `0x40001000`。DUT 在 PBMT=NC 两种故障形态下均写指令起始地址，直接违反该规范条文；PBMT=PMA 对照写 `0x40001000`，排除指令编码和 trap handler 本身的问题。
- 是否属于实现定义、未规定、扩展或 draft 行为：不属于。§3.1.16 对支持可变长指令的 hart 明确使用 “will contain the virtual address of the portion of the instruction that caused the fault”，未将该值留给实现定义。
- 替代解释或反例：Difftest 在 trap 时同步/复制 `mtval` 到参考模型，因此 `emu --diff` 不报告差异；但软件 `csrr t6,mtval` 与 `--dump-commit-trace`、波形 CSR 快照均直接显示错误值，且 PBMT=PMA 对照正确，不能解释为 Difftest 或环境问题。issue 为 open 且标记 `type: bug/confirmed`；上游修复分支 `origin/fix-7230`（commit `5b8400fc44e85831f467b88479ed0efaf4109178`）修改同一 IFU crossPageException 逻辑，进一步支持该判定。

## 覆盖范围与未确认项

- 已核对章节：Volume II §3.1.16 Machine Trap Value (`mtval`) Register（印刷页 52 / PDF 页 59）。
- 未核对 / 待确认：未在修复后的 RTL commit 上回归；未运行完整架构合规测试；issue 静态 RTL 备注提到的 `IFU.scala:1020` `mmio_resend_gpaddr` 路径未被这三个程序动态覆盖，未单独验证。

## 参考

- 手册入口：https://docs.riscv.org/reference/isa/v20260120/
- 手册 PDF（PDF 第 59 页）：https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=59
- 原始 issue 描述：`case/attachments/original_input/description.md`
- 反汇编：`case/programs/disasm/IFUNCTV01.disasm`
- 波形分析：`report/wave_analysis.json`、`report/wave_analysis_report.md`
