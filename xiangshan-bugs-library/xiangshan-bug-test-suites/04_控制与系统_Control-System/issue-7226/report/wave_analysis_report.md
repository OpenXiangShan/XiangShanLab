# Issue #7226 波形分析报告

## 结论

- 工具：wavekit（通过 `scripts/wave_analyze.py` 调用）。两个自检 run 均使用完整波形派生关键窗口；负向和正向对照均为 `bug_consistency.verdict = consistent`，置信度 `high`。
- 一致性结论：**consistent**。C1–C6 在两个 run 均通过，C7（UART 自检 RESULT）因程序通过 good trap 结束且波形 UART 无结果文本而保持 `unknown`，不构成矛盾。
- 关键窗口在 `run/wave/`，完整波形位于 `run/wave_full/`，分析完成后由 `purge_full_waves.py` 清理并保留路径、字节数、SHA256、`complete` 与清理元数据；完整波形不进入交付包。

## 输入与目标

- 负向对照：`case/programs/bin/chain-spurious.bin`，run `chain-spurious-selfcheck`，完整波形 `run/wave_full/chain-spurious-selfcheck.vcd`。
- 正向对照：`case/programs/bin/chain-positive.bin`，run `chain-positive-selfcheck`，完整波形 `run/wave_full/chain-positive-selfcheck.vcd`。
- 分析目标 PC：`0x800000ec`（`test_load: ld t0,0(a0)` 的 PC，也是断点 trap 的 `mepc`）。`0x80000300` 是负向程序的 `bug_triggered` 标记 PC，不是 trap 的 `mepc`；`0x80000200` 是正向程序的 `spec_passed` 标记 PC。
- 派生窗口：`run/wave/chain-spurious-selfcheck_window.vcd` 与 `run/wave/chain-positive-selfcheck_window.vcd`（窗口 cycle 8300..8704 / 8300..8710）；事件文本在 `run/wave/text/`。

## 关键波形证据

两个 run 的触发配置和访存触发时序一致，差异在 slot0 `tdata2`（负向 `0x80000408`，正向 `0x800000ec`）：

1. **CSR 配置写入**：负向在 cycle 8429 写入 slot0 `tdata2=0x80000408`、cycle 8450 写入 slot0 `tdata1=0x6000000000000844`（type=6, M=1, execute=1, chain=1）；cycle 8524 写入 slot1 `tdata1=0x6000000000000041`（type=6, M=1, load=1, chain=0），`tdata2=0x80001010` 在 cycle 8505 写入。正向的相同 CSR 写入序列发生在同一周期。
2. **MemTrigger 更新仅到 slot1**：波形中 `csr.csrMod.debugMod.io_out_memTrigger_tUpdate_valid` 只在 cycle 8526 出现一次有效脉冲（slot1 更新，`addr=1`、`load=1`、`chain=0`、`tdata2=0x80001010`）；slot0 在 cycle 8450 的 execute-only 配置没有产生 `memTrigger_tUpdate_valid`。`memBlock.inner_tdata_0_chain` 在整个窗口内恒为 0，`memBlock.inner_LoadUnit_2.loadTrigger.tdataVec_io_fromCsrTrigger_tdataVec_0_chain` 也恒为 0；`memBlock.inner_tdata_1_load` 在 cycle 8529 置 1。
3. **slot1 独立命中并触发**：两个 run 都在 cycle 8570 观察到 load 访问地址 `0x80001010`（`tdataVec_io_fromLoadStore_vaddr=0x80001010`），LoadUnit_2 的 `tiggerVaddrHit_1=1`、`triggerCanFireVec_1=1`、`triggerFireVec_1=1`、`fireBreakpointExpVec_1=1`、`breakPointExp=1`。slot0 的 execute 链条件并未传给 LoadUnit，但 slot1 仍独立通过 `TriggerCheckCanFire` 并触发。
4. **架构记录**：两个 run 都在 cycle 8665 观察到 `mcause=0x3`、`mepc=0x800000ec`、`mtval=0x80001010`；负向 `mtvec=0x80000118`、正向 `mtvec=0x800000f4`。负向随后在 `rob_commit` 提交 `0x80000300`（`bug_triggered`，cycle 8698..8704）；正向提交路径对应 `spec_passed`（运行日志 `HIT GOOD TRAP at pc = 0x80000200`）。

## 一致性检查（两个 run 各 7 项）

- C1 `reproduced_and_rtl_bug`：pass（issue 判定 reproduced=true 且 is_rtl_bug=true，强制波形分析）。
- C2 `target_pc_resolved`：pass（`--target-pc=0x800000ec`，与 `case/issue.json` 的标记 PC `0x80000300` 区分记录）。
- C3 `target_pc_in_disasm`：pass（`case/programs/disasm/*.disasm` 中 `0x800000ec: ld t0,0(a0)`）。
- C4 `target_pc_in_waveform`：pass（`rob_commit` 观察到 27 个 `0x800000ec` 事件，起始 cycle 8571）。
- C5 `trap_mepc_matches_target`：pass（cycle 8665 `mcause=0x3`、`mepc=0x800000ec`）。
- C6 `reported_actual_matches_waveform`：pass（波形 CSR 与运行结果中的实际行为一致）。
- C7 `uart_matches_run_result`：unknown（无自检 RESULT 行；不影响 C1–C6 与整体 `consistent`）。

## 局限

- wavekit 自动脚本只加载有限 PC/CSR/UART 和人工追加的触发信号，不构成完整流水线形式化证明；本报告通过追加 CSR 配置、MemBlock 本地触发数据、LoadUnit_2 命中/触发与 trap CSR 信号完成因果核对。
- C7 UART 一致性未验证；程序以 `HIT GOOD TRAP` 标记结束，自检由 `run/runs/*/emu.log` 与 `run/result.json` 记录。
