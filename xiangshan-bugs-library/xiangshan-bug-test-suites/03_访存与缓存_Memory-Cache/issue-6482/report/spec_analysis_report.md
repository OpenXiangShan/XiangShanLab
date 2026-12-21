# #6482 RISC-V 规范分析

## 结论摘要

- 规范判定：`implementation_defined`
- 置信度：`high`
- 对应运行证据：`run/runs/001_unit__to__unit.elf-nemu/emu.log`、`case/original_logs/001_unit__to__unit.log`、`case/programs/disasm/001_unit__to__unit.disasm`、`report/wave_analysis.json`、RTL `src/main/scala/xiangshan/mem/MemBlock.scala:401-403,1427 @ 5d39341327`

本 issue 的 `mcause=5`（Load access fault）与 `mepc=0x80001040` 均符合 RISC-V 特权架构要求。`mtval` 在 load access fault 时写零还是写 faulting VA 由平台规定；依据 v20260120 手册，仅凭 ISA 文本不能把“是否要求 mtval 非零”判为规范违背，故总体判定为 `implementation_defined`。但本平台使用的 NEMU 参考模型明确要求 `mtval=0x8`，且 §3.1.16 规定一旦写入非零 `mtval`，其值必须为 faulting VA；DUT 返回的 `0x4` 既不是零也不是当前 faulting VA `0x8`，而是 `LoadExceptionBuffer` 旧记录残留。上游修复提交 `195b433c32` 明确标注 `Fixes #6482`，因此仍属于平台约定下的真实 RTL 缺陷。

## 规范依据

- 手册版本：RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release
- 卷/章节：Volume II §3.1.15 Machine Cause (mcause) Register，Table 16
- 页码：手册第 50 页 / PDF 第 57 页
- 规范原文：
  > 0 5 Load access fault
- 规范要求：`mcause` 低 63 位 Exception Code 为 5 且 Interrupt=0 时，表示 Load access fault。

- 卷/章节：Volume II §3.1.14 Machine Exception Program Counter (mepc) Register
- 页码：手册第 49 页 / PDF 第 56 页
- 规范原文：
  > When a trap is taken into M-mode, mepc is written with the virtual address of the instruction that was interrupted or that encountered the exception.
- 规范要求：异常进入 M-mode 时，`mepc` 写入被中断或遇到异常的指令虚拟地址。

- 卷/章节：Volume II §3.1.16 Machine Trap Value (mtval) Register
- 页码：手册第 52 页 / PDF 第 59 页
- 规范原文：
  > When a trap is taken into M-mode, mtval is either set to zero or written with exception-specific information to assist software in handling the trap. ... The hardware platform will specify which exceptions must set mtval informatively, which may unconditionally set it to zero, and which may exhibit either behavior, depending on the underlying event that caused the exception. ... If mtval is written with a nonzero value when a breakpoint, address-misaligned, access-fault, page-fault, or hardware-error exception occurs on an instruction fetch, load, or store, then mtval will contain the faulting virtual address.
- 规范要求：平台可规定哪些异常必须向 `mtval` 写入信息、哪些可恒为零；一旦平台对 load access fault 写入非零 `mtval`，其值必须为 faulting virtual address。

## 行为对比

- Issue/架构期望：在 `0x80001038` 的 `vle8.v v8,(t6)`（`t6=0x4`）首次触发 Load access fault，trap handler 将 `mepc` 加 4 并返回后，`0x80001040` 的 `vle8.v v24,(t6)`（`t6=0x8`）再次触发 Load access fault；第二次 trap 应记录 `mcause=0x5`、`mepc=0x80001040`，且本平台 NEMU 期望 `mtval=0x8`。
- 实际 RTL 行为：原始日志与本次运行日志均记录 `[25] exception pc 0x80001038 inst 020f8407 cause 0x5` 与 `[31] exception pc 0x80001040 inst 020f8c07 cause 0x5`；第二次 trap 的参考状态为 `mcause=0x5, mepc=0x80001040, mtval=0x8`，DUT 行为为 `mcause=0x5, mepc=0x80001040, mtval=0x4`；difftest 报 `mtval different at pc = 0x008000016a, right = 0x0000000000000008, wrong = 0x0000000000000004`，随后 Core 0 ABORT，`instrCnt=355, cycleCnt=8940`。
- 偏差与证据：
  - 原始日志 `case/original_logs/001_unit__to__unit.log` L58/L64/L90/L188/L190；本次运行 `run/runs/001_unit__to__unit.elf-nemu/emu.log` L59/L65/L91/L189/L190-L191，失败签名逐项一致。
  - 反汇编 `case/programs/disasm/001_unit__to__unit.disasm` L1121/L1123 确认两次触发指令分别为 `vle8.v v8,(t6)`（`t6=0x4`）和 `vle8.v v24,(t6)`（`t6=0x8`）。
  - 波形人工复核（`report/wave_analysis.json` W5/W6）：cycle 8886 首次 fault 的 `ldvecFeedback` 以 `robIdx=56, vaddr=0x4` 进入 `LoadExceptionBuffer`；cycle 8888 `req_valid=1` 且 `req_fullva=0x4`；cycle 8895 MemBlock 输入 redirect 为 `isVlsException=1, level=1(flush), robIdx=56`；cycle 8896 `LoadExceptionBuffer` 收到被改写后的 `level=0(flushAfter), robIdx=56`，因同 `robIdx` 不满足 `needFlush` 的 self-flush 条件，旧记录未被清除。cycle 8969 第二次 fault 的 `robIdx=61, vaddr=0x8` 到达后，`selectOldest` 仍选中更老的 `robIdx=56`，最终 cycle 8982 CSR 锁存 `mcause=0x5, mepc=0x80001040, mtval=0x4`。

## 判定与推理

- 为什么构成或不构成规范违背：`mcause=5` 符合 §3.1.15，`mepc=0x80001040` 符合 §3.1.14。`mtval` 是否必须写为 faulting VA 属于平台可选策略；本次 `satp=0`（未启用页式虚拟内存），因此不能仅凭 ISA 文本把 access fault 的 `mtval` 策略本身判为规范违背。然而，§3.1.16 明确规定：若平台写入非零 `mtval`，对于 load access fault 必须写入 faulting VA；本平台 NEMU 选择 informative 行为并要求 `0x8`，而 DUT 的 `0x4` 既非零也非当前 faulting VA `0x8`，是 `LoadExceptionBuffer` 旧记录残留，违反平台契约及 §3.1.16 对非零值的条件性要求。
- 是否属于实现定义、未规定、扩展或 draft 行为：属于实现定义（平台可选的 `mtval` 策略）；不是 draft 或扩展问题。按 ISA 文本总体归类为 `implementation_defined`，但按本平台契约与 RTL 行为属于真实 bug。
- RTL 直接原因：`MemBlock.scala:401-403 @ 5d39341327` 将所有 `isVlsException` redirect 的 `level` 一律改为 `RedirectLevel.flushAfter`，再经 `MemBlock.scala:1427` 的 `lsq.io.brqRedirect` 送入 LSQ；`LSQWrapper.scala:214` 将该 redirect 接到 `LoadQueue.io.redirect`，`LoadQueue.scala:263` 再接入 `LoadExceptionBuffer.io.redirect`。`LoadExceptionBuffer.scala:44-95` 用 `needFlush(io.redirect)` 过滤旧记录并由 `selectOldest` 选择最老异常地址；`RobBundles.scala:210-213` 的 `needFlush` 在 `flushAfter` 时不会 self-flush 同一 `robIdx`，因此首次 fault 的 `robIdx=56/fullva=0x4` 残留并压制第二次 fault 的 `robIdx=61/fullva=0x8`，最终 `LoadQueue.io.exceptionAddr` 输出 `0x4` 并写入 `mtval`。
- 替代解释或反例：若平台明确规定所有 access fault 的 `mtval` 恒为零，则 `mtval=0` 本身可被 ISA 接受；但本 issue 所用 NEMU 参考模型明确给出 `right=0x8`，且 DUT 实际输出的是非零旧值 `0x4` 而非零，排除了“该平台选择恒零”的解释。波形中 cycle 8899 与 8982 两次 trap 均保持 `mtval=0x4`，同时 `LoadExceptionBuffer` 始终选中 `robIdx=56/fullva=0x4`，与“旧记录残留”完全吻合。
- 上游修复佐证：XiangShan 后续提交 `195b433c321c50f4db1417050adb619e29897816`（`fix(MemBlock): split VLS exception redirect by flush level (#6548)`，提交说明明确 `Fixes #6399, #6482, #6540`）把 VLS exception redirect 拆分为 `rawRedirect` 与 `flushAfterRedirect`：`ExceptionBuffers` 和 `lsq.io.brqRedirect` 使用原始 flush level，只有 SQ recovery / StoreMisalignBuffer 使用 `flushAfter`，与上述根因完全对应。

## 覆盖范围与未确认项

- 已核对章节：Volume II §3.1.14、§3.1.15（Table 16）、§3.1.16。
- 已核对证据：原始/本次 difftest 日志、反汇编、`run/result.json`、`report/wave_analysis.json`、RTL `5d39341327` 源码及上游修复提交 `195b433c32`。
- 未核对 / 待确认：未运行完整指令集合规套件；未在独立平台策略下验证 `mtval` 配置；未覆盖虚拟内存开启（`satp!=0`）或 store→store 路径的同类异常缓冲污染，也未逐一运行附件中的全部 98 个组合程序。

## 参考

- RISC-V Privileged Architecture v20260120, §3.1.15 Machine Cause (mcause) Register, Table 16, printed page 50 / PDF page 57: https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=57
- RISC-V Privileged Architecture v20260120, §3.1.14 Machine Exception Program Counter (mepc) Register, printed page 49 / PDF page 56: https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=56
- RISC-V Privileged Architecture v20260120, §3.1.16 Machine Trap Value (mtval) Register, printed page 52 / PDF page 59: https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=59
- XiangShan issue #6482: https://github.com/OpenXiangShan/XiangShan/issues/6482
- RTL：`src/main/scala/xiangshan/mem/MemBlock.scala`、`src/main/scala/xiangshan/mem/lsqueue/LoadQueue.scala`、`src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala`、`src/main/scala/xiangshan/mem/lsqueue/LoadExceptionBuffer.scala`、`src/main/scala/xiangshan/backend/rob/RobBundles.scala` @ `5d393413277b3fab3043be145a1d48710586babf`
- 上游修复：`195b433c321c50f4db1417050adb619e29897816`
