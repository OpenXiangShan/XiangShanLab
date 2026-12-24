# #7108 波形分析 · CONSISTENT

本分析使用 wavekit 0.8.3 解析完整 VCD，按 `TOP.clock` 上升沿采样。自动脚本完成 C1–C7 基础核对后，针对 LoadUnit 的 corrupt 转发 + same-cycle nuke 双写回机制，对三个 run 的完整波形做了人工深度追踪。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 判定依据：`min-fwd-err` 完整波形在 cycle 6693 捕获目标 load（`inner_LoadUnit_2`，pc `0x80000254`，robIdx 101）同时出现 `s2_fwd_frm_d_chan=1`、`s2_d_corrupt=1`、`s2_nuke=1`，`s2_real_exceptionVec_19=1` 而 `s2_exception=0`；cycle 6694 同一周期同时输出 `io_ldout_valid=1`（exceptionVec_19=1）与 `io_fast_rep_out_valid=1`；cycle 6696 重放 uop 携带 `exceptionVec_19=1` 使 `s2_exception=1`；cycle 6697 再次 `io_ldout_valid=1` 写回同一 robIdx 101；ROB 表项 101 的 7 位 `uopNum` 由 1→0→127 回绕且永不提交，deqPtr 停在 101，最后 commitValid 脉冲在 cycle 6870。两个对照分别去掉 corrupt 或 nuke，均不出现双写回与回绕，并正常完成。
- 目标 PC：`0x80000254`（`min-fwd-err`）；各 run 目标分别为 `min-fwd-err-selfcheck:0x80000254`、`min-control-noerr-selfcheck:0x80000228`、`min-control-nonuke-selfcheck:0x80000258`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/min-fwd-err-selfcheck_window.vcd`（cycles `5468..7178`）
- 关键窗口波形：`run/wave/min-control-noerr-selfcheck_window.vcd`（cycles `5348..7285`）
- 关键窗口波形：`run/wave/min-control-nonuke-selfcheck_window.vcd`（cycles `5468..7302`）
- 文本事件摘录：`run/wave/text/min-fwd-err-selfcheck_events.txt`、`run/wave/text/min-control-noerr-selfcheck_events.txt`、`run/wave/text/min-control-nonuke-selfcheck_events.txt`
- 完整波形：`run/wave_full/min-fwd-err-selfcheck.vcd`（1,916,546,283 B，SHA256 `37db9eab4228f553e121a5001b96ce35885bb3fde9b3c70fec8125b957efda41`，complete=true；分析后清理，不进入 deliver）
- 完整波形：`run/wave_full/min-control-noerr-selfcheck.vcd`（1,510,918,346 B，SHA256 `c9a0d622d5dae061dc94ea9bee3b31ff96c7db3f40a5cad068f8cd5e96eb0ea3`，complete=true；分析后清理，不进入 deliver）
- 完整波形：`run/wave_full/min-control-nonuke-selfcheck.vcd`（1,566,760,551 B，SHA256 `b78f2531b98546176bff3dc4871da72ef7ec5c73f89c4483350d8ebea5baf44a`，complete=true；分析后清理，不进入 deliver）
- 反汇编锚点：`min-fwd-err` `0x80000254` = `0003b603 ld a2,0(t2)`；`min-control-noerr` `0x80000228` = `ld a2,0(t2)`；`min-control-nonuke` `0x80000258` = `ld a2,0(t2)`

## 覆盖范围

- 程序：`min-fwd-err.bin`、`min-control-noerr.bin`、`min-control-nonuke.bin`
- 时间窗口：`min-fwd-err` cycles `5468..7178` / time `10936..14356`；`min-control-noerr` cycles `5348..7285` / time `10696..14570`；`min-control-nonuke` cycles `5468..7302` / time `10936..14604`
- 自动读取的基础 PC/CSR/UART 信号：见 `report/wave_analysis.json:covered.signals`（共 40 个基础信号）
- 人工深度读取的 LoadUnit 信号路径前缀：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_LoadUnit_2.`（memBlock 内共 `inner_LoadUnit_0/1/2` 三个实例，目标 load 落在 `_2`），覆盖 `s2_valid`、`s2_ready`、`s2_dcache_miss`、`s2_fwd_frm_d_chan`、`s2_d_corrupt`、`s2_d_denied`、`s2_fwd_frm_d_chan_or_mshr`、`s2_nuke`、`s2_exception`、`s2_exception_vec_19`、`s2_real_exception`、`s2_real_exceptionVec_19`、`s2_in_r_uop_exceptionVec_19`、`s2_in_r_uop_pc`、`s2_in_r_uop_robIdx_value`、`s2_in_r_uop_lqIdx_value`、`s2_in_r_vaddr`、`s2_in_r_paddr`、`s3_valid_last_REG`、`s3_out_valid`、`s3_safe_writeback`、`s3_fast_rep`、`s3_fast_rep_REG`、`s3_writeback_exception`、`s3_exception`、`io_ldout_valid`、`io_ldout_bits_uop_robIdx_value`、`io_ldout_bits_uop_exceptionVec_19`、`io_ldout_bits_uop_lqIdx_value`、`io_ldout_bits_data`、`io_ldout_bits_debug_paddr`、`io_fast_rep_out_valid`、`io_fast_rep_out_bits_uop_robIdx_value`、`io_lsq_ldin_valid`
- 人工深度读取的 ROB 信号路径前缀：`TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.`，覆盖 `robEntries_101_*`（`valid`/`uopNum`/`needFlush`/`stdWritebacked`/`debug_pc`）、同类表项 91/102、`deqPtrVec_0_value`、`io_commits_commitValid_0..7`、`io_commits_info_0_debug_pc`、`io_headNotReady`、`io_exception_valid`、`io_exception_bits_exceptionVec_19`、`io_exception_bits_instr`、`io_redirect_valid`、`io_redirect_bits_robIdx_value`

## 缺陷机制与 Chisel 溯源

Chisel 源码按 issue 描述给出的仓库相对路径定位，不在本包内复制（RTL commit `3624cdcaa6e8db6f969120fb983d800a2d9005d7`）：

- `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1262-1263`：`s2_exception` 由 `s2_exception_vec` 计算，不包含仅由转发错误产生的 `hardwareError`。
- `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1373-1375`：`s2_real_exceptionVec(hardwareError)` 在 `s2_fwd_frm_d_chan && s2_d_corrupt && !s2_d_denied || s2_fwd_data_valid && s2_fwd_frm_mshr && s2_mshr_corrupt && !s2_mshr_denied` 时置位。
- `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1284-1290`：转发有效（`s2_fwd_frm_d_chan_or_mshr || s2_full_fwd || !s2_in.nc`）时掩掉 miss/nack 异常。
- `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1334-1357`：`s2_troublem = !s2_exception && ...`；`s2_nuke_fast_rep` 与 `s2_fast_rep` 包含 `s2_troublem`；同一 s2 周期的 nuke 选中 fast replay。
- `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1387`：`s2_safe_writeback = s2_real_exception || s2_safe_wakeup || s2_vp_match_fail`，因 `s2_real_exception` 为真而允许写回。
- `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1658`：`s3_out.valid := s3_valid && s3_safe_writeback && !toMisalignBufferValid`，s3 产生第一次写回。
- `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1731-1733`：`s3_late_writeback_error` 只检查 `s3_hw_err || tl_error_delayed`，miss 路径延迟 DCache 错误为 0；`s3_fast_rep := RegNext(s2_fast_rep) && !s3_late_writeback_error`。
- `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1851`：`io.fast_rep_out.valid := s3_valid && s3_fast_rep`，同一 s3 周期发出 fast replay。
- `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1444`：`s2_out.uop.exceptionVec := s2_real_exceptionVec`，第一次写回/重放携带 `exceptionVec(19)`；重放后第二次 s2 时 `s2_exception=1`，不再重放但再次写回。
- `src/main/scala/xiangshan/cache/dcache/loadpipe/LoadPipe.scala:320`：`s1_tl_error = Mux(s1_need_replacement, 0, s1_hit_error)`，miss/替换路径不设置延迟错误，使 `s3_late_writeback_error` 不阻断 fast replay。
- `src/main/scala/xiangshan/backend/rob/Rob.scala:1053-1056`：ROB 在 flush 分支对每次写回无下界检查地递减 `uopNum`。
- `src/main/scala/xiangshan/backend/rob/RobBundles.scala:99`：`def isWritebacked: Bool = !uopNum.orR && stdWritebacked`；`uopNum` 7 位回绕到 127 后永不满足。

本次波形直接观察到的链路与上述 Chisel 机制逐项一致：cycle 6693 `s2_real_exceptionVec_19=1` 但 `s2_exception=0`；cycle 6694 同时 `io_ldout_valid` 与 `io_fast_rep_out_valid`；cycle 6696 重放携带 `s2_in_r_uop_exceptionVec_19=1`；cycle 6697 第二次 `io_ldout_valid`；ROB 表项 101 `uopNum` 1→0→127 且不提交。两个控制程序分别只满足 nuke 或 corrupt 一个条件，均无此现象。

## 人工深度时间线（LoadUnit / ROB）

### min-fwd-err.bin-selfcheck（corrupt 转发 + same-cycle nuke，挂起）

- cycle `6682`：`inner_LoadUnit_2` 目标 load（pc `0x80000254`，robIdx 101，lqIdx 23，vaddr/paddr `0x80500100`）冷 miss：`s2_valid=1`、`s2_ready=1`、`s2_dcache_miss=1`，`fwd=0, corrupt=0, nuke=0, s2_exception=0, s2_real_exception=0, s2_real_exceptionVec_19=0`；下一周期 `io_ldout_valid=0`、`io_lsq_ldin_valid=1`。
- cycle `6693`：refill 转发与同一地址较旧 store 的 nuke 同周期到达：`s2_valid=1`、`s2_ready=1`、`s2_fwd_frm_d_chan=1`、`s2_d_corrupt=1`、`s2_d_denied=0`、`s2_fwd_frm_d_chan_or_mshr=1`、`s2_nuke=1`、`s2_dcache_miss=0`、`s2_mq_nack=0`、`s2_full_fwd=0`；关键为 `s2_exception=0`、`s2_exception_vec_19=0`，但 `s2_real_exception=1`、`s2_real_exceptionVec_19=1`。
- cycle `6694`：`s3_valid_last_REG=1`、`s3_out_valid=1`、`s3_safe_writeback=1`、`s3_fast_rep=1`、`s3_fast_rep_REG=1`、`s3_writeback_exception=1`、`s3_exception=1`；同时 `io_ldout_valid=1`（robIdx `101`，`exceptionVec_19=1`，lqIdx `23`，data `0x5a5a5a5a12345678`，paddr `0x80500100`）与 `io_fast_rep_out_valid=1`（robIdx `101`，lqIdx `23`），`io_lsq_ldin_valid=0`。第一次写回与 fast replay 同周期发出。
- cycle `6696`：重放 uop 携带 `exceptionVec(19)` 再入 s2：`s2_in_r_uop_exceptionVec_19=1`、`s2_exception=1`、`s2_exception_vec_19=1`、`s2_real_exception=1`、`s2_real_exceptionVec_19=1`，`s2_fwd_frm_d_chan=0`、`s2_nuke=0`。
- cycle `6697`：第二次写回：`s3_valid_last_REG=1`、`s3_out_valid=1`、`s3_safe_writeback=1`、`s3_fast_rep=0`、`s3_writeback_exception=1`、`s3_exception=1`；`io_ldout_valid=1`（robIdx `101`，`exceptionVec_19=1`，lqIdx `23`），`io_fast_rep_out_valid=0`，`io_lsq_ldin_valid=1`。
- ROB 表项 `101`：cycle `6674` `valid=1, uopNum=1, stdWritebacked=1, needFlush=0, debug_pc=0x80000254`；cycle `6696` `uopNum` 1→0 且 `needFlush` 0→1；cycle `6699` `uopNum`→127；到 cycle `10055` 一直保持 `valid=1, uopNum=127, needFlush=1, stdWritebacked=1, pc=0x80000254`，不满足 `isWritebacked`。
- ROB 提交：`deqPtrVec_0_value` 在 cycle `6871` 到达 101 后停住；最后一次 `io_commits_commitValid_*` 脉冲在 cycle `6870`（slot0 `debug_pc=0x80000250`，`deqPtrVec_0_value=100`）；cycle `6871..10055` 所有 `io_commits_commitValid_0..7=0`、`io_headNotReady=1`、`io_commits_info_0_debug_pc=0x80000254`，无异常重定向。注意 `io_commits_isCommit` 在波形中恒为 1，`io_commits_info_*_commit_v/walk_v` 为 head 调试字段，二者不能作为提交证据。
- 对应日志：`run/runs/min-fwd-err-selfcheck/emu.log` 打印 `S`、`R`、`A 04 0017d3`，之后无 trap 输出、无 `E` 输出；结尾 `Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x800000f0`、`instrCnt = 395, cycleCnt = 10,000`。波形 cycle 与 emu 日志 `cycleCnt` 存在小幅偏移，但事件链一致；目标指令 0x80000254 在 ROB 表项 101 永不提交。

### min-control-noerr.bin-selfcheck（NOINJ，仅 nuke 无 corrupt，正常完成）

- cycle `6558`：目标 load（pc `0x80000228`，robIdx 91）冷 miss：`fwd=0, corrupt=0, nuke=0, ex=0, rex=0, r19=0`；下一周期 `io_ldout_valid=0, io_lsq_ldin_valid=1`。
- cycle `6569`：`s2_fwd_frm_d_chan=1`、`s2_d_corrupt=0`、`s2_nuke=1`、`s2_exception=0`、`s2_real_exception=0`、`s2_real_exceptionVec_19=0`。
- cycle `6570`：只出现 `io_fast_rep_out_valid=1`，`io_ldout_valid=0`、`io_lsq_ldin_valid=0`；无异常写回。
- cycle `6572`：重放 robIdx 91；约 cycle `6747` 单次正常写回 `io_ldout_valid=1`、`exceptionVec_19=0`、`io_lsq_ldin_valid=1`。
- ROB 表项 `91`：cycle `6550` `valid=1, uopNum=1, pc=0x80000228`；cycle `6749` `uopNum` 1→0（仅一次递减）、`io_commits_commitValid_0=1` 提交 pc `0x80000228`；cycle `6750` `valid=0`；无 127 回绕，无 `needFlush` 滞留。
- 对应日志：`S`、`R`、`A 04 001758`、`E 000 000`，`HIT GOOD TRAP at pc = 0x800001a8`，`instrCnt = 494, cycleCnt = 7,456`。

### min-control-nonuke.bin-selfcheck（NONUKE，有 corrupt 无 nuke，正常 cause 19 后完成）

- cycle `6680`：目标 load（pc `0x80000258`，robIdx 102）冷 miss：`fwd=0, corrupt=0, nuke=0, ex=0, rex=0, r19=0`；下一周期 `io_ldout_valid=0, io_lsq_ldin_valid=1`。
- cycle `6691`：`s2_fwd_frm_d_chan=1`、`s2_d_corrupt=1`、`s2_nuke=0`、`s2_exception=0`、`s2_real_exception=1`、`s2_real_exceptionVec_19=1`。
- cycle `6692`：仅一次 `io_ldout_valid=1`（robIdx `102`，`exceptionVec_19=1`）、`io_lsq_ldin_valid=1`，`io_fast_rep_out_valid=0`；无 fast replay、无双写回。
- ROB 表项 `102`：cycle `6672` `valid=1, uopNum=1, pc=0x80000258`；cycle `6694` `uopNum` 1→0、`needFlush=1`；后续无第二次递减或 127 回绕。
- cycle `6870`：ROB 异常重定向 `io_exception_valid=1`、`io_exception_bits_exceptionVec_19=1`、`io_exception_bits_instr=0x3b603`（`ld a2,0(t2)`）、`io_redirect_valid=1`、`io_redirect_bits_robIdx_value=102`；cycle `6872` 表项 102 `valid=0`。cycle `6874` CSR `mcause=0x13`（19）、`mepc=0x80000258`、`mtval=0x80500100`。
- 对应日志：`S`、`R`、`A 04 0017d3`、`tE 001 000`，`HIT GOOD TRAP at pc = 0x800001d8`，`instrCnt = 518, cycleCnt = 7,727`。

## 自动检查与人工检查

判定：`consistent`；置信度：`high`。自动 C1–C7 中不适用的 trap/UART 项保留 `unknown`（R3.C5 trap CSR 自动 pass），不当作一致性证据；新增人工检查 R1.C8–R1.C10、R2.C8–R2.C9、R3.C8–R3.C9 直接给出 LoadUnit 双输出、重放二次写回、ROB 回绕/不提交及两个对照的证据。

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1–R1.C4 | `pass` | 强制分析条件、目标 PC 解析、反汇编锚点 `ld a2,0(t2)`、目标 PC 在波形 PC 信号中均通过 |
| R1.C5–R1.C7 | `unknown` | 非 trap/非 UART 自检序列不适用；目标未提交与核心挂起由 R1.C8–R1.C10 人工检查覆盖 |
| R1.C8 loadunit_corrupt_forward_nuke_dual_issue | `pass` | cycle 6693 corrupt 转发+nuke 时 `s2_real_exceptionVec_19=1` 而 `s2_exception=0`；cycle 6694 `io_ldout_valid` 与 `io_fast_rep_out_valid` 同周期有效 |
| R1.C9 loadunit_replay_carries_exception_and_second_writeback | `pass` | cycle 6696 重放携带 `s2_in_r_uop_exceptionVec_19=1` 且 `s2_exception=1`；cycle 6697 第二次 `io_ldout_valid` 写回同一 robIdx 101 |
| R1.C10 rob_uopnum_wrap_and_never_commit | `pass` | ROB 101 `uopNum` 1→0→127、`needFlush=1`、`valid=1` 持续；deqPtr 停 101，最后 commitValid 脉冲 6870，之后无提交、headNotReady=1，日志达到周期上限 |
| R2.C1–R2.C4 | `pass` | 目标 PC `0x80000228` 与反汇编一致，在波形中可见 |
| R2.C5–R2.C7 | `unknown` | 非 trap/非 UART 自检序列不适用；对照行为由 R2.C8–R2.C9 人工检查覆盖 |
| R2.C8 noerr_nuke_only_fast_replay_without_exception | `pass` | cycle 6569 corrupt=0、nuke=1、`s2_real_exception=0`；cycle 6570 仅 fast replay，无 ldout |
| R2.C9 noerr_single_normal_writeback_and_commit | `pass` | 约 cycle 6747 单次正常写回 exceptionVec_19=0；ROB 91 单次 1→0 并在 6749 commitValid 提交，无回绕并完成 |
| R3.C1–R3.C5 | `pass` | 目标 PC `0x80000258` 与反汇编一致，波形可见，且 cycle 6874 自动观察到 `mcause=0x13, mepc=0x80000258` |
| R3.C6–R3.C7 | `unknown` | UART 信号未纳入自动读取；由 R3.C8–R3.C9 与日志覆盖 |
| R3.C8 nonuke_corrupt_forward_without_nuke_single_exception_writeback | `pass` | cycle 6691 corrupt=1、nuke=0、`s2_real_exceptionVec_19=1`；cycle 6692 仅单次异常 ldout，无 fast replay |
| R3.C9 nonuke_no_wrap_exception_redirect_and_completion | `pass` | ROB 102 `uopNum` 单次 1→0 无回绕；cycle 6870 cause 19 重定向 robIdx 102，6872 冲刷，trap handler 提交并正常完成 |

### 未验证项与限制

- 自动 C5/C6/C7 的 trap CSR/UART 比对在非 trap/非 UART 自检序列上不适用；一致性结论基于人工读取的 LoadUnit/ROB 完整波形证据，不使用 unknown 项。
- 原始附件三个全尺寸程序未在本包运行（700000/188097/211437 周期，完整 VCD 成本过高）；issue 原始波形表与日志作为输入证据保留，最小程序保留 attempt 4 的地址与相对时序并在匹配 EMU 上验证同一机制。
- 波形中 `io_commits_isCommit` 恒为 1、`io_commits_info_*_commit_v/walk_v` 为调试字段，报告仅使用 `io_commits_commitValid_0..7` 与 `deqPtrVec_0_value` 判定提交/停滞。
- 关键窗口为选定信号的派生 VCD，不声称是完整波形的二进制截断；完整波形已按策略清理并保留 path/bytes/sha256/complete/purged 元数据。

## 信号溯源与读取方式

- 读取器：wavekit `VcdReader`（wavekit 0.8.3），`load_waveform(signal, clock='TOP.clock', sample_on_posedge=True)`，按 VCD cycle 采样。
- 完整波形位于 `run/wave_full/`，分析/报告完成后通过 `scripts/purge_full_waves.py` 清理，仅保留路径、字节数、SHA256、`complete` 与 `purged`/`purged_at`/`purge_reason` 元数据，不随 deliver 交付。
- 关键窗口位于 `run/wave/`，是由完整波形派生的选定信号 VCD，不是二进制截断；文本事件摘录位于 `run/wave/text/`。
- LoadUnit 波形层级 `TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_LoadUnit_2` 对应 `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala`；memBlock 内存在 `inner_LoadUnit_0/1/2` 三个实例，目标 load 落在 `_2`，扫描覆盖全部三个实例以避免遗漏。ROB 层级 `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob` 对应 `src/main/scala/xiangshan/backend/rob/Rob.scala`。
- 所有引用路径均为包内相对路径或仓库相对源码路径；未使用开发者绝对路径。

## 备注

- 自动脚本与人工深度追踪结果记录在 `report/wave_analysis.json`；本报告与 `run/result.json:wave`、`run/wave/wave_manifest.json` 保持一致。
