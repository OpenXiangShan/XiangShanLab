# #7233 RISC-V 规范分析

- 规范：The RISC-V Instruction Set Manual, Volume II: Privileged Architecture，官方正式版 `v20260120`（已通过 `/xs-riscv-manual` 校验为最新正式版），https://docs.riscv.org/reference/isa/v20260120/
- 总体判定：`violation`（置信度 `high`）

## F1 Machine Trap Value (mtval) Register — violation

- 位置：§3.1.16，手册第 52 页 / PDF 第 59 页，https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=59
- 规范原文：“If mtval is written with a nonzero value when a breakpoint, address-misaligned, access-fault, page-fault, or hardware-error exception occurs on an instruction fetch, load, or store, then mtval will contain the faulting virtual address.”
- 期望：`amoadd.d t1,t2,(s1)`（`0x80000170`，s1=0x80010000）因 corrupt GrantData 触发 hardware error（cause 19）时，`mtval` 必须为故障 AMO 虚拟地址 `0x80010000`。
- 观察：RTL EMU 陷入 `mcause=0x13`、`mepc=0x80000170`、`mtval=0x20000000`（先前 `0x80000044` load access fault 遗留的地址），见 `run/runs/atom-cache-error-mtval.bin-selfcheck/emu.log` 与 `report/wave_analysis.json`（cycle 9267）。
- 结论：违反 §3.1.16。根因是 `AtomicsUnit.scala` 在 `s_cache_resp_latch` 置位 `exceptionVec(hardwareError)` 时未置 `atom_override_xtval`，使 `io.exceptionInfo.valid=0`，`MemBlock` 选择 `lsq.io.exceptionAddr.vaddr` 而非 AMO vaddr。

## F2 Machine Cause (mcause) Register — not_applicable

- 位置：§3.1.15，手册第 50 页 / PDF 第 57 页，https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=57
- 规范原文：异常编码表 `19 Hardware error`。
- 观察：程序与波形均记录 `mcause=0x13`（异常码 19），与编码表一致。该条用于确认异常类别属于 §3.1.16 的 hardware-error，本身不构成违反。

## F3 Supervisor Trap Value (stval) Register — violation

- 位置：§12.1.9，手册第 121 页 / PDF 第 128 页，https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=128
- 规范原文：“If stval is written with a nonzero value when a breakpoint, address-misaligned, access-fault, page-fault, or hardware-error exception occurs on an instruction fetch, load, or store, then stval will contain the faulting virtual address.”
- 期望：S/HS 态发生同一 cache-error hardware fault 时 `stval` 必须为故障 AMO 虚拟地址。
- 观察：源码分析显示同一 `exceptionVaddr` 路径进入 supervisor trap-value CSR，会把陈旧 `0x20000000` 写入 `stval`；本包裸机程序运行于 M 态，未单独执行 S 态陷阱（列为未验证项）。
- 结论：源码级违反 §12.1.9，由 F1 的运行时证据与源码路径共同支持。

## 未验证项

- 未单独执行 S 态运行时复现（`stval`）。
- kunminghu-v3 整机表现被 `ExceptionInfoGen` 全无效端口选择掩盖；v3 结论来自 issue 单元测试证据与源码检查。
- NEMU/Spike 不建模 L1D 数据伪错误注入与 L2 corrupt 传播，本案例使用 `--no-diff` selfcheck。

## 证据引用

- `run/runs/atom-cache-error-mtval.bin-selfcheck/emu.log`
- `case/programs/disasm/atom-cache-error-mtval.disasm`
- `report/wave_analysis.json`
- `report/wave_analysis_report.md`
- `report/spec_analysis.json`
