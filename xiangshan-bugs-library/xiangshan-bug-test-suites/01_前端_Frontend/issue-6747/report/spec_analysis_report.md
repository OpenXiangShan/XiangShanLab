# #6747 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/A-n0-spike/emu.log`、`run/runs/B-n0-spike/emu.log`、`run/runs/SA-n0-spike/emu.log`、`run/runs/SB-n0-spike/emu.log`；RTL 根因位置 `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:1181-1183`、`NewCSR.scala:997-999`、`src/main/scala/xiangshan/backend/decode/PreDecode.scala:449-501`

## 规范依据

- 手册版本：The RISC-V Debug Specification, Version 1.0, Revised 2025-02-21: Ratified（官方文档站点当前正式版，2026-12-23 核对）
- 检索说明：先调用 `/xs-riscv-manual` 核验，但该 skill 覆盖 RISC-V ISA 手册（非特权/特权卷），不覆盖 Debug Specification；控制性规范直接核验官方 RISC-V 文档站发布的上述 Debug Specification 1.0 PDF（SHA256 `ce2787b25233a6109c9bc767b2bc497798148b721390f72fb9b48ff0ed986fc8`，119 页）。
- 卷/章节：Debug Specification §5.4 Native Triggers
- 页码：手册第 61–62 页 / PDF 第 66–67 页（option 1 在手册第 62 页 / PDF 第 67 页）
- 规范原文（§5.4 option 1）：

  > Harts that support triggers with action=0 should implement one of the following two solutions to solve the problem of reentrancy: 1. The hardware prevents triggers with action=0 from matching or firing while in M-mode and while MIE in mstatus is 0. If medeleg [3]=1 then it prevents triggers with action=0 from matching or firing while in S-mode and while SIE in sstatus is 0. If medeleg [3]=1 and hedeleg [3]=1 then it prevents triggers with action=0 from matching or firing while in VS-mode and while SIE in vstatus is 0. 2. mte and mpte in tcontrol is implemented. medeleg [3] is hard-wired to 0.

- 规范要求：支持 action=0（breakpoint exception）native trigger 的 hart 必须采用两种方案之一。方案 1 要求：M 态且 `mstatus.MIE=0` 时禁止 action=0 trigger 匹配/触发；当 `medeleg[3]=1` 时，S 态且 `sstatus.SIE=0` 时同样禁止匹配/触发；当 `medeleg[3]=1` 且 `hedeleg[3]=1` 时，VS 态且 `vsstatus.SIE=0` 时同样禁止。

## 行为对比

- Issue/架构期望：紧邻目标指令之前的 CSR 指令将 MIE/SIE 置 1 时，目标指令的 action=0 execute trigger 应触发 breakpoint；将 MIE/SIE 清 0 时，目标指令的 action=0 trigger 不应触发。A-n0/SA-n0 期望 breakpoint（`mcause`/`scause=3`，`mepc`/`sepc=bp_target`）；B-n0/SB-n0 期望无 breakpoint（目标指令正常提交）。
- 实际 RTL 行为：
  - A-n0（`csrs mstatus,8` 将 MIE 0→1 后到 `bp_target=0x80000030`）：RTL 未触发 breakpoint，目标指令提交，`mcause=0`；Spike 触发 breakpoint，`mepc=0x80000030`、`mcause=3`（`run/runs/A-n0-spike/emu.log`）。
  - B-n0（`csrc mstatus,8` 将 MIE 1→0 后到 `bp_target=0x80000034`）：RTL 误触发 breakpoint，`mcause=3`、`mepc=0x80000034`、`MPIE=0`；Spike 不触发（`run/runs/B-n0-spike/emu.log`）。
  - SA-n0（`csrs sstatus,2` 将 SIE 0→1 且 `medeleg[3]=1` 后到 `bp_target=0x80000084`）：RTL 未触发 delegated breakpoint，目标指令提交，`scause=0`；Spike 触发 `scause=3`、`sepc=0x80000084`（`run/runs/SA-n0-spike/emu.log`）。
  - SB-n0（`csrc sstatus,2` 将 SIE 1→0 且 `medeleg[3]=1` 后到 `bp_target=0x80000084`）：RTL 误触发 delegated breakpoint，`scause=3`、`sepc=0x80000084`、`SPIE=0`；Spike 不触发（`run/runs/SB-n0-spike/emu.log`）。
- 偏差与证据：四组主案例在目标指令处出现“该触发未触发 / 不该触发却触发”的成对反向偏差，且 trap CSR（`mcause/scause`、`mepc/sepc`、`MPIE/SPIE`）差异与目标 MIE/SIE 写入方向一一对应。控制实验 C0/HS0/LDA/STA 的触发结果与参考一致（仅保留 issue 说明的 handler-step 比较偏移），LDB 在 `MIE=0` 下加载未触发且无 difftest 差异，排除 trigger 配置或程序本身错误。

## 判定与推理

- 为什么构成规范违背：实现采用 §5.4 方案 1（未实现 `tcontrol.mte/mpte`，`medeleg` 可配置）。规范要求 action=0 trigger 在 M 态且 MIE=0、以及 `medeleg[3]=1` 时 S 态且 SIE=0 时不得匹配/触发。RTL 在目标指令取指/预译码阶段用组合信号 `triggerCanRaiseBpExp`（`NewCSR.scala:1181-1183`）判定，而只是更新 MIE/SIE 的 `csrs/csrc mstatus/sstatus` 写入不在 `NewCSR.flushPipe` 的 flush 条件中（`NewCSR.scala:997-999`），已预取的目标指令带着旧的 trigger tag 进入流水线，导致 0→1 时漏报、1→0 时误报。这与规范要求的“按 MIE/SIE 当前值阻止匹配/触发”直接冲突。
- 是否属于实现定义、未规定、扩展或 draft 行为：不属于。§5.4 为 ratified Debug Specification 1.0 的规范性条款，且本实现选择方案 1；该行为既非实现定义，也不是 draft 行为。
- 替代解释或反例：已排除参考模型/程序错误（Spike 在相同程序上行为符合规范）、dirty build 干扰（使用 clean `2acbf327cf` 动态构建）、单纯 handler 步进时序差异（主案例是 breakpoint 是否发生的架构差异，而非仅 handler 内寄存器步进偏移）。

## 覆盖范围与未确认项

- 已核对章节：Debug Specification 1.0 §5.4 Native Triggers（option 1 原文及 M/S/VS 三种特权态条件），以及 issue 引用的官方 PDF 第 67 页。
- 未核对 / 待确认：VS 态与 `hedeleg[3]=1` 组合未在本 issue 附件中单独提供程序，本次仅验证 M 态与 `medeleg[3]=1` 的 S 态方向；根因代码同样覆盖 VS 条件，但未做单独运行验证。未验证 v3 commit `96c3f568f9`。

## 参考

- 官方 PDF（issue 引用）：https://docs.riscv.org/reference/debug/_attachments/riscv-debug-specification.pdf#page=67
- Debug Specification 1.0, Revised 2025-02-21: Ratified, §5.4 Native Triggers, printed pp. 61–62, PDF pp. 66–67.
- 程序与反汇编：`case/programs/src/{A-n0,B-n0,SA-n0,SB-n0}.s`、`case/programs/disasm/{A-n0,B-n0,SA-n0,SB-n0}.disasm`
