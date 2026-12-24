# #7304 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样；自动窗口派生后，按 07 文档完成了 DCache MissQueue / MainPipe / ProbeQueue / ROB 的深度人工追踪，并以单遍 VCD 流式解析器对全部 4 个 run 的完整 VCD 进行逐周期复核。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x8000047c`（`sd t0,0(s8)`，store 到 `0x85014800`）
- 时钟/采样沿：`TOP.clock` / `posedge`
- EMU：`artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c2-tvcd-th8`，RTL commit `f2145ad6dd8cd2568711123c28ea5859ef1a60f6`，`KunminghuV2Config`，2 cores，VCD trace
- 关键窗口波形（随 deliver 交付，位于 `run/wave/`）：
  - `run/wave/btot-lost-store.bin-nemu_window.vcd`（cycles `8830..9313`，time `17660..18626`）
  - `run/wave/btot-lost-store.bin-selfcheck_window.vcd`（cycles `8830..9313`，time `17660..18626`）
  - `run/wave/control-noprobe.bin-nemu_window.vcd`（cycles `8830..9310`，time `17660..18620`）
  - `run/wave/control-noprobe.bin-selfcheck_window.vcd`（cycles `8830..9310`，time `17660..18620`）
- 完整波形（位于 `run/wave_full/`，仅用于分析；分析/报告完成后清理并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）：
  - `run/wave_full/btot-lost-store.bin-nemu.vcd`（4530594214 bytes，sha256 `65d68e2fe069e128b6c9d7e0b9cdf23926eb21eadd48b9572625d4bec3fcfe15`，complete=True）
  - `run/wave_full/btot-lost-store.bin-selfcheck.vcd`（4530594224 bytes，sha256 `32f14d18ede14da40bc182cd0a6aad557d2bb0ee119db9503540e2ed75b907b1`，complete=True）
  - `run/wave_full/control-noprobe.bin-nemu.vcd`（4532909349 bytes，sha256 `5917815c63d3ddb339a32c1de5385ef8f96ca62cfac8c128096003b6f630cfbf`，complete=True）
  - `run/wave_full/control-noprobe.bin-selfcheck.vcd`（4532914008 bytes，sha256 `714b674ff4bed16c87da6099df8d6fab6179cbf9c3ac0875673c7420239f707f`，complete=True）
- 核心结论：4 个 BtoT entry 在 4-way set `0x20` 中，`entries_1` 与 `entries_2` 的 `occupy_way` 均为 `0x8`，`io.btot_ways_for_set` 以按位 OR 归并后只剩 3 个置位（`0xb`），低估 in-flight BtoT 数；随后替换冲突使 `entries_1` 改占 way2（`0x4`），`btot_ways_for_set=0xf`，`entries_0` 的非 BtoT store miss 在 s2 锁存 `next_evict_way=PriorityEncoderOH(~4'hf)=0`；重试时 `way_en=0`，data/meta/tag 写端口均 no-op 却通过 `store_hit_resp` 完成，导致已提交 store 丢失；后续 load 读到旧值 `0x1111222233334444`，difftest 在 cycle 9245 报 Refill test failed，程序在 `0x80000570` 触发 XSTrap。

## 波形来源、工具与采样

- 自动分析：`scripts/wave_analyze.py` + wavekit 0.8.3 读取完整 VCD，按 `TOP.clock` 上升沿采样，派生 `run/wave/*_window.vcd` 与 `run/wave/text/*_events.txt`，并生成初始 `report/wave_analysis.json` / `report/wave_analysis_report.md` 与 `run/wave/wave_manifest.json`。
- 深度追踪：由于完整 VCD 约 4.5 GB/个，wavekit 单信号扫描会遍历全部 value change；本报告的人工复核使用单遍 VCD 流式解析器按 VCD code 提取选定信号（仅扫描至 time 18650），posedge 采样，并与 wavekit 0.8.3 对 `io_btot_ways_for_set` 的逐周期结果核对一致。
- 作用域：Core 0 = `TOP.SimTop.cpu.l_soc.core_with_l2.core`，Core 1 = `TOP.SimTop.cpu.l_soc.core_with_l2_1.core`；DCache = `...core.memBlock.inner_dcache.dcache`，ROB = `...core.backend.inner_ctrlBlock.rob`。
- VCD 时间与 cycle：VCD timescale 下 `time = 2 × cycle`，`TOP.clock` posedge 在偶数 time；VCD 原始 cycle 计数包含复位周期，emu.log 的 `time=` 比 VCD cycle 小约 49–55。已核对：emu.log `[ERROR][time=9027]` 对应 VCD cycle 9076/9077（`entries_1` `evict_BtoT_way`），`[PERF][time=9273]` 对应 VCD 结束 cycle 9323，最终 `cycleCnt=9268`。下文除特别说明外，cycle 均为 VCD 原始 cycle。
- 关键窗口是选定信号的派生 VCD（不是完整波形的二进制截断）；完整波形在 `run/wave_full/`，`run/wave/` 随交付包交付。

## 覆盖范围

- 程序：btot-lost-store.bin、control-noprobe.bin
- 时间窗口：
  - btot-lost-store.bin-nemu：cycles `8830..9313`，time `17660..18626`
  - btot-lost-store.bin-selfcheck：cycles `8830..9313`，time `17660..18626`
  - control-noprobe.bin-nemu：cycles `8830..9310`，time `17660..18620`
  - control-noprobe.bin-selfcheck：cycles `8830..9310`，time `17660..18620`
- 自动窗口读取信号数：40（ROB debug_pc、CSR/HCSR、UART、clock）
- 深度追踪补充信号（R1/R2，Core 0）：
  - TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.missQueue.* (entries_0..4, io_btot_ways_for_set, io_occupy_fail_0..2, io_main_pipe_*, io_mainpipe_info_*, io_probe_block, io_replace_block, io_evict_set)
  - TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.mainPipe.* (s1/s2/s3_*, io_miss_req_*, io_data_write_*, io_meta_write_*, io_tag_write_*, io_replace_*, io_btot_ways_for_set, io_mainpipe_info_*, io_store_hit_resp_*, io_store_replay_resp_*, difftest_refill_*)
  - TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.probeQueue.* (io_mem_probe_*, entries_0..7, io_pipe_req_*)
  - TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.* (io_commits_*, io_redirect_*, io_flushOut_*, io_lsq_*)
  - TOP.SimTop.cpu.l_soc.core_with_l2_1.core.backend.inner_ctrlBlock.rob.* (Core1 commit 0x800481e0/0x800481e4)
- 深度追踪覆盖的 RTL：`src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala`、`src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala`、`src/main/scala/xiangshan/cache/dcache/mainpipe/ProbeQueue.scala`、`src/main/scala/xiangshan/backend/rob/`（commit/redirect 信号）；RTL commit `f2145ad6dd8cd2568711123c28ea5859ef1a60f6`。

## 未覆盖 / 未验证项

- 已分析所选的全部 4 个 run；人工深度追踪覆盖 R1/R2 的 DCache MissQueue/MainPipe/ProbeQueue/ROB 关键信号及 R3/R4 的 ROB commit PC
- 未逐一审计 Core1 全部微架构状态、DCache 阵列内部存储单元及其他非相关模块；Core1 仅核对 amoswap/fence commit 与程序构造的 Probe 来源
- control-noprobe 派生窗口 8830..9310 不包含 good trap PC 0x8000052c；其 good trap 结论来自 emu.log
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付
- `R1.C5`/`R2.C5`（trap-at-target-PC 的 CSR 快照）：本 issue 目标 store 在 9013 正常提交，最终 trap `0x80000570` 是程序主动 XSTrap，未以 CSR 快照核对，保留 `unknown`。
- `R1.C7`/`R2.C7`（UART RESULT）：程序以 trap 指令退出，无 UART RESULT 行，保留 `unknown`。
- `R3.C6`/`R4.C6` 与对照程序 good trap PC：`control-noprobe` 派生窗口结束于 cycle 9310，good trap PC `0x8000052c` 晚于窗口，仅由 emu.log 核对，保留 `unknown`。

## 指令与架构级时间线（Core 0 ROB）

| VCD cycle | ROB 提交 PC / 事件 | 说明 |
| --- | --- | --- |
| 8959 | `0x80000400` | 程序初始化阶段 |
| 9006 | `0x80000470` | `ld t5,0(s9)`（读 `0x85010800`） |
| 9013 | `0x8000047c` | 目标 `sd t0,0(s8)`：`debug_instr=0x005c3023`，`commitType=0x3`（store），`instrSize=1`，lane0 `commitValid_0=1` |
| 9014 | `io_lsq_scommit=1` | `io_lsq_pendingst` 高 9010..9015；store 进入 LSQ/DCache 流程 |
| 9020..9085 | `entries_0` 分配 | 非 BtoT store miss，`req_addr=req_vaddr=0x85014800`，`req_cmd=1`，`req_isBtoT=0`，`req_occupy_way=0` |
| 9076/9077 | `entries_1` `evict_BtoT_way=1` | `occupy_way` `0x8→0x4`；emu.log 在此处打印 `[ERROR][time=9027] ...missQueue.entries_1: BtoT request will never evict a way` |
| 9077 | `btot_ways_for_set=0xf` | `next_evict_way=PriorityEncoderOH(~4'hf)=0x0` |
| 9079 | `entries_0` `evict_BtoT_way=1` | 锁存 `next_evict_way=0x0`，`req_occupy_way=0x0`；9080 `miss_fail_cause_evict_btot=1` |
| 9081..9083 | `entries_0` 重试 s1→s2→s3 | `s3_way_en=0x0`；data/meta/tag 写 valid 但 way_en=0；`store_hit_resp` valid id=0；9085 `primary_ready=1`，`req_valid` 降 0 |
| 9110..9112 | `flushOut_valid`/`redirect_valid` | 仅在 store 生命周期之后出现，store 期间无 flush/redirect |
| 9245 | `difftest_refill_valid=1` | addr `0x85014820`，`data_0=0x1111222233334444`；emu.log `Refill test failed! addr 85014800 Gold 5a5a... Core 1111...` |
| 9247 | `0x800004c0` | `ld s4,0(s8)` 提交，读到旧值 |
| 9252 | `0x800004e4` | 分支提交并跳转 `lost_store_trap` |
| 9320 | `0x80000570` | XSTrap 提交，`basicDebug_isXSTrap=1`，`debug_instr=0x0005006b` |

## 深度微架构因果追踪

以下证据均来自 `run/wave_full/btot-lost-store.bin-nemu.vcd`（R1），并在 `run/wave_full/btot-lost-store.bin-selfcheck.vcd`（R2）上逐项核对为相同值。信号名为 Core 0 完整路径的缩写（`MQ` = `...dcache.missQueue`，`MP` = `...dcache.mainPipe`，`PQ` = `...dcache.probeQueue`，`ROB` = `...core.backend.inner_ctrlBlock.rob`）。

### R1.D1 已提交的 store 0x8000047c 在 ROB 正常提交，并作为非 BtoT store miss 进入 DCache MissQueue entries_0

- cycle `9013`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x8000047c` — ROB lane0 commitValid_0=1, io_commits_isCommit=1; debug_instr=0x005c3023 (sd t0,0(s8)); commitType=0x3 (store), instrSize=0x1
- cycle `9014`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_lsq_scommit` = `0x1` — io_lsq_pendingst 高 9010..9015；store 已提交进入 LSQ/DCache 流程
- cycle `9020`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.missQueue.entries_0.req_valid` = `0x1` — entries_0 分配；req_addr=req_vaddr=0x85014800, req_cmd=0x1 (STORE), req_isBtoT=0x0, req_occupy_way=0x0；req_valid 保持到 9085
- cycle `9078`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.missQueue.entries_0.io_main_pipe_req_valid` = `0x1` — entries_0 main_pipe_req 在 9076..9077、9080..9081 有效；mainpipe_req_fired=1 at 9078

### R1.D2 Probe(toN) 0x8500c800 在 entries_1 取得 w_grantfirst 之前到达，way 3 被置为 Nothing；entries_1 仍保持 isBtoT=1 与旧 occupy_way=0x8，随后 0x85010800 refill 复用同一 way

- cycle `8995`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.probeQueue.io_mem_probe_valid` = `0x1` — Core0 ProbeQueue 收到 probe；io_mem_probe_bits_address=0x8500c800, param=0x2 (toN)；req_vaddr=0x8500c800
- cycle `8996`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.probeQueue.entries_0.state[1:0]` = `0x1` — probeQueue entries_0: 8995 io_req_valid=1, 8996 state=1, 8997 state=2 且 io_pipe_resp_valid=1, 8998 state=0；io_pipe_req_valid=1 at 8997, addr=vaddr=0x8500c800, probe_param=2
- cycle `9000`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.mainPipe.s3_req_probe` = `0x1` — probe 在 mainPipe s1 8998..9002 / s2 8999..9003 / s3 9000..9004；s3_way_en=0x8 (way3), s3_idx=0x20, s3_tag_match=1, s3_hit_coh_state=0x1；io_meta_write_valid=1 way_en=0x8 meta_coh_state=0x0 (Nothing), io_data_write_valid=0, io_tag_write_valid=0；probe_update_meta=1 9000..9004
- cycle `8995`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.missQueue.entries_1.io_probe_block` = `0x0` — entries_1 在 8995 时尚未 w_grantfirst（其 w_grantfirst 在 9076），且 missQueue.io_probe_block 全窗口为 0；Probe 未阻断 entries_1
- cycle `8991`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.missQueue.entries_1.req_isBtoT` = `0x1` — entries_1 req_valid=1 8991..9089, req_addr=0x8500c800, req_cmd=0x1, req_isBtoT=1, req_occupy_way=0x8 (way3)；其后 0x85010800 refill 在 9005 以 way_en=0x8 写入 tag/meta/data

### R1.D3 4 个 BtoT entry 共存于同一 4-way set 0x20：entries_1 与 entries_2 的 occupy_way 均为 0x8，OR 归并后只保留 3 个置位（0xb），PopCount 低估 in-flight BtoT 数

- cycle `8991`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.missQueue.io_btot_ways_for_set[3:0]` = `0x0` — 随后 8999=0x8；entries_1 (0x8) 与 entries_2 (0x8) 同占 way3
- cycle `9033`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.missQueue.io_btot_ways_for_set[3:0]` = `0x9` — entries_3 (0x85000800, occupy_way=0x1) 加入；entries_2 于 9029 以 isBtoT=1, occupy_way=0x8 重新分配
- cycle `9036`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.missQueue.io_btot_ways_for_set[3:0]` = `0xb` — entries_4 (0x85008800, occupy_way=0x2) 于 9037 分配；4 个 BtoT entry (entries_1/2/3/4) 对应 way 8/8/1/2，OR 后仅 3 bits (0xb)
- cycle `9036`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.missQueue.io_occupy_fail_0` = `0x1` — io_occupy_fail_0 与 io_occupy_fail_2 在 9036 升高、9093 下降；io_occupy_fail_1 从未升高；MissQueue.scala:1268-1284 以 OR 归并 occupy_way 并计算 PopCount(occupy_ways) > (nWays-2).U
- cycle `9029`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.missQueue.entries_2.req_valid` = `0x1` — entries_2 8994..9007 先为 0x85010800 普通 refill (cmd=0, isBtoT=0)，9029..9093 为 isBtoT=1, occupy_way=0x8, req_addr=0x85010800, cmd=1
- cycle `9034`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.missQueue.entries_3.req_valid` = `0x1` — entries_3 9034..9097 isBtoT=1, occupy_way=0x1, req_addr=0x85000800, cmd=1；main_pipe_req_valid 9079..9093
- cycle `9037`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.missQueue.entries_4.req_valid` = `0x1` — entries_4 9037..9105 isBtoT=1, occupy_way=0x2, req_addr=0x85008800, cmd=1；main_pipe_req_valid 9099..9100

### R1.D4 MainPipe 替换路径 (way1, tag 0x85008) 与 entries_4 的 BtoT store 行 0x85008800 冲突，触发 s2_replace_block 与 evict_BtoT_way；entries_1 取得 next_evict_way=0x4，btot_ways_for_set 变为 0xf

- cycle `9076`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.mainPipe.io_replace_way_way` = `0x1` — 替换路为 way1；io_replace_way_set_bits=0x20, s1_repl_way_en=0x2, s2_tag=0x85008 → replace.req.bits.addr=0x85008800
- cycle `9037`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.missQueue.entries_4.io_replace_block` = `0x1` — entries_4 9037..9081 与 9101..9104 高；其 BtoT store 行 0x85008800 正占用 way1
- cycle `9076`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.mainPipe.s2_replace_block` = `0x1` — 9076..9077 (entries_1 s2) 与 9079..9080 (entries_0 s2) 高；entries_1.io_replace_block 全窗口为 0
- cycle `9076`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.missQueue.entries_1.io_main_pipe_evict_BtoT_way` = `0x1` — entries_1 于 9076 收到 evict_BtoT_way；9075 mainpipe_req_fired=1, 9076 w_grantfirst=1, 9077 w_grantlast=1
- cycle `9077`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.missQueue.entries_1.req_occupy_way` = `0x4` — occupy_way 0x8→0x4；evict_BtoT_way=1 保持到 9089；io_main_pipe_req_bits_miss_fail_cause_evict_btot 在 9077 变 1
- cycle `9077`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.missQueue.io_btot_ways_for_set[3:0]` = `0xf` — entries_1/2/3/4 分别占 way 4/8/1/2，OR=0xf；MainPipe.scala:1052 io.mainpipe_info.s2_next_evict_way := PriorityEncoderOH(~io.btot_ways_for_set) 在 9077 输出 0x0
- cycle `9079`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.missQueue.io_mainpipe_info_s2_next_evict_way[3:0]` = `0x0` — next_evict_way 序列：9033=0x2, 9036=0x4, 9077=0x0, 9089=0x4, 9097=0x1；entries_0 在 9079 s2_evict_BtoT_way=1 并锁存 0x0
- cycle `9079`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.missQueue.entries_0.io_main_pipe_evict_BtoT_way` = `0x1` — entries_0 evict_BtoT_way 在 9079 高；9080 miss_fail_cause_evict_btot 变 1；entries_0 req_occupy_way 保持 0x0
- cycle `9076`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.missQueue.io_mainpipe_info_s2_evict_BtoT_way` = `0x1` — entries_1 在 VCD cycle 9076 触发 XSError；emu.log L94-96: Assertion failed at LogUtils.scala:133, [ERROR][time=9027] missQueue.entries_1: BtoT request will never evict a way（VCD cycle ≈ log time + 49/50）

### R1.D5 entries_0 以 way_en=0x0 重试并通过 store_hit_resp 完成：data/meta/tag 写端口 valid 但 way_en=0，所有阵列写入为 no-op

- cycle `9081`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.mainPipe.s1_req_miss_fail_cause_evict_btot` = `0x1` — entries_0 retry s1：s1_valid/fire=1, s1_req_miss=1, s1_req_miss_id=0, s1_req_addr=s1_req_vaddr=0x85014800, s1_req_source=1 (STORE), s1_req_cmd=1, s1_req_occupy_way=0, s1_repl_way_en=0, s1_way_en=0
- cycle `9082`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.mainPipe.s2_way_en` = `0x0` — s2_valid/fire=1, s2_fire_to_s3=1, s2_way_en=0；MainPipe.scala:375-384 s1_repl_way_en 在 s1_req.miss_fail_cause_evict_btot 时取 s1_req.occupy_way
- cycle `9083`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.mainPipe.s3_way_en` = `0x0` — s3_valid/fire=1, s3_req_miss=1, s3_req_id=0, s3_req_addr=s3_req_vaddr=0x85014800, s3_req_source=1, s3_req_cmd=1, s3_way_en=0, s3_hit=0, s3_store_hit=0, s3_tag_match=0, s3_coh_state=0, s3_req_probe=0, s3_req_replace=0
- cycle `9083`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.mainPipe.io_data_write_bits_data_0[63:0]` = `0x5a5a5a5a5a5a5a5a` — io_data_write_valid=1, wmask=0xff, data_0=0x5a5a5a5a5a5a5a5a (其余 bank=0), io_data_write_dup_0_valid=1 way_en=0 addr=0x85014800；数据来自 MainPipe.scala:510 Mux(s2_req.miss, io.refill_info.bits.store_data, s2_req.store_data)
- cycle `9083`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.mainPipe.io_meta_write_bits_way_en[3:0]` = `0x0` — io_meta_write_valid=1 idx=0x20 way_en=0 meta_coh_state=0x3
- cycle `9083`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.mainPipe.io_tag_write_bits_way_en[3:0]` = `0x0` — io_tag_write_valid=1 idx=0x20 way_en=0 tag=0x85014
- cycle `9083`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.mainPipe.io_store_hit_resp_valid` = `0x1` — io_store_hit_resp_bits_id=0；io_store_replay_resp_valid=0；store miss 在 way_en=0 下完成并释放 entries_0（primary_ready=1 at 9085, req_valid 降 0）

### R1.D6 后续 load 0x800004c0 读到旧值 0x1111222233334444；difftest refill 在 9245 报错并导致 lost_store_trap 0x80000570

- cycle `9245`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.difftest_refill_valid` = `0x1` — difftest_refill_addr=0x85014820, data_0=0x1111222233334444, data_1..7=0, coreid=0, index=1, mask=0xff；9244/9246 valid=0
- cycle `9247`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800004c0` — ld s4,0(s8) 提交；随后分支 0x800004e4 在 9252 lane2 提交（0x800004c0/0x800004e4 在控制程序波形窗口同样可见）
- cycle `9320`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000570` — lost_store_trap 0x80000570 提交：basicDebug_isXSTrap=1, commitValid_0=1, debug_instr=0x0005006b (自定义 trap 指令)；emu.log L55833-55838: Refill test failed! addr 85014800 Gold 5a5a... Core 1111...; Core 0 HIT BAD TRAP pc=0x80000570, instrCnt=9,292, cycleCnt=9,268
- cycle `9245`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_dcache.dcache.difftest_refill_data_0[63:0]` = `0x1111222233334444` — 与 emu.log L55835-55836 的 Core 值一致；Gold 值 0x5a5a5a5a5a5a5a5a 与 9083 s3 写端口 data_0 一致，证明 store 数据正确但未写入阵列

### R1.D7 store 生命周期 9013..9085 内 ROB 无 redirect/flush，排除 flush 导致 store 丢失；Core1 对应 amoswap 0x800481e0 在波形 cycle 9036 提交，其发起的 Probe(toN) 即 Core0 8995 收到的 probe

- cycle `9013`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_redirect_valid` = `0x0` — io_redirect_valid 仅在 9111..9112 出现 (robIdx 0x37)；io_flushOut_valid 在 9110；9013..9085 内无 redirect/flush
- cycle `9085`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_flushOut_valid` = `0x0` — store entries_0 req_valid 9020..9085 期间无 flushOut
- cycle `9036`：`TOP.SimTop.cpu.l_soc.core_with_l2_1.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800481e0` — Core1 amoswap.d 提交（instr 0x09ebbfaf）；Core1 fence 0x800481e4 提交于 9054；Core1 循环 0x800481f4；Probe 可在 store/atomic 退休前发出

### RTL 依据（Chisel，仓库相对路径）

- `src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala:1268-1284`：`btot_evict_set_hit` 与 `btot_occupy_ways` 逐项以 `Fill(nWays, hit) & way` 按位 OR 归并；`io.btot_ways_for_set := ...reduce(_|_)`；`occupy_ways` 同样 OR 归并，`io.occupy_fail(i) := PopCount(occupy_ways) > (nWays-2).U`。本配置 `nWays=4`（`io_btot_ways_for_set` 4 bit），阈值为 `PopCount > 2`。两个 entry 同占 way3 时 `0x8 | 0x8 = 0x8`，4 个 BtoT entry 只产生 3 个置位 `0xb`。
- `src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala:901-907` 与 `1261-1266`：`io.probe.block` 要求 `req_valid && w_grantfirst && block_addr 相同 && alias 相同`；`io.replace.block` 汇总 entries 与 `miss_req_pipe_reg.block_and_alias_match(...)`。`MissQueue.scala:282-295` 中 `evict_set_match` 与 `block_and_alias_match` 使用 `reg_valid()`；`MissQueue.scala:1206` 将 `io.mainpipe_info.s2_evict_BtoT_way` 路由到对应 `s2_miss_id` 的 entry。
- `src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala:706-715`：`when (io.main_pipe_replay || io.main_pipe_evict_BtoT_way) { s_mainpipe_req := false.B }`；`.elsewhen (io.main_pipe_evict_BtoT_way) { evict_BtoT_way := true.B; req.occupy_way := io.main_pipe_next_evict_way }`；`XSError(req_valid && req.isBtoT && io.main_pipe_evict_BtoT_way, "BtoT request will never evict a way")`。
- `src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala:1047-1054`：`io.mainpipe_info.s2_evict_BtoT_way := s2_can_go_to_mq_evict_fail`；`io.mainpipe_info.s2_next_evict_way := PriorityEncoderOH(~io.btot_ways_for_set)`。`btot_ways_for_set=4'hf` 时 `~4'hf=4'h0`，`PriorityEncoderOH(0)=0`。
- `src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala:375-394`：`s1_repl_way_en` 在 `s1_req.miss_fail_cause_evict_btot` 时选择 `s1_req.occupy_way`；`s1_way_en` 在 `s1_need_replacement` 时选择 `s1_repl_way_en`。`MainPipe.scala:466-476`：`s2_has_more_then_3_ways_BtoT = PopCount(io.btot_ways_for_set) > (nWays-2).U`，`s2_grow_perm_fail = s2_has_more_then_3_ways_BtoT && s2_grow_perm`，并有 `XSError(s2_valid && s2_grow_perm && io.btot_ways_for_set.andR, "BtoT grow permission, but all ways are BtoT\n")`。
- `src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala:534`：`s3_way_en = RegEnable(s2_way_en, s2_fire_to_s3)`。`MainPipe.scala:906-946, 963-964`：`io.meta_write.valid := s3_fire && update_meta`、`io.tag_write.valid := s3_fire && s3_req.miss`、`io.data_write.valid := s3_valid && s3_update_data_cango && update_data`，三者 `way_en := s3_way_en`；`way_en=0` 时所有阵列写入 no-op。
- `src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala:870-874`：`io.store_hit_resp.valid := s3_valid && (s3_store_can_go || (s3_miss_can_go && s3_req.isStore))`，`bits.id := s3_req.id`；因此 store miss 在 way_en=0 下仍被确认完成。`MainPipe.scala:508-514`：`s2_store_data_merged_without_cache` 在 `s2_req.miss` 时选择 `io.refill_info.bits.store_data`，解释 s3 写端口 data_0 为 `0x5a5a5a5a5a5a5a5a` 而 s1/s2 `req.store_data` 为 0。
- `src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala:955-957`：`io.replace.req.valid := s2_valid && s2_need_eviction && !s2_refill_tag_eq_way`；`io.replace.req.bits.addr := get_block_addr(Cat(s2_tag, get_untag(s2_req.vaddr)))`。本波形 `io_replace_way_way=0x1`（way1）、`io_replace_way_set_bits=0x20`、`s1_repl_way_en=0x2`、`s2_tag=0x85008`，故 replace 行地址为 `0x85008800`，与 `entries_4` 的 BtoT store 行相同。
- `src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala:817-825, 1308-1316`：refill 到 LDQ 与 difftest refill 事件使用 `io.refill_to_ldq.bits.addr/data_raw`，`difftest.valid := io.refill_to_ldq.valid && hasdata && refill_done`；波形 `difftest_refill_addr=0x85014820`、`data_0=0x1111222233334444` 与 emu.log 的 Core 值一致。

## 替换冲突与 btot_ways_for_set 演化

`io.btot_ways_for_set`（4 bit）在关键窗口的精确变化：

| VCD cycle | btot_ways_for_set | 说明 |
| --- | --- | --- |
| 8990 | `0x8` | entries_1 分配前 |
| 8991 | `0x0` | entries_1 分配过渡 |
| 8999 | `0x8` | entries_1（`0x8500c800`，way3） |
| 9033 | `0x9` | entries_3（`0x85000800`，way0）加入 |
| 9036 | `0xb` | entries_2（`0x85010800`，way3）与 entries_4（`0x85008800`，way1）后；4 个 BtoT entry 仅 3 bits（way3 重复） |
| 9077 | `0xf` | entries_1 因替换冲突改占 way2（`0x4`）；entries_1/2/3/4 = way2/3/0/1 |
| 9089 | `0xb` | entries_1 完成释放 |
| 9093 | `0x3` | entries_3 释放 |
| 9097 | `0x2` | entries_4 仍占 way1 |
| 9105 | `0x0` | entries_4 释放 |

`io_occupy_fail_0` 与 `io_occupy_fail_2` 于 cycle 9036 升高、9093 下降；`io_occupy_fail_1` 从未升高。`io_mainpipe_info_s2_next_evict_way` 在 9033=0x2、9036=0x4、9077=0x0、9089=0x4、9097=0x1。

替换冲突解释：`entries_4` 是 `0x85008800` 的 BtoT store，占用 way1（`occupy_way=0x2`），因此 `entries_4.io_replace_block=1`（9037..9081）。MainPipe 的替换路也为 way1（`io_replace_way_way=0x1`，`s2_tag=0x85008`），`s2_replace_block=1` 于 9076-9077（entries_1 在 s2）与 9079-9080（entries_0 在 s2）出现。这使 `entries_1` 在 9076 收到 `evict_BtoT_way`（其自身地址 `0x8500c800` 与 replace 行不同，但 `replace.block` 由 entries_4 匹配），并在 9077 将 `occupy_way` 从 `0x8` 改为 `next_evict_way=0x4`；随后 `btot_ways_for_set` 变为 `0xf`，`entries_0` 在 9079 锁存 `next_evict_way=0x0`。

## MainPipe 流水线与握手摘要

| 请求 | s1 fire | s2 valid/fire | s2_replace_block | evict_BtoT_way / 关键动作 | s3 valid/fire | s3_way_en |
| --- | --- | --- | --- | --- | --- | --- |
| entries_1（BtoT, 0x8500c800） | 9075 | 9076 | 9076..9077 | 9076 evict_BtoT_way=1；9077 occupy_way 0x8→0x4；重试 s1 9085 | 9087 | 0x4 |
| entries_0（store miss, 0x85014800） | 9078 | 9079 | 9079..9080 | 9079 evict_BtoT_way=1；9080 fce=1；重试 s1 9081 | 9083 | 0x0（no-op 写，store_hit_resp 完成） |
| entries_2（BtoT, 0x85010800） | 9089 | 9090 | 9090..9092 | 9090 `s2_grow_perm` / `s2_grow_perm_fail` 出现；s3 9091 | 9091 | 0x8 |
| entries_3（BtoT, 0x85000800） | 9093 | 9094 | 9094..9096 | s3 9095 | 9095 | 0x1 |

entries_0 在 cycle 9083 的 s3 完整状态：`s3_valid=1`、`s3_fire=1`、`s3_req_miss=1`、`s3_req_id=0`、`s3_req_addr=s3_req_vaddr=0x85014800`、`s3_req_cmd=1`、`s3_req_source=1`（STORE）、`s3_req_probe=0`、`s3_req_replace=0`、`s3_req_access=0`、`s3_hit=0`、`s3_store_hit=0`、`s3_tag_match=0`、`s3_coh_state=0`、`s3_way_en=0`；写端口 `io_data_write_valid=1`、`wmask=0xff`、`data_0=0x5a5a5a5a5a5a5a5a`、`io_data_write_dup_0 way_en=0 addr=0x85014800`、`io_meta_write_valid=1 idx=0x20 way_en=0 meta_coh_state=0x3`、`io_tag_write_valid=1 idx=0x20 way_en=0 tag=0x85014`；`io_store_hit_resp_valid=1 bits_id=0`；`io_store_replay_resp_valid=0`。

## 队列与状态机摘要

- ProbeQueue entries_0（Probe(toN) `0x8500c800`）：8995 `io_req_valid=1`（`io_mem_probe_valid=1`，param=2）；8996 `state=1`（`io_pipe_req_valid=1`，addr=vaddr=`0x8500c800`）；8997 `state=2` 且 `io_pipe_resp_valid=1`，顶层 `io_pipe_req_valid=1`、`perfValidCount=1`；8998 `state=0`；8999 `perfValidCount=0`。Probe 在 MainPipe s1 8998..9002、s2 8999..9003、s3 9000..9004，s3 时 `s3_req_probe=1`、`s3_way_en=0x8`、`s3_idx=0x20`、`s3_tag_match=1`、`s3_hit_coh_state=0x1`、`io_meta_write_valid=1`（meta_coh_state=0x0 Nothing），无 data/tag 写。
- MissQueue entries_0：9020 分配（`req_valid=1`，`req_addr=0x85014800`，`req_cmd=1`，`req_isBtoT=0`，`req_occupy_way=0`，`io_replace_block=1` 9020..9027）；9076..9077 与 9080..9081 `io_main_pipe_req_valid=1`；9078 `mainpipe_req_fired=1`、`s_mainpipe_req=1`、`w_grantfirst=1`、`io_refill_to_ldq_valid=1`；9079 `w_grantlast=1`、`s_grantack=1`、`io_main_pipe_evict_BtoT_way=1`；9080 `miss_fail_cause_evict_btot=1`；9083..9084 `io_main_pipe_refill_resp=1`；9084 `w_refill_resp=1`；9085 `primary_ready=1`、`req_valid=0`。
- MissQueue entries_1（BtoT `0x8500c800`）：8991 分配（`req_isBtoT=1`，`req_occupy_way=0x8`，`req_cmd=1`）；9074..9075 与 9077..9085 `io_main_pipe_req_valid=1`；9075 fired；9076 `w_grantfirst=1`、`io_main_pipe_evict_BtoT_way=1`；9077 `w_grantlast=1`、`occupy_way=0x4`、`miss_fail_cause_evict_btot=1`；9087..9088 `io_main_pipe_refill_resp=1`；9089 `primary_ready=1`、`req_valid=0`。
- MissQueue entries_2（`0x85010800`）：8994..9007 初始非 BtoT refill（`cmd=0`，`isBtoT=0`）；9029..9093 BtoT（`isBtoT=1`，`occupy_way=0x8`，`cmd=1`）；`replace_block` 9029..9031、9090..9092；fired 9002、9089。
- MissQueue entries_3（`0x85000800`）：9034..9097 BtoT（`isBtoT=1`，`occupy_way=0x1`，`cmd=1`）；`main_pipe_req_valid` 9079..9093；`replace_block` 9034、9094..9096；fired 9093。
- MissQueue entries_4（`0x85008800`）：9037..9105 BtoT（`isBtoT=1`，`occupy_way=0x2`，`cmd=1`）；`main_pipe_req_valid` 9099..9100；`replace_block` 9037..9081、9101..9104；fired 9100。

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`
- 矛盾项：无

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R1.C2 target_pc_resolved | `pass` | 目标 PC 0x8000047c 来源：cli:--target-pc |
| R1.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/btot-lost-store.disasm: 8000047c:	005c3023          	sd	t0,0(s8) |
| R1.C4 target_pc_in_waveform | `pass` | 在 24 个波形事件中观察到目标 PC |
| R1.C5 trap_mepc_matches_target | `unknown` | 本 issue 非 trap-at-target-PC：目标 store 0x8000047c 于 9013 正常提交，最终 trap 0x80000570 为程序主动 XSTrap；未以 CSR 快照核对 mepc，保留 unknown |
| R1.C6 reported_actual_matches_waveform | `pass` | emu.log 报告的 Core 实际值 0x1111222233334444 与波形 difftest_refill_data_0@9245 一致；Gold 期望 0x5a5a5a5a5a5a5a5a 与 9083 s3 写端口 data_0 一致；日志 trap PC 0x80000570 与 ROB 提交@9320 一致 |
| R1.C7 uart_matches_run_result | `unknown` | 无自检 RESULT: UART 行；程序以 trap 指令退出，波形 UART 信号未产生 RESULT 行 |
| R2.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R2.C2 target_pc_resolved | `pass` | 目标 PC 0x8000047c 来源：cli:--target-pc |
| R2.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/btot-lost-store.disasm: 8000047c:	005c3023          	sd	t0,0(s8) |
| R2.C4 target_pc_in_waveform | `pass` | 在 24 个波形事件中观察到目标 PC |
| R2.C5 trap_mepc_matches_target | `unknown` | 本 issue 非 trap-at-target-PC：目标 store 0x8000047c 于 9013 正常提交，最终 trap 0x80000570 为程序主动 XSTrap；未以 CSR 快照核对 mepc，保留 unknown |
| R2.C6 reported_actual_matches_waveform | `pass` | emu.log 报告的 Core 实际值 0x1111222233334444 与波形 difftest_refill_data_0@9245 一致；Gold 期望 0x5a5a5a5a5a5a5a5a 与 9083 s3 写端口 data_0 一致；日志 trap PC 0x80000570 与 ROB 提交@9320 一致 |
| R2.C7 uart_matches_run_result | `unknown` | 无自检 RESULT: UART 行；程序以 trap 指令退出，波形 UART 信号未产生 RESULT 行 |
| R3.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R3.C2 target_pc_resolved | `pass` | 目标 PC 0x8000047c 来源：cli:--target-pc |
| R3.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/control-noprobe.disasm: 8000047c:	000afa93          	andi	s5,s5,0 |
| R3.C4 target_pc_in_waveform | `pass` | 在 24 个波形事件中观察到目标 PC |
| R3.C5 trap_mepc_matches_target | `unknown` | 对照程序以 HIT GOOD TRAP 正常退出，无 trap-at-target-PC；保留 unknown |
| R3.C6 reported_actual_matches_waveform | `unknown` | 对照程序日志无 mismatch actual 值；good trap PC 0x8000052c 晚于派生窗口 end cycle 9310，仅在 emu.log 核对，保留 unknown |
| R3.C7 uart_matches_run_result | `unknown` | 无自检 RESULT: UART 行；保留 unknown |
| R4.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R4.C2 target_pc_resolved | `pass` | 目标 PC 0x8000047c 来源：cli:--target-pc |
| R4.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/control-noprobe.disasm: 8000047c:	000afa93          	andi	s5,s5,0 |
| R4.C4 target_pc_in_waveform | `pass` | 在 24 个波形事件中观察到目标 PC |
| R4.C5 trap_mepc_matches_target | `unknown` | 对照程序以 HIT GOOD TRAP 正常退出，无 trap-at-target-PC；保留 unknown |
| R4.C6 reported_actual_matches_waveform | `unknown` | 对照程序日志无 mismatch actual 值；good trap PC 0x8000052c 晚于派生窗口 end cycle 9310，仅在 emu.log 核对，保留 unknown |
| R4.C7 uart_matches_run_result | `unknown` | 无自检 RESULT: UART 行；保留 unknown |
| R1.C8 target_store_committed | `pass` | ROB lane0 于 9013 提交目标 store 0x8000047c (debug_instr=0x005c3023, commitType=0x3 store, instrSize=0x1)；io_lsq_scommit 于 9014 脉冲 |
| R1.C9 store_miss_alloc_entries_0 | `pass` | entries_0 于 9020..9085 分配：req_addr=req_vaddr=0x85014800, req_cmd=1 (STORE), req_isBtoT=0, req_occupy_way=0；mainpipe_req_fired@9078，primary_ready@9085 释放 |
| R1.C10 probe_toN_and_btot_duplicate_way | `pass` | Probe(toN) 0x8500c800 于 8995 到达，9000 在 s3 以 way3 置 meta=Nothing；entries_1 (occupy_way=0x8) 未受 probe.block 阻断；entries_1/2 同占 way3，entries_3 way0，entries_4 way1，OR 后 btot_ways_for_set=0xb (3 bits) 而 4 个 BtoT entry，io_occupy_fail_0/_2 于 9036 高 |
| R1.C11 replacement_conflict_evict_btot_next_evict_zero | `pass` | replace way1 tag 0x85008 → addr 0x85008800 与 entries_4 BtoT store 冲突，entries_4.io_replace_block=1 9037..9081；s2_replace_block@9076-9077/9079-9080；entries_1@9076 evict_BtoT_way，occupy_way 8→4@9077；btot_ways_for_set=0xf@9077；entries_0@9079 evict_BtoT_way，next_evict_way=0x0，fce=1@9080，occupy_way=0 |
| R1.C12 store_completed_way_en_zero | `pass` | retry s1@9081 fce=1 occupy_way=0 way_en=0；s2@9082 way_en=0；s3@9083 way_en=0，data_write valid wmask=0xff data_0=0x5a5a5a5a5a5a5a5a，meta_write/tag_write valid 但 way_en=0，store_hit_resp valid id=0；阵列写入全部 no-op |
| R1.C13 load_reads_stale_and_trap | `pass` | difftest_refill@9245 addr=0x85014820 data_0=0x1111222233334444；ld 0x800004c0 提交@9247；分支 0x800004e4 提交@9252；XSTrap 0x80000570 提交@9320 isXSTrap=1；emu.log L55833-55838 记录 Refill test failed 与 HIT BAD TRAP pc=0x80000570 |
| R1.C14 no_redirect_during_store_lifetime | `pass` | store 生命周期 9013..9085 内 io_redirect_valid=0 且 io_flushOut_valid=0；redirect 仅在 9111..9112，flushOut 在 9110，排除 flush 导致 store 丢失 |
| R2.C8 target_store_committed | `pass` | ROB lane0 于 9013 提交目标 store 0x8000047c (debug_instr=0x005c3023, commitType=0x3 store, instrSize=0x1)；io_lsq_scommit 于 9014 脉冲 |
| R2.C9 store_miss_alloc_entries_0 | `pass` | entries_0 于 9020..9085 分配：req_addr=req_vaddr=0x85014800, req_cmd=1 (STORE), req_isBtoT=0, req_occupy_way=0；mainpipe_req_fired@9078，primary_ready@9085 释放 |
| R2.C10 probe_toN_and_btot_duplicate_way | `pass` | Probe(toN) 0x8500c800 于 8995 到达，9000 在 s3 以 way3 置 meta=Nothing；entries_1 (occupy_way=0x8) 未受 probe.block 阻断；entries_1/2 同占 way3，entries_3 way0，entries_4 way1，OR 后 btot_ways_for_set=0xb (3 bits) 而 4 个 BtoT entry，io_occupy_fail_0/_2 于 9036 高 |
| R2.C11 replacement_conflict_evict_btot_next_evict_zero | `pass` | replace way1 tag 0x85008 → addr 0x85008800 与 entries_4 BtoT store 冲突，entries_4.io_replace_block=1 9037..9081；s2_replace_block@9076-9077/9079-9080；entries_1@9076 evict_BtoT_way，occupy_way 8→4@9077；btot_ways_for_set=0xf@9077；entries_0@9079 evict_BtoT_way，next_evict_way=0x0，fce=1@9080，occupy_way=0 |
| R2.C12 store_completed_way_en_zero | `pass` | retry s1@9081 fce=1 occupy_way=0 way_en=0；s2@9082 way_en=0；s3@9083 way_en=0，data_write valid wmask=0xff data_0=0x5a5a5a5a5a5a5a5a，meta_write/tag_write valid 但 way_en=0，store_hit_resp valid id=0；阵列写入全部 no-op |
| R2.C13 load_reads_stale_and_trap | `pass` | difftest_refill@9245 addr=0x85014820 data_0=0x1111222233334444；ld 0x800004c0 提交@9247；分支 0x800004e4 提交@9252；XSTrap 0x80000570 提交@9320 isXSTrap=1；emu.log L55833-55838 记录 Refill test failed 与 HIT BAD TRAP pc=0x80000570 |
| R2.C14 no_redirect_during_store_lifetime | `pass` | store 生命周期 9013..9085 内 io_redirect_valid=0 且 io_flushOut_valid=0；redirect 仅在 9111..9112，flushOut 在 9110，排除 flush 导致 store 丢失 |
| R3.C8 control_good_trap | `pass` | emu.log 记录 Core 0: HIT GOOD TRAP at pc = 0x8000052c, instrCnt=9,293, cycleCnt=9,265；Core1 HIT GOOD TRAP at pc=0x800481dc；exit 0 |
| R3.C9 control_no_assertion_or_refill_error | `pass` | emu.log 无 Assertion failed、[ERROR]、Refill test failed；与缺陷程序形成对照（无 Probe(toN) 与 BtoT 冲突） |
| R4.C8 control_good_trap | `pass` | emu.log 记录 Core 0: HIT GOOD TRAP at pc = 0x8000052c, instrCnt=9,293, cycleCnt=9,265；Core1 HIT GOOD TRAP at pc=0x800481dc；exit 0 |
| R4.C9 control_no_assertion_or_refill_error | `pass` | emu.log 无 Assertion failed、[ERROR]、Refill test failed；与缺陷程序形成对照（无 Probe(toN) 与 BtoT 冲突） |

### 未验证项

- btot-lost-store.bin-nemu R1.C5 trap_mepc_matches_target: 非 trap-at-target-PC：目标 store 正常提交，最终 trap 0x80000570 为程序主动 XSTrap，未用 CSR 快照核对
- btot-lost-store.bin-nemu R1.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- btot-lost-store.bin-selfcheck R2.C5 trap_mepc_matches_target: 非 trap-at-target-PC：目标 store 正常提交，最终 trap 0x80000570 为程序主动 XSTrap，未用 CSR 快照核对
- btot-lost-store.bin-selfcheck R2.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- control-noprobe.bin-nemu R3.C5 trap_mepc_matches_target: 对照程序正常 good trap 退出，无 target-PC trap CSR 快照
- control-noprobe.bin-nemu R3.C6 reported_actual_matches_waveform: 对照程序无 mismatch actual；good trap PC 0x8000052c 晚于派生窗口 cycle 9310，仅在 emu.log 核对
- control-noprobe.bin-nemu R3.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- control-noprobe.bin-selfcheck R4.C5 trap_mepc_matches_target: 对照程序正常 good trap 退出，无 target-PC trap CSR 快照
- control-noprobe.bin-selfcheck R4.C6 reported_actual_matches_waveform: 对照程序无 mismatch actual；good trap PC 0x8000052c 晚于派生窗口 cycle 9310，仅在 emu.log 核对
- control-noprobe.bin-selfcheck R4.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- 已按 07-wavekit-instruction-trace.md 完成人工深度追踪（R1/R2 D1-D7 与 C8-C14，R3/R4 D1 与 C8-C9）；C5/C7（以及对照 R3/R4.C6）仍为 unknown，不作为一致性依据
- control-noprobe 波形窗口 8830..9310 不包含 good trap PC 0x8000052c；good trap 仅由 emu.log 核对

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后由 `scripts/purge_full_waves.py` 自动删除以节省空间，仅保留路径、字节数、SHA256、`complete`、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。
- 自动分析生成的 W1/W4 目标 PC 证据仅覆盖 ROB debug_pc 出现；本报告 D1–D7 与 C8–C14 给出了完整因果链。

## 备注

- VCD 原始 cycle 计数包含复位周期；emu.log 的 time= 比 VCD cycle 小约 49-55。已核对：emu.log [ERROR][time=9027] 对应 VCD cycle 9076/9077（entries_1 evict_BtoT_way），PERF time=9273 对应 VCD end 9323，最终 cycleCnt=9268。
- 深度追踪使用单遍 VCD 流式解析（按 VCD code 提取选定信号，posedge 采样），并与 wavekit 0.8.3 对 io_btot_ways_for_set 的读取结果逐周期核对一致；wavekit 仍用于自动窗口派生与报告生成。
- RTL commit f2145ad6dd8cd2568711123c28ea5859ef1a60f6；RTL 行号引用见 report/run_report.md 与 report/wave_analysis_report.md。
- 对照程序 control-noprobe 的 `0x8000047c` 反汇编为 `andi s5,s5,0`，不是 store；目标 PC 自动检查对其仅表示 PC 存在，不用于判定该程序的缺陷行为。对照程序结果以 emu.log 的 HIT GOOD TRAP `0x8000052c` 与无断言/无 Refill test failed 为准。

