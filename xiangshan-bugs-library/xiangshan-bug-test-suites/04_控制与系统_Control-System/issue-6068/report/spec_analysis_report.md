# #6068 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/aia-wfi-vstopi-poc-selfcheck/emu.log:8-10,27658-27659`、`report/wave_analysis.json` C4/C6/W1-W3
- 结论：当 `hvictl.VTI=1, IID=16` 使 `vstopi=0x00100002` 非零时，VS 级已有 pending interrupt；按 AIA §5.5，WFI 必须恢复执行，但基线 RTL 的 `wfiEvent` 未检查 `vstopi`，导致 WFI 停顿 1,048,591 cycles 直至 2^20 硬件超时，构成明确的规范违背。

## 规范依据

- 手册版本：The RISC-V Advanced Interrupt Architecture, Version 1.0, Revised 20250312（SHA256 `2d359579dcb84c6d00a1b284db3a7f8ec8c87764d96406a45cbaa9052f04c7c8`）
- 章节：AIA §5.5 WFI (Wait for Interrupt) instruction；§6.3.2 Hypervisor virtual interrupt control CSR (hvictl)；§6.3.4 Interrupt traps to VS-mode
- 页码：§5.5 手册第 66 页 / PDF 第 67 页；§6.3.2 手册第 72-73 页 / PDF 第 73-74 页；§6.3.4 手册第 74 页 / PDF 第 75 页

### AIA §5.5 WFI (Wait for Interrupt) instruction

- 规范原文：
  > Instead, execution must resume from a WFI whenever an interrupt is pending at any privilege level (regardless of whether the interrupt privilege level is higher or lower than the hart’s current privilege mode). An interrupt is pending at machine level if register mtopi is not zero. If S-mode is implemented, an interrupt is pending at supervisor level if stopi is not zero. And if the H extension is implemented, an interrupt is pending at VS level if vstopi (Section 6.3.3) is not zero.
- 规范要求：只要任意特权级存在 pending interrupt，WFI 就必须恢复；实现 H 扩展时，`vstopi` 非零即表示 VS 级存在 pending interrupt。

### AIA §6.3.2 hvictl

- 规范原文：
  > Register hvictl has no effect on any of mip, sip, hip, or vsip; it affects only vstopi and the trapping of some instructions.
- 规范要求：`hvictl.VTI` 只通过 `vstopi` 表达虚拟中断，不改变 `mip`、`sip`、`hip` 或 `vsip`。

### AIA §6.3.4 Interrupt traps to VS-mode

- 规范原文：
  > The Advanced Interrupt Architecture modifies the H extension such that an interrupt is pending at VS level if and only if vstopi is not zero.
- 规范要求：`vstopi` 非零与 VS 级 interrupt pending 等价。

## 行为对比

- Issue/架构期望：PoC Case B 写入 `hvictl=0x40100102`（`VTI=1, IID=16, IPRIOM=1, IPRIO=2`）并读到 `vstopi=0x00100002` 后，在 `0x80000254` 执行 WFI；按 AIA §5.5 与 §6.3.4，应在短周期内恢复执行（独立 Spike 对照为 2 cycles）。
- 实际 RTL 行为：在精确匹配提交 `ad21e8099e`、`KunminghuV2Config`、1 core、no-diff EMU 上，Case A 为 20 cycles，Case B 停顿 1,048,591 cycles 直到 2^20 WFI 硬件超时，日志第 10 行打印 `BUG: vstopi pending but WFI stalled 1048591 cycles to hardware timeout`。
- 波形证据：诊断完整波形中，cycle 10140 `hvictl.VTI=1`、`IID=0x10`；cycle 10141 `vstopi.IID=0x10`、`IPRIO=0x2`；cycle 10243 ROB commit lane 0 提交 WFI PC `0x80000254`；cycle 10243..30000 期间 `hasWFI=1`、`vstopi.IID=0x10`、`mip.rdata=0`、`mie.rdata=0`、`io_status_wfiEvent=0`，`wfi_cycles` 持续增至 19757。
- RTL 证据：`XiangShan@ad21e8099e:src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:1144` 的 `wfiEvent` 仅包含 `debugIntr || (mie.rdata & mip.rdata).orR || nmip.orR`，未观察 `vstopi.IID`；`InterruptFilter.scala:288,434-446` 在 `hvictl.VTI=1` 时生成非零 `vstopi`；`Rob.scala:412-424` 仅在 `wfiEvent`、flush 或 `wfi_timeout` 时清除 `hasWFI`，因此 2^20 timeout 成为唯一退出路径。

## 判定与推理

- 为什么构成规范违背：AIA §6.3.4 明确定义 `vstopi != 0` 等价于 VS 级 interrupt pending；§5.5 要求在任意特权级 interrupt pending 时从 WFI 恢复。本案例 `vstopi=0x00100002` 非零且持续存在，RTL 却未唤醒 WFI，只能用硬件超时退出，直接违反 §5.5 的规范性要求。
- 是否属于实现定义、未规定、扩展或 draft 行为：不属于。该行为由已发布的 AIA 1.0（Revised 20250312）明确规定；Spike 对照与 PR #6067 修复也确认应检查 `vstopi.IID != 0`。
- 替代解释或反例：无。`hvictl` 不改变 `mip/mie` 符合 §6.3.2，因此 `mip & mie == 0` 并不能解释 WFI 不应唤醒；问题在于 `wfiEvent` 漏掉了规范要求观察的 `vstopi`。

## 覆盖范围与未确认项

- 已核对章节：AIA §5.5、§6.3.2、§6.3.4。
- 已核对证据：issue 元数据与评论、PoC 源码与反汇编、正常运行日志、30,000-cycle 诊断完整波形、RTL 基线源码与 PR #6067 修复。
- 未核对 / 待确认：未运行完整 RISC-V 架构合规测试套件；诊断波形不随交付包提供，正常运行完整波形已按策略清理并保留墓碑元数据。

## 参考

- The RISC-V Advanced Interrupt Architecture, Version 1.0, Revised 20250312
- Issue：https://github.com/OpenXiangShan/XiangShan/issues/6068
- 修复 PR：https://github.com/OpenXiangShan/XiangShan/pull/6067
