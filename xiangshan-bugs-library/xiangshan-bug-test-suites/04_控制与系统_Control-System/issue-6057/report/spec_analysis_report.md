# #6057 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/mtval_wrong_instruction_repro-spike/emu.log:55,90-92`、`report/wave_analysis.json` C5/C6（cycle 8581）
- 结论：在故障 PC `0x8000101c` 执行非法指令 `0x002026f3` 时，RTL 的 `mtval` 被写成更年轻指令 `0xc02cf5d3`；非零 `mtval` 应包含故障指令位（或为 0），该行为直接违反 Privileged Architecture §3.1.16。

## 规范依据

- 手册版本：RISC-V Instruction Set Manual, Volume II (Privileged Architecture), v20260120 Official Release
- URL：https://docs.riscv.org/reference/isa/v20260120/

### Volume II §3.1.16 Machine Trap Value (mtval) Register

- 卷/章节：Volume II §3.1.16 `Machine Trap Value (mtval) Register`
- 页码：手册第 52-53 页 / PDF 第 59-60 页
- 规范原文：
  > The mtval register can optionally also be used to return the faulting instruction bits on an illegal-instruction exception (mepc points to the faulting instruction in memory). If mtval is written with a nonzero value when an illegal-instruction exception occurs, then mtval will contain the shortest of: the actual faulting instruction; the first ILEN bits of the faulting instruction; the first MXLEN bits of the faulting instruction. ... The value loaded into mtval on an illegal-instruction exception is right-justified and all unused upper bits are cleared to zero.
- 规范要求：非法指令异常时 `mtval` 可以写 0；如果写非零值，必须包含故障指令的编码位，不能包含其他指令的编码。

## 行为对比

- Issue/架构期望：故障指令 PC=`0x8000101c`，编码 `0x002026f3`（`csrrs a3, frm, zero`）；`mtval` 应为 0 或 `0x00000000002026f3`。
- 实际 RTL 行为：在精确 RTL `b381818d`（`DefaultConfig`, 1 core）EMU 上运行原始镜像，日志记录 `exception pc 000000008000101c inst 002026f3 cause 0000000000000002`，随后 `mtval different at pc = 0x0080001014, right = 0x00000000002026f3, wrong = 0x00000000c02cf5d3`，并在 `0x8000103a` ABORT。波形 cycle 8581 确认 `mcause=0x2`、`mepc=0x8000101c`、`mtval=0xc02cf5d3`。
- 偏差与证据：`0xc02cf5d3` 是 PC+8（`0x80001024`）处年轻指令 `fcvt.l.s a1, fs9, dyn` 的编码，并非故障指令 `0x002026f3`。`TrapInstMod` 暂存了更年轻的 decode trap，随后更老的 CSR trap 到达时未替换为最老 trap 的指令信息，造成 `mtval` 错误。

## 判定与推理

- 为什么构成规范违背：§3.1.16 明确规定非零 `mtval` 在非法指令异常下必须为故障指令位；写入 PC+8 的年轻指令编码明确违反该规定。
- 是否属于实现定义、未规定、扩展或 draft 行为：不属于。规范允许在 0 与故障指令编码之间选择，但不允许写入其他指令的编码；本行为落在规范禁止的范围。
- 替代解释或反例：无。RTL 源码 `TrapInstMod.scala:61-94` 的暂存/刷新路径、维护者评论和 PR #6084 修复提交 `48658ded025fe5fd905cbe0ab5871e115f992597` 均指向同一缺陷；未加载 host shim 的 SIGSEGV 仅属于 host TLS 环境问题，加载 shim 后同一 guest 镜像稳定复现纯 RTL 语义错误。

## 覆盖范围与未确认项

- 已核对章节：Volume II §3.1.16。
- 已核对证据：issue 元数据与评论、程序反汇编、运行日志、波形分析、RTL 源码路径与修复提交。
- 未核对 / 待确认：未运行完整架构合规测试套件；未在 issue 报告的 Spike `40a76fd1` 上运行（本地不可用，使用精确 RTL 对应的 Spike `611a62b7`）。

## 参考

- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=59
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=60
- Issue：https://github.com/OpenXiangShan/XiangShan/issues/6057
- 修复 PR：https://github.com/OpenXiangShan/XiangShan/pull/6084
