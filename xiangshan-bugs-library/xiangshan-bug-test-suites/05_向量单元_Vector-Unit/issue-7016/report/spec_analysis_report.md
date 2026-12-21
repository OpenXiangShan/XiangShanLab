# #7016 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/u_inv15-selfcheck/emu.log:3-7`、`run/runs/ctl_u_ok-selfcheck/emu.log:3-7`、`case/attachments/logs/kunminghu-v2/u_inv15.diff.log:184`、`report/wave_analysis.json`

## 规范依据

- 手册版本：RISC-V Instruction Set Manual, Volume I: Unprivileged Architecture，`v20260120 Official Release`（`latest_verified`）
- 卷/章节：Volume I §31.7.7 Unit-stride Fault-Only-First Loads
- 页码：手册第 308 页 / PDF 第 327 页
- 规范原文：
  > The unit-stride fault-only-first load instructions are used to vectorize loops with data-dependent exit conditions ("while" loops). These instructions execute as a regular load except that they will only take a trap caused by a synchronous exception on element 0. If element 0 raises an exception, vl is not modified, and the trap is taken. If an element > 0 raises an exception, the corresponding trap is not taken, and the vector length vl is reduced to the index of the element that would have raised an exception.
- 规范要求：unit-stride fault-only-first load 仅在 element 0 发生同步异常时产生 trap；当 element 0 发生异常并进入 trap 时，`vl` 必须保持不变。只有 element > 0 发生异常且不 trap 时，才允许把 `vl` 裁剪到该异常 element 的索引。

## 行为对比

- Issue/架构期望：在 PC `0x800000fe` 执行 `vle8ff.v v8,(a1)`，初始 `vl=16`，element 0 因用户页且 `mstatus.SUM=0` 触发 load page fault；应以 `mcause=13`、`mtval=0x40000ff1`、`vstart=0` 进入 trap，并且 trap handler 与 `mret` 后读到的 `vl` 仍为 `16`（`0x10`）。
- 实际 RTL 行为：在精确匹配 commit `e520652de55eb6823bc0d419207f32391cb3d89b`、`DefaultConfig`、1 core 的 RTL EMU 上，`u_inv15.bin` 输出 `C=000000000000000d`、`T=0000000040000ff1`、`V=0000000000000000`、`H=000000000000000f`、`S=000000000000000f`，随后 `HIT GOOD TRAP at pc = 0x80000174`（instrCnt=794，cycleCnt=13,234）。同一配置的对照 `ctl_u_ok.bin` 输出 `H=0000000000000010`、`S=0000000000000010`（instrCnt=792，cycleCnt=13,277）。
- 偏差与证据：原始附件 NEMU difftest 日志在 `case/attachments/logs/kunminghu-v2/u_inv15.diff.log:184` 报告 `vl different at pc = 0x2b60132e6430, right = 0x0000000000000010, wrong = 0x000000000000000f`。RTL 中 `VMergeBuffer.scala:90-93` 在 enqueue 时保存 `originVl=16`；`VMergeBuffer.scala:291-307` 在后到达 element 异常（`vstart!=0`）时执行 `entry.vl := min(entry.vl, vstart)` 将 `vl` 裁剪为 15；随后 element 0 异常（`vstart==0`）的分支只记录异常字段，未恢复 `entry.vl := originVl`。裁剪后的 `vl` 经 `VMergeBuffer.scala:127` 和 `VfofBuffer.scala:124-134` 写回架构状态，导致 `vl` 最终为 15。

## 判定与推理

- 为什么构成规范违背：规范明确要求 element 0 异常并 trap 时 `vl` 不被修改；实际 RTL 把架构 `vl` 从 16 改成了 15，且错误值在 trap handler 和 `mret` 后持续可见。这是对 normative requirement 的直接违反，不是实现定义行为。
- 是否属于实现定义、未规定、扩展或 draft 行为：不属于。该行为位于已批准的 RVV 1.0 unit-stride fault-only-first load 语义范围内，由 `v20260120 Official Release` 的 Volume I §31.7.7 明确规定。
- 替代解释或反例：同一配置下 `ctl_u_ok.bin`（第二页为有效 supervisor PTE，不发生后到达 element 异常）输出 `H=S=0x10`，排除了测试程序、PMP/页表配置或执行环境本身导致 `vl` 错误的解释。上游修复提交 `5c94a1cc1074dfcde70c24bc5af746c9e7623d8b`（PR #7020，Fixes #7016）在 element-0 异常分支补充 `when(entry.fof) { entry.vl := entry.originVl }`，与上述根因一致。

## 覆盖范围与未确认项

- 已核对章节：Volume I §31.7.7 Unit-stride Fault-Only-First Loads（`v20260120 Official Release`，印刷页 308 / PDF 页 327）。
- 未核对 / 待确认：未运行完整 RISC-V 合规测试套件；未在修复后的 RTL 上重建 EMU 回归；包内关键窗口波形不包含 `vl` CSR 信号，`vl` 数值依赖程序自检输出与原始附件 NEMU difftest 日志；其余 7 个附件变体未在当前会话全部重跑。

## 参考

- <https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=327>
- `run/runs/u_inv15-selfcheck/emu.log`
- `run/runs/ctl_u_ok-selfcheck/emu.log`
- `case/attachments/logs/kunminghu-v2/u_inv15.diff.log`
- `case/programs/disasm/u_inv15.disasm`
- `report/wave_analysis.json`
- <https://github.com/OpenXiangShan/XiangShan/issues/7016>
- <https://github.com/OpenXiangShan/XiangShan/pull/7020>
