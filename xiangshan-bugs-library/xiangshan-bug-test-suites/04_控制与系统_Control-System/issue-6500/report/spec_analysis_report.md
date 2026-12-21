# #6500 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/wfi-ld-min-selfcheck/emu.log`（L5、L8、L29830、L29831）、`case/original_logs/emu_nodiff_trimmed.log`（L4、L27、L47、L53）、`case/programs/disasm/wfi-ld-min.disasm`（L27-L29）、`report/wave_analysis.json`、RTL `src/main/scala/xiangshan/backend/rob/Rob.scala:404-423,572-576,1137-1151` 与 `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:1141-1142` @ `2e148b41d52307bb90d0e7812462dacd90bc8b33`

本 issue 属于明确的 RISC-V 特权规范违背：当 hart 因 `wfi` 停顿并被已使能中断（本程序为 MTI）唤醒时，规范要求中断 trap 在下一条指令上接收且 `mepc = wfi_pc + 4`。实际 RTL 允许 `wfi` 后的 2 字节 `c.ld` 在 trap 前提交并读取旧 `flag=0`，随后才在 `nop` 上接收中断，得到 `mepc = 0x80000052`（`wfi` 位于 `0x8000004c`，偏移 +6 而非 +4）。本实现确实停顿 WFI，因此“将 WFI 实现为 NOP / 任意原因恢复”的允许条款不适用。

## 规范依据

- 手册版本：RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release（https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf）
- 卷/章节：Volume II §3.3.3 Wait for Interrupt（节起始于手册第 61 页 / PDF 第 68 页）
- 页码：手册第 62 页 / PDF 第 69 页
- 规范原文：
  > If an enabled interrupt is present or later becomes present while the hart is stalled, the interrupt trap will be taken on the following instruction, i.e., execution resumes in the trap handler and mepc = pc + 4.
- 规范要求：hart 因 WFI 停顿时，如果已使能中断已经 pending 或在停顿期间变为 pending，则 trap 必须在 WFI 的下一条指令上接收，`mepc` 等于 WFI 的 PC 加 4；软件从 handler 返回后才会执行 WFI 之后的指令。
- 关键边界：同页 NOTE 允许实现在未停顿时将 WFI 视为 NOP，或“for any reason”恢复执行；但本次运行中 XiangShan 明确停顿 WFI（`Rob.scala:407-423` 的 `hasWFI` 阻塞提交且 `io.cpu_halt := hasWFI && wfiSafe`），唤醒原因是已使能的 machine timer interrupt（`mcause=0x8000000000000007`），不是超时或非中断事件，因此上述 NOTE 不改变 `mepc = pc + 4` 的强制要求。

- 卷/章节：Volume II §3.1.14 Machine Exception Program Counter (mepc) Register
- 页码：手册第 49 页 / PDF 第 56 页
- 规范原文：
  > When a trap is taken into M-mode, mepc is written with the virtual address of the instruction that was interrupted or that encountered the exception.
- 规范要求：M-mode trap 进入时，`mepc` 写入被中断指令的虚拟地址；结合 §3.3.3，WFI 被中断唤醒时应为 `wfi_pc + 4 = 0x80000050`。

- 卷/章节：Volume II §3.1.15 Machine Cause (mcause) Register，Table 16
- 页码：手册第 50 页 / PDF 第 57 页
- 规范原文：
  > The Interrupt bit in the mcause register is set if the trap was caused by an interrupt. ... Table 16. Machine cause (mcause) register values after trap. ... 1 7 Machine timer interrupt
- 规范要求：Machine timer interrupt 的 `mcause` 应为 Interrupt=1、Exception Code=7；RV64 下为 `0x8000000000000007`。

## 行为对比

- Issue/架构期望：`wfi`（`0x8000004c`）停顿时 MTI 变为 pending；handler 应先于 `0x80000050` 的 `c.ld a0,0(s0)`（反汇编显示为 `ld a0,0(s0)`，编码 `6008`）执行并置 `flag=1`；trap 应记录 `mcause=0x8000000000000007`、`mepc=0x80000050`，返回后再执行 `c.ld` 并观察到 `ld_flag=1`。
- 实际 RTL 行为：RTL 先让 `0x80000050` 的 `c.ld` 提交，读取 handler 尚未写入的旧 `flag=0`；随后在 `0x80000052` 的 `nop` 上接收中断，记录 `mcause=0x8000000000000007`、`mepc=0x80000052`。程序输出 `RESULT: mcause=0x8000000000000007 mepc_wfi=6 ld_flag=0 BUG_REPRODUCED`，并在 `0x8000011c` 触发预期 bad trap（`instrCnt=800, cycleCnt=12079`）。
- 偏差与证据：
  - `run/runs/wfi-ld-min-selfcheck/emu.log` L5：`Core  0's Commit SHA is: 2e148b41d5, dirty: 0`；L8：`RESULT: mcause=0x8000000000000007 mepc_wfi=6 ld_flag=0 BUG_REPRODUCED`；L29830-L29831：`HIT BAD TRAP at pc = 0x8000011c`、`instrCnt = 800, cycleCnt = 12079`。
  - `case/programs/disasm/wfi-ld-min.disasm` L27-L29：`8000004c: 10500073 wfi`、`80000050: 6008 ld a0,0(s0)`（2 字节压缩指令）、`80000052: 0001 nop`。因此 `mepc=0x80000052` 表示 `wfi+6`，而规范要求 `wfi+4=0x80000050`。
  - `case/original_logs/emu_nodiff_trimmed.log` L27/L47：原始附件程序的 `[C]` 组在 `wfi;ld` 与 `wfi;ld x3` 上分别报告 `mepc-wfi=+6`、`+10` 与 `ld-after-wfi read flag=0 (stale)`；`sd` 为 +6，`csrr`/`fence` 为 +8。
  - 波形分析 `report/wave_analysis.json` 与 `run/wave/text/wfi-ld-min_events.txt` 记录了目标 trap PC、`mcause`/`mepc` 快照及 UART `RESULT` 行，和运行日志一致。
- RTL 结构证据：
  - `Rob.scala:421-423 @ 2e148b4`：`when(RegNext(RegNext(io.csr.wfiEvent)) || io.flushOut.valid || wfi_timeout) { hasWFI := false.B }` —— 中断唤醒只解除 WFI 停顿，不强制在 WFI 后继指令接收中断。
  - `Rob.scala:576`：`val intrEnable = intrBitSetReg && !hasWaitForward && deqPtrEntry.interrupt_safe && !deqHasFlushed` —— 只有在 ROB 头指令 `interrupt_safe` 时才接收中断。
  - `Rob.scala:1137-1151`：`allow_interrupts` 排除了 load/store、fence、CSR、vset 与 AMO，故 `deqPtrEntry.interrupt_safe` 对 `c.ld` 为 false，ROB 必须先提交该 load，trap 才顺延到后面的 `nop`。
  - `NewCSR.scala:1142`：`io.status.wfiEvent := debugIntr || (mie.rdata.asUInt & mip.rdata.asUInt).orR || nmip.asUInt.orR` —— 已使能中断 pending 时产生 WFI 唤醒事件，但该事件与后继指令的 trap 语义未耦合。

## 判定与推理

- 为什么构成规范违背：§3.3.3 明确要求在 WFI 停顿期间到来的已使能中断必须在下一条指令上接收，且 `mepc = pc + 4`；§3.1.14 要求 `mepc` 指向被中断指令。本运行中 WFI 确实停顿并被 MTI 唤醒（`mcause=0x8000000000000007`），但 RTL 将下一条 `c.ld` 先提交，导致 `mepc=0x80000052`（`wfi+6`）且 `c.ld` 读到旧值 `0`。因此构成明确的规范违背。
- 是否属于实现定义、未规定、扩展或 draft 行为：不属于。规范句子是 normative 文本，v20260120 为正式版本。唯一可能的替代解释是“实现将 WFI 当作 NOP/未停顿”，但 XiangShan `hasWFI` 明确阻塞 WFI 提交并在 `wfiEvent` 时解除；且本程序无超时、无 debug 或 flush 事件，唤醒源就是已使能的 MTI。因此 NOP 允许条款不适用。
- 中断原因编码：`mcause=0x8000000000000007` 符合 §3.1.15 Table 16（Interrupt=1, code=7 Machine timer interrupt），说明中断本身已被正确识别；缺陷集中在 trap take-point/`mepc` 与后继指令的提前执行，而非中断控制器或 `mcause` 编码。
- 替代解释或反例：若问题来自定时器时序不稳定，则不同 delay 应产生不同 off-by-one 结果；原始程序 delay 4..64 以及本次 delay 4 均稳定给出 `wfi;ld` 偏移 +6，而控制组 `wfi;nop` 稳定为 +4，且 `mcause` 始终正确，排除时序误差与程序错误。若 WFI 未 stall，则 `wfi;nop` 与 `wfi;ld` 的 trap 点不应呈现“仅非 interrupt-safe 指令后移”的规律；该规律与 RTL `interrupt_safe` 门控完全吻合。
- 后续指令覆盖：issue 描述还将 load/store/CSR/fence/vset/AMO 列为同类 non-interrupt-safe 指令；原始附件日志对 ld/sd/csrr/fence 与三段 ld 给出 +6/+8/+10 的实测结果。本次构造的最小程序覆盖其中 `c.ld` 的代表路径，RTL `allow_interrupts` 代码同时排除 vset/AMO，但本次未单独运行 vset/AMO 用例。

## 覆盖范围与未确认项

- 已核对章节：Volume II §3.3.3 Wait for Interrupt（printed 61-62 / PDF 68-69）、§3.1.14 mepc（printed 48-49 / PDF 55-56）、§3.1.15 mcause（printed 49-50 / PDF 56-57）。
- 已核对证据：`run/runs/wfi-ld-min-selfcheck/emu.log`、`run/wave/text/wfi-ld-min_events.txt`、`report/wave_analysis.json`、`case/programs/disasm/wfi-ld-min.disasm`、`case/original_logs/emu_nodiff_trimmed.log`、RTL `Rob.scala` 与 `NewCSR.scala` @ `2e148b4`。
- 未核对 / 待确认：未运行完整 RISC-V 架构合规套件；未逐一运行原始附件的 `sd`/`csrr`/`fence`/`vset`/`AMO` 变体与全部 delay 4..64；未验证 S-mode 委派中断、虚拟化或 debug 模式下的 WFI 交互；未执行独立环境的二次复跑（`validation/reproduce.json` 为 `not_run`）。
- 原始附件日志 `case/original_logs/emu_nodiff_trimmed.log` 的 marker 为 `2acbf327cf`，与 issue Environment 和本次匹配的 `2e148b4` 不同；本规范判定的实际运行依据是匹配 `2e148b4` 的本次 `wfi-ld-min-selfcheck` 日志与波形，原始日志仅作为 issue 附带证据。

## 参考

- RISC-V Privileged Architecture v20260120, §3.3.3 Wait for Interrupt, printed page 61-62 / PDF page 68-69: https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=68 、 https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=69
- RISC-V Privileged Architecture v20260120, §3.1.14 Machine Exception Program Counter (mepc) Register, printed page 48-49 / PDF page 55-56: https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=56
- RISC-V Privileged Architecture v20260120, §3.1.15 Machine Cause (mcause) Register, Table 16, printed page 49-50 / PDF page 56-57: https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=57
- XiangShan issue #6500: https://github.com/OpenXiangShan/XiangShan/issues/6500
- RTL：`src/main/scala/xiangshan/backend/rob/Rob.scala`（404-423、572-576、1137-1151）、`src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala`（1141-1142）@ `2e148b41d52307bb90d0e7812462dacd90bc8b33`
