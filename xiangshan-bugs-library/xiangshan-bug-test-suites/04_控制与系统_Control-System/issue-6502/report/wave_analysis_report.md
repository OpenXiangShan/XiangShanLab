# #6502 波形分析 · PASS

本报告使用 **wavekit 0.8.3** 读取并查询完整 VCD 波形，按 `TOP.clock` 上升沿采样，周期号为波形内绝对周期。分析对象为 `run/runs/nmie0_deleg_minimal.bin-selfcheck/emu.log` 对应的最小复现程序 `nmie0_deleg_minimal.bin`。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x800000e4`（S-mode `ecall`，编码 `00000073`）
- 时钟 / 采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/nmie0_deleg_minimal_window.vcd`（cycles `10238..10717`，time `20476..21434`）
- 完整波形：`run/wave_full/nmie0_deleg_minimal.bin-selfcheck.vcd`（2,399,491,842 bytes，SHA256 `ba4e7a246971d9268029f60e43c57e32f214dc6782f54ff71a5c73ad8d770e94`；用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 结论：完整波形与 issue 描述一致。phase1（NMIE=1）的 delegated S-mode `ecall` 正常进入 `stvec`；phase2 清除 `mnstatus.NMIE` 后，同一类 `ecall` 已在 `TrapHandleModule` 中分类为 `trapToHS=1`/`handleTrapUnderHS=1`，但 `trapEntryHSEvent.valid` 被 `NMIE` 门控为 0，随后 `criticalErrorState` 锁存并阻塞 ROB 提交，直到 12,000 周期上限。

## 方法与覆盖范围

- 程序：`nmie0_deleg_minimal.bin`（源码 `case/programs/src/nmie0_deleg_minimal.s`，反汇编 `case/programs/disasm/nmie0_deleg_minimal.disasm`）。
- 运行：`run/runs/nmie0_deleg_minimal.bin-selfcheck/emu.log`，`outcome=limit`，`instrCnt=220`，`cycleCnt=12,000`。
- 关键窗口：cycles `10238..10717`，保留 40 个选定信号，用于交付包定位；关键窗口是完整波形选定信号的派生 VCD，不是对完整波形做二进制截断。
- 完整波形：位于 workplace 的 `run/wave_full/nmie0_deleg_minimal.bin-selfcheck.vcd`，不进入 `deliver/`、`manifest.json` 或 `SHA256SUMS`。
- 深层查询：对完整波形定点读取 phase1（cycles `8476..8482`）、phase2（cycles `10408..10445`）、critical/ROB 持续状态（cycles `10420..12000`）、endpoint CSR（cycles `10415..10425`、`11998..12004`）以及全量 UART 输出（cycles `0..12000`）。
- 已读取并可复核的信号包括：`mnstatus.regOut_NMIE`、`trapHandleMod.trapToHS`、`trapHandleMod.handleTrapUnderHS`、`trapEntryHSEvent.valid`、`trapEntryHSEvent.out_scause_valid`、`trapEntryHSEvent.out_sepc_valid`、`trapEntryHSEvent.in_causeNO_ExceptionCode`、`trapEntryHSEvent.in_trapPc`、`trapEntryHSEvent_valid_isModeHS`、`criticalErrorState`、`rob.blockCommit`、`rob.io_csr_criticalErrorState`、`rob.io_commits_isCommit`、`rob.io_commits_commitValid_0`、`rob.io_commits_info_0_debug_pc`、endpoint CSR 以及 `difftest_uart_out_valid/ch`。

## 关键事件与因果证据

### 1. 目标 PC 与指令对应（W1、W4）

- cycles `10410..10417`：`rob.io_commits_info_0_debug_pc` 持续为 `0x800000e4`，与反汇编 `800000e4: 00000073 ecall` 精确对应。
- `run/runs/nmie0_deleg_minimal.bin-selfcheck/emu.log:5` 记录运行时 marker `Core  0's Commit SHA is: 2acbf327cf, dirty: 0`。

### 2. phase1 对照：NMIE=1 时 delegated S-mode ecall 正常进入 HS trap（W3）

- cycle `8478`：`mnstatus.regOut_NMIE=1`；`trapHandleMod.trapToHS=1`、`trapHandleMod.handleTrapUnderHS=1`；`trapEntryHSEvent.valid=1`、`out_scause_valid=1`、`out_sepc_valid=1`；`in_causeNO_ExceptionCode=0x9`、`in_trapPc=0x80000058`、`trapEntryHSEvent_valid_isModeHS=1`。
- cycle `8480`：endpoint CSR `scause=0x9`、`sepc=0x80000058`，证明同一条 delegated S-mode `ecall` 在 NMIE=1 时可以正常写入 S-mode trap 状态。
- cycle `8528`：`s_trap` 将 `sepc` 加 4 后成为 `0x8000005c`，后续 `sret` 返回并完成 phase1。

### 3. phase2：NMIE=0 时分类为 HS trap，但 trap entry 被 NMIE 门控为 0（W2、W5）

- cycle `10419`：`mnstatus.regOut_NMIE=0`；虽然 `trapHandleMod.trapToHS=1`、`trapHandleMod.handleTrapUnderHS=1`、`trapEntryHSEvent_valid_isModeHS=1`，且 `in_causeNO_ExceptionCode=0x9`、`in_trapPc=0x800000e4`，但 `trapEntryHSEvent.valid=0`、`out_scause_valid=0`、`out_sepc_valid=0`。
- cycle `10420`：`criticalErrorState=1`（锁存），`rob.io_csr_criticalErrorState=1`，`rob.blockCommit=1`；同时 `rob.io_commits_isCommit=0`、`rob.io_commits_commitValid_0=0`。
- cycles `10420..12000`：共 1,581 个采样周期中，`criticalErrorState` 和 `rob.blockCommit` 恒为 1，`rob.io_commits_isCommit` 与 `rob.io_commits_commitValid_0` 恒为 0，ROB 实际提交冻结。
- cycles `10424..12004`：endpoint CSR 仍为 `scause=0x9`、`sepc=0x8000005c`，即 phase1 的遗留值；phase2 未把 `sepc` 更新为 `0x800000e4`，也未进入 `stvec=0x80000170`。

### 4. UART / 自检结果对应（W6）

- cycles `8793..9263`：`difftest_uart_out_valid` 逐字节输出 `P1:OK\n`（6 个字符分别位于 cycles `8793, 8887, 8981, 9075, 9169, 9263`）。
- cycles `9463..10318`：逐字节输出 `P2:NMIE=0\n`（10 个字符分别位于 cycles `9463, 9558, 9653, 9748, 9843, 9938, 10033, 10128, 10223, 10318`）。
- cycles `0..12000`：完整 UART 字节流仅为 `P1:OK\nP2:NMIE=0\n`，没有 `RESULT: OK`。这与 `emu.log:8-9` 以及 `emu.log:29831-29832` 的 cycle limit 一致。

## RTL 源码对应关系

以下源码均来自触发版本 `2acbf327cf7fb514593acc00d4c41117ec499e08`：

- `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:804`：`trapEntryHSEvent.valid := hasTrap && entryPrivState.isModeHS && !entryDebugMode && !debugMode && mnstatus.regOut.NMIE`。该全局 `NMIE` 门控直接解释了 cycle `10419` 中 `trapToHS=1`/`handleTrapUnderHS=1` 但 `trapEntryHSEvent.valid=0`。
- `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:1519-1522`：`("csr_dbltrp_inMN", !mnstatus.regOut.NMIE && hasTrap && !entryDebugMode)` 将 `criticalErrorStateInCSR` 置位。谓词没有限定 trap 必须发生在 M-mode，解释了 cycle `10420` 的 `criticalErrorState=1`。
- `src/main/scala/xiangshan/backend/fu/NewCSR/TrapHandleModule.scala:70,86-90`：`handleTrapUnderHS = !privState.isModeM && hsHasTrap`，`trapToHS = handleTrapUnderHS && !s_EX_DT && !vs_EX_DT`。说明 delegation 分类本身正确，问题出在后续 `NMIE` 门控。
- `src/main/scala/xiangshan/backend/rob/Rob.scala:769-770`：`blockCommit` 包含 `criticalErrorState`，且 `io.commits.isCommit := state === s_idle && !blockCommit`。这解释了 `criticalErrorState` 锁存后实际提交冻结。
- `src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:429-433,605-606`：该版本 `mnstatus.NMIE` 复位为 1 且允许软件清零，测试程序通过 `csrc 0x744, 8` 进入 phase2 目标状态。

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`
- 矛盾项：无

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | `reproduced=true` 且 `is_rtl_bug=true`，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC `0x800000e4` 来源：`cli:--target-pc`、`case/issue.json` |
| C3 target_pc_in_disasm | `pass` | 反汇编 `case/programs/disasm/nmie0_deleg_minimal.disasm:73`: `800000e4: 00000073 ecall` |
| C4 target_pc_in_waveform | `pass` | cycles `10410..10417` 在 ROB debug PC 观察到 `0x800000e4` |
| C5 trap_mepc_matches_target | `pass` | cycle `10388` 观察到 `mepc=0x800000e4`；phase2 trap 在 cycle `10419` 形成 `trapPC=0x800000e4` |
| C6 reported_actual_matches_waveform | `pass` | 完整波形复现了 `NMIE=0` → HS trap 被门控 → `criticalErrorState=1` → ROB 冻结且 CSR 未更新 |
| C7 uart_matches_run_result | `pass` | 完整波形 UART 输出 `P1:OK\nP2:NMIE=0\n`，无 `RESULT: OK`，与日志/自检结果一致 |

## 未验证项

- 未在 Spike 上重跑本最小程序；Spike 参考行为来自 issue 描述，规范结论依据本地 RISC-V v20260120 手册原文。
- 未覆盖 M-mode 中 `NMIE=0` 触发 critical error 的预期路径、非委托 S/U→M 异常以及 VS-mode 路径。
- 关键窗口仅包含 40 个选定信号；完整流水线所有握手与内部 FSM 未逐一展开，因果解释聚焦于 `TrapHandleModule`、`NewCSR`、`Rob` 与 `criticalErrorState` 的直接证据。
- 完整波形 `run/wave_full/` 仅保留在 workplace，不随交付包发布；`run/wave/` 仅包含派生关键窗口、文本摘录与 `wave_manifest.json`。

## 参考

- `run/wave/wave_manifest.json`
- `report/wave_analysis.json`
- `case/programs/disasm/nmie0_deleg_minimal.disasm`
- `run/runs/nmie0_deleg_minimal.bin-selfcheck/emu.log`
- RISC-V Privileged Architecture v20260120，Volume II §3.1.6.2、§3.1.8、§8.3、§8.5
