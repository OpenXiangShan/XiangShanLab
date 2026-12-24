# #5846 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样；自动检查后按 `07-wavekit-instruction-trace` 人工复核 StoreQueue 指针记账因果链。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80000d02`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/test-nemu_window.vcd`（cycles `8712..9133`）
- 完整波形：`run/wave_full/test-nemu.vcd`（SHA256 `744a4eb5d1d07213ac87b8655881ea2ff4881d1a4e1794b2e8f33d47e534a17f`，1,680,454,781 字节，`complete=true`；用于分析，分析/报告完成后清理并保留路径、字节数、SHA256、complete 与清理元数据，不进入 deliver）
- EMU SHA256：`997dcc1dd10f4fc87eda6f8c2e5fedda854522b4930d7a94fbc11fc558472b09`
- 反汇编指令：`add	a2,a2,a4`

## 覆盖范围

- 程序：test.bin
- 时间窗口：cycles `8712..9133`，time `17424..18266`
- 已读取信号数：64
- 完整因果链复核：人工使用 wavekit 读取 `run/wave_full/test-nemu.vcd` 中 StoreQueue deqModule/dataQueue 的 `cross16BDeqReg`、`sbufferFireNum`、`io_sqDeqCnt`、`deqPtrExt`、`rdataPtrExt`、`cmtPtrExt`、`toSbufferValid`、`writeSbufferWire`、Sbuffer 写请求 valid/ready 与 vaddr 信号。

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序
- 自动脚本仅读取有限的 PC/CSR/UART 信号；完整流水线因果链已由人工在完整波形上补充复核（C8/W5）
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### W1 目标 PC 0x80000d02 在波形中被观察到

- `cycle=8862` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_1_bits_pc_addr[48:0]` = `0x40000681`（stage=ibuffer match=halfword）
- `cycle=8864` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_1_bits_debug_pc[49:0]` = `0x80000d02`（stage=rename match=exact）
- `cycle=8865` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.dispatch.io_fromRename_1_bits_debug_pc[49:0]` = `0x80000d02`（stage=dispatch match=exact）
- `cycle=8869` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_3_bits_pc_addr[48:0]` = `0x40000681`（stage=ibuffer match=halfword）
- `cycle=8871` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_3_bits_debug_pc[49:0]` = `0x80000d02`（stage=rename match=exact）
- `cycle=8872` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.dispatch.io_fromRename_3_bits_debug_pc[49:0]` = `0x80000d02`（stage=dispatch match=exact）
- `cycle=8878` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000d02`（stage=rob_commit match=exact）
- 目标 PC 共在 54 个波形事件中出现，覆盖取指、rename、dispatch 与 ROB commit 阶段。

### W4 目标 PC 与反汇编指令对应

- `cycle=8862` `disasm` = `963a`（add	a2,a2,a4）

### W5 跨 16 字节存储拆分期间 cross16BDeqReg 提前清零导致 deqPtr 多推进 1

人工在 `run/wave_full/test-nemu.vcd` 中追踪完整因果链（VCD cycle 索引与 guest cycleCnt 存在起始偏移）：

- cycles `9004..9007`：正常跨 16 字节存储的两个半部在同一周期写入 Sbuffer（`writeSbufferWire_0/1_valid+ready=11`），`cross16BDeqReg` 于 cycle 9005 由 0→1，cycle 9006 `sbufferFireNum=2`、`io_sqDeqCnt=1`，cycle 9007 `deqPtr` 0→1，记账正确。
- cycles `9086..9087`：失败触发存储 PC `0x80000d66`（`sd a4,0(t4)`）、有效地址 `0x8000a37f` 的 cross16B 项进入 rdata 头部并拆分两个写请求（`io_rdataCtrlEntries_0_cross16Byte=1`）；cycle 9087 `rdataPtr` 17→18、`cross16BDeqReg` 0→1，dataQueue 两个半部均分配到缓冲。
- cycles `9087..9113`：Sbuffer 背压，`io_writeToSbuffer_req_0/1_valid=11` 但 `ready=00`，两个拆分写请求均不能完成。
- cycles `9114..9115`：cycle 9114 端口 0 的 Sbuffer 写请求完成第一个半部（`vaddr=0x8000a370`）；同周期 `writeSbufferWire_0` 由后继普通存储（`vaddr=0x8000ab70`，非 cross16B）触发并写入 Sbuffer，导致 `cross16BDeqReg` 在 cycle 9115 由 1→0；cycle 9115 `sbufferFireNum=2`、`io_sqDeqCnt=1`，cycle 9116 `deqPtr` 17→18。
- cycles `9116..9118`：cycle 9116 端口 0 完成第二个半部（`vaddr=0x8000a380`），此时 `cross16BDeqReg=0`；cycle 9117 `sbufferFireNum=2`、`io_sqDeqCnt=1`，cycle 9118 `deqPtr` 18→19。两个半部因此被分别计为一次完整出队信用，而实际 `rdataPtr` 只按每个存储推进一次。
- cycles `9114..9132`：共 8 次 Sbuffer 写请求完成使 `deqPtr` 从 17 推进到 25，而 7 次 `writeSbufferWire` 仅使 `rdataPtr` 从 17 推进到 24。VCD cycles `9132/9133` 观测到 `deqPtrExt_0=25 > rdataPtrExt_0=24` 且 `cmtPtrExt_0=24 < deqPtrExt_0=25`，与 `run/runs/test-nemu/emu.log` 中 `time=9083` 的 `storeQueue: Why deqPtr > rdataPtr? something error!` 和 `storeQueue: pointer update error!` 及仿真终止一致。
- RTL 源码对应（`src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala`，commit `001f69e97d07b252e716dd4dda6091eb2345f2b1`）：L1088 `headCross16B = headCtrlEntry.cross16Byte`、L1140 `cross16BDeqReg = RegEnable(headCross16B, writeSbufferWire(0).fire)`（全局单个寄存器）、L1232-L1255 `sbufferFireNum = Mux(cross16BDeqReg, Cat(RegNext(io.writeToSbuffer.req.head.fire), 0.U), Cat(io.writeToSbuffer.req.map{p => RegNext(p.fire)}))` 与 `deqCount`/`io.sqDeqCnt`/`deqPtrExtNext`；修复提交 `a03ddb8a47cf6395b40b2d53c204a47bb3c13c28`（#5855）改为按请求记录 `deqPtrMove` 并以 `RegNext(dataQueue.io.deqPtrMove)` 驱动记账。

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | run/result.json 记录 verdict=reproduced、reproduced=true、is_rtl_bug=true，满足强制波形分析条件 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x80000d02 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/test.disasm: 80000d02:	963a                	add	a2,a2,a4 |
| C4 target_pc_in_waveform | `pass` | 在 54 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `unknown` | 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等） |
| C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为由人工复核补充 C8/W5 |
| C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| C8 manual_rtl_microarchitecture_pointer_accounting | `pass` | 人工追踪完整波形：跨 16 字节拆分在背压后将两个半部均计入出队信用，deqPtr 比 rdataPtr 多推进 1，VCD cycles 9132/9133 指针越界与日志 time=9083 断言一致 |

### 未验证项

- test-nemu C5 trap_mepc_matches_target: 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等）
- test-nemu C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工复核，已补充 C8 与 W5
- test-nemu C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付：`run/wave/test-nemu_window.vcd`（cycles `8712..9133`，time `17424..18266`，238,686 字节，SHA256 `b94f9cfe0eededfd1f8ebb9a06942151084f1e02bbc615ac6b93229079468f94`）与 `run/wave/text/test-nemu_events.txt`（10,198 字节，SHA256 `f2a249c469bbcd5289e83e7cd8eb7a803da533c348168e3a4e401c0eb2eb4d78`）。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 人工按 `07-wavekit-instruction-trace.md` 复核补充 C8/W5，自动脚本有限信号检查与人工完整波形/RTL 源码追踪结论一致，无矛盾项。
