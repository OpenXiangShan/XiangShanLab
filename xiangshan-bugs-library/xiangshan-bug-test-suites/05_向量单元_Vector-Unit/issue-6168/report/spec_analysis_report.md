# #6168 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/fof_debug_trigger.bin-selfcheck/emu.log:11`（`RESULT: tdata1=6800000000001041 tdata2=0000000080003081 vl_before=0000000000000004 vl_after=0000000000000001 BUG_REPRODUCED`）、`run/runs/fof_debug_trigger.bin-selfcheck/emu.log:29901`（`HIT GOOD TRAP at pc = 0x80000104`）、`src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala:294-305 @ 45eeffeb8061530134449f3c44480f19ba7d2f78`

## 规范依据

- 手册版本：The RISC-V Instruction Set Manual, Volume I: Unprivileged Architecture v20260120 Official Release（`edition_status: latest_verified`，经 `/xs-riscv-manual` 校验为最新正式版；URL `https://docs.riscv.org/reference/isa/v20260120/`；PDF `https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf`，696 页，SHA256 `06bb3c23074f72060a0ec061a80933af948cae7ceafdcd9d1fe177b05fd150bc`）
- 卷/章节：Volume I §31.7.7 Unit-stride Fault-Only-First Loads
- 页码：手册第 309 页 / PDF 第 328 页
- 规范原文：
  > When the fault-only-first instruction would trigger a debug data-watchpoint trap on an element after the first, implementations should not reduce vl but instead should trigger the debug trap as otherwise the event might be lost.
- 规范要求：fault-only-first 指令在首元素之后的元素命中 debug data-watchpoint 时，不应缩减 vl，而应触发该 debug trap，否则事件可能丢失。

补充规范依据（Debug Specification 1.0 不在 `/xs-riscv-manual` 覆盖范围内，依据官方 v1.0 PDF 直接核对，`edition_status: latest_verified`；URL `https://docs.riscv.org/reference/debug/v1.0/`；PDF `https://docs.riscv.org/reference/debug/v1.0/_attachments/riscv-debug-specification.pdf`，119 页，SHA256 `ce2787b25233a6109c9bc767b2bc497798148b721390f72fb9b48ff0ed986fc8`）：

- §5.2 Actions，手册第 60 页 / PDF 第 65 页：action=1 表示进入 Debug Mode，`dpc` 必须包含为保持程序流所需的下一条指令虚拟地址；该动作仅当 `dmode=1` 时合法。
- §5.5.2 Combined Accesses，手册第 63 页 / PDF 第 68 页：向量加载/存储等一次指令产生多次访存时，Trigger Module 应把这些访问当作各自独立发生来匹配；向量加载应按多个大小为 SEW 的加载匹配。
- §5.7.12 Match Control Type 6 (mcontrol6)，手册第 78–83 页 / PDF 第 83–88 页：`load=1` 时 trigger 在任何 load 的虚拟地址/数据上触发；`action` 指定触发时动作；`match=0 (equal)` 在任一 compare value 等于 `tdata2` 时匹配；`m=1` 在 M-mode 使能该 trigger。

## 行为对比

- Issue/架构期望：`vle8ff.v` 在首元素之后的第 1 个元素命中 `tdata2=fof_buf+1` 的 debug load watchpoint（`dmode=1, action=1, m=1, load=1, match=0`）时，`vl` 不应被缩减，且应进入 Debug Mode trap，使 watchpoint 事件不丢失。
- 实际 RTL 行为：程序经 JTAG 在 Debug Mode 中写入并回读 `tdata1=0x6800000000001041`（type=Mcontrol6、dmode=1、action=1、match=0、m=1、load=1）与 `tdata2=0x0000000080003081`；M-mode 使能 FS/VS 后执行 `vsetvli e8,m1`（`vl_before=4`）与 16 字节对齐基址的 `vle8ff.v v1,(fof_buf)`（`fof_buf=0x80003080`）。执行后 `vl_after=1`，未进入 Debug Mode，程序继续输出 `BUG_REPRODUCED` 并在 `0x80000104` 执行自检终止。
- 偏差与证据：
  - `run/runs/fof_debug_trigger.bin-selfcheck/emu.log:11` 显示 `vl_before=0000000000000004`、`vl_after=0000000000000001`，直接证明 `vl` 被缩减。
  - `run/runs/fof_debug_trigger.bin-selfcheck/emu.log:29901` 显示最终到达 `HIT GOOD TRAP at pc = 0x80000104`，整个过程中没有 Debug Mode trap 进入记录。
  - `src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala:294-305`（commit `45eeffeb8061530134449f3c44480f19ba7d2f78`）：`when(!entry.fof || vstart === 0.U)` 分支保存 `entry.vstart`、`entry.exceptionVec` 和 `entry.uop.trigger := selPort(0).trigger`；而 FOF 非首元素的 `.otherwise` 分支只执行 `entry.vl := Mux(entry.vl < vstart, entry.vl, vstart)`，既不保存 `entry.uop.trigger`，也不设置异常/调试动作。

## 判定与推理

- 为什么构成规范违背：未特权规范 §31.7.7 对 fault-only-first 非首元素命中 debug data-watchpoint 给出了明确的专门规则——不得缩减 `vl`，必须触发 debug trap，原因是“否则事件可能丢失”。本复现中 `action=1`、`dmode=1`、`load=1`、`match=0` 的 trigger 已在 Debug Mode 中成功编程并回读验证，`tdata2` 精确等于第 1 个元素有效地址，但 DUT 将 `vl` 从 4 缩减为 1，且没有进入 Debug Mode，正是规范所警告的 debug watchpoint 事件丢失；同时违反 Debug Specification §5.2 action=1 的进入 Debug Mode 动作要求。
- 是否属于实现定义、未规定、扩展或 draft 行为：不属于。§31.7.7 的 debug watchpoint 规则是公开正式版规范文本中的明确规范句；同节“即使未引发异常也允许处理少于 vl 个元素并缩减 vl”的许可针对一般元素处理，不能覆盖专门的 debug data-watchpoint 情形。Debug Specification 1.0 已 Ratified（2025-02-21 Revised），action=1 和 mcontrol6 字段语义均为正式规范。
- 替代解释或反例：
  - 触发器配置无效？排除：主程序在 M-mode 通过 `csrr tdata1/tdata2` 读回 `0x6800000000001041`/`0x0000000080003081`，且 `dmode=1`、`action=1`、`m=1`、`load=1`、`match=0` 均与规范字段定义一致。
  - 地址未对齐导致无法匹配？排除：`fof_buf=0x80003080` 16 字节对齐，`e8/m1` 元素访问为 8-bit，第 1 个元素地址正是 `0x80003081`；Debug Spec §5.5.2 要求向量加载按多个 SEW 大小独立访问匹配。
  - 普通 load 异常导致 vl 缩减？排除：`fof_buf` 是正常可访问 RAM（`.data` 16 字节零填充），日志无异常 trap 记录；且 RTL `.otherwise` 分支仅由 FOF 非首元素触发/异常合并路径进入，其行为为更新 `vl` 而丢弃 `entry.uop.trigger` 与 `entry.exceptionVec`。
  - 仅 `vl` 缩减是否属于 unspecified 优化？排除：§31.7.7 对 debug data-watchpoint 明确要求不得缩减 `vl`，且必须触发 debug trap。

## 覆盖范围与未确认项

- 已核对章节：Unprivileged ISA v20260120 §31.7.7（印刷页 308–309 / PDF 327–328）；Debug Specification 1.0 §5.2（印刷页 60 / PDF 65）、§5.5.2（印刷页 63 / PDF 68）、§5.7.12（印刷页 78–83 / PDF 83–88）。
- 未核对 / 待确认：未取得 commit `45eeffe` 之后的修复提交或上游实现讨论；波形窗口未直接读取 `MemTrigger`/`VMergeBuffer` 内部 trigger 信号，匹配证据来自 RTL 源码、程序输出与 `vl` 变化。

## 参考

- The RISC-V Instruction Set Manual, Volume I: Unprivileged Architecture v20260120 Official Release, §31.7.7, printed p.309 / PDF p.328: https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=328
- The RISC-V Instruction Set Manual, Volume I: Unprivileged Architecture v20260120 Official Release, §31.7.7, printed p.308 / PDF p.327: https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=327
- The RISC-V Debug Specification 1.0 (Revised 2025-02-21, Ratified), §5.2 Actions, printed p.60 / PDF p.65: https://docs.riscv.org/reference/debug/v1.0/_attachments/riscv-debug-specification.pdf#page=65
- The RISC-V Debug Specification 1.0 (Revised 2025-02-21, Ratified), §5.5.2 Combined Accesses, printed p.63 / PDF p.68: https://docs.riscv.org/reference/debug/v1.0/_attachments/riscv-debug-specification.pdf#page=68
- The RISC-V Debug Specification 1.0 (Revised 2025-02-21, Ratified), §5.7.12 Match Control Type 6 (mcontrol6), printed p.78 / PDF p.83: https://docs.riscv.org/reference/debug/v1.0/_attachments/riscv-debug-specification.pdf#page=83
- The RISC-V Debug Specification 1.0 (Revised 2025-02-21, Ratified), §5.7.12 mcontrol6, printed p.81 / PDF p.86: https://docs.riscv.org/reference/debug/v1.0/_attachments/riscv-debug-specification.pdf#page=86
- The RISC-V Debug Specification 1.0 (Revised 2025-02-21, Ratified), §5.7.12 mcontrol6, printed p.83 / PDF p.88: https://docs.riscv.org/reference/debug/v1.0/_attachments/riscv-debug-specification.pdf#page=88
- `case/issue.json`
- `case/programs/src/fof_debug_trigger.s`
- `case/programs/disasm/fof_debug_trigger.disasm`
- `run/runs/fof_debug_trigger.bin-selfcheck/emu.log`
- `src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala @ 45eeffeb8061530134449f3c44480f19ba7d2f78`
