# #7226 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：负向 run `run/runs/chain-spurious-selfcheck/emu.log`（`HIT GOOD TRAP at pc = 0x80000300`，`mcause=0x3`、`mepc=0x800000ec`、`mtval=0x80001010`）与正向 run `run/runs/chain-positive-selfcheck/emu.log`（`HIT GOOD TRAP at pc = 0x80000200`）；波形分析见 `report/wave_analysis.json`、`report/wave_analysis_report.md`；RTL 依据为 commit `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` 的 `src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala:80-133`、`src/main/scala/xiangshan/backend/debug/MemBlock.scala:832-842`、`src/main/scala/xiangshan/backend/debug/Trigger.scala:202-218`、`src/main/scala/xiangshan/mem/ls/load/LoadUnit.scala:1155-1173`。

## 规范依据

- 手册版本：The RISC-V Debug Specification，edition `v1.0`，edition_status `latest_verified`，URL `https://docs.riscv.org/reference/debug/v1.0/_attachments/riscv-debug-specification.pdf`。2026-12-23 核对 `https://docs.riscv.org/reference/debug/` 跳转到 `v1.0/index.html`，并从该页下载官方 PDF（119 页，PDF 标题 The RISC-V Debug Specification）。
- 最新 ISA Manual 核验：已调用 `/xs-riscv-manual` 的 `scripts/lookup.py --check-update`，校验最新正式版 RISC-V ISA Manual 为 `v20260120`（`latest_verified`）；`mcontrol6` 定义在独立的官方 Debug Specification 中，不在 ISA Manual 中，因此本条以 Debug Specification v1.0 为规范依据。
- 卷/章节：Debug Specification Volume `debug` §5.7.12 `Match Control Type 6 (mcontrol6, at 0x7a1)`；§5.2 `Actions`（Table 12）；§5.7.12 `chain` 字段。
- 页码与规范原文：
  - §5.7.12，手册第 78 页 / PDF 第 83 页：
    > A chain of triggers must only fire if every trigger in the chain was matched by the same instruction.
  - §5.7.12 `chain` 字段，手册第 82 页 / PDF 第 87 页：
    > 1 (enabled): While this trigger does not match, it prevents the trigger with the next index from matching. ... The action on that final trigger will be taken if and only if all the triggers in the chain match at the same time.
  - §5.2 `Actions` Table 12，手册第 60 页 / PDF 第 65 页：
    > 0 Raise a breakpoint exception. (Used when software wants to use the trigger module without an external debugger attached.) xepc must contain the virtual address of the next instruction that must be executed to preserve the program flow.
  - §5.7.12 `mcontrol6` load/execute 字段，手册第 84 页 / PDF 第 89 页：
    > execute: When set, the trigger fires on the virtual address or opcode of an instruction that is executed.
    > load: When set, the trigger fires on the virtual address or data of any load.
  - §5.7.12 `mcontrol6` faulting virtual address 说明，手册第 78 页 / PDF 第 83 页：
    > The faulting virtual address for an mcontrol6 trigger with action=0 is the address being accessed and which caused that trigger to fire.
  - tdata1 type=6 定义，§5.7 `Trigger Module Registers` tdata1 字段表，手册第 67 页 / PDF 第 72 页：
    > 6 (mcontrol6): The trigger is an address/data match trigger. The remaining bits in this register act as described in mcontrol6.
- 规范要求：trigger 链中 `chain=1` 的槽只有在其自身条件被当前指令匹配时，才允许下一索引的槽匹配；链尾槽的 action（本案例 slot1 的 action=0，产生 breakpoint exception）只有在同一条指令同时匹配链中每个 trigger 时才执行。执行地址匹配和 load 访问地址匹配属于不同匹配条件，必须由同一条指令同时满足，不能在 execute 槽未匹配时由 load 槽独立触发。

## 行为对比

- Issue/架构期望：程序在 M 态配置 slot0 为 execute-only 且 `chain=1`，`tdata2=PC_other=0x80000408`；slot1 为 load 且 `chain=0`，`tdata2=&cell=0x80001010`；随后在 `0x800000ec: ld t0,0(a0)` 读取 cell。由于该指令 PC 不等于 slot0 的 execute 地址，链中 slot0 未匹配，slot1 不应触发，`ld` 应正常完成并继续执行到 `spec_passed`（`0x80000200`）。
- 实际 RTL 行为：负向程序 `case/programs/bin/chain-spurious.bin` 在该 `ld` 上触发了 breakpoint exception：`mcause=0x3`、`mepc=0x800000ec`、`mtval=0x80001010`，trap handler 校验后跳到 `bug_triggered` 标记 `0x80000300` 并以 `HIT GOOD TRAP` 结束（`instrCnt=107, cycleCnt=8649`）。波形中 `csr.csrMod.debugMod.io_out_memTrigger_tUpdate_valid` 只在 cycle 8526 对 slot1 配置出现一次，slot0 的 execute-only 配置未产生 memTrigger 更新；`MemBlock.inner_tdata_0_chain` 与 `LoadUnit_2.tdataVec_io_fromCsrTrigger_tdataVec_0_chain` 恒为 0，而 cycle 8570 LoadUnit_2 的 `tiggerVaddrHit_1`、`triggerCanFireVec_1`、`triggerFireVec_1`、`fireBreakpointExpVec_1`、`breakPointExp` 均置 1。
- 正向对照：`case/programs/bin/chain-positive.bin` 仅将 slot0 `tdata2` 改为 `0x800000ec`（即该 `ld` 的 PC）；同一 `ld` 同时匹配 slot0 execute 与 slot1 load，按规范应触发，实际 handler 校验后到达 `spec_passed` 标记 `0x80000200`（`instrCnt=107, cycleCnt=8655`），证明配置和观测通路正常。
- 偏差与证据：RTL commit `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` 的 `Debug.scala:80-133` 仅在写入选择内存访问或旧选择为内存访问时驱动 `memTriggerUpdate`；直接写入 execute-only 的 slot0 不驱动该更新。`MemBlock.scala:832-842` 的本地 `tdata` 仅在 `mem_trigger.update.valid` 时更新，本地 slot0 `chain` 保持 reset 值 0；随后 `Trigger.scala:202-218` 的 `TriggerCheckCanFire` 用 `!chainVec(0)` 放行 slot1，`LoadUnit.scala:1155-1173` 产生断点异常。上述路径与 issue #7226 描述一致。

## 判定与推理

- 为什么构成规范违背：规范明确要求 chain 中每个 trigger 必须由同一指令匹配、链尾 action 仅当所有槽同时匹配时执行。实际在 slot0 execute 地址未匹配的情况下，slot1 load 槽仍独立匹配并产生 action=0 的 breakpoint exception，改变了架构控制流并导致程序观察到错误的 `mcause=3` 与 `mepc=0x800000ec`。这是运行时 RTL 逻辑缺陷，不是程序配置错误、预期行为或实现定义的时序选择（Debug Spec 允许实现选择触发 timing，但不允许链语义被破坏）。
- 替代解释：正向对照在 slot0 地址匹配时正确触发，排除了 CSR 配置未生效、trap handler 自身异常或程序回读校验错误；波形进一步显示 slot0 的 chain 配置从未进入 MemBlock/LoadUnit 本地状态，支持根因为 `memTriggerUpdate` 条件遗漏 execute-only 槽，而非测试程序或参考行为差异。
- 是否属于实现定义、未规定、扩展或 draft：`mcontrol6` 的 chain/execute/load/action=0 语义均由正式版 Debug Specification v1.0 规定；虽然规范允许各实现选择触发时机（timing），但本案例触发时 `mepc`/`mtval` 均指向同一 `ld`，不涉及 timing 不确定性，且违反“同一指令匹配链中每个 trigger”的硬性要求。

## 覆盖范围与未确认项

- 已核对章节：Debug Specification v1.0 §5.2 Actions/Table 12（手册第 59–60 页 / PDF 第 64–65 页）、§5.7.12 mcontrol6（手册第 77–84 页 / PDF 第 82–89 页，含 type=6、m/execute/load、chain、action 与 faulting address 说明）；ISA Manual 最新版 `v20260120` 校验记录。
- 未核对 / 待确认：未运行官方 Sail/Spike 等触发器参考模型；未覆盖其他链长度、timing 组合、虚拟化模式或数据匹配类型；未运行修复版 RTL 做双向对照。未确认项不影响本案例基于规范条文、负向运行和正向对照的 `violation` 判定。

## 参考

- 官方 Debug Specification 索引：https://docs.riscv.org/reference/debug/
- 官方 Debug Specification v1.0：https://docs.riscv.org/reference/debug/v1.0/
- 官方 PDF：https://docs.riscv.org/reference/debug/v1.0/_attachments/riscv-debug-specification.pdf
- 包内结构化分析：`report/spec_analysis.json`、`report/wave_analysis.json`、`report/run_report.md`
