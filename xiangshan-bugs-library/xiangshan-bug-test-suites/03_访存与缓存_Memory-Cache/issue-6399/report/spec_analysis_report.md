# #6399 RISC-V 规范分析

## 结论摘要

- 规范判定：`implementation_defined`
- 置信度：`high`
- 对应运行证据：`run/runs/t_min.elf-nemu/emu.log`、`case/original_logs/t_min.log`、`case/programs/disasm/t_min.disasm`、`report/wave_analysis.json`、RTL `src/main/scala/xiangshan/mem/MemBlock.scala:401-403,1422 @ e12436c7c`

本 issue 的 `mcause` 与 `mepc` 均符合 RISC-V 特权架构要求；`mtval` 在 store access fault 时写零还是写 faulting VA 由平台规定。依据 v20260120 手册，仅凭 ISA 文本不能把 `mtval=0` 单独判为规范违背，故总体判定为 `implementation_defined`。但本平台使用的 NEMU 参考模型明确要求 `mtval=0x917af882bf507110`，且 DUT 返回零的直接原因是 `StoreExceptionBuffer` 旧记录未被 VLS exception redirect 清除，上游修复提交 `195b433c32` 明确标注 `Fixes #6399`，因此仍属于平台约定下的真实 RTL 缺陷。

## 规范依据

- 手册版本：RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release
- 卷/章节：Volume II §3.1.15 Machine Cause (mcause) Register，Table 16
- 页码：手册第 50 页 / PDF 第 57 页
- 规范原文：
  > 0 7 Store/AMO access fault
- 规范要求：`mcause` 低 63 位 Exception Code 为 7 且 Interrupt=0 时，表示 Store/AMO access fault。

- 卷/章节：Volume II §3.1.14 Machine Exception Program Counter (mepc) Register
- 页码：手册第 49 页 / PDF 第 56 页
- 规范原文：
  > When a trap is taken into M-mode, mepc is written with the virtual address of the instruction that was interrupted or that encountered the exception.
- 规范要求：异常进入 M-mode 时，`mepc` 写入被中断或遇到异常的指令虚拟地址。

- 卷/章节：Volume II §3.1.16 Machine Trap Value (mtval) Register
- 页码：手册第 52 页 / PDF 第 59 页
- 规范原文：
  > When a trap is taken into M-mode, mtval is either set to zero or written with exception-specific information to assist software in handling the trap. ... The hardware platform will specify which exceptions must set mtval informatively, which may unconditionally set it to zero, and which may exhibit either behavior, depending on the underlying event that caused the exception. ... If mtval is written with a nonzero value when a breakpoint, address-misaligned, access-fault, page-fault, or hardware-error exception occurs on an instruction fetch, load, or store, then mtval will contain the faulting virtual address.
- 规范要求：平台可规定哪些异常必须向 `mtval` 写入信息、哪些可恒为零；一旦平台对访问异常写入非零 `mtval`，其值必须为 faulting virtual address。

## 行为对比

- Issue/架构期望：在 `0x8000102c` 的 `vsse32.v v11,(t4),s1` 触发 Store/AMO access fault 并 `mret` 返回后，后续独立标量 store `0x8000105c: sb sp,-1918(t6)`（`t6=0x917af882bf50788e`，有效地址 `0x917af882bf50788e - 0x77e = 0x917af882bf507110`）同样触发 `mcause=7`，且本平台 NEMU 期望 `mtval=0x917af882bf507110`。
- 实际 RTL 行为：原始日志与本次运行日志均记录 `[19] exception pc 0x8000102c cause 7`、`[31] exception pc 0x8000105c cause 7`；第二次 trap 的参考状态为 `mcause=7, mepc=0x8000105c, mtval=0x917af882bf507110`，DUT 行为为 `mcause=7, mepc=0x8000105c, mtval=0x0`，difftest 报 `mtval different at pc = 0x0010000008, right = 0x917af882bf507110, wrong = 0x0000000000000000`，随后 Core 0 ABORT，`instrCnt=299, cycleCnt=8791`。
- 偏差与证据：
  - 原始日志 `case/original_logs/t_min.log` L52/L64/L90/L188；本次运行 `run/runs/t_min.elf-nemu/emu.log` L53/L65/L91/L189，失败签名逐项一致。
  - 反汇编 `case/programs/disasm/t_min.disasm` L1104/L1116 确认触发指令编码与有效地址计算。
  - 波形人工复核（`report/wave_analysis.json` W5/W6）：cycle 8759 `isVlsException=1, level=1(flush), robIdx=144`，cycle 8760 MemBlock 将 redirect 改为 `level=0(flushAfter)`，`StoreExceptionBuffer` 的旧记录 `robIdx=144, fullva=0x0` 保持到 cycle 8844；cycle 8830-8831 新标量 fault 记录 `robIdx=155, fullva=0x917af882bf507110` 到达，但 cycle 8838 redirect 的 `needFlush` 不满足旧记录 `isAfter` 条件，`selectOldest` 未选中新记录；cycle 8841 CSR 锁存 `mtval=0x0`。

## 判定与推理

- 为什么构成或不构成规范违背：`mcause=7` 符合 §3.1.15，`mepc=0x8000105c` 符合 §3.1.14。`mtval=0` 在 §3.1.16 下属于平台可实现行为之一（本次 `satp=0`，未启用虚拟内存），因此不能仅凭 ISA 判为规范违背。但本平台通过 NEMU 参考模型选择了“access fault 写 faulting VA”，DUT 输出零并非平台策略，而是内部异常地址记录残留，违反本平台既定契约。
- 是否属于实现定义、未规定、扩展或 draft 行为：属于实现定义（平台选择）行为；不是 draft 或扩展问题。按规范原文总体判定 `implementation_defined`。
- RTL 直接原因：`MemBlock.scala:401-403 @ e12436c7c` 将所有 `isVlsException` redirect 的 `level` 改为 `RedirectLevel.flushAfter`，再经 `MemBlock.scala:1422` 的 `lsq.io.brqRedirect` 送入 `StoreQueue`；`StoreQueue.scala:73-144` 中 `needFlush` 只清除比 redirect 更新的记录，因此同 `robIdx=144` 的旧异常记录（`fullva=0`）未被清除。后续标量 store fault 产生 `robIdx=155, fullva=0x917af882bf507110`，`selectOldest` 选择更老的 `robIdx=144`；`LSQWrapper.scala:251-257` 将该地址复用到 `exceptionAddr`，最终写入 `mtval=0`。
- 替代解释或反例：若平台明确规定所有异常 `mtval` 恒为零，则 `mtval=0` 本身可被 ISA 接受；但本 issue 所用 NEMU 参考模型明确给出 `right=0x917af882bf507110`，且 `mtval` 在第一次 VLS fault（有效地址 0）时为 0，符合残留在缓冲区的旧记录特征，排除了“该平台选择恒零”的解释。
- 上游修复佐证：XiangShan 后续提交 `195b433c321c50f4db1417050adb619e29897816`（`fix(MemBlock): split VLS exception redirect by flush level (#6548)`，提交说明明确 `Fixes #6399, #6482, #6540`）把 VLS exception redirect 拆分为 `rawRedirect` 与 `flushAfterRedirect`：`ExceptionBuffers` 和 `lsq.io.brqRedirect` 使用原始 flush level，只有 SQ recovery / StoreMisalignBuffer 使用 `flushAfter`，与上述根因完全对应。

## 覆盖范围与未确认项

- 已核对章节：Volume II §3.1.14、§3.1.15（Table 16）、§3.1.16。
- 已核对证据：原始/本次 difftest 日志、反汇编、`run/result.json`、`report/wave_analysis.json`、RTL `e12436c7c` 源码及上游修复提交 `195b433c32`。
- 未核对 / 待确认：未运行完整指令集合规套件；未在独立平台策略下验证 `mtval` 配置；未覆盖虚拟内存开启（`satp!=0`）时的 `stval` 同类污染路径。

## 参考

- RISC-V Privileged Architecture v20260120, §3.1.15 Machine Cause (mcause) Register, Table 16, printed page 50 / PDF page 57: https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=57
- RISC-V Privileged Architecture v20260120, §3.1.14 Machine Exception Program Counter (mepc) Register, printed page 49 / PDF page 56: https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=56
- RISC-V Privileged Architecture v20260120, §3.1.16 Machine Trap Value (mtval) Register, printed page 52 / PDF page 59: https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=59
- XiangShan issue #6399: https://github.com/OpenXiangShan/XiangShan/issues/6399
- RTL：`src/main/scala/xiangshan/mem/MemBlock.scala`、`src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala`、`src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala` @ `e12436c7cba86b195deec24981976d78bc263661`
- 上游修复：`195b433c321c50f4db1417050adb619e29897816`
