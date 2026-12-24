# #7222 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/repro_ld_cross16b_eq-selfcheck/emu.log`、`run/runs/repro_vst_cross16b_eq-selfcheck/emu.log`、`case/programs/disasm/repro_ld_cross16b_eq.disasm`、`case/programs/disasm/repro_vst_cross16b_eq.disasm`、`src/main/scala/xiangshan/backend/rob/Rob.scala:660-666`、`src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/TrapEntryMEvent.scala:73-100`

## 规范依据

- 手册版本：The RISC-V Instruction Set Manual, Volume II: Privileged Architecture, edition `v20260120`，`edition_status=latest_verified`，URL https://docs.riscv.org/reference/isa/v20260120/
- 卷/章节：Volume II §3.1.16 Machine Trap Value (mtval) Register
- 页码：手册第 52 页 / PDF 第 59 页
- 规范原文：
  > If mtval is written with a nonzero value when a breakpoint, address-misaligned, access-fault, page-fault, or hardware-error exception occurs on an instruction fetch, load, or store, then mtval will contain the faulting virtual address.
- 规范要求：数据地址断点（load/store breakpoint）导致 trap 且实现写入非零 mtval 时，mtval 必须保存发生故障的内存虚拟地址，而不是指令地址 mepc。

## 行为对比

- Issue/架构期望：两个自动生成的 M-mode 程序分别在 `0x80000070`（`ld t0,0(a5)`）与 `0x80000084`（`vsse64.v v24,(a5),x0`）执行跨 16B 边界访问，a5=0x8000100c，第二次 split 访问落在 0x80001010，命中 `mcontrol6` type=6/match=EQ/load 或 store=1/action=0 数据地址断点。断点异常 mcause=3，mtval 应等于故障虚拟地址 `target_buf+0x10=0x80001010`，程序应走 `pass_trap` 分支（a0=0）。
- 实际 RTL 行为：陷阱处理观察到 `mcause=3`、`mepc` 等于 test_insn PC，但 mtval 等于 trapPC（0x80000070 / 0x80000084），程序走 `bug_mtval_is_pc` 分支（a0=1），终端 `HIT GOOD TRAP at pc = 0x800000c0`（标量，49 指令/8,551 周期）与 `0x800000d4`（向量，54 指令/8,554 周期）。波形 CSR 快照同样记录 mcause=3 与 trap 入口 CSR 值。
- 偏差与证据：mtval 非零却写成 trapPC，违反 §3.1.16“包含 faulting virtual address”。源码原因是 `LoadMisalignBuffer`/`StoreMisalignBuffer` 未保存 `resp.uop.trigger` 且向量写回硬编码 `TriggerAction.None`，`Rob.scala:660-666` 因此将 `EX_BP && trigger===None` 判为 `isPcBkpt=true`，`TrapEntryMEvent.scala:73-100` 的 `tvalFillPc` 覆盖 `tvalFillMemVaddr`。

## 判定与推理

- 为什么构成规范违背：规范对 breakpoint（包括 load/store 数据地址断点）发生且写入非零 mtval 时的取值有明确要求；DUT 写入了非零 trapPC，与故障虚拟地址 0x80001010 不同，属于可观察的架构状态违规，不是实现定义行为。
- 扩展/Debug 规范范围：Sdtrig/mcontrol6 的具体寄存器编码在 RISC-V Debug Specification 中，不在本次核验的 Privileged Manual 内；但触发后产生的 breakpoint 异常及其 mtval 规则由 Privileged Manual §3.1.16 明确规定，因此不影响本判定。
- 替代解释：`HIT GOOD TRAP` 字样可能被误读为通过；但程序以 `.word 0x0000006b` 自检退出，emu 不按 a0 区分，终端 PC 0x800000c0/0x800000d4 位于 `bug_mtval_is_pc`（a0=1）分支，修复后应位于 `pass_trap` 分支（0x800000d0/0x800000e4）。

## 其他相关规范条款

- §3.1.15 Machine Cause (mcause) Register / Table 16（印刷页 50 / PDF 页 57）：异常码 3 为 Breakpoint；实际 mcause=3 符合。表 17（印刷页 51 / PDF 页 58）及 §15.6 Table 51（印刷页 181 / PDF 页 188）给出 load/store/AMO address breakpoint 的同步异常优先级。
- §12.1.9 Supervisor Trap Value (stval) Register（印刷页 121 / PDF 页 128）：stval 对 load/store breakpoint 非零值同样要求写入 faulting virtual address；`TrapEntryHSEvent.scala:75-102` 同构路径存在相同缺陷（源码级推导，本包未单独运行 S-mode）。
- §15.2.17 Virtual Supervisor Trap Value (vstval) Register（印刷页 166 / PDF 页 173）：V=1 时 vstval 替代 stval，继承同一要求；`TrapEntryVSEvent.scala:80-103` 同构路径存在相同缺陷（源码级推导，本包未运行 VS 态）。

## 覆盖范围与未确认项

- 已核对章节：§3.1.16（mtval）、§3.1.15 Table 16/17（mcause 与同步异常优先级）、§12.1.9（stval）、§15.2.17（vstval）、§15.6 Table 51（hypervisor 同步异常优先级）。
- 未核对 / 待确认：Sdtrig/mcontrol6 寄存器编码与 DebugMode action=1 行为属于 Debug Specification，未在 Privileged Manual 中核验；DebugMode 触发丢失未运行时测试；S-mode/VS-mode 的 stval/vstval 影响未运行时单独执行。

## 参考

- 官方手册：https://docs.riscv.org/reference/isa/v20260120/
- mtval：https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=59
- mcause：https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=57
- sync exception priority：https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=58
- stval：https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=128
- vstval：https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=173
- hypervisor trap priority：https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=188
- 包内证据：`report/spec_analysis.json`、`report/run_report.md`、`report/wave_analysis_report.md`
