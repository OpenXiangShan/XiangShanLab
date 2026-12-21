# #6501 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/minstret_write_minimal.bin-selfcheck/emu.log`、`case/original_logs/minstret-write_emu_nodiff_trimmed.log`、`case/programs/disasm/minstret_write_minimal.disasm`、`report/wave_analysis.json:W5,C6`、RTL `src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:353-361 @ 2acbf327cf`

本 issue 中 `csrw minstret, 0x1000` 后紧接 `csrr t1, minstret` 观察到 `0x1001`，直接违反 RISC-V Privileged Architecture v20260120 Volume II §3.1.10 关于显式 CSR 写必须在写指令“otherwise completed”之后生效的要求。手册规定写生效后，写指令自身的退休增量不得再叠加到新值上；规范要求下一条指令必须观察到 `0x1000`，而 RTL 输出 `0x1001`。

## 规范依据

- 手册版本：RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release
- 卷/章节：Volume II §3.1.10 Hardware Performance Monitor
- 页码：手册第 46 页 / PDF 第 53 页
- 规范原文：
  > The counter registers have an arbitrary value after the hart is reset, and can be written with a given value. Any CSR write takes effect after the writing instruction has otherwise completed.
- 规范要求：对 `minstret` 的显式 CSR 写必须在写指令自身正常完成之后才生效；写指令不能被再次作为退休计数叠加到刚写入的值之上，因此紧随其后的指令应读取到写入值 `X`，而不是 `X+1`。

## 行为对比

- Issue/架构期望：在 M-mode、`mcountinhibit.IR=0` 下执行 `li t0, 0x1000; csrw minstret, t0; csrr t1, minstret`，`t1` 应为 `0x1000`（规范与 issue 引用的 Spike 行为一致）。
- 实际 RTL 行为：在匹配 RTL 提交 `2acbf327cf7fb514593acc00d4c41117ec499e08` 的 DefaultConfig 1-core EMU 上，程序输出 `RESULT: BUG minstret=X+1`，随后在 PC `0x8000002c` 触发 `HIT BAD TRAP`；本次运行 `instrCnt=226, cycleCnt=10,715`。
- 偏差与证据：
  - 反汇编 `case/programs/disasm/minstret_write_minimal.disasm` L7-L8：`0x80000008: csrw minstret,t0`、`0x8000000c: csrr t1,minstret`。
  - 原始日志 `case/original_logs/minstret-write_emu_nodiff_trimmed.log` 记录 `csrw minstret,X ; csrr -> X+1 (spec: X+0) <-- MISMATCH`，且 `IR=1` 控制行读取 `X+0`，排除了其他来源的固定偏移。
  - 本次运行日志 `run/runs/minstret_write_minimal.bin-selfcheck/emu.log` L5 为 `Core  0's Commit SHA is: 2acbf327cf, dirty: 0`，L8 为 `RESULT: BUG minstret=X+1`。
  - 完整波形人工复核（`report/wave_analysis.json:W5,C6`）：cycle 8323 `minstret.w_wen=1, w_wdata=0x1000`；cycle 8324 `minstret.reg_ALL=0x1000`；cycle 8326 ROB 提交 `0x80000008`（写指令）；cycle 8327 `robCommit.instNum_bits=1` 到达 CSR；cycle 8328 `minstret.reg_ALL=0x1001`；cycle 8330 目标 `csrr` 读取 `minstret.rdata=0x1001`。

## 判定与推理

- 为什么构成规范违背：§3.1.10 的“Any CSR write takes effect after the writing instruction has otherwise completed”明确规定了写入相对于写指令自身退休的次序。当前 RTL 先应用写入，再将同一条 `csrw` 的退休数 `+1` 累加到寄存器，使后继 `csrr` 读到 `X+1`，与规范要求的 `X` 不符。
- RTL 直接原因：`src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:353-361 @ 2acbf327cf` 中，`when(w.wen)` 分支把 `w.wdata` 写入 `minstret`，而独立的 `elsewhen(!this.mcountinhibit.IR && robCommit.instNum.valid)` 分支在稍后周期继续将 `robCommit.instNum.bits` 加到 `reg`。`src/main/scala/xiangshan/backend/rob/Rob.scala:1248-1254` 从提交批次生成 `retiredInstr`，`CtrlBlock.scala:768` 经 `RegNext` 送到 CSR，`NewCSR.scala:613` 接到 `mcf.robCommit.instNum`，正好解释波形中 cycle 8323 写入、cycle 8327 收到 `instNum=1`、cycle 8328 变为 `0x1001` 的时序。
- 是否属于实现定义、未规定、扩展或 draft 行为：不属于。§3.1.10 是已发布 v20260120 特权规范的规范性文本；`minstret` 为 64 位标准机器模式性能计数器，显式写后立即读取的语义没有被留给实现定义。
- 替代解释或反例：若 `mcountinhibit.IR=1`，硬件退休计数被禁止，原始日志的控制实验读到 `X+0`；本次最小程序先执行 `csrw 0x320, zero` 明确设置 `mcountinhibit=0`，并在波形确认 `mcountinhibit_IR=0`，排除了计数被抑制或测试指令本身导致偏移的解释。NEMU 存在相同 `X+1` 偏差且 difftest 不比较 `minstret`，因此本次使用带明确签名的 selfcheck，而不是将 NEMU 作为正确参考。
- 上游修复佐证：提交 `b2a4d86d0661460275b2ec41592c03b493361426`（`fix(csr): prevent minstret from counting its own writing instruction (#6501)`）新增 `written` 寄存器，在显式写或 Sireg 写后抑制首个非零退休批次，并声明 `Fixes #6501`，与本报告定位完全一致。

## 覆盖范围与未确认项

- 已核对章节：Volume II §3.1.10 Hardware Performance Monitor。
- 已核对证据：原始日志、本次 selfcheck 运行日志、最小程序源码/反汇编、完整波形与人工因果链、RTL `2acbf327cf` 源码及上游修复提交 `b2a4d86d06`。
- 未核对 / 待确认：未在本次环境单独执行 Spike；未运行完整指令集合规套件；未覆盖 `mcycle`/`mhpmcounter3-31` 以及 issue 所述 read-side retirement lag。

## 参考

- RISC-V Privileged Architecture v20260120, §3.1.10 Hardware Performance Monitor, printed page 46 / PDF page 53: https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=53
- XiangShan issue #6501: https://github.com/OpenXiangShan/XiangShan/issues/6501
- RTL：`src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:353-361`、`src/main/scala/xiangshan/backend/rob/Rob.scala:1248-1254`、`src/main/scala/xiangshan/backend/CtrlBlock.scala:768`、`src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:613` @ `2acbf327cf7fb514593acc00d4c41117ec499e08`
- 上游修复：`b2a4d86d0661460275b2ec41592c03b493361426`
