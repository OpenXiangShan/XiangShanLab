# #6497 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/lcofip-lost-poc-riscv64-xs.bin-nemu/emu.log`、`case/original_logs/emu_diff_nemu.log`、`case/programs/disasm/lcofip-lost-poc-riscv64-xs.disasm`、`report/wave_analysis.json`、RTL `src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:294-305 @ 2e148b41d52307bb90d0e7812462dacd90bc8b33`

本 issue 违反 Sscofpmf 扩展对 count-overflow 中断请求的要求。`mhpmcounter11` 在 `mhpmevent11.OF=0` 时溢出并产生了 count-overflow 中断请求，但同拍 `csrc mip,a2` 的 CSR RMW 在下一拍用旧写回值把短暂置位的 `mip.LCOFIP` 清回 0；随后 `OF=1` 按规范禁止该计数器再产生请求，于是请求永久丢失。规范中的 “eventually, but not necessarily immediately” 只允许实现延迟，不允已经生成的请求永久消失。因此总体判定为 `violation`（置信度 `high`）。

## 规范依据

- 手册版本：RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release
- URL：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf`

### §14.1 Count Overflow Control

- 卷/章节：Volume II §14.1 Count Overflow Control
- 页码：手册第 148 页 / PDF 第 155 页
- 规范原文：
  > The OF bit is set when the corresponding hpmcounter overflows, and remains set until written by software. Since hpmcounter values are unsigned values, overflow is defined as unsigned overflow of the implemented counter bits.
- 规范要求：`hpmcounter` 发生无符号溢出时 `mhpmeventn.OF` 置 1，并保持到软件显式写该位。

### §14.2 Supervisor Count Overflow (scountovf) Register

- 卷/章节：Volume II §14.2 Supervisor Count Overflow (scountovf) Register
- 页码：手册第 149 页 / PDF 第 156 页
- 规范原文：
  > If an hpmcounter overflows while the associated OF bit is zero, then a "count overflow interrupt request" is generated. If the OF bit is one, then no interrupt request is generated. ... This count-overflow-interrupt-request signal is treated as a standard local interrupt that corresponds to bit 13 in the mip/mie/sip/sie registers. ... Generation of a count-overflow-interrupt request by an hpmcounter sets the associated OF bit. When an OF bit is set, it eventually, but not necessarily immediately, sets the LCOFIP bit in the mip/sip registers.
- 规范要求：当 `OF=0` 的计数器溢出时必须产生 count-overflow 中断请求；`OF=1` 时不再产生请求；该请求对应 `mip/mie/sip/sie` 的 bit 13；请求置位 `OF` 后，`OF` 被置位最终会设置 `mip/sip` 的 `LCOFIP`。

- 页码：手册第 149 页 / PDF 第 156 页（同一节 NOTE/正文）
- 规范原文：
  > If the OF bit is one, then no interrupt request is generated. ... Once a counter has overflowed, it and the OF bit must be reinitialized before another overflow interrupt can be generated.
- 规范要求：`OF=1` 期间同一计数器不会再次产生溢出中断请求；计数器与 `OF` 必须由软件重新初始化后才能再次产生请求。

### §3.1 Machine-Level CSRs

- 卷/章节：Volume II §3.1 Machine-Level CSRs
- 页码：手册第 45 页 / PDF 第 52 页
- 规范原文：
  > If the Sscofpmf extension is implemented, bits mip.LCOFIP and mie.LCOFIE are the interrupt-pending and interrupt-enable bits for local-counter-overflow interrupts. LCOFIP is read-write in mip and reflects the occurrence of a local counter-overflow overflow interrupt request resulting from any of the mhpmeventn.OF bits being set.
- 规范要求：`mip.LCOFIP` 是 local-counter-overflow 中断的 pending 位，应反映由任一 `mhpmeventn.OF` 置位所产生的 count-overflow 中断请求。

### §12.1 Supervisor CSRs

- 卷/章节：Volume II §12.1 Supervisor CSRs
- 页码：手册第 118 页 / PDF 第 125 页
- 规范原文：
  > If the Sscofpmf extension is implemented, bits sip.LCOFIP and sie.LCOFIE are the interrupt-pending and interrupt-enable bits for local-counter-overflow interrupts. LCOFIP is read-write in sip and reflects the occurrence of a local counter-overflow overflow interrupt request resulting from any of the mhpmeventn.OF bits being set.
- 规范要求：`sip.LCOFIP` 是 supervisor 视角下同一 local-counter-overflow 中断的 pending 位，同样应反映该请求。

## 行为对比

- Issue/架构期望：`csrw mip,zero`、`csrw mhpmevent11,a0`（`OF=0`）、`csrw mhpmcounter11,a1`（初始化负值使能计数回绕）后，执行 `csrc mip,a2` 突发。当 `mhpmcounter11` 恰在 `csrc mip,a2` 的 CSR RMW 窗口溢出（`OF=0`）时，硬件必须产生 count-overflow 请求，并最终将 `mip.LCOFIP` 置 1。NEMU 参考模型在该失败点期望 `mip=0x2000`（bit 13=1）。
- 实际 RTL 行为：本次运行与 issue 原始日志一致，在 `PC 0x008000013e` 触发 difftest 差异 `mip different at pc = 0x008000013e, right = 0x0000000000002000, wrong = 0x0000000000000000`，随后 `ABORT at pc = 0x800002a8`，`instrCnt=12657`、`cycleCnt=43547`。
- 偏差与证据：
  - `case/programs/disasm/lcofip-lost-poc-riscv64-xs.disasm:89-92` 确认目标序列为 `csrw mip,zero` / `csrw mhpmevent11,a0` / `csrw mhpmcounter11,a1` / `csrc mip,a2`。
  - 波形关键窗口（`report/wave_analysis.json` W5/W6/W7、`run/wave/text/lcofip-lost-poc-riscv64-xs_events.txt`）显示：cycle 43593 `mhpmcounters_8.counterAdd=0x10000000000000005`、`toMhpmeventOF=1`、`Mhpmevent11.regOut_OF=0`、`mip.lcofiReq=1`，同拍 `csrc mip,a2` 正在 CSR 单元执行；cycle 43594 `Mhpmevent11.regOut_OF=1` 且 `mip.regOut_LCOFIP=1`，同拍 RMW 的 T1 写回 `mip.w_wen=1`、`mip.w_wdata=0x0`；cycle 43595 stale 写回将 `mip.regOut_LCOFIP` 与 `endpoint.csr.io_bits_mip` 清回 0。此后 `Mhpmevent11.regOut_OF=1` 保持，`mip.lcofiReq=0`，`mip.LCOFIP=0` 直到窗口末尾 cycle 43599。
  - 自检日志 `case/original_logs/emu_nodiff_selfcheck_trimmed.log:12-19` 记录 `csrrc x0,mip,SSIP` 与 `csrrc x0,sip,SSIP` 各 `LOST=48`，并在延迟后仍为 `mip.LCOFIP=0 scountovf[11]=1 mhpmevent11.OF=1 -> PERMANENTLY LOST`。

## 判定与推理

- 为什么构成规范违背：
  - F1（§14.1）判定 `compliant`：`mhpmevent11.OF` 在溢出后置 1 并保持到窗口末尾，sticky OF 本身正确。
  - F2（§14.2）判定 `violation`：溢出发生在 `OF=0`，硬件确实产生了 `lcofiReq=1`，但该请求被同拍 CSR RMW 的旧值写回清除；随后 `OF=1` 按规范禁止再次产生请求，最终软件永远看不到 `LCOFIP=1`。规范允许 “eventually” 的延迟，但这里不是延迟，而是请求永久丢失。
  - F3（§3.1）判定 `violation`：`mhpmevent11.OF=1` 时 `mip.LCOFIP` 未保持 1，`endpoint.csr.io_bits_mip=0x0` 与 NEMU 期望 `0x2000` 不符。
  - F4（§12.1）判定 `violation`：`sip.LCOFIP` 是 `mip.LCOFIP` 的同一 pending 状态别名，该共享状态被清 0，故 supervisor 视角同样丢失请求。
  - F5（§14.2）判定 `compliant`：`OF=1` 时后续 `lcofiReq` 为 0，符合“OF=1 不再产生请求”的规定；这也说明丢失的请求无法自动重发，必须软件重新初始化计数器。
- 是否属于实现定义、未规定、扩展或 draft 行为：不属于。Sscofpmf 是已 ratified 的特权扩展；`OF` 与 `LCOFIP` 的置位/保持语义在 v20260120 手册中有明确规范文本。手册未规定从请求产生到 `LCOFIP` 置位的精确周期数，允许“eventually”，但不允许永久为 0。
- 替代解释或反例：
  - 程序自己写 0 清除 `LCOFIP`：不成立。目标指令 `csrc mip,a2` 中 `a2=2`（仅操作 bit 1 `SSIP`），按 RMW 语义不写 bit 13；且波形显示 cycle 43594 `LCOFIP` 先由硬件置 1，cycle 43595 才被 T0 采样的旧 `wdata=0x0` 写回清除。
  - 计时器被 inhibit 或软件写计数器导致不溢出：不成立。波形显示 `toMhpmeventOF=1`、`counterAdd` bit 64 进位且 `OF` 实际置 1。
  - 请求只是延迟尚未到达：不成立。从 cycle 43595 到窗口末尾 43599，以及自检日志 `after delay` 读回，`OF=1` 而 `LCOFIP=0`，且 `OF=1` 阻止后续请求，形成永久丢失。

## 覆盖范围与未确认项

- 已核对章节：Volume II §3.1（mip.LCOFIP）、§12.1（sip.LCOFIP）、§14.1（OF sticky）、§14.2（count overflow request 与 LCOFIP、OF disable 规则）。
- 未核对 / 待确认：
  - 未运行完整 RISC-V 架构合规套件；本次仅核对与 #6497 直接相关的章节。
  - 失败 difftest 与关键窗口对应 `csrc mip,a2` 路径；PoC 的 `csrc sip`/`vsip` 路径未在本关键窗口单独逐拍追踪，但 RTL 共享同一 LCOFIP pending 状态和 `fromSip/fromVSip` 优先级逻辑，结论一致。
  - NEMU 期望值 `0x2000` 来自包内 `ready-nemu.so` 的 difftest 日志，未在独立平台/独立参考模型下复验。
  - 未核对 Sscofpmf 与 AIA 等其他扩展的交互细节。

## 参考

- RISC-V Privileged Architecture v20260120 PDF：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=155`、`#page=156`、`#page=52`、`#page=125`
- Issue：`https://github.com/OpenXiangShan/XiangShan/issues/6497`
- RTL（commit `2e148b41d52307bb90d0e7812462dacd90bc8b33`）：`src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala`、`src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala`、`src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala`
- 上游修复：`280b54bda8fbe9a0c544ecdec9a576371b6c1150`（`fix(CSR): prevent LCOFIP loss during CSR RMW (#6522)`）
