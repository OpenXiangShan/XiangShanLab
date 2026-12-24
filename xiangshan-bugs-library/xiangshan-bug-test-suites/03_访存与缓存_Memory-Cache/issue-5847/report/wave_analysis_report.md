# #5847 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样；自动检查后按 `07-wavekit-instruction-trace` 人工复核 StoreQueue 指针记账因果链。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80001032`（cross16b_off44-selfcheck）、`0x8000107a`（cross16b_off60-selfcheck）
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/cross16b_off44-selfcheck_window.vcd`（cycles `1067..1573`）
- 关键窗口波形：`run/wave/cross16b_off60-selfcheck_window.vcd`（cycles `1068..1738`）
- 完整波形：`run/wave_full/cross16b_off44-selfcheck.vcd`（SHA256 `2d35e63483cb7c4244a6a79d2bd23028db90daae13dc33cefb47796476628395`，301,742,340 字节，`complete=true`；用于分析，分析/报告完成后清理并保留路径、字节数、SHA256、complete 与清理元数据，不进入 deliver）
- 完整波形：`run/wave_full/cross16b_off60-selfcheck.vcd`（SHA256 `ef7fa17d8bdfdc3b06bbee51f50e3f223774fe01fda3d2dfbf57781838baa90b`，337,696,645 字节，`complete=true`；用于分析，分析/报告完成后清理并保留路径、字节数、SHA256、complete 与清理元数据，不进入 deliver）
- EMU SHA256：`0d4cdfcf84d45bac981a6532d5d7b9960e0a44e2df60dd7553c7172683c3a829`
- 反汇编指令：`sd	t0,12(s0)`（off44）、`lui	t2,0xf`（off60）

## 覆盖范围

- 程序：cross16b_off44.bin, cross16b_off60.bin
- 时间窗口：cycles `1067..1573`，time `2134..3146`（off44）
- 时间窗口：cycles `1068..1738`，time `2136..3476`（off60）
- 已读取信号数：64（自动窗口）+ 人工复核读取 StoreQueue deqModule/dataQueue 的 `cross16BDeqReg`、`sbufferFireNum`、`io_sqDeqCnt`、`deqPtrExt_0_*`、`rdataPtrExt_0_*`、`cmtPtrExt_0_*`、`io_writeToSbuffer_req_0/1_*`、`writeSbufferWire_0/1_*`、`io_rdataCtrlEntries_0_cross16Byte` 等信号
- 完整因果链复核：人工使用 wavekit 读取完整波形，追踪目标 PC、反汇编指令、StoreQueue 拆分出队与指针记账全链路，并与 RTL 源码及修复提交旁证互证。

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序
- 自动脚本仅读取有限的 PC/CSR/UART 信号；完整流水线 StoreQueue 因果链已由人工在完整波形上补充复核（R1.C8/R2.C8 与 R1.W5/R2.W5）
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### R1.W1 [cross16b_off44-selfcheck] 目标 PC 0x80001032 在波形中被观察到

- `cycle=1217` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_7_bits_debug_pc[49:0]` = `0x80001032`（stage=rename match=exact）
- `cycle=1218` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_7_bits_debug_pc[49:0]` = `0x80001032`（stage=rename match=exact）
- `cycle=1220` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_7_bits_debug_pc[49:0]` = `0x80001032`（stage=rename match=exact）
- `cycle=1224` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_7_bits_debug_pc[49:0]` = `0x80001032`（stage=rename match=exact）
- `cycle=1277` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.dispatch.io_fromRename_7_bits_debug_pc[49:0]` = `0x80001032`（stage=dispatch match=exact）
- `cycle=1278` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.dispatch.io_fromRename_7_bits_debug_pc[49:0]` = `0x80001032`（stage=dispatch match=exact）
- `cycle=1285` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80001032`（stage=rob_commit match=exact）
- `cycle=1286` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80001032`（stage=rob_commit match=exact）
- 目标 PC 共在 60 个波形事件中出现，覆盖取指、rename、dispatch 与 ROB commit 阶段。

### R1.W4 [cross16b_off44-selfcheck] 目标 PC 与反汇编指令对应

- `cycle=1217` `disasm` = `00543623`（sd	t0,12(s0)）

### R1.W5 [cross16b_off44-selfcheck] 跨 16 字节存储拆分期间 cross16BDeqReg 提前清零导致 deqPtr 多推进 1

人工在 `run/wave_full/cross16b_off44-selfcheck.vcd` 中追踪完整因果链（VCD cycle 索引与 guest log time 偏移 49）：

- cycles `1514..1520`：循环前序跨 16 字节存储（如 `sd t0,28(s0)`，拆分块 `vaddr 0x80030010/0x80030020`）在 `cross16BDeqReg=1` 下，`sbufferFireNum=2`、`io_sqDeqCnt=1`，deqPtr 与 rdataPtr 各推进 1，记账正确。
- cycles `1521..1523`：`sd t0,44(s0)`（PC `0x8000103a`，vaddr `0x8003002c`）拆分出 `vaddr 0x80030020/0x80030030`，cycle 1521 `writeSbufferWire_0/1` 将两个拆分块写入 dataQueue（`io_rdataCtrlEntries_0_cross16Byte=1` 且 `cross16BDeqReg=1`）；cycle 1522 `io_writeToSbuffer_req_0/1_valid=11`、`ready=00` 且 `writeSbufferWire_valid=11`、`ready=00` 背压。
- cycle `1523`：`io_writeToSbuffer_req_0/1` 同周期 fire 两个半部（`vaddr 0x80030020/0x80030030`），同时 `writeSbufferWire_0/1` 搬运后继普通存储对（`vaddr 0x80040000/0x80040040`，headCross16B=0）。
- cycles `1524..1525`：`cross16BDeqReg` 于 cycle 1524 由 1→0（被后继普通存储提前清零）；cycle 1524 `sbufferFireNum=3`（二进制 `11`）、`io_sqDeqCnt=2`，使 cycle 1525 `deqPtr` 由 3→5，而该跨 16 字节存储实际应仅推进 1 次；同期 `rdataPtr` 因后继普通存储对由 3→5，二者的暂时相抵掩盖了 +1 多推进。
- cycles `1571..1573`：排水阶段 cycle 1571 `writeSbufferWire_0/1` 搬运下一迭代跨 16 字节拆分块 `vaddr 0x80030000/0x80030010`；cycle 1572 `cross16BDeqReg=1`，`rdataPtrExt_0` 由 19→0（flag 1→0），而 `deqPtrExt_0` 由 19→1（flag 1→0），出现 `deqPtrExt_0=1(flag=0) > rdataPtrExt_0=0(flag=0)`。该 VCD cycles 1572/1573 与 `run/runs/cross16b_off44-selfcheck/emu.log:14` 的 `time=1523` 指针断言及 `ABORT at pc = 0x80001032` 对应。
- RTL 源码对应（`src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala`，commit `7a3e976da3c3a13fa612cea352b4a18750a50ce8`）：
  - L1088 `private val headCross16B = headCtrlEntry.cross16Byte`
  - L1140 `private val cross16BDeqReg = RegEnable(headCross16B, writeSbufferWire(0).fire)`（全局单个寄存器）
  - L1170-L1195 `toSbufferValid` / `unalignStall` 生成逻辑
  - L1232-L1235 `private val sbufferFireNum = Mux(cross16BDeqReg, Cat(RegNext(io.writeToSbuffer.req.head.fire), 0.U), Cat(io.writeToSbuffer.req.map{case p => RegNext(p.fire)}))`
  - L1251-L1255 `deqCount`/`io.sqDeqCnt`/`io.deqPtrExtNext`
  - L1257-L1278 `pipelineConnectFireNum`/`rdataMoveCnt`
  - L1915-L1918 `deqPtrExt` 更新与 `XSError(deqPtrExt(0) > rdataPtrExt(0), "Why deqPtr > rdataPtr? something error!")`
  - 修复提交 `a03ddb8a47cf6395b40b2d53c204a47bb3c13c28`（#5855）移除全局 `cross16BDeqReg`/`sbufferFireNum` 记账，改为按请求 `deqPtrMove` 记账。

### R2.W1 [cross16b_off60-selfcheck] 目标 PC 0x8000107a 在波形中被观察到

- `cycle=1218` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_4_bits_pc_addr[48:0]` = `0x4000083d`（stage=ibuffer match=halfword，对应 PC `0x8000107a` 的 2 字节粒度地址）
- `cycle=1219` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_4_bits_pc_addr[48:0]` = `0x4000083d`（stage=ibuffer match=halfword）
- `cycle=1221` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_4_bits_pc_addr[48:0]` = `0x4000083d`（stage=ibuffer match=halfword）
- `cycle=1225` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_4_bits_pc_addr[48:0]` = `0x4000083d`（stage=ibuffer match=halfword）
- `cycle=1278` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_2_bits_pc_addr[48:0]` = `0x4000083d`（stage=ibuffer match=halfword）
- `cycle=1294` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_3_bits_pc_addr[48:0]` = `0x4000083d`（stage=ibuffer match=halfword）
- `cycle=1313` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_7_bits_pc_addr[48:0]` = `0x4000083d`（stage=ibuffer match=halfword）
- `cycle=1314` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_2_bits_pc_addr[48:0]` = `0x4000083d`（stage=ibuffer match=halfword）
- 目标 PC 共在 60 个波形事件中出现。

### R2.W4 [cross16b_off60-selfcheck] 目标 PC 与反汇编指令对应

- `cycle=1218` `disasm` = `63bd`（lui	t2,0xf）

### R2.W5 [cross16b_off60-selfcheck] 跨 16 字节存储拆分期间 cross16BDeqReg 提前清零导致 deqPtr 多推进 1

人工在 `run/wave_full/cross16b_off60-selfcheck.vcd` 中追踪完整因果链（VCD cycle 索引与 guest log time 偏移 49）：

- cycles `1628..1629`：`sd t0,60(s1)`（PC `0x80001076`，vaddr `0x8002203c`）为跨 16 字节且跨 64B cache line 存储，拆分出 `vaddr 0x80022030/0x80022040`；cycle 1628 `writeSbufferWire_0/1` 将两个拆分块写入 dataQueue（`io_rdataCtrlEntries_0_cross16Byte=1`），cycle 1629 `cross16BDeqReg=1`、`rdataPtr` 3→4。
- cycle `1629`：`io_writeToSbuffer_req_0/1` 同周期 fire 两个半部（`vaddr 0x80022030/0x80022040`），同时 `writeSbufferWire_0/1` 搬运后继普通存储对（`vaddr 0x800220c0/0x80022100`，headCross16B=0）。
- cycles `1630..1631`：cycle 1630 `cross16BDeqReg` 由 1→0；cycle 1630 `sbufferFireNum=3`、`io_sqDeqCnt=2`，使 cycle 1631 `deqPtr` 由 3→5（单次跨 16 字节存储被计 2 次出队信用），同期 `rdataPtr` 因普通存储对由 4→6。
- cycles `1733..1738`：cycle 1735 `io_writeToSbuffer_req_0/1` fire 普通存储对 `vaddr 0x80022440/0x80022480`；cycle 1736 `writeSbufferWire_0/1` 搬运下一迭代跨 16 字节拆分块 `vaddr 0x80022030/0x80022040`（`rdataPtr` 14→15）；cycle 1737 `cross16BDeqReg=1`，`deqPtrExt_0=16(flag=1) > rdataPtrExt_0=15(flag=1)`。VCD cycle 1737 与 `run/runs/cross16b_off60-selfcheck/emu.log:14` 的 `time=1688` 指针断言及 `ABORT at pc = 0x8000107a` 对应。
- RTL 源码对应同 R1.W5（`src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala`，commit `7a3e976da3c3a13fa612cea352b4a18750a50ce8`：L1088、L1140、L1170-L1195、L1232-L1235、L1251-L1255、L1257-L1278、L1915-L1918；修复提交 `a03ddb8a47cf6395b40b2d53c204a47bb3c13c28`）。

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R1.C2 target_pc_resolved | `pass` | 目标 PC 0x80001032 来源：cli:--target-pc |
| R1.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/cross16b_off44.disasm: 80001032:	00543623          	sd	t0,12(s0) |
| R1.C4 target_pc_in_waveform | `pass` | 在 60 个波形事件中观察到目标 PC |
| R1.C5 trap_mepc_matches_target | `unknown` | 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等） |
| R1.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为已由人工复核补充 C8 与 W5 |
| R1.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R1.C8 manual_rtl_microarchitecture_pointer_accounting | `pass` | 人工追踪完整波形：sd t0,44(s0) 拆分两半部在背压后由 sbufferFireNum=3 计为 2 次出队信用，cross16BDeqReg 于 cycle 1524 提前清零；VCD cycle 1572 deqPtr=1(flag=0) > rdataPtr=0(flag=0) 与日志 time=1523 断言一致 |
| R2.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R2.C2 target_pc_resolved | `pass` | 目标 PC 0x8000107a 来源：cli:--target-pc |
| R2.C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/cross16b_off60.disasm: 8000107a:	63bd               	lui	t2,0xf |
| R2.C4 target_pc_in_waveform | `pass` | 在 60 个波形事件中观察到目标 PC |
| R2.C5 trap_mepc_matches_target | `unknown` | 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等） |
| R2.C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为已由人工复核补充 C8 与 W5 |
| R2.C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| R2.C8 manual_rtl_microarchitecture_pointer_accounting | `pass` | 人工追踪完整波形：sd t0,60(s1) 拆分两半部在背压后由 sbufferFireNum=3 计为 2 次出队信用，cross16BDeqReg 于 cycle 1630 提前清零；VCD cycle 1737 deqPtr=16(flag=1) > rdataPtr=15(flag=1) 与日志 time=1688 断言一致 |

### 未验证项

- cross16b_off44-selfcheck R1.C5 trap_mepc_matches_target: 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等）
- cross16b_off44-selfcheck R1.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为已由人工复核补充 C8 与 W5
- cross16b_off44-selfcheck R1.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- cross16b_off60-selfcheck R2.C5 trap_mepc_matches_target: 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等）
- cross16b_off60-selfcheck R2.C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为已由人工复核补充 C8 与 W5
- cross16b_off60-selfcheck R2.C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付：`run/wave/cross16b_off44-selfcheck_window.vcd`（cycles `1067..1573`，time `2134..3146`，81,487 字节，SHA256 `7cf02b4292b4abae1af7c607117219f0487825cce42916991d90e2830f17bcc6`）、`run/wave/cross16b_off60-selfcheck_window.vcd`（cycles `1068..1738`，time `2136..3476`，166,392 字节，SHA256 `8f526496246918db0fbe253f183d702a6c6b7ea10c7e04e1c5101a04b1184047`）、`run/wave/text/cross16b_off44-selfcheck_events.txt`（12,012 字节，SHA256 `dfbda82077ed90b199a2aa28f8bd649835f0821aca10e43d3b4caf785c62151a`）与 `run/wave/text/cross16b_off60-selfcheck_events.txt`（11,948 字节，SHA256 `5de7d9023e7c50c9cfa52038ac46ad3661566d58c7a66c9b3d52ddcb3618cc87`）；清单 `run/wave/wave_manifest.json`；分析 `report/wave_analysis.json` 与 `report/wave_analysis_report.md`。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 人工按 `07-wavekit-instruction-trace.md` 复核补充 R1.C8/R2.C8 与 R1.W5/R2.W5，自动脚本有限信号检查与人工完整波形/RTL 源码追踪结论一致，无矛盾项。
- VCD cycle 索引与 guest log time 偏移为 49：off44 指针越界出现在 VCD cycles 1572/1573，对应 `run/runs/cross16b_off44-selfcheck/emu.log` 的 time=1523；off60 指针越界出现在 VCD cycle 1737，对应 `run/runs/cross16b_off60-selfcheck/emu.log` 的 time=1688。
