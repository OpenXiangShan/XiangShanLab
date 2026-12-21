# #7186 复现经验：同槽位 `flushItself` 与 `TrapTvalMod` 状态清理

## 问题模式

- `TrapTvalMod` 记录后端 jump/xret 的全 64 位目标及 `robIdx`，供后续 `isFetchMalAddr` 异常填充 `sepc/stval`。
- `RobPtr.needFlush` 明确把 `flushItself() && isSameSlot(robIdx)` 视为需要冲刷；但 `TrapTvalMod.scala` 的 `clearFromFlush` 只使用严格 `isBeforeSlot(robIdx)`，漏掉同槽位非故障冲刷，导致旧推测目标在 Rename 回滚后仍保持 `valid=true`。
- 后续架构取指异常经 `fetchMalTval` 把该 stale 目标写入 `sepc` 与 `stval`，表现为“页错误原因正确，但 faulting address 变成更早的推测目标”。

## 最小复现设计

- 用 Case 1（干净 `jalr`）和 Case 2（较老分支冲刷推测 `jalr`）作为对照，Case 3 让 STIP 恰在 `spec_jalr` 同槽位发生（`flushItself`）。
- 通过 `medeleg[12]` 将取指页错误委托给 S-mode，用 UART 输出三个 `(scause, sepc, stval)` 元组及 `irq_sepc`；以 `c1/c2` 正确、`c3` 等于 `0xDEADBEEF00001000` 且 `irq_sepc=0x800001b4` 作为 bug 签名。
- 注意区分标签与指令：`case3_arch_jalr` 标签在 `0x800001b8`，实际架构 `jalr` 在 `0x800001c0`；波形中的 `sepc=0x800001b8` 是 handler 的 `sret` 目标。

## 判定经验

- 先检查控制案例与 `scause`：`scause=12` 在 Sv39 非规范取指下是正确的 Instruction page fault，不应因源码中的 `EX_IPF` 注释误判为 access fault。
- 再区分 WARL 自由度与微架构泄漏：`sepc/stval` 对非法地址有 WARL 转换余地，但写入值来自已冲刷的推测 `jalr`、而非实际架构 faulting address，仍是运行时 RTL 缺陷；规范置信度应据此标为 `medium`，波形一致性则可保持 `consistent`（`high`）。
- 每次运行必须保留完整波形并校验 `complete=true`、SHA256 与窗口派生关系；报告完成后清理 `run/wave_full/**`，只交付 `run/wave/` 派生窗口和清理元数据。
