# #6482 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80001040`
- 运行记录：`run/runs/001_unit__to__unit.elf-nemu/emu.log`
- 程序：`001_unit__to__unit.elf`
- EMU / 配置：`artifacts/emulator/emu-5d393413277b3fab3043be145a1d48710586babf`（RTL `5d393413277b3fab3043be145a1d48710586babf`，`DefaultConfig`，1 core）；参考模型：`artifacts/references/ready-nemu.so`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/001_unit__to__unit.elf-nemu_window.vcd`（cycles `8730..8994`）
- 完整波形：`run/wave_full/001_unit__to__unit.elf-nemu.vcd`（1,780,712,090 bytes，SHA256 `c0a20d21b30b0b145d95e8beff0377db3c58d1c304fa1fb0541b478c31afeb34`；用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`vle8.v	v24,(t6)`

## 覆盖范围

- 程序：`001_unit__to__unit.elf`
- 时间窗口：cycles `8730..8994`，time `17460..17988`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序（`reproduce_elf.zip` 共含 98 个 ELF 组合），未逐一运行全部 98 个程序
- 未运行完整 RISC-V 指令集合规套件
- 自动脚本只读取有限的 PC/CSR/UART 信号；完整因果链已在 workplace 的完整波形中人工复核，但交付的关键窗口 VCD 只包含派生时选定的 40 个信号
- 关键窗口为选定信号的派生 VCD；完整波形位于 `run/wave_full/` 且不随 deliver 交付

## 关键事件

### W1 目标 PC 0x80001040 在波形中被观察到

- `cycle=8880` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80001040`（stage=rob_commit match=exact）
- `cycle=8881` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80001040`（stage=rob_commit match=exact）
- `cycle=8882` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80001040`（stage=rob_commit match=exact）
- `cycle=8883` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80001040`（stage=rob_commit match=exact）
- `cycle=8884` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80001040`（stage=rob_commit match=exact）
- `cycle=8885` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80001040`（stage=rob_commit match=exact）
- `cycle=8886` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80001040`（stage=rob_commit match=exact）
- `cycle=8887` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]` = `0x80001040`（stage=rob_commit match=exact）
- `cycle=8919` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80001040`（stage=rob_commit match=exact）
- `cycle=8920` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80001040`（stage=rob_commit match=exact）
- `cycle=8921` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80001040`（stage=rob_commit match=exact）
- `cycle=8922` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x80001040`（stage=rob_commit match=exact）

### W2 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8899` `csr.mcause,mepc,mstatus,mtval` = `hstatus=0x200000000, mcause=0x5, mepc=0x80001038, mstatus=0x8000040a00287ea2, mtval=0x4, mtvec=0x80001000, privilegeMode=0x3, sstatus=0x8000000200086622, stvec=0x80001010, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=8931` `csr.mepc` = `hstatus=0x200000000, mcause=0x5, mepc=0x8000103c, mstatus=0x8000040a00287ea2, mtval=0x4, mtvec=0x80001000, privilegeMode=0x3, sstatus=0x8000000200086622, stvec=0x80001010, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=8982` `csr.mepc,mstatus` = `hstatus=0x200000000, mcause=0x5, mepc=0x80001040, mstatus=0x8000040a00287ea2, mtval=0x4, mtvec=0x80001000, privilegeMode=0x3, sstatus=0x8000000200086622, stvec=0x80001010, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`

### W4 目标 PC 与反汇编指令对应

- `cycle=8880` `disasm` = `020f8c07`（vle8.v	v24,(t6)）

### W5 人工复核：VLS exception redirect 被改为 flushAfter，旧 load 异常记录未自清

- `cycle=8886` `TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_lsq.io_ldvecFeedback_0_valid` = `1`（robIdx=56 (0x38), vaddr=0x4, feedback=FLUSH；同拍 `exceptionBuffer.io_req_3_valid=1, robIdx=56, fullva=0x4`）
- `cycle=8888` `TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_lsq.loadQueue.exceptionBuffer.req_valid` = `1`（旧记录 `req_uop_robIdx_value=56 (0x38), req_fullva=0x4, io_exceptionAddr_vaddr=0x4`）
- `cycle=8895` `TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.io_redirect_bits_isVlsException` = `1`（`io_redirect_valid=1, isVlsException=1, level=1(flush), robIdx=56`）
- `cycle=8896` `TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_lsq.loadQueue.exceptionBuffer.io_redirect_bits_level` = `0`（MemBlock 寄存后的 redirect 为 `level=0(flushAfter), robIdx=56`，LoadExceptionBuffer 无法 self-flush 同 robIdx 旧记录）
- `cycle=8899` `TOP.SimTop.endpoint.csr.io_bits_mtval[63:0]` = `0x4`（首次 fault 的 CSR 快照：`mcause=0x5, mepc=0x80001038, mtval=0x4`）

### W6 人工复核：新 RVV load fault 记录到达但未被选中，最终 mtval 被旧记录污染

- `cycle=8969` `TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_lsq.io_ldvecFeedback_0_valid` = `1`（robIdx=61 (0x3d), vaddr=0x8, feedback=FLUSH；同拍 `exceptionBuffer.io_req_3_valid=1, robIdx=61, fullva=0x8`）
- `cycle=8970` `TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_lsq.loadQueue.exceptionBuffer.req_uop_robIdx_value` = `0x38`（已选 req 仍为旧记录 `robIdx=56, req_fullva=0x4, io_exceptionAddr_vaddr=0x4`，新记录 `robIdx=61/fullva=0x8` 未被 `selectOldest` 选中）
- `cycle=8978` `TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.io_redirect_bits_isVlsException` = `1`（`io_redirect_valid=1, isVlsException=1, level=1(flush), robIdx=61`）
- `cycle=8979` `TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_lsq.loadQueue.exceptionBuffer.io_redirect_bits_level` = `0`（redirect 被改写为 `level=0(flushAfter), robIdx=61`；旧 robIdx=56 更老，不满足 `needFlush` 的 `isAfter` 条件）
- `cycle=8982` `TOP.SimTop.endpoint.csr.io_bits_mtval[63:0]` = `0x4`（第二次 fault 的 CSR 快照：`mcause=0x5, mepc=0x80001040, mtval=0x4`；NEMU 期望 `right=0x8`）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | `reproduced=true` 且 `is_rtl_bug=true`，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC `0x80001040` 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 `case/programs/disasm/001_unit__to__unit.disasm`: `80001040: 020f8c07 vle8.v v24,(t6)` |
| C4 target_pc_in_waveform | `pass` | 在 23 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `pass` | 在 cycle 8982 观察到 `mcause=0x5, mepc=0x80001040` |
| C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：`mcause=0x5, mepc=0x80001040, mtval=0x4`；NEMU 为 `mtval=0x8` |
| C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- C7 `uart_matches_run_result`: 无自检 RESULT 行或波形 UART 信号不可用

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 自动 wavekit 分析（C1-C7）给出 `bug_consistency=consistent`（`confidence=high`）：C1-C6 均为 pass，仅 C7 因本 issue 使用 NEMU difftest 且无 RESULT 自检行而为 unknown。
- C7 unknown 不构成矛盾：C6 已把波形 CSR 的 `mtval=0x4` 与运行日志 `wrong=0x4` 以及 NEMU `right=0x8` 直接对齐。
- 人工复核在完整波形中追踪 `LoadExceptionBuffer`：首次 fault 记录 `robIdx=56/fullva=0x4` 在 cycle 8895 收到 `level=1(flush)` redirect，cycle 8896 被 MemBlock 改写为 `level=0(flushAfter)`，因同 robIdx 不满足 `RobPtr.needFlush` 的 self-flush 条件而残留；cycle 8969 第二次 fault 的 `robIdx=61/fullva=0x8` 记录到达后，`selectOldest` 仍选中更老的 `robIdx=56`，最终 cycle 8982 CSR 锁存 `mcause=0x5, mepc=0x80001040, mtval=0x4`。
- 关键窗口 `run/wave/001_unit__to__unit.elf-nemu_window.vcd` 为选定信号派生窗口（cycles 8730..8994），包含两次 trap 的 CSR 变化；`LoadExceptionBuffer` 内部信号仅保留在 workplace 的完整波形 `run/wave_full/001_unit__to__unit.elf-nemu.vcd` 中，不进入 deliver。
