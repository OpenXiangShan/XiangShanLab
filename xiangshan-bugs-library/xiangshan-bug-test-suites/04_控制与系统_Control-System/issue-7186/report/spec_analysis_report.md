# #7186 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`medium`
- 对应运行证据：`run/runs/repro_traptval.bin-selfcheck/emu.log:3`（UART RESULT）、`run/runs/repro_traptval.bin-selfcheck/emu.log:35334`（commit marker）、`run/wave/repro_traptval.bin-selfcheck_window.vcd`（cycles 9105/9529/9623/9669/25233）、`case/programs/disasm/repro_traptval.disasm`、`src/main/scala/xiangshan/backend/fu/NewCSR/TrapTvalMod.scala:27-52 @ 3c75c53c90`
- 核心判断：`scause=12` 与 Sv39 非规范地址取指页错误一致；但 `sepc`/`stval` 写入了被同槽位 `flushItself` 冲刷的推测 `jalr` 目标 `0xDEADBEEF00001000`，而不是实际架构取指失败目标 `0xCAFEBABE00002000`。两者均为非规范地址，`sepc`/`stval` 的 WARL 非法地址转换自由度将置信度限制为 `medium`；但该值来自未提交的推测状态而非对架构 faulting address 的转换，仍构成规范违背。

## 规范依据

- 手册版本：*The RISC-V Instruction Set Manual, Volume II: Privileged Architecture*，`v20260120`，`latest_verified`（2026-12-20 经 `$riscv-manual` 核验为最新正式版）
- 补充手册：*The RISC-V Instruction Set Manual, Volume I: Unprivileged Architecture*，`v20260120`，`latest_verified`
- 官方入口：`https://docs.riscv.org/reference/isa/v20260120/`

### F1 Sv39 非规范取指地址必须触发页错误（`compliant`）

- 卷/章节：Volume II §12.4.1 Addressing and Memory Protection
- 页码：手册第 136 页 / PDF 第 143 页
- 规范原文：
  > Instruction fetch addresses and load and store effective addresses, which are 64 bits, must have bits 63–39 all equal to bit 38, or else a page-fault exception will occur.
- 规范要求：Sv39 下，64 位取指地址的 bits 63–39 必须等于 bit 38；不满足时必须产生页错误。
- 行为对比：`0xCAFEBABE00002000`（bit38=0，bits63–39=`0x195fd75`）与 `0xDEADBEEF00001000`（bit38=1，bits63–39=`0x1bd5b7d`）均不满足符号扩展条件，属于非规范地址。波形 cycle 9105、9669 及 UART RESULT 均记录 `scause=0xc`；该页错误结果是符合规范的。

### F2 `scause=12` 表示 Instruction page fault（`compliant`）

- 卷/章节：Volume II §12.1.8 Supervisor Cause (scause) Register
- 页码：手册第 120–121 页 / PDF 第 127–128 页
- 规范原文：
  > When a trap is taken into S-mode, scause is written with a code indicating the event that caused the trap.
  >
  > Table 37. Supervisor cause (scause) register values after trap. … 0 12 Instruction page fault
- 规范要求：取指页错误应报告 exception code 12；instruction access fault 是 code 1，不是 code 12。
- 行为对比：Case 1/2/3 均报告 `scause=0xc`，与 Sv39 非规范地址取指页错误一致。源码注释中的 `EX_IPF` 以及部分 issue 文案将其称为 access fault，但按 Table 37 正式名称应为 **Instruction page fault**；RTL 的 `scause=12` 本身正确。

### F3 委托给 S-mode 的 trap 必须写入该 trap 的架构信息（`violation`）

- 卷/章节：Volume II §3.1.8 Machine Trap Delegation (medeleg and mideleg) Registers
- 页码：手册第 42 页 / PDF 第 49 页
- 规范原文：
  > When a trap is delegated to S-mode, the scause register is written with the trap cause; the sepc register is written with the virtual address of the instruction that took the trap; the stval register is written with an exception-specific datum; the SPP field of mstatus is written with the active privilege mode at the time of the trap; the SPIE field of mstatus is written with the value of the SIE field at the time of the trap; and the SIE field of mstatus is cleared.
- 规范要求：程序通过 `medeleg[12]` 将取指页错误委托给 S-mode（见 `case/programs/src/repro_traptval.s`）；该 trap 写入的 `scause`/`sepc`/`stval` 应描述实际触发 trap 的取指异常，而不是其他指令的推测状态。
- 行为对比：Case 3 中 `sepc` 与 `stval` 均为 `0xDEADBEEF00001000`，该值是此前被同槽位 STIP `flushItself` 冲刷的 `spec_jalr`（`0x800001b4`）的推测目标，而非随后架构取指失败所对应的目标 `0xCAFEBABE00002000`（实际架构 `jalr` 位于 `0x800001c0`）。

### F4 `sepc` 应写入被中断或触发异常指令的虚拟地址（`violation`，含 WARL 限制）

- 卷/章节：Volume II §12.1.7 Supervisor Exception Program Counter (sepc) Register
- 页码：手册第 119 页 / PDF 第 126 页
- 规范原文：
  > sepc is a WARL register that must be able to hold all valid virtual addresses. It need not be capable of holding all possible invalid addresses. Prior to writing sepc, implementations may convert an invalid address into some other invalid address that sepc is capable of holding.
  >
  > When a trap is taken into S-mode, sepc is written with the virtual address of the instruction that was interrupted or that encountered the exception. Otherwise, sepc is never written by the implementation, though it may be explicitly written by software.
- 规范要求：S-mode trap 的 `sepc` 来自触发异常的架构指令；但对非法虚拟地址，WARL 允许在写入前转换为另一个非法地址。
- 行为对比：Case 3 实际触发取指页错误的架构目标为 `0xCAFEBABE00002000`，观测 `sepc=0xDEADBEEF00001000`，后者是已冲刷的推测 `jalr` 的残留目标。由于两者均为非法地址，单独比较两个非法值不足以构成强结论；但该值并非对 faulting address 的编码转换，而是来自未提交的同槽位推测目标，属于 `TrapTvalMod` 状态泄漏。

### F5 非零 `stval` 在取指页错误时须包含 faulting virtual address（`violation`，含 WARL 限制）

- 卷/章节：Volume II §12.1.9 Supervisor Trap Value (stval) Register
- 页码：手册第 121–122 页 / PDF 第 128–129 页
- 规范原文：
  > If stval is written with a nonzero value when a breakpoint, address-misaligned, access-fault, page-fault, or hardware-error exception occurs on an instruction fetch, load, or store, then stval will contain the faulting virtual address.
  >
  > stval is a WARL register that must be able to hold all valid virtual addresses and the value 0. It need not be capable of holding all possible invalid addresses. Prior to writing stval, implementations may convert an invalid address into some other invalid address that stval is capable of holding.
- 规范要求：本例 `stval` 被写成非零值，因此应包含 faulting virtual address；对非法地址，WARL 允许转换为另一个非法地址，但转换输入仍应是该架构异常地址。
- 行为对比：观测 `stval=0xDEADBEEF00001000`，它是被冲刷的 `spec_jalr` 目标，而不是 Case 3 架构 `jalr` 的目标 `0xCAFEBABE00002000`。波形 cycle 9669 的 `scause=0xc, sepc=stval=0xdeadbeef00001000` 与 UART RESULT 一致；RTL 也确认 `fetchMalTval` 直接将 stale `tval` 写入 `stval`（`TrapEntryHSEvent.scala:145-147`、`CSR.scala:121,215`）。这一将非架构推测值写入架构 trap CSR 的路径不满足上述语义。

### F6 WARL 返回值应确定性依赖非法写入值与架构状态（`ambiguous`，辅助论证）

- 卷/章节：Volume II §2.3.3 Write Any Values, Reads Legal Values (WARL)
- 页码：手册第 25 页 / PDF 第 32 页
- 规范原文：
  > Implementations can return any legal value on the read of a WARL field when the last write was of an illegal value, but the legal value returned should deterministically depend on the illegal written value and the architectural state of the hart.
- 规范要求：对 WARL 字段，实现返回的合法值应确定性依赖写入的非法值和架构状态。
- 行为对比：Case 3 的 `sepc`/`stval` 取决于同槽位已冲刷的推测 `spec_jalr` 目标，而非仅依赖架构 faulting address 与架构状态。该句使用 `should`，且非法地址转换本身保留实现自由度，因此作为辅助论证，不单独作为确定性违背；但结合 F3–F5 可说明该行为属于微架构陈旧状态泄漏。

### F7 Trap 精确性最终由 EEI 定义（`implementation_defined`，限制说明）

- 卷/章节：Volume I §1.7 UNSPECIFIED Behaviors and Values
- 页码：手册第 21 页 / PDF 第 40 页
- 规范原文：
  > The EEI defines for each trap whether it is handled precisely, though the recommendation is to maintain preciseness where possible.
- 规范要求：trap 是否精确由 EEI 定义，但推荐尽可能保持精确；Volume I §1.6 Exceptions, Traps, and Interrupts（手册第 20 页 / PDF 第 39 页）说明 trap 是由异常或中断引起的控制转移。
- 行为对比：本次没有找到平台 EEI 文档声明允许在同步取指页错误中将已冲刷推测目标写入 `sepc`/`stval`；该条作为解释性限制，而非主要违规依据。

## 行为对比

- Issue/架构期望：Case 1/2 对照与 Case 3 架构取指失败均应报告 `scause=12`、`sepc=stval=0xCAFEBABE00002000`；Case 3 的 STIP 应发生在 `spec_jalr=0x800001b4`，随后 `s_irq_handler` 将 `sepc` 重定向到 `case3_arch_jalr` 标签 `0x800001b8`，并在 `0x800001c0` 执行 `jalr x0,0(x18)` 跳转到 `0xCAFEBABE00002000`。
- 实际 RTL 行为：Case 1/2 正确报告 `0xCAFEBABE00002000`；Case 3 报告 `scause=0xc`、`sepc=stval=0xDEADBEEF00001000`，`irq_sepc=0x800001b4`，UART RESULT 为 `fail=3 BUG_REPRODUCED`。
- 偏差与证据：`run/runs/repro_traptval.bin-selfcheck/emu.log:3` 的签名与波形一致；波形 cycle 9529 观测 STIP `scause=0x8000000000000005, sepc=0x800001b4`，cycle 9623 观测 handler 重定向后的 `sepc=0x800001b8`（标签），cycle 9669 观测取指页错误 `scause=0xc, sepc=stval=0xdeadbeef00001000`，cycle 25233 UART 输出与日志完全一致。
- RTL 因果链：`Rob.scala:780-826` 在待处理中断时以 `deqPtr` 和 `RedirectLevel.flush`（`flushItself`）发出非故障冲刷；`TrapTvalMod.scala:39` 的 `clearFromFlush` 只检查严格 `robIdx.isBeforeSlot(robIdx)`，而同槽位该条件为 false（`RobPtr.scala:44-49`），`RobPtr.needFlush` 才显式包含 `flushItself() && isSameSlot(...)`（`RobPtr.scala:87-90`）。因此 `TrapTvalMod` 保留 `spec_jalr` 的 `0xDEADBEEF00001000`，并经 `CSR.scala:121,214-217`、`NewCSR.scala:851-865` 与 `TrapEntryHSEvent.scala:140-147` 写入后续 `scause=12` 的 `sepc/stval`。
- 参考证据：原始 `case/attachments/issue-7186/source/xstop_vs_spike.log` 记录 Spike 对 Case 3 的 `sepc/stval=0xcafebabe00002000`，XSTop 为 `0xdeadbeef00001000`；`case/attachments/issue-7186/source/fix.diff` 通过 `fromTargetPc` 与 `robIdx.needFlush(flush)` 修复同槽位清理路径；维护者评论引用 PR #7193。

## 判定与推理

- 为什么构成规范违背：规范要求 S-mode 委托异常的 `sepc`/`stval` 反映触发 trap 的架构取指（§3.1.8、§12.1.7、§12.1.9），且 WARL 转换应确定性依赖非法写入值和架构状态（§2.3.3）。本案写入的是同槽位已冲刷推测 `jalr` 的陈旧目标，完全由非架构推测状态决定；即使将非法地址转换视为实现定义，也不能用无关推测目标替换实际 faulting address。因此整体判定为 `violation`。
- 实现定义与未规定部分：`0xCAFEBABE00002000` 与 `0xDEADBEEF00001000` 均为非规范地址，`sepc`（§12.1.7，手册第 119 页 / PDF 第 126 页）与 `stval`（§12.1.9，手册第 122 页 / PDF 第 129 页）均为 WARL，允许把非法地址转换为另一个可保存的非法地址；因此仅凭“非规范地址具体数值不同”不能得出 `high` 置信度。Volume I §1.7（手册第 21 页 / PDF 第 40 页）还说明 trap 精确性取决于 EEI。综合这些自由度，置信度定为 `medium`。
- 替代解释或反例：程序自身错误、页表配置错误或参考模型差异均被 Case 1/2 对照、`scause=12` 的正确性、波形 CSR 值和原始 Spike 日志排除；`0xDEADBEEF00001000` 只在 `spec_jalr` 送入 `s1` 后被同槽位冲刷，RTL 源码与 fix.diff 均能独立解释该值如何泄漏到 `sepc/stval`。若构造合法虚拟地址但映射为不可执行/非存在的取指页错误变体，WARL 非法地址转换的自由度将消失，规范违背可提升为 `high` 置信度。

## 覆盖范围与未确认项

- 已核对章节：Volume II §12.4.1、§12.1.8、§3.1.8、§12.1.7、§12.1.9、§2.3.3；Volume I §1.6、§1.7；均已按 `$riscv-manual` 在 `v20260120` 上核验印刷页与 PDF 页。
- 未核对 / 待确认：未运行“合法虚拟地址映射到不可执行/非存在页”的取指页错误对照变体；未在本包内重建并运行应用 `fix.diff` 的 RTL EMU；未获取平台 EEI 文档以确认其对同步取指页错误精度的额外定义；未运行完整 ACT4 审计；未验证不同微架构时序下 WARL 转换结果是否变化。

## 参考

- RISC-V Unprivileged ISA, `v20260120`: `https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf`（§1.6 PDF p39 / §1.7 PDF p40）
- RISC-V Privileged ISA, `v20260120`: `https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf`（§2.3.3 PDF p32；§3.1.8 PDF p49；§12.1.7 PDF p126；§12.1.8–§12.1.9 PDF p127–129；§12.4.1 PDF p143）
- XiangShan RTL @ `3c75c53c90d86bcff671db46bfe981d3d2845c6f`：`src/main/scala/xiangshan/backend/fu/NewCSR/TrapTvalMod.scala`、`src/main/scala/xiangshan/backend/rob/Rob.scala`、`src/main/scala/xiangshan/backend/rob/RobPtr.scala`、`src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala`、`src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala`、`src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/TrapEntryHSEvent.scala`、`src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/TrapEntryMEvent.scala`
- 包内证据：`run/runs/repro_traptval.bin-selfcheck/emu.log`、`run/runs/repro_traptval.bin-selfcheck/result.json`、`run/wave/repro_traptval.bin-selfcheck_window.vcd`、`report/wave_analysis.json`、`case/programs/disasm/repro_traptval.disasm`、`case/attachments/issue-7186/source/xstop_vs_spike.log`、`case/attachments/issue-7186/source/fix.diff`
