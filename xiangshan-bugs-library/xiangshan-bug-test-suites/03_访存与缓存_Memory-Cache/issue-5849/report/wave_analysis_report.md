# #5849 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x8000105e`（`sd t0,12(s0)`，StoreQueue entry6 跨 16 字节存储）
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/cross16b_double_deq_window.vcd`（cycles `1270..1395`，43511 bytes）
- 关键窗口文本事件：`run/wave/text/cross16b_double_deq_events.txt`
- 完整波形：`run/wave_full/cross16b_double_deq-selfcheck.vcd`（259917132 bytes，SHA256 `3962c101cb982e9d28e72ca1531686a142aae6c4f595a69926d549da603a92f0`，complete=true，truncated=false；用于分析，分析/报告完成后清理，仅保留路径、字节数、SHA256、complete 与 `purged`/`purged_at`/`purge_reason` 元数据，不进入 deliver）
- 反汇编指令：`sd	t0,12(s0)`（0x8000105e: `00543623`）

## 覆盖范围

- 程序：cross16b_double_deq.bin
- 时间窗口：cycles `1270..1395`，time `2540..2790`
- 已读取信号数：186（含人工通过 `--extra-signal` 补充的 122 个 StoreQueue 关键信号）
- StoreQueue 关键观测信号：`ctrlEntries_{0..13}_{allocated,cross16Byte,committed}`、`deqCancel*`、`deqPtrExt_{0,1}_{value,flag}`、`rdataPtrExt_0_value/flag`、`rdataPtrExt_1_value`、`deqModule.deqCount/sbufferFireNum/io_sqDeqCnt/cross16BDeqReg/toSbufferValid_0/1/io_rdataCtrlEntries_0_cross16Byte/writeSbufferWire_0/1_*`、`io_writeToSbuffer_req_0/1_*`、`deqModule.dataQueue.allocated_0/1/deqPtrVec_*/enqPtrVec_*/doDeqNum`、8 端口 `io_enq_req_*`

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序
- 自动脚本读取有限的 PC/CSR/UART 与补充 StoreQueue 信号；C5/C6/C7 仍为 unknown（本断言为内部 `XSError`，不发生 trap 且无 UART 自检结果）
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### W1 目标 PC 0x8000105e 在波形中被观察到

- `cycle=1374` `rename` 读到 `0x8000105e`（`rename.io_out_0_bits_debug_pc[49:0]`）
- `cycle=1375`、`cycle=1376` `dispatch` 读到 `0x8000105e`（`dispatch.io_fromRename_0_bits_debug_pc[49:0]`）
- `cycle=1382`、`cycle=1383`、`cycle=1384`、`cycle=1385`、`cycle=1386` `rob_commit` 依次读到 `0x8000105e`（`rob.io_commits_info_4..0_debug_pc[49:0]`）
- `ibuffer` 在 cycles 1184-1191、1255-1256、1269、1271-1276 读到 `0x4000082f`，为 `pc[49:0]` 半字匹配的伪命中（`0x4000082f << 1 = 0x8000105e`），不是完整取指 PC 命中；完整 PC 命中以 rename/dispatch/rob_commit 为准
- 在 StoreQueue 入队侧，`cycle=1376` `io_enq_req_0` 入队 entry6（`PC=0x8000105e`，`sqIdx=6`，`cross16Byte=1`）

### W4 目标 PC 与反汇编指令对应

- `8000105e:	00543623		sd	t0,12(s0)`（`case/programs/disasm/cross16b_double_deq.disasm`）
- 该指令为 8 字节存储，`s0=0x80020000`，有效地址 `0x8002000c`，覆盖 `0x8002000c..0x80020013`，跨越 16 字节边界（`0x8002000c` 与 `0x80020010` 两个 16B 块），与 issue 描述的 cross-16B store 一致

### W5 跨 16 字节存储 entry6 与后继普通存储 entry7 同周期操作使 cross16BDeqReg 提前清零，deqPtr 多推进并触发 double deq! index: 12

人工按 07-wavekit-instruction-trace 使用 wavekit 在完整波形上逐周期复核：

| 周期 (VCD cycle) | 观测信号与值 | 因果解释 |
| --- | --- | --- |
| 1376-1378 | Enqueue: entry6 `PC=0x8000105e sq6 cross16Byte=1`；entry7..11 `PC=0x8000106c..0x8000107c sq7..11 cross16Byte=0`（均普通存储） | entry6 为跨 16B 存储且其后存在已分配且后续提交的普通存储项；entry12 从未分配 |
| 1388 | `ctrlEntries_allocated=[6..11]`，`cross16Byte=[6]`，`deqPtr=6/7`，`rdataPtr=6/7`，`cross16BDeqReg=0`，`dataQueue.allocated=[0,0]` | entry6 尚未拆分，execution 前状态：后继项已分配/提交，dataQueue 为空，无背压 |
| 1389 | `rdataCtrlEntries_0_cross16Byte=1`，`toSbufferValid_0/1=1/1`，`writeSbufferWire_0/1 valid=1 ready=1 vaddr=0x80020000/0x80020010`，`rdataPtr` 随后 6/7 -> 7/8 | head entry6 为 cross16B，拆分出的两个写请求写入 dataQueue，`writeSbufferWire(0).fire=1`，下一周期 cross16BDeqReg=1 |
| 1390 | `cross16BDeqReg=1`；`io_writeToSbuffer_req_0/1 valid=1 ready=1 vaddr=0x80020000/0x80020010`；`writeSbufferWire_0 valid=1 ready=1 vaddr=0x80020000`，`rdataCtrlEntries_0_cross16Byte=0`（head 转为 entry7 普通存储） | entry6 两个拆分写请求在 DQ 同周期 fire；同一周期后继普通存储 entry7（PC 0x8000106c，sq7，headCross16B=0）经 `writeSbufferWire(0)` fire，满足 `cross16BDeqReg = RegEnable(headCross16B, writeSbufferWire(0).fire)` 的更新条件并写入 0 |
| 1391 | `cross16BDeqReg=0`（1->0）；`sbufferFireNum=3`；`io_sqDeqCnt=2`；`deqCount=48`；`deqPtr=6/7`，`rdataPtr=8/9`；`deqCancel=[6,7]`；`dataQueue.allocated=[0,1]`，`doDeq=1`；`io_writeToSbuffer_req_0 valid/ready=10/11`（仅 port0 fire）；`writeSbufferWire_0/1 valid/ready=11/11` | 全局 `cross16BDeqReg` 被提前清零后，`sbufferFireNum` 走非 cross 路径 `Cat(req.map(RegNext(p.fire)))`，把 entry6 两个拆分半部（port0/port1）各自计成一条存储的 `RegNext(fire)`，得到 `3`（二进制 11）；`PopCount` 后 `io_sqDeqCnt=2`，单条 entry6 被计 2 个出队信用 |
| 1392 | `ctrlEntries_allocated=[8,9,10,11]`（6、7 已清除）；`deqCancel=[8]`；`deqPtr=8/9`（+2）；`rdataPtr=10/11`；`sbufferFireNum=2`；`io_sqDeqCnt=1`；`writeSbufferWire_0/1 valid/ready=11/11`；`io_writeToSbuffer_req_0/1 valid/ready=11/11`；`dataQueue.allocated=[1,1]`，`doDeq=2` | `deqPtr` 按上一周期 `sqDeqCnt=2` 推进 2（entry6 本身 + 多计的 1 个信用），`deqCancel` 释放已分配项 6、7；rdataPtr 因 2 个写请求推进 2 |
| 1393 | `ctrlEntries_allocated=[9,10,11]`（8 已清除）；`deqCancel=[9,10]`；`deqPtr=9/10`（+1）；`rdataPtr=12/13`；`sbufferFireNum=3`；`io_sqDeqCnt=2`；`writeSbufferWire_0/1 valid/ready=11/11`；`io_writeToSbuffer_req_0/1 valid/ready=11/11` | 多推进的 `deqPtr` 继续逐项取消已分配表项 8、9、10；`rdataPtr=12/13` 已领先 `deqPtr=9/10`，因此未出现 `deqPtr > rdataPtr` 断言 |
| 1394 | `ctrlEntries_allocated=[11]`；`deqPtrExt_0/1=11/12`（+2）；`rdataPtr=12/13`；`deqCancel=[11,12]`；`sbufferFireNum=3`；`io_sqDeqCnt=2`；`io_writeToSbuffer_req valid=00` | 对 `j=1`，`deqPtrExt(1).value=12` 且 `sqDeqCnt=2>1`，故 `deqCancel_12=1`；而 `ctrlEntries_12_allocated=0`，满足 `XSError(!ctrlEntries(i).allocated && deqCancel, s"double deq! index: ${i}\n")`，触发 `double deq! index: 12` |
| 1395 | `ctrlEntries_allocated=[]`；`deqPtr=13/14`；`rdataPtr=12/13`；`io_sqDeqCnt=0` | 断言后模拟停止的最后一个采样 |

对应运行日志（`run/runs/cross16b_double_deq-selfcheck/emu.log`）：

- `:8 Assertion failed at .../NewStoreQueue.sv:14106.`
- `:9 The simulation stopped. There might be some assertion failed.`
- `:10 Seed=0 Guest cycle spent: 1,346`
- `:12 Assertion failed at LogUtils.scala:132`
- `:13 [ERROR][time=                1345] ...storeQueue: double deq! index: 12`

VCD cycle 与 guest log time 的偏移为 49：VCD cycle 1394 对应日志 `time=1345`；`Guest cycle spent: 1,346` 为 0-based cycle 计数到 1394 的累计值。

RTL 对应关系（`src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala`，commit `7a3e976da3c3a13fa612cea352b4a18750a50ce8`）：

- L1088 `headCross16B = headCtrlEntry.cross16Byte`
- L1140 `cross16BDeqReg = RegEnable(headCross16B, writeSbufferWire(0).fire)`（全局单寄存器，只由写端口 0 的 fire 更新）
- L1232-L1235 `sbufferFireNum = Mux(cross16BDeqReg, Cat(RegNext(io.writeToSbuffer.req.head.fire), 0.U), Cat(io.writeToSbuffer.req.map{case p => RegNext(p.fire)}))`
- L1251-L1255 `deqCount`、`io.sqDeqCnt := PopCount(VecInit(deqCount).asUInt)`、`io.deqPtrExtNext := io.deqPtrExt.map(_ + io.sqDeqCnt)`
- L1257 `pipelineConnectFireNum = Mux(headCross16B, Cat(writeSbufferWire.head.fire, 0.U), Cat(writeSbufferWire.map(_.fire)))`
- L1574-L1577 `deqCancel = deqPtrExt(j).value === i.U && sqDeqCnt > j.U`
- L1781 `XSError(!ctrlEntries(i).allocated && deqCancel, s"double deq! index: ${i}\n")`（编译后 `NewStoreQueue.sv:14106`）
- L1915 `deqPtrExt := deqPtrExtNext`

修复提交 `a03ddb8a47cf6395b40b2d53c204a47bb3c13c28`（#5855 `fix(StoreQueue): fix cross16B handle of storeQueue`）移除全局 `cross16BDeqReg`，改为按每个请求的 `deqPtrMove` 记账；该提交仅作 commit 历史旁证，未用于运行或判决。

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x8000105e 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 `case/programs/disasm/cross16b_double_deq.disasm`: `8000105e:	00543623		sd	t0,12(s0)` |
| C4 target_pc_in_waveform | `pass` | 在 35 个波形事件中观察到目标 PC（含 rename/dispatch/rob_commit 完整 PC 命中） |
| C5 trap_mepc_matches_target | `unknown` | 波形中未读取到 trap CSR 更新（本断言为内部 XSError，不发生 trap） |
| C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为已由人工复核补充 C8 与 W5 |
| C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| C8 manual_rtl_microarchitecture_pointer_accounting | `pass` | 人工按 07-wavekit-instruction-trace 在完整波形上复核：c1389 entry6 拆分写入 dataQueue，c1390 两半部同周期 fire 且后继普通存储 entry7 经 writeSbufferWire_0 fire，c1391 cross16BDeqReg 1->0、sbufferFireNum=3、io_sqDeqCnt=2，deqPtr 于 c1392 多推进 1，c1394 deqPtrExt_1.value=12 且 ctrlEntries_12_allocated=0 触发 double deq! index: 12；与 emu.log:13 time=1345（偏移 49）一致 |

### 未验证项

- C5 trap_mepc_matches_target: 波形中未读取到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等）
- C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为已由人工复核补充 C8 与 W5
- C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付：`run/wave/cross16b_double_deq_window.vcd`、`run/wave/text/cross16b_double_deq_events.txt`，清单见 `run/wave/wave_manifest.json`。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 人工按 07-wavekit-instruction-trace.md 在完整波形 run/wave_full/cross16b_double_deq-selfcheck.vcd 上完成 C8 与 W5 深度因果链复核，并与 RTL 源码及修复提交旁证互证；自动脚本仅读取有限的 PC/CSR/UART 信号，StoreQueue 关键信号通过 `--extra-signal` 派生到 `run/wave/cross16b_double_deq_window.vcd`。
- VCD cycle 索引与 guest log time 偏移为 49：double deq 断言出现在 VCD cycle 1394，与 run/runs/cross16b_double_deq-selfcheck/emu.log:13 的 `[ERROR][time= 1345] double deq! index: 12` 对应；emu.log:10 `Guest cycle spent: 1,346` 与 cycle 全局计数一致。
- 修复提交 a03ddb8a47cf6395b40b2d53c204a47bb3c13c28 (#5855 fix(StoreQueue): fix cross16B handle of storeQueue) 仅作 commit 历史旁证，未用于运行或判决。
