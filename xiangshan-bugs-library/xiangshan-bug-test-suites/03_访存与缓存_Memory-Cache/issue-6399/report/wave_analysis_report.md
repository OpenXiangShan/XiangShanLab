# #6399 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x8000105c`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/t_min.elf-nemu_window.vcd`（cycles `8584..8845`）
- 完整波形：`run/wave_full/t_min.elf-nemu.vcd`（1,740,713,174 bytes，SHA256 `99a1356cf2d489c0297801b6a17981a9bede392c720ed920d07657f4cd60c35d`；用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`sb	sp,-1918(t6)`

## 覆盖范围

- 程序：t_min.elf
- 时间窗口：cycles `8584..8845`，time `17168..17690`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序
- 自动脚本只读取有限的 PC/CSR/UART 信号，未证明完整流水线因果链
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### W1 目标 PC 0x8000105c 在波形中被观察到

- `cycle=8734` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x8000105c`（stage=rob_commit match=exact）
- `cycle=8735` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x8000105c`（stage=rob_commit match=exact）
- `cycle=8736` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x8000105c`（stage=rob_commit match=exact）
- `cycle=8737` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x8000105c`（stage=rob_commit match=exact）
- `cycle=8738` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x8000105c`（stage=rob_commit match=exact）
- `cycle=8739` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x8000105c`（stage=rob_commit match=exact）
- `cycle=8740` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x8000105c`（stage=rob_commit match=exact）
- `cycle=8741` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x8000105c`（stage=rob_commit match=exact）
- `cycle=8783` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_6_debug_pc[49:0]` = `0x8000105c`（stage=rob_commit match=exact）
- `cycle=8784` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_6_debug_pc[49:0]` = `0x8000105c`（stage=rob_commit match=exact）
- `cycle=8785` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x8000105c`（stage=rob_commit match=exact）
- `cycle=8786` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x8000105c`（stage=rob_commit match=exact）

### W2 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8763` `csr.mcause,mepc,mstatus,privilegeMode` = `hstatus=0x200000000, mcause=0x7, mepc=0x8000102c, mstatus=0x8000040a00286700, mtvec=0x80001000, privilegeMode=0x3, sstatus=0x8000000200086700, stvec=0x80001014, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=8797` `csr.mepc` = `hstatus=0x200000000, mcause=0x7, mepc=0x80001030, mstatus=0x8000040a00286700, mtvec=0x80001000, privilegeMode=0x3, sstatus=0x8000000200086700, stvec=0x80001014, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=8841` `csr.mepc,mstatus,privilegeMode` = `hstatus=0x200000000, mcause=0x7, mepc=0x8000105c, mstatus=0x8000040a00286700, mtvec=0x80001000, privilegeMode=0x3, sstatus=0x8000000200086700, stvec=0x80001014, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`

### W4 目标 PC 与反汇编指令对应

- `cycle=8734` `disasm` = `882f8123`（sb	sp,-1918(t6)）

### W5 人工复核：VLS exception redirect 被改为 flushAfter，旧异常记录未自清

- `cycle=8759` `TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.io_redirect_bits_isVlsException` = `1`（`io_redirect_valid=1, isVlsException=1, level=1(flush), robIdx=144`）
- `cycle=8760` `TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_redirect_next_bits_r_level` = `0`（MemBlock 寄存后的 redirect: valid=1, level=0(flushAfter), robIdx=144）
- `cycle=8760` `TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_lsq.storeQueue.exceptionBuffer.io_redirect_bits_level` = `0`（StoreExceptionBuffer 接收到 level=0(flushAfter)、robIdx=144 的 redirect）
- `cycle=8760` `TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_lsq.storeQueue.exceptionBuffer.req_valid` = `1`（旧记录 req_uop_robIdx_value=144、req_fullva=0x0 持续保持到 cycle 8844）

### W6 人工复核：新标量 store fault 记录到达但未被选中，最终 mtval 被旧记录污染

- `cycle=8830` `TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_lsq.storeQueue.exceptionBuffer.s2_valid_1` = `1`（`s2_req_1_uop_robIdx_value=155, s2_req_1_fullva=0x917af882bf507110`）
- `cycle=8838` `TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_lsq.storeQueue.exceptionBuffer.io_redirect_bits_level` = `1`（标量 fault redirect: level=1(flush), robIdx=155；旧 robIdx=144 更老，不满足 needFlush 的 isAfter 条件）
- `cycle=8841` `TOP.SimTop.endpoint.csr.io_bits_mtval[63:0]` = `0x0`（同拍 CSR 快照 mcause=0x7、mepc=0x8000105c、mtval=0x0；exceptionBuffer.io_exceptionAddr_vaddr=0x0）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x8000105c 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/t_min.disasm: 8000105c:	882f8123          	sb	sp,-1918(t6) |
| C4 target_pc_in_waveform | `pass` | 在 49 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `pass` | 在 cycle 8841 观察到 mcause=0x7, mepc=0x8000105c |
| C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：mcause=0x7, mtval=0x0 |
| C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- t_min.elf-nemu C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- 自动脚本完成确定性核对；完整因果解释仍需按 07-wavekit-instruction-trace.md 人工复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
