# #5654 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/repro-selfcheck/emu.log`（`RESULT: BUG_REPRODUCED mcause=0000000000000009 mepc=0000000040001000 mtval=0000000000000000`）；波形 `report/wave_analysis_report.md`（cycle 8752 `backendException=1` 但 `isBackendException=0`；cycle 8883-8888 非规范 VA `0x10040001000` 进入流水线并提交 `ecall`；cycle 8901 trap CSR）
- RTL：commit `ab5c6ce36326ff5a915808865f1fc52b5730cc94`，`src/main/scala/xiangshan/frontend/ftq/Ftq.scala:88,129,259,302-310`、`src/main/scala/xiangshan/backend/fu/wrapper/JumpUnit.scala:47-61`、`src/main/scala/xiangshan/backend/CSREvent.scala:76-116`

## 规范依据

- 手册版本：The RISC-V Instruction Set Manual, Volume II: Privileged Architecture, `v20260120 Official Release`（edition_status=`latest_verified`，经 `/xs-riscv-manual` 校验为最新正式版），https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf
- 卷/章节：Volume II §12.4.1 Addressing and Memory Protection
- 页码：手册第 136 页 / PDF 第 143 页
- 规范原文：
  > Instruction fetch addresses and load and store effective addresses, which are 64 bits, must have bits 63–39 all equal to bit 38, or else a page-fault exception will occur.
- 规范要求：Sv39 下 64 位指令取指地址的 bits 63–39 必须全部等于 bit 38；不满足时必须产生页故障异常（取指时为 Instruction page fault）。

补充依据：

- Volume II §3.1.15 Machine Cause (mcause) Register，Table 16，手册第 50 页 / PDF 第 57 页：异常码 `12 = Instruction page fault`，`9 = Environment call from S-mode`。
- Volume II §3.1.14 Machine Exception Program Counter (mepc) Register，手册第 49 页 / PDF 第 56 页：
  > When a trap is taken into M-mode, mepc is written with the virtual address of the instruction that was interrupted or that encountered the exception.
- Volume II §3.1.16 Machine Trap Value (mtval) Register，手册第 52 页 / PDF 第 59 页：
  > When a trap is taken into M-mode, mtval is either set to zero or written with exception-specific information. ... If mtval is written with a nonzero value when a breakpoint, address-misaligned, access-fault, page-fault, or hardware-error exception occurs on an instruction fetch, load, or store, then mtval will contain the faulting virtual address.

## 行为对比

- Issue/架构期望：程序在 M-mode 建立 Sv39 页表（VA `0x40000000`→PA `0x80000000` 代码页，VA `0x40001000`→PA `0x80001000` ecall 见证页），PMP 全放行，`mret` 到 S-mode VA `0x40000200`，执行 `li t0, 0x0000010040001000; jr t0`。该目标 bits 63–39 不等于 bit 38，按 §12.4.1 必须在取指时触发 instruction page fault（mcause=12），正确陷入后 mepc 应记录故障虚拟地址 `0x0000010040001000`；mtval 可写 0 或该虚拟地址。
- 实际 RTL 行为：缺陷版 EMU 输出 `RESULT: BUG_REPRODUCED mcause=0000000000000009 mepc=0000000040001000 mtval=0000000000000000`（`run/runs/repro-selfcheck/emu.log:7`），随后 `HIT GOOD TRAP`。波形确认：cycle 8752 后端异常标记 `ftq.backendException=ExceptionType.Pf`，但 `ftq.io_toICache_fetchReq_bits_isBackendException` 恒 0；cycle 8883 cfVec/cycle 8884 rename/cycle 8885 dispatch/cycle 8888 ROB 均出现完整非规范 VA `0x10040001000`，ROB 在 cycle 8888 提交 `instr=0x73 (ecall)`；cycle 8901 写 CSR `mcause=0x9`、`mepc=0x40001000`、`mtval=0`、`privilegeMode=3`。`mepc=0x40001000` 来自 `CSREvent.scala:102` 的 `genTrapVA` 对 `addr.take(39)` 做 `SignExt`：`0x10040001000` 低 39 位为 `0x40001000`。
- 偏差与证据：程序实际执行了低 39 位别名 VA `0x40001000` 映射的 ecall 指令并因此 trap（mcause=9），而不是在非规范目标上触发 instruction page fault（mcause=12）；对应 F1/F2/F3。`mtval=0` 属于 §3.1.16 允许的实现选择，未单独判为违背（F4）。

## 判定与推理

- 明确违背：Volume II §12.4.1 对 Sv39 指令取指地址规范性是强制条款；非规范地址必须 page-fault，而 DUT 未触发取指页故障并将低 39 位别名页指令实际提交执行，直接违反该条款（F1）。这导致 mcause 为 9 而非 12（F2），mepc 也未保留原故障虚拟地址 `0x0000010040001000`（F3）。
- `mtval` 判定：§3.1.16 明确允许写 0 或写异常附加信息；观察到 `mtval=0` 不应作为独立违背，因此 F4 记为 `implementation_defined`，不夸大规范结论。
- 替代解释：程序自身设置经复核满足 Sv39 激活条件（`satp=0x8000000000080004` 在 waveform cycle 8448 生效，PMP `pmpcfg0` 全放行，`mret` 后 `privilegeMode=1` 于 cycle 8555，随后 `jr t0` 在 cycle 8751 提交）；没有证据表明这是环境/页表配置错误。维护者评论确认 bug 并给出修复提交 #6235。

## 覆盖范围与未确认项

- 已核对章节：Volume II §12.4.1（printed 136 / PDF 143）、§3.1.15 Table 16（printed 50 / PDF 57）、§3.1.14（printed 49 / PDF 56）、§3.1.16（printed 52 / PDF 59）。
- 未核对 / 待确认：未覆盖 VS/Xen 态、Sv48/Sv57 及其他非规范访存路径；未运行修复提交做对照；`mtval=0` 依规范按实现允许处理，未作为违背判据。

## 参考

- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=143
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=57
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=56
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=59
- `report/wave_analysis_report.md`
- `run/runs/repro-selfcheck/emu.log`
