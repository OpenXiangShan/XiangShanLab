# #7030 波形分析 · CONSISTENT

本分析使用 wavekit 0.8.3 解析完整 VCD，按 `TOP.clock` 上升沿采样。自动脚本完成 C1–C7 基础核对后，针对 PtwCache 双命中机制对三个 run 的完整波形做了人工深度追踪。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 判定依据：`repro_st` 与 `repro_ld` 的完整波形均捕获 PtwCache 对 VPN `0x80600` 同时命中 l0 与 sp，响应 lane0 的 `n=1` 与来自 l0 的 `ppn=0x10062/ppn_low=5` 混合为 `PPN=0x80315`；`control` 全窗口无同时 l0+sp 命中，且无断言。
- 目标 PC：`0x8000029c`（`repro_st`）；各 run 目标分别为 `repro_st:0x8000029c`、`repro_ld:0x80000264`、`control:0x80000394`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/repro_st.bin-selfcheck_window.vcd`（cycles `6070..6570`）
- 关键窗口波形：`run/wave/repro_ld.bin-selfcheck_window.vcd`（cycles `6394..6551`）
- 关键窗口波形：`run/wave/control.bin-selfcheck_window.vcd`（cycles `6559..6715`）
- 文本事件摘录：`run/wave/text/repro_st.bin-selfcheck_events.txt`、`run/wave/text/repro_ld.bin-selfcheck_events.txt`、`run/wave/text/control.bin-selfcheck_events.txt`
- 完整波形：`run/wave_full/repro_st.bin-selfcheck.vcd`（1,472,079,236 B，SHA256 `879d5e1d2ad288b43ff0873f81513f423b1a29c5cc2a480b7b21ec6be3086309`，complete=true；分析后清理，不进入 deliver）
- 完整波形：`run/wave_full/repro_ld.bin-selfcheck.vcd`（1,463,116,287 B，SHA256 `804893d57ded3ff7c47860da39d40ded31963f612bf2501b8000b8bc8373df3d`，complete=true；分析后清理，不进入 deliver）
- 完整波形：`run/wave_full/control.bin-selfcheck.vcd`（1,506,772,651 B，SHA256 `ebf4e306d1dec13f5f1c3a323cb555c6e3706a9667893c298a8b32f2ac7d683d`，complete=true；分析后清理，不进入 deliver）
- 反汇编锚点：`repro_st` `0x8000029c` = `sd t0,0(s1)`；`repro_ld` `0x80000264` = `ld a1,0(s1)`；`control` `0x80000394` = `.insn 4, 0x0005006b`

## 覆盖范围

- 程序：`repro_st.bin`、`repro_ld.bin`、`control.bin`
- 时间窗口：`repro_st` cycles `6070..6570` / time `12140..13140`；`repro_ld` cycles `6394..6551` / time `12788..13102`；`control` cycles `6559..6715` / time `13118..13430`
- 自动读取的 PC/CSR/UART 信号：见 `report/wave_analysis.json:covered.signals`（共 40 个基础信号）
- 人工深度读取的 PtwCache 信号前缀：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_ptw.ptw.cache.`，覆盖 `io_req_valid`、`io_req_bits_req_info_vpn`、`io_resp_valid`、`io_resp_bits_req_info_vpn`、`io_resp_bits_hit`、`resp_res_l0_hit`、`resp_res_sp_hit`、`l0Hit`、`spHit`、`l0_hitWay`、`resp_res_sp_n`、`resp_res_sp_ppn`、`resp_res_sp_level`，以及 `io_resp_bits_stage1_entry_{0..7}_{v,n,ppn,ppn_low,level,perm_w}`

## 缺陷机制与 Chisel 溯源

Chisel 源码按 issue 描述给出的仓库相对路径定位，不在本包内复制：

- `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:808-835`：响应 lane 的 `ppn`/`ppn_low` 与 `perm` 按 `resp_res.l0.hit` 选择，但 `n` 按 `resp_res.sp.hit` 单独选择；当两者同时命中时，同一响应 entry 混用了 l0 的 PPN/权限与 sp 的 `n`。
- `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:835`：`XSError(stageResp.valid && resp_res.l0.hit && resp_res.sp.hit, "normal page and super page both hit")`。
- `src/main/scala/xiangshan/cache/mmu/L2TLB.scala:714-715,830-832`：bitmap 关闭时把请求 lane 的 `ppn` 与 `n` 传给 L1 TLB。
- `src/main/scala/xiangshan/cache/mmu/MMUBundle.scala:227,371-373,397-399`：L1 TLB 将 `n != 0` 的 entry 视为 64 KiB NAPOT，tag 忽略 VPN[3:0] 并把 `n` 与 PPN 用于翻译。

本次波形直接观察到的响应字段与上述机制一致：l0 命中时 lane0 取得页面 0 PTE 的 `ppn=0x10062`、`ppn_low=5`、`perm_w=1`、`level=0`（组合 PPN `(0x10062<<3)|5=0x80315`），而 `n` 由 sp 命中置为 `n=1`；同周期 `resp_res_sp_n=1`、`resp_res_sp_ppn=0x80308`。这使响应 entry 带有 superpage/NAPOT 的 `n`，却保留普通页 l0 的 PPN 字段，正是 `PageTableCache.scala:808-835` 的跨来源混合。

## 人工深度时间线（PtwCache）

### repro_st.bin-selfcheck（默认 emu，断言 ABORT）

- cycle `6566`：`io_req_valid=1`，`io_req_bits_req_info_vpn=0x80600`（页面 0 访问）。
- cycle `6569`：`io_resp_valid=1`，`io_resp_bits_req_info_vpn=0x80600`，`io_resp_bits_hit=1`。
- cycle `6569`：`resp_res_l0_hit=1` 且 `resp_res_sp_hit=1`，`l0Hit=1`、`spHit=1`、`l0_hitWay=0`；`resp_res_sp_n=1`、`resp_res_sp_ppn=0x80308`、`resp_res_sp_level=0`。
- cycle `6569`：`io_resp_bits_stage1_entry_0_v=1`、`_n=1`、`_ppn=0x10062`、`_ppn_low=5`、`_perm_w=1`、`_level=0`，组合 PPN 为 `0x80315`；`n=1` 与 `ppn/ppn_low` 来源在响应中同时成立。
- 对应日志：`run/runs/repro_st.bin-selfcheck/emu.log` 在 `time= 6520` 打印 `...ptw.cache: normal page and super page both hit`，随后 `Assertion failed at .../PtwCache.sv:6405`、`ABORT pc=0x80000030`、`cycleCnt=6516`。完整波形最大 cycle 为 `6570`，尾部双命中响应与日志断言时间窗一致（VCD cycle 相对 emu cycleCnt 存在约 54 周期仿真偏移）。
- 目标指令 `0x8000029c`（`sd t0,0(s1)`）在断言 ABORT 前未提交，因此自动 C4 为 `unknown`；其反汇编锚点无矛盾，缺陷机制由 R1.C8/R1.C9 直接证明。

### repro_ld.bin-selfcheck（默认 emu，断言 ABORT）

- 目标 PC `0x80000264`（`ld a1,0(s1)`）在 ROB commit 信号 cycles `6544..6551` 可见（自动 R2.C4 pass）。
- cycle `6547`：`io_req_valid=1`，`io_req_bits_req_info_vpn=0x80600`。
- cycle `6550`：`io_resp_valid=1`，`io_resp_bits_req_info_vpn=0x80600`，`io_resp_bits_hit=1`；同时 `resp_res_l0_hit=1`、`resp_res_sp_hit=1`、`l0Hit=1`、`spHit=1`、`resp_res_sp_n=1`、`resp_res_sp_ppn=0x80308`。
- cycle `6550`：lane0 `v=1`、`n=1`、`ppn=0x10062`、`ppn_low=5`、`perm_w=1`、`level=0`，组合 PPN=`0x80315`，与 `repro_st` 相同的混合字段响应。
- 对应日志：`run/runs/repro_ld.bin-selfcheck/emu.log` 在 `time= 6501` 打印 `normal page and super page both hit`，随后 `ABORT pc=0x80000038`、`cycleCnt=6497`；完整波形最大 cycle `6551`。

### control.bin-selfcheck（无页面 8 NAPOT 加载的对照）

- 对 `cycles >= 6000` 全窗口检查，不存在任何周期同时满足 `resp_res_l0_hit=1 && resp_res_sp_hit=1`。
- cycle `6469`：仅 l0 命中（`io_resp_bits_hit=1`、`resp_res_l0_hit=1`、`resp_res_sp_hit=0`、`l0Hit=1`、`spHit=0`），lane0 `n=0`、`ppn=0x10062`、`ppn_low=5`（PPN=`0x80315`，普通页翻译）。
- cycles `6625..6628`：仅 sp 命中（`resp_res_l0_hit=0`、`resp_res_sp_hit=1`、`l0Hit=0`、`spHit=1`、`resp_res_sp_n=0`）。
- 对应日志：`run/runs/control.bin-selfcheck/emu.log` 无 `normal page and super page both hit`，到达 `HIT BAD TRAP at pc = 0x80000394`（`cycleCnt=6660`）；目标 PC 在 ROB commit cycles `6709..6715` 可见。

## 自动检查与人工检查

判定：`consistent`；置信度：`high`。自动 C1–C7 中未适用的 trap/UART 项保留 `unknown`，不当作一致性证据；新增人工检查 R1.C8/R1.C9、R2.C8/R2.C9、R3.C8 直接给出 PtwCache 双命中与对照证据。

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1–R1.C3 | `pass` | 强制分析条件、目标 PC 解析、反汇编锚点 `sd t0,0(s1)` 均通过 |
| R1.C4 | `unknown` | 目标指令在 PtwCache 断言 ABORT 前未提交；由 R1.C8/R1.C9 人工检查覆盖机制 |
| R1.C5–R1.C7 | `unknown` | 非 trap/非 UART 自检程序不适用，不作为一致性依据 |
| R1.C8 ptw_cache_l0_sp_dual_hit_and_mixed_entry | `pass` | cycle 6569 同时 l0+sp 命中，lane0 `n=1` 与 `ppn=0x10062/ppn_low=5` 混合为 PPN `0x80315` |
| R1.C9 ptw_cache_error_log_matches_dual_hit_waveform | `pass` | 日志 `normal page and super page both hit`、断言 ABORT 与波形尾部双命中一致 |
| R2.C1–R2.C4 | `pass` | 目标 PC `0x80000264` 与反汇编一致，ROB commit cycles 6544..6551 可见 |
| R2.C5–R2.C7 | `unknown` | 非 trap/非 UART 自检程序不适用，不作为一致性依据 |
| R2.C8 ptw_cache_l0_sp_dual_hit_and_mixed_entry | `pass` | cycle 6550 同时 l0+sp 命中，lane0 同为 `n=1` + PPN `0x80315` 混合响应 |
| R2.C9 load_target_commit_and_error_assertion_match_waveform | `pass` | load 目标提交与 cycle 6550 双命中、日志 `time=6501` 断言/ABORT 一致 |
| R3.C1–R3.C4 | `pass` | 对照目标 PC `0x80000394` 与反汇编一致，ROB commit cycles 6709..6715 可见 |
| R3.C5–R3.C7 | `unknown` | 非 trap/非 UART 自检程序不适用，不作为一致性依据 |
| R3.C8 control_has_no_simultaneous_l0_sp_hit | `pass` | control 全窗口无同时 l0+sp 命中，cycle 6469 仅 l0、6625..6628 仅 sp，与无断言一致 |

### 未验证项与限制

- `repro_st` 的目标 PC `0x8000029c` 因断言 ABORT 未提交，自动 PC/C4 信号未观察到；此为运行被截断的结果，不是矛盾。
- 未重建 `STOP_COND=0` 版本；issue 描述中 `repro_st` 的 page0/page3 写入地址 `0x80310000`/`0x80313000` 与 `repro_ld` 的 load 返回值未在本次默认 emu 完整波形中直接观察，仅由 RTL 响应字段与 issue 描述互证。
- 自动 C5/C6/C7 的 trap CSR/UART 比对不适用于本自检程序；一致性结论基于人工读取的 PtwCache 双命中与混合字段证据，不使用 unknown 项。

## 信号溯源与读取方式

- 读取器：wavekit `VcdReader`（wavekit 0.8.3），`load_waveform(signal, clock='TOP.clock', sample_on_posedge=True)`，按 VCD cycle 采样。
- 完整波形位于 `run/wave_full/`，分析/报告完成后通过 `scripts/purge_full_waves.py` 清理，仅保留路径、字节数、SHA256、`complete` 与 `purged`/`purged_at`/`purge_reason` 元数据，不随 deliver 交付。
- 关键窗口位于 `run/wave/`，是由完整波形派生的选定信号 VCD，不是二进制截断；文本事件摘录位于 `run/wave/text/`。
- PtwCache 波形层级 `TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_ptw.ptw.cache` 对应 `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala`；日志中模块路径写作 `inner.ptw.ptw.cache`，两者为同一实例的 VCD/日志命名差异。
- 所有引用路径均为包内相对路径或仓库相对源码路径；未使用开发者绝对路径。

## 备注

- 自动脚本与人工深度追踪结果记录在 `report/wave_analysis.json`；本报告与 `run/result.json:wave`、`run/wave/wave_manifest.json` 保持一致。
