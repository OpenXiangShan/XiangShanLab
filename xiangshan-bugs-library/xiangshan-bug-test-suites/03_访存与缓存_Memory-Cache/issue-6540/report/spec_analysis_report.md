# #6540 RISC-V 规范分析

## 结论摘要

- 规范判定：`implementation_defined`
- 置信度：`high`
- 对应运行证据：`run/runs/id_0_1043.elf-nemu/emu.log`、`case/original_logs/stock_repro_5d393413.log`、`case/programs/disasm/id_0_1043.disasm`、`report/wave_analysis.json`、RTL `src/main/scala/xiangshan/mem/MemBlock.scala:401-403,1427 @ 5d39341327`

本 issue 的 `scause=0xf`（Store/AMO page fault）与 `sepc=0x26f6` 均符合 RISC-V 特权架构要求。`stval` 在 page fault 时写零还是写 faulting VA 由硬件平台规定；依据 v20260120 手册，仅凭 ISA 文本不能把“是否要求 stval 非零”判为规范违背，故总体判定为 `implementation_defined`。但本平台使用的 NEMU 参考模型明确要求 `stval=0x600fa`，且 §12.1.9 规定一旦写入非零 `stval`，对于 page fault 必须包含当前 faulting virtual address；DUT 返回的 `0x10020` 既不是零也不是当前 faulting VA `0x600fa`，而是 `StoreExceptionBuffer` 旧记录残留。上游修复提交 `195b433c32` 明确标注 `Fixes #6540`，因此仍属于平台约定下的真实 RTL 缺陷。

## 规范依据

- 手册版本：RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release
- 卷/章节：Volume II §12.1.8 Supervisor Cause (scause) Register，Table 37
- 页码：手册第 121 页 / PDF 第 128 页
- 规范原文：
  > 0 15 Store/AMO page fault
- 规范要求：`scause` 的 Exception Code 为 15 且 Interrupt=0 时，表示 Store/AMO page fault。

- 卷/章节：Volume II §12.1.7 Supervisor Exception Program Counter (sepc) Register
- 页码：手册第 119 页 / PDF 第 126 页
- 规范原文：
  > When a trap is taken into S-mode, sepc is written with the virtual address of the instruction that was interrupted or that encountered the exception.
- 规范要求：异常进入 S-mode 时，`sepc` 写入被中断或遇到异常的指令虚拟地址。

- 卷/章节：Volume II §12.1.9 Supervisor Trap Value (stval) Register
- 页码：手册第 121 页 / PDF 第 128 页
- 规范原文：
  > When a trap is taken into S-mode, stval is written with exception-specific information to assist software in handling the trap. ... The hardware platform will specify which exceptions must set stval informatively, which may unconditionally set it to zero, and which may exhibit either behavior, depending on the underlying event that caused the exception. ... If stval is written with a nonzero value when a breakpoint, address-misaligned, access-fault, page-fault, or hardware-error exception occurs on an instruction fetch, load, or store, then stval will contain the faulting virtual address.
- 规范要求：平台可规定哪些异常必须向 `stval` 写入信息、哪些可恒为零；一旦平台对 page fault 写入非零 `stval`，其值必须为当前 faulting virtual address。

## 行为对比

- Issue/架构期望：在 `0x800026d8` 的 `vse32.v v26,(t1)`（运行时 VA `0x26d8`，`t1=0x10020`）首次触发 Store page fault，trap handler 处理后，`0x800026f6` 的 `fsd fs10,-24(t3)`（运行时 VA `0x26f6`，`t3=0x60112`，有效地址 `0x600fa`）再次触发 Store page fault；第二次 trap 应记录 `scause=0xf`、`sepc=0x26f6`，且本平台 NEMU 期望 `stval=0x600fa`。
- 实际 RTL 行为：原始日志与本次运行日志均记录 `[31] exception pc 0x26f6 inst ffae3427 cause 0xf`；第二次 trap 的参考状态为 `scause=0xf, sepc=0x26f6, stval=0x600fa`，DUT 行为为 `scause=0xf, sepc=0x26f6, stval=0x10020`；difftest 报 `stval different at pc = 0xffffffffffe001d8, right = 0x00000000000600fa, wrong = 0x0000000000010020`，随后 Core 0 ABORT，`instrCnt=3,021, cycleCnt=14,404`。
- 偏差与证据：
  - 原始日志 `case/original_logs/stock_repro_5d393413.log` L69/L96/L193；本次运行 `run/runs/id_0_1043.elf-nemu/emu.log` L70/L97/L194，失败签名逐项一致。
  - 反汇编 `case/programs/disasm/id_0_1043.disasm` L863/L877 确认两次触发指令分别为 `vse32.v v26,(t1)` 与 `fsd fs10,-24(t3)`；ELF 物理地址 `0x800026f6` 在 S-mode Sv39（`satp=0x8000000000080006`）下映射为运行时虚拟地址 `0x26f6`。
  - 波形人工复核（`report/wave_analysis.json` W5/W6）：cycle 14039 首次 fault 的 `robIdx=34, fullva=0x10020` 记录进入 `StoreExceptionBuffer`；cycle 14048 MemBlock 输入 redirect 为 `isVlsException=1, level=1(flush), robIdx=34`；cycle 14049 `StoreExceptionBuffer` 收到被改写后的 `level=0(flushAfter), robIdx=34`，因同 `robIdx` 不满足 `needFlush` 的 self-flush 条件，旧记录未被清除。cycle 14388 第二次 fault 的 `robIdx=157, fullva=0x600fa` 记录到达后，`selectOldest` 仍选中更老的 `robIdx=34`，最终 cycle 14454 CSR 锁存 `scause=0xf, sepc=0x26f6, stval=0x10020`。

## 判定与推理

- 为什么构成或不构成规范违背：`scause=0xf` 符合 §12.1.8（Table 37 code 15），`sepc=0x26f6` 符合 §12.1.7。`stval` 是否必须写为 faulting VA 属于平台可选策略；仅凭 ISA 文本不能把 page fault 的 `stval` 策略本身判为规范违背。然而，§12.1.9 明确规定：若平台写入非零 `stval`，对于 page fault 必须写入当前 faulting VA；本平台 NEMU 选择 informative 行为并要求 `0x600fa`，而 DUT 的 `0x10020` 既非零也非当前 faulting VA `0x600fa`，是 `StoreExceptionBuffer` 旧记录残留，违反平台契约及 §12.1.9 对非零值的条件性要求。
- 是否属于实现定义、未规定、扩展或 draft 行为：属于实现定义（平台可选的 `stval` 策略）；不是 draft 或扩展问题。按 ISA 文本总体归类为 `implementation_defined`，但按本平台契约与 RTL 行为属于真实 bug。
- RTL 直接原因：`MemBlock.scala:401-403 @ 5d39341327` 将所有 `isVlsException` redirect 的 `level` 一律改为 `RedirectLevel.flushAfter`，再经 `MemBlock.scala:1427` 的 `lsq.io.brqRedirect` 送入 LSQ；`LSQWrapper.scala:187` 将该 redirect 接到 `StoreQueue.io.brqRedirect`，`StoreQueue.scala:229` 再接入 `StoreExceptionBuffer.io.redirect`。`StoreQueue.scala:73-144` 的 `StoreExceptionBuffer` 用 `needFlush(io.redirect)` 过滤旧记录并由 `selectOldest` 选择最老异常地址；`RobBundles.scala:210-213` 的 `needFlush` 在 `flushAfter` 时不会 self-flush 同一 `robIdx`，因此首次 fault 的 `robIdx=34/fullva=0x10020` 残留并压制第二次 fault 的 `robIdx=157/fullva=0x600fa`，最终 `StoreQueue.io.exceptionAddr` 输出 `0x10020` 并写入 `stval`。
- 替代解释或反例：若平台明确规定所有 page fault 的 `stval` 恒为零，则 `stval=0` 本身可被 ISA 接受；但本 issue 所用 NEMU 参考模型明确给出 `right=0x600fa`，且 DUT 实际输出的是非零旧值 `0x10020` 而非零，排除了“该平台选择恒零”的解释。波形中 cycle 14052 与 14454 两次 trap 均保持 `stval=0x10020`，同时 `StoreExceptionBuffer` 始终选中 `robIdx=34/fullva=0x10020`，与“旧记录残留”完全吻合。
- 上游修复佐证：XiangShan 后续提交 `195b433c321c50f4db1417050adb619e29897816`（`fix(MemBlock): split VLS exception redirect by flush level (#6548)`，提交说明明确 `Fixes #6399, #6482, #6540`）把 VLS exception redirect 拆分为 `rawRedirect` 与 `flushAfterRedirect`：`ExceptionBuffers` 和 `lsq.io.brqRedirect` 使用原始 flush level，只有 SQ recovery / StoreMisalignBuffer 使用 `flushAfter`，与上述根因完全对应。

## 覆盖范围与未确认项

- 已核对章节：Volume II §12.1.7、§12.1.8（Table 37）、§12.1.9。
- 已核对证据：原始/本次 difftest 日志、反汇编、`run/result.json`、`report/wave_analysis.json`、RTL `5d39341327` 源码及上游修复提交 `195b433c32`。
- 未核对 / 待确认：未运行完整指令集合规套件；未在独立平台策略下验证 `stval` 配置；未覆盖其他虚拟内存映射、非 Sv39 配置或其他页故障边界下的同类异常缓冲污染。

## 参考

- RISC-V Privileged Architecture v20260120, §12.1.8 Supervisor Cause (scause) Register, Table 37, printed page 121 / PDF page 128: https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=128
- RISC-V Privileged Architecture v20260120, §12.1.7 Supervisor Exception Program Counter (sepc) Register, printed page 119 / PDF page 126: https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=126
- RISC-V Privileged Architecture v20260120, §12.1.9 Supervisor Trap Value (stval) Register, printed page 121 / PDF page 128: https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=128
- XiangShan issue #6540: https://github.com/OpenXiangShan/XiangShan/issues/6540
- RTL：`src/main/scala/xiangshan/mem/MemBlock.scala`、`src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala`、`src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala`、`src/main/scala/xiangshan/backend/rob/RobBundles.scala` @ `5d393413277b3fab3043be145a1d48710586babf`
- 上游修复：`195b433c321c50f4db1417050adb619e29897816`
