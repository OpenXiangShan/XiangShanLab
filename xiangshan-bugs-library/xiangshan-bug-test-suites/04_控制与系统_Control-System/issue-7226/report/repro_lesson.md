# Issue #7226 复现经验

## 根因要点

- 链式 trigger 不能只看 CSR 中的 `tdata1.chain`：在本次 commit `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` 中，`src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala:80-133` 的 `memTriggerUpdate` 对 execute-only 槽写入不发射更新，`src/main/scala/xiangshan/backend/debug/MemBlock.scala:832-842` 的本地 `chain` 保持 0，最终 `src/main/scala/xiangshan/backend/debug/Trigger.scala:202-218` 把被链住的 load 槽当成独立 trigger。
- 构造复现程序时，必须显式做 CSR 回读校验，并用正向对照只改变链首 `tdata2`（同一 `ld` PC）来证明配置通路正常；负向与正向均走 `report/run_report.md` 记录的自检标记（`bug_triggered=0x80000300` 对比 `spec_passed=0x80000200`）。

## 调试/取证技巧

- 断点异常的真正目标是 `mepc=0x800000ec`（`ld` 的 PC），不是程序结束标记 PC `0x80000300`；波形分析应以 `mepc`/被触发指令 PC 为目标，否则 `bug_consistency` 容易误报不一致（见 `report/wave_analysis_report.md`）。
- 触发逻辑实际位于 `LoadUnit_2`（`...core.memBlock.inner_LoadUnit_2.loadTrigger`），`LoadUnit_0` 信号保持 0；应从完整波形层级发现实际单元，不要预设编号。
- 关键取证信号组合：slot `tdata1/tdata2` 写入、`debugMod.io_out_memTrigger_tUpdate_valid`、`MemBlock.inner_tdata_0_chain`、`LoadUnit_2.tdataVec_0_chain`、`tiggerVaddrHit_1/triggerCanFireVec_1/breakPointExp` 及 trap CSR；证据见 `report/wave_analysis.json` 与 `run/wave/wave_manifest.json`。
- 完整波形在 `run/wave_full/` 分析后按策略清理，结论和哈希保留在 `run/result.json`、`run/wave/wave_manifest.json`、`report/wave_analysis.json`；派生窗口保留在 `run/wave/`。
