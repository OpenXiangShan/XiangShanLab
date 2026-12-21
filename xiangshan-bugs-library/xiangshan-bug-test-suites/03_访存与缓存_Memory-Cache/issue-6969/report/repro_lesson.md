# #6969 复现经验

- 现象签名优先：`bcv-d0.bin` 的退出 PC 位于程序不同结果分支，`0x80000224`（stale hit）与 `0x80000218`（全部检查通过）可直接区分是否复现；无对应 NEMU 参考库时，程序自身的分支退出 PC 仍能提供确定性证据。
- 检查门控与状态更新是否原子：对带 SRAM 的缓存，clock gate 条件会同时影响写 enable 与外部 valid 状态时，必须核对二者是否受同一 `flush`/写使能条件约束。`BitmapCheck.scala:452` 门控 SRAM 写而 `:503-512` 仍更新 `bcv`，是本案的关键不一致。
- 清理类控制信号的作用域：BCLEAR 只清 valid 位而不清 SRAM 数据时，任何“valid 置位但数据未写”的路径都可能在下一轮替换中复活旧数据；复现时应在 BCLEAR 后显式安排与 flush 同周期的 refill。
- 波形先验证调用点再下因果结论：wavekit 关键窗口确认 `mcause=0x5`、`mepc=0x80000188` 与目标 `ld t1,0(s0)`，但未直接采样 bitmap SRAM/bcv；最终因果依据需组合 RTL 源码、程序退出 PC、附件 expected/actual 表和上游修复 PR #7004。
