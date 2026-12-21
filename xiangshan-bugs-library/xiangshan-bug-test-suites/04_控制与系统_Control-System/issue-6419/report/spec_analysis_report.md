# #6419 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/dcsr_stopcount.bin-selfcheck/emu.log:L6`、`run/wave/text/dcsr_stopcount_events.txt`、`report/wave_analysis_report.md`、RTL `NewCSR.scala:290-294`、`Unprivileged.scala:132-142,170-180`、`MachineLevel.scala:342-361 @ e12436c7cba86b195deec24981976d78bc263661`

结论：`dcsr.stopcount=1` 的规范要求是停止 Debug Mode 下所有 hart-local 计数器，包括 `instret`；而 `cycle`/`instret` 是 `mcycle`/`minstret` 的只读影子，二者不能独立增长。本次运行中 `dcsr.stopcount` 已回读为 1，但 `mcycle` 与 `minstret` 仍继续递增，只有 `cycle`/`instret` 读值被冻结并在 `dret` 后跳变，构成对 Debug Spec 1.0 `stopcount` 语义及 Privileged ISA 计数器/影子关系的违背。

## 规范依据

- 手册版本：RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release，<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf>
- 卷/章节：Volume II §3.1.10 Hardware Performance Monitor
- 页码：手册第 46 页 / PDF 第 53 页
- 规范原文：
  > The mcycle CSR counts the number of clock cycles executed by the processor core on which the hart is running. The minstret CSR counts the number of instructions the hart has retired. The mcycle and minstret registers have 64-bit precision on all RV32 and RV64 harts.
- 规范要求：`mcycle` 统计 hart 所在处理器核心执行的时钟周期，`minstret` 统计该 hart 退休的指令数；它们就是机器级计数器本体。

- 卷/章节：Volume II §3.1.11 Machine Counter-Enable (mcounteren) Register
- 页码：手册第 47 页 / PDF 第 54 页
- 规范原文：
  > The cycle, instret, and hpmcountern CSRs are read-only shadows of mcycle, minstret, and mhpmcountern, respectively.
- 规范要求：`cycle` 和 `instret` 分别是 `mcycle` 和 `minstret` 的只读影子，不是可以独立推进或独立冻结的计数器。正确的计数器冻结必须让计数器本体与影子保持一致。

- 卷/章节：Volume II §1.3 Debug Mode
- 页码：手册第 12 页 / PDF 第 19 页
- 规范原文：
  > The separate debug specification describes operation of a RISC-V hart in debug mode.
- 规范要求：Debug Mode 的具体操作由 RISC-V Debug Specification 规定；该规范中的 `dcsr.stopcount` 与 Privileged ISA 的计数器/影子定义共同适用。

- 规范来源：RISC-V Debug Specification 1.0，`dcsr` 寄存器 bit 10 `stopcount`（本地 v20260120 手册集未附 Debug Spec PDF，故不标注未核验页码）
- 规范原文（按 issue-6419 引述）：
  > Don't increment any hart-local counters while in Debug Mode … These counters include the instret CSR.
  >
  > On a single-hart core, cycle should be stopped.
- 规范要求：当 `dcsr.stopcount=1` 时，Debug Mode 内 hart-local 计数器不得递增，包括 `instret`；单 hart 场景下 `cycle` 也应停止。因此 `mcycle`/`minstret` 本体应冻结，`cycle`/`instret` 影子只是在冻结期间保持与本体一致，而不是单独冻结读值。

- 补充上下文：Volume II §12.1.4 Supervisor Timers and Performance Counters（手册第 118 页 / PDF 第 125 页）说明 supervisor 软件使用与 user-mode 相同的硬件性能监控设施，包括 `time`、`cycle` 与 `instret`，进一步确认这些计数器对应同一套 HPM 计数资源。

## 行为对比

- Issue/架构期望：在 `dcsr.stopcount=1` 的 Debug Mode 内，`mcycle`、`minstret` 不递增；由于 `cycle`/`instret` 是其只读影子，四者在整个 halt 期间保持一致；`dret` 返回后不应出现影子向前追赶已推进计数器的跳变。
- 实际 RTL 行为：程序在 Debug Mode 中设置并回读 `dcsr=0x400004C3`（bit 10 `STOPCOUNT=1`），随后执行 128 次循环。`mcycle` 从 `0x5E4F` 增至 `0x5F26`（+0xD7），`minstret` 从 `0x59D1` 增至 `0x5AE2`（+0x111）；与此同时 `cycle` 保持 `0x5E46`、`instret` 保持 `0x59D0`。`dret` 后 `post_instret=0x5B34`，落在 Debug Mode 期间已推进的 `minstret`（退出时为 `0x5B30`）附近，证实影子读值在返回后切回实时计数器并向前跳变。
- 偏差与证据：`run/runs/dcsr_stopcount.bin-selfcheck/emu.log:L6` 的 `RESULT:` 行逐项记录上述数值；波形中 cycle 24186 `dcsr.reg_STOPCOUNT=1`、24187 `debugModeStopCount=1`，24195 首次快照为 `0x5e4f/0x59d1/0x5e46/0x59d0`，24410 循环后为 `0x5f26/0x5ae2/0x5e46/0x59d0`，27167 退出 Debug Mode 时 `mcycle=0x69eb`、`minstret=0x5b30`，27168 `cycle`/`instret` 切回实时计数器并变为 `0x69ec`/`0x5b30`。这与运行日志和 `RESULT:` 行一致。

## 判定与推理

- 为什么构成规范违背：Debug Spec 1.0 明确规定 `stopcount=1` 时 Debug Mode 内不得递增任何 hart-local 计数器，并特别指出包括 `instret`；Privileged ISA 又明确规定 `cycle`/`instret` 是 `mcycle`/`minstret` 的只读影子。因此，`mcycle`/`minstret` 在 halt 期间继续增长、而只有影子被冻结，既违反 `stopcount` 对计数器本体的冻结要求，也破坏了影子与本体的一致性。`dret` 后影子的追赶跳变正是这种不一致的直接可观测后果。
- RTL 直接原因：`NewCSR.scala:290-294 @ e12436c7c` 生成 `debugModeStopCount`，但 `Unprivileged.scala:132-142,170-180` 仅将其用于 `cycle`/`instret` 的 `regOut` 读值选择，并在 `unprivCountUpdate` 时把影子寄存器锁存为 `mHPM.cycle`/`mHPM.instret`；而 `MachineLevel.scala:342-361` 中 `mcycle`、`minstret` 的递增路径没有 `debugModeStopCount` 冻结项。结果是冻结信号只到达读 mux，没有到达计数器本体。
- 是否属于实现定义、未规定、扩展或 draft 行为：`dcsr.stopcount` 属于已批准的 RISC-V Debug Specification 1.0；`mcycle`/`minstret` 与 `cycle`/`instret` 的定义属于 v20260120 Privileged Architecture 的既有规则，均不是实现定义或未规定行为。
- 替代解释或反例：不能将现象解释为“单 hart 下 `cycle` 本就不同于 `mcycle`”，因为程序使用 `DefaultConfig`/`NUM_CORES=1`，且 `cycle` 读数是 `mcycle` 的只读影子；一致快照中 `cycle=0x5E46`、`mcycle=0x5E4F` 的小偏差来自读 CSR 与影子锁存时刻不同，但 Debug Mode 期间 `mcycle` 增加 0xD7 而 `cycle` 完全不动，以及 `dret` 后 `cycle`/`instret` 追到 `0x69EC`/`0x5B30`，都无法用普通的读时序解释。也不能用 `mcountinhibit` 解释，因为实际运行中两个机器计数器都在增长，说明未被 `CY`/`IR` 抑制，问题只在 Debug Mode 的 `stopcount` 冻结链路缺失。

## 覆盖范围与未确认项

- 已核对章节：Privileged Architecture v20260120 §1.3、§3.1.10、§3.1.11、§12.1.4；Debug Spec 1.0 `dcsr` bit 10 `stopcount` 语义（按 issue-6419 引述，未标注未核验页码）。
- 已核对行为：JTAG 进入 Debug Mode、写 `dcsr.stopcount=1`、Debug Mode 内读取 `mcycle`/`minstret`/`cycle`/`instret`、`dret` 后读取 `instret`、UART `RESULT` 与 `HIT BAD TRAP` 终止。
- 未核对 / 待确认：未使用独立 Spike/NEMU 参考模型比较；未覆盖多 hart 共享 `mcycle`、`mcountinhibit` 预置位、异常/中断进入和退出 Debug Mode 的其他路径；Debug Spec 1.0 未在本地 PDF 中逐页核验。

## 参考

- RISC-V Privileged Architecture v20260120，§1.3 Debug Mode，手册第 12 页 / PDF 第 19 页：<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=19>
- RISC-V Privileged Architecture v20260120，§3.1.10 Hardware Performance Monitor，手册第 46 页 / PDF 第 53 页：<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=53>
- RISC-V Privileged Architecture v20260120，§3.1.11 Machine Counter-Enable (mcounteren) Register，手册第 47 页 / PDF 第 54 页：<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=54>
- RISC-V Privileged Architecture v20260120，§12.1.4 Supervisor Timers and Performance Counters，手册第 118 页 / PDF 第 125 页：<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=125>
- RISC-V Debug Specification：<https://github.com/riscv/riscv-debug-spec>
- 运行与波形：`run/runs/dcsr_stopcount.bin-selfcheck/emu.log`、`run/wave/text/dcsr_stopcount_events.txt`、`report/wave_analysis_report.md`
