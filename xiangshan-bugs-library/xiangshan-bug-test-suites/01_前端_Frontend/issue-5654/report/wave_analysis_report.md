# #5654 波形分析 · PASS（consistent）

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样；自动脚本结果已按 `07-wavekit-instruction-trace` 用完整波形深层探针人工复核。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x40001000`（trap 时由 Sv39 低 39 位符号扩展得到的 `mepc`）
- 非规范取指 VA：`0x10040001000`（低 39 位 alias 即 `0x40001000`）
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/repro-selfcheck_window.vcd`（cycles `8751..9201`，64 个选定信号的派生窗口）
- 完整波形：`run/wave_full/repro-selfcheck-2.vcd`（bytes `1907535434`，sha256 `224b5c49e62d10a4e692a7589da0d34bd4c4d3c03c7650425e17624292c1a1cd`，complete `true`；分析/报告完成后已清理，仅保留路径、字节数、SHA256、complete 与清理元数据，不进入 deliver；`purged=true`、`purged_at=2026-12-23T18:31:23+08:00`、`purge_reason=analysis_and_report_complete`）

## 覆盖范围

- 程序：`repro.bin`（`origin=constructed/...`，见 `case/programs/programs.json`）
- 时间窗口：cycles `8751..9201`，time `17502..18402`
- 已读取信号：75 个 = 交付窗口选定的 64 个默认信号 + 清理前在完整波形上读取的 11 个深层探针信号（FTQ/前端/ROB instr 与 commit_v），深层探针不包含在派生窗口 VCD 中
- 运行：`repro-selfcheck`，`run/runs/repro-selfcheck/emu.log`，`HIT GOOD TRAP`，`Core-0 instrCnt = 1,071, cycleCnt = 13,096`

## 关键事件

### W1 后端检测到非规范取指页故障，但 FTQ 未传到取指（cycle 8751–8903）

- cycle 8751：`frontend.io_backend_toFtq_redirect_valid=1`；ROB 提交 `pc=0x4000020c`，`instr=0x28067`（`jr t0`），`commit_v=1`。
- cycle 8752：`ftq.backendException=0x1 (ExceptionType.Pf)`，保持 1 至 cycle 8903，cycle 8904 清 0；同时 `ftq.ifuPtr_ptrs_0_value=0x9`（重定向后的新 FTQ 表项）。
- cycle 8753：`ftq.io_toICache_fetchReq_valid=1`，但 `io_toICache_fetchReq_bits_isBackendException=0`（全程恒 0）；`io_toICache_prefetchReq_bits_backendException_value=0` 亦恒 0。
- RTL 对照（commit `ab5c6ce`）：`Ftq.scala:88` 的 `ifuWbPtr=RegInit(FtqPtrVec())` 从未在重定向时更新；`Ftq.scala:129` 的 `backendExceptionPtr` 初始为 0 且仅在 `backendRedirect.valid` 时写 `ifuWbPtr(0)`；`Ftq.scala:259` 用 `backendExceptionPtr === ifuPtr(0)` 生成 `isBackendException`，与 `ifuPtr=0x9` 不匹配；`Ftq.scala:302-310` 只更新 `bpuPtr/ifuPtr/pfPtr`，漏更新 `ifuWbPtr`。因此后端 IPF 标记丢失。

### W2 非规范 VA 0x10040001000 进入流水线并作为 ecall 提交（cycle 8883–8888）

- cycle 8883：`frontend.io_backend_cfVec_0_bits_pc=0x10040001000`
- cycle 8884：`rename.io_out_0_bits_debug_pc=0x10040001000`
- cycle 8885：`dispatch.io_fromRename_0_bits_debug_pc=0x10040001000`
- cycle 8888：`rob.io_commits_info_0_debug_pc=0x10040001000`，`debug_instr=0x73`（`ecall`），`commit_v=1`
- 说明：流水线保留完整 50 位非规范 VA；其低 39 位 alias 为 `0x40001000`，经 Sv39 映射到 PA `0x80001000` 的见证页并执行 `ecall`。自动脚本默认 PC 信号只按字面 `0x40001000` 搜索未命中，深层探针确认该 alias 关系。

### W3 trap CSR 更新与规范预期不符（cycle 8901）

- cycle 8901：`mcause=0x9`（S-mode ecall，规范预期应为 `0x12` Instruction page fault）、`mepc=0x40001000`、`mtval=0x0`、`privilegeMode=0x3 (M-mode)`、`mstatus=0x40a00000800`、`mtvec=0x80000214`、`satp=0x8000000000080004`。
- 对照：cycle 8544 程序写 `mepc=0x40000200`；cycle 8555 `mret` 后 `privilegeMode=0x1 (S-mode)`；trap 后回到 M 态。
- `mtval` 全程保持 0（规范允许实现写 0 或写故障 VA，不作为违例结论）。
- `mepc=0x40001000` 由 RTL `CSREvent.scala:102` 的 `genTrapVA` 对 Sv39 `addr.take(39)` 再 `SignExt` 得到：`0x10040001000` 的低 39 位为 `0x40001000` 且 bit38=0。

### W4 波形 UART 输出与运行日志一致（cycle 13150）

- cycle 13150：`TOP.SimTop.difftest_uart_out` 输出 `RESULT: BUG_REPRODUCED mcause=0000000000000009 mepc=0000000040001000 mtval=0000000000000000`，与 `run/runs/repro-selfcheck/emu.log` 第 7 行完全一致。

## bug 一致性检查

- 判定：`consistent`
- 置信度：`high`
- 矛盾项：无

| 检查 | 状态 | 说明 | 证据 |
| --- | --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 | `run/result.json` |
| C2 target_pc_resolved | `pass` | 目标 PC `0x40001000` 来自日志/自检输出的 mepc；完整非规范取指 VA 为 `0x10040001000` | `run/runs/repro-selfcheck/emu.log:7`；cycle 8901 CSR；cycle 8883 cfVec0 |
| C3 target_pc_in_disasm | `unknown` | 反汇编为物理地址（`0x8000...`），不含虚拟取指 PC；VA `0x40001000` 映射到 PA `0x80001000` 见证页，非规范 VA 本应取指故障；不构成矛盾 | `case/programs/disasm/repro.disasm`；`case/programs/src/repro.s:146-149` |
| C4 target_pc_in_waveform | `pass` | 默认信号字面搜索未命中；深层探针观察到完整非规范 VA `0x10040001000` 在 cfVec/rename/dispatch/ROB 出现并提交 `instr=0x73`，低 39 位即 target | cycles 8883/8884/8885/8888 |
| C5 trap_mepc_matches_target | `pass` | cycle 8901 观察到 mcause=0x9, mepc=0x40001000, mtval=0, privilegeMode=3；mepc 匹配目标且 mcause=9 与预期 12 不符 | cycle 8901 CSR |
| C6 reported_actual_matches_waveform | `pass` | 日志结果行数值与 cycle 8901 CSR 完全一致，且符合 issue 机制 | `emu.log:7`；W1-W3 |
| C7 uart_matches_run_result | `pass` | UART 输出包含与日志相同的结果行 | cycle 13150 UART |

### 未验证项

- C3 仅涉及物理地址反汇编与虚拟/非规范取指边界，已按 Sv39 映射解释，无矛盾。
- `backendExceptionPtr` / `ifuWbPtr` 内部寄存器被优化不在 VCD 中；其恒 0/未更新由 RTL 源码与 `backendException=1` 时 `isBackendException` 恒 0 联合确认。
- 深层探针信号仅在清理前完整波形上读取，交付窗口只含 64 个默认信号；未对全芯片所有信号做形式化覆盖。
- 单程序单次运行验证该缺陷路径。

## 完整波形与交付窗口

- `run/wave_full/repro-selfcheck-2.vcd` 为本次分析的完整波形（bytes 1907535434，sha256 `224b5c49...`）；`run/wave_full/` 不进入 `deliver/`、`manifest.json` 或 `SHA256SUMS`。
- 分析/报告完成后已清理完整波形，保留路径、字节数、SHA256、complete、`purged=true`/`purged_at=2026-12-23T18:31:23+08:00`/`purge_reason=analysis_and_report_complete` 元数据。
- `run/wave/repro-selfcheck_window.vcd`（cycles 8751..9201，bytes 101705，sha256 `37c4975b...`）为 wavekit 从完整波形派生的选定信号窗口，不声称是二进制截断。
- `run/wave/text/repro-selfcheck_events.txt` 保存文本事件摘录，随 deliver 交付。
