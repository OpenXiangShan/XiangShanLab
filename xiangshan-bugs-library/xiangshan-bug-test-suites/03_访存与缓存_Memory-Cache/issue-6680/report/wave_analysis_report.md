# #6680 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x800000d0`（`0x00053903`，`ld s2,0(a0)`）
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/gvma_addr_sel_window.vcd`（cycles `8956..9151`，time `17912..18302`）
- 完整波形：`run/wave_full/gvma_addr_sel-nemu.vcd`（1,803,794,501 bytes，SHA256 `8d63b12a8d2a4eb2e3bd80590fecde774aa5ebf2b86566b19d77fcf7e8d52d38`；用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`ld	s2,0(a0)`

## 覆盖范围

- 程序：gvma_addr_sel.bin
- 时间窗口：cycles `8956..9151`，time `17912..18302`（196 个上升沿采样点）
- 已读取信号数：72
- 完整波形：`run/wave_full/gvma_addr_sel-nemu.vcd`（1,803,794,501 bytes；SHA256 `8d63b12a8d2a4eb2e3bd80590fecde774aa5ebf2b86566b19d77fcf7e8d52d38`）
- 派生关键窗口：`run/wave/gvma_addr_sel_window.vcd`（25,122 bytes；SHA256 `3ad0ba5165a50592ad4c713ed260b3d241512684a3b14ab4666d52f7a8adca05`）
- 事件文本摘录：`run/wave/text/gvma_addr_sel_events.txt`

## 关键事件

### W1 目标 PC 0x800000d0 在 ROB 提交项信号中被观察到

- `cycle=9106` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000d0`（stage=rob_commit match=exact）
- `cycle=9107` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000d0`（stage=rob_commit match=exact）
- `cycle=9108` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000d0`（stage=rob_commit match=exact）
- `cycle=9109` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000d0`（stage=rob_commit match=exact）
- `cycle=9110` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000d0`（stage=rob_commit match=exact）
- `cycle=9111` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000d0`（stage=rob_commit match=exact）
- `cycle=9112` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000d0`（stage=rob_commit match=exact）
- `cycle=9113` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x800000d0`（stage=rob_commit match=exact）

说明：`io_commits_info_0_*` 是 ROB head 提交项的持续信号（`commit_v` 在 cycles 9106..9121 为高），不能单独当作退休完成；正式提交以 cycle 9146 的 `io_commits_commitValid_0`、`commit_w` 与 `difftest_commit_valid` 同时为 1 为准。

### W2 目标加载指令 0x800000d0 在 cycle 9146 正式提交，写入 x18/s2

- `cycle=9146` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_commitValid_0` = `0x1`（ROB commit valid）
- `cycle=9146` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_commit_w` = `0x1`（ROB commit write）
- `cycle=9146` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_rfWen` = `0x1`（ROB commit info integer write enable）
- `cycle=9146` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.difftest_commit_valid` = `0x1`（difftest commit valid）
- `cycle=9146` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.difftest_commit_pc` = `0x800000d0`（retired PC）
- `cycle=9146` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.difftest_commit_instr[31:0]` = `0x00053903`（ld s2,0(a0)）
- `cycle=9146` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.difftest_commit_rfwen` = `0x1`（integer register write enable）
- `cycle=9146` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.difftest_commit_wdest[7:0]` = `0x12`（architectural rd=18 (s2)）
- `cycle=9146` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.difftest_commit_robIdx` = `0x63`（ROB index 99）
- `cycle=9146` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.difftest_commit_isLoad` = `0x1`（load instruction）

### W3 cycle 9145 ROB writeback port 22 将 0x2222222222222222 写回物理寄存器 107

- `cycle=9145` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_writeback_22_valid` = `0x1`（writeback valid）
- `cycle=9145` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_writeback_22_bits_intWen` = `0x1`（integer write enable）
- `cycle=9145` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_writeback_22_bits_pdest[7:0]` = `0x6b`（physical destination 107）
- `cycle=9145` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_writeback_22_bits_robIdx_value` = `0x63`（ROB index 99）
- `cycle=9145` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_writeback_22_bits_data_0[63:0]` = `0x2222222222222222`（writeback data）
- `cycle=9145` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_dataPath.intRegFilePart0..3.io_writePorts_7_wen` = `0x1`（all four 16-bit parts write）
- `cycle=9145` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_dataPath.intRegFilePart0..3.io_writePorts_7_addr[6:0]` = `0x6b`（physical register 107）
- `cycle=9145` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_dataPath.intRegFilePart0..3.io_writePorts_7_data[15:0]` = `0x2222`（each 16-bit part; composed phys107=0x2222222222222222）

### W4 物理寄存器 107 在 cycle 9146 读出 0x2222222222222222，与日志 L69/L197 一致

- `cycle=9146` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_dataPath.intRegFilePart0..3.io_debug_all_rdata_107[15:0]` = `0x2222/0x2222/0x2222/0x2222`（combined phys107=0x2222222222222222 (s2)）
- `run/runs/gvma_addr_sel-nemu/emu.log` L69 = `commit pc 00000000800000d0 inst 00053903 wen 1 dst 18 data 2222222222222222 idx 063 (02)`（commit trace）
- `run/runs/gvma_addr_sel-nemu/emu.log` L197 = `s2 different at pc = 0x0080000112, right = 0x3333333333333333, wrong = 0x2222222222222222`（difftest mismatch）

### W5 目标 PC 与反汇编指令对应

- `cycle=9146` `disasm` = `00053903`（ld	s2,0(a0)）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x800000d0 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/gvma_addr_sel.disasm: 800000d0:	00053903          	ld	s2,0(a0) |
| C4 target_pc_in_waveform | `pass` | 目标 PC 0x800000d0 在 ROB commit item 信号中于 cycles 9106..9113 持续可见，并在 cycle 9146 由 difftest_commit_valid 正式 retire |
| C5 trap_mepc_matches_target | `unknown` | 该 issue 为 difftest mismatch（s2 寄存器值错误），不是 trap/异常路径；波形中无对应 trap CSR 更新，本项不适用并保留 unknown，不构成矛盾 |
| C6 reported_actual_matches_waveform | `pass` | 波形直接观测到目标加载 0x800000d0 (instr=0x00053903, ld s2,0(a0)) 于 cycle 9146 正式提交（difftest_commit_valid=1, io_commits_commitValid_0=1, io_commits_info_0_commit_w=1, io_commits_info_0_rfWen=1, wdest=18/s2, robIdx=99, isLoad=1）；其写回数据来自 cycle 9145 ROB writeback port 22（pdest=107, robIdx=99, intWen=1, data=0x2222222222222222），intRegFilePart0..3 于 cycle 9145 向物理寄存器 107 写入每个 16-bit 分片 0x2222，cycle 9146 读出 0x2222222222222222，与日志 L69 及 issue mismatch wrong=0x2222222222222222 完全一致 |
| C7 uart_matches_run_result | `unknown` | 该 issue 为 difftest mismatch，无自检 RESULT 行或波形 UART 信号不可用，保留 unknown，不构成矛盾 |

### 未验证项

- C5 trap_mepc_matches_target: 该 issue 为 difftest mismatch（寄存器值错误），不经过 trap/异常路径；波形无对应 trap CSR 更新，本项不适用并保留 unknown，不构成矛盾
- C7 uart_matches_run_result: 该 issue 无自检 RESULT 行，波形 UART 无对应输出，保留 unknown，不构成矛盾
- 自动脚本完成确定性核对；完整 TLB refill 逐级因果链未在波形中逐级打点，由 RTL 源码与日志 L11-L21 REF walk 交叉印证

## 微架构证据与 Chisel 来源

- 目标指令：`0x800000d0: 00053903 ld s2,0(a0)`，由 `a0=0x8000c000` 读取 guest-physical 映射页；在 cycle 9145 通过 22 号 ROB writeback 端口将 `0x2222222222222222` 写回物理寄存器 107，cycle 9146 正式提交并写回 `x18/s2`。
- 该值与 `run/runs/gvma_addr_sel-nemu/emu.log` L69 的提交轨迹 `commit pc 00000000800000d0 inst 00053903 wen 1 dst 18 data 2222222222222222 idx 063 (02)` 一致，也与 L197 的 difftest wrong 值 `0x2222222222222222` 一致。
- 日志 L11-L21 的 L1 TLB refill probe 显示：`vpn=0x8000c, DUT ppn=0x8000d, REF ppn=0x8000e, s2xlate=2 (onlyStage2)`，`Mismatch: REF ppn 0x8000e != DUT ppn 0x8000d (diff = 0x3)`；说明 L1 TLB 重填时走了旧的 non-leaf 页表缓存。后续 `0x80000112: 00649463 bne s1,t1,8000011a` 是程序检查 `s2` 的位置（ABORT PC 0x80000112），不是目标加载 PC。
- Chisel 来源（RTL commit `42f87803d10bc21bbc5df2807a2fc07db6c9dc89`）：
  - `src/main/scala/xiangshan/backend/rob/RobBundles.scala:104-197`：`RobCommitEntryBundle` 包含 `commit_v`、`commit_w`、`rfWen`、`debug_instr`、`basicDebug` 等字段，对应波形中的 `io_commits_info_0_*` 与 `difftest_commit_*`。
  - `src/main/scala/xiangshan/backend/regfile/Regfile.scala:20-135,240-285`：`RfWritePort` 的 `wen/addr/data` 与按 `splitNum` 切分的寄存器堆写端口，对应波形中的 `intRegFilePart0..3.io_writePorts_7_*`（本设计 4 个 16-bit 分片拼成 64 位物理寄存器）。
  - `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:1215-1256`：`hfence.gvma` 的地址限定分支（`Fence.scala:71` 将 `imm(4,0)===0.U` 赋给 `bits.rs1`，因此 `bits.rs1` 为高表示 `rs1==x0`，`otherwise` 为 `rs1!=x0` 分支）只更新 `l0v` 与 `spv`，未更新 `l1v`/`l2v`；因此仅清 L0 叶/大页缓存，L1 TLB refill 仍命中旧的 L1/L2 non-leaf 条目。

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- wavekit 0.8.3 解析 1,803,794,501 bytes 完整 VCD；按 TOP.clock posedge 采样 196 个时钟周期（cycles 8956..9151，time 17912..18302）。
- 关键窗口由 72 个显式信号派生，包含 ROB commit/writeback、difftest commit、UART、CSR/HCSR，以及 intRegFilePart0..3 写端口与物理寄存器 107 读出。
- 目标指令 0x800000d0: 00053903 ld s2,0(a0) 在 cycle 9146 正式提交；cycle 9145 ROB writeback port 22 与寄存器堆写端口给出 0x2222222222222222，直接对应日志 L69 与 L197 的 wrong 值。
- Chisel 来源（commit 42f87803d10bc21bbc5df2807a2fc07db6c9dc89）：src/main/scala/xiangshan/backend/rob/RobBundles.scala:104-197（RobCommitEntryBundle: commit_v/commit_w/debug_instr/rfWen）、src/main/scala/xiangshan/backend/regfile/Regfile.scala:20-135,240-285（RfWritePort wen/addr/data 与 splitNum 寄存器堆）、src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:1215-1256（地址限定 hfence.gvma 仅更新 l0v/spv，未清 l1v/l2v）。
