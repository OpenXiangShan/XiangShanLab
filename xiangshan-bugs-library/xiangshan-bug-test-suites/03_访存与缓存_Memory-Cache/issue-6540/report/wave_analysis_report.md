# #6540 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x26f6`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/id_0_1043.elf-nemu_window.vcd`（cycles `13902..14458`）
- 完整波形：`run/wave_full/id_0_1043.elf-nemu.vcd`（分析/报告完成后已清理完整波形，仅保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`fsd	fs10,-24(t3)`

## 覆盖范围

- 程序：id_0_1043.elf
- 时间窗口：cycles `13902..14458`，time `27804..28916`
- 已读取信号数：40

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序
- 自动脚本只读取有限的 PC/CSR/UART 信号；StoreExceptionBuffer 因果链已针对同一 SHA256 的完整波形人工复核，交付窗口 VCD 只包含 40 个选定信号
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留清理元数据，不随 deliver 交付

## 关键事件

### W1 目标 PC 0x26f6 在波形中被观察到

- `cycle=14440` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x26f6`（stage=rob_commit match=exact）
- `cycle=14441` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x26f6`（stage=rob_commit match=exact）
- `cycle=14442` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x26f6`（stage=rob_commit match=exact）
- `cycle=14443` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x26f6`（stage=rob_commit match=exact）
- `cycle=14444` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x26f6`（stage=rob_commit match=exact）
- `cycle=14445` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x26f6`（stage=rob_commit match=exact）
- `cycle=14446` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x26f6`（stage=rob_commit match=exact）
- `cycle=14447` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x26f6`（stage=rob_commit match=exact）
- `cycle=14448` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x26f6`（stage=rob_commit match=exact）

### W2 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=9929` `csr.mstatus,privilegeMode,scause,sstatus,stval` = `hstatus=0x200000000, mstatus=0x8000000a00006600, mtvec=0x800001a8, privilegeMode=0x1, satp=0x8000000000080006, scause=0xc, sepc=0x2668, sstatus=0x8000000200006600, stval=0x2668, stvec=0xffffffffffe00230, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=12007` `csr.mstatus,privilegeMode,scause,sepc,sstatus,stval` = `hstatus=0x200000000, mstatus=0x8000000a00006600, mtvec=0x800001a8, privilegeMode=0x1, satp=0x8000000000080006, scause=0xd, sepc=0x26c8, sstatus=0x8000000200006600, stval=0x101c6, stvec=0xffffffffffe00230, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=14052` `csr.mstatus,privilegeMode,scause,sepc,sstatus,stval` = `hstatus=0x200000000, mstatus=0x8000000a00006600, mtvec=0x800001a8, privilegeMode=0x1, satp=0x8000000000080006, scause=0xf, sepc=0x26d8, sstatus=0x8000000200006600, stval=0x10020, stvec=0xffffffffffe00230, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`
- `cycle=14454` `csr.mstatus,privilegeMode,sepc,sstatus` = `hstatus=0x200000000, mstatus=0x8000000a00006600, mtvec=0x800001a8, privilegeMode=0x1, satp=0x8000000000080006, scause=0xf, sepc=0x26f6, sstatus=0x8000000200006600, stval=0x10020, stvec=0xffffffffffe00230, vsscratch=0xbe379150a9e1d836, vsstatus=0x200000000`

### W4 W4 人工复核：目标指令物理地址与 S-mode 虚拟地址对应

- `cycle=0` `disasm` = `ffae3427`（ELF 物理地址 800026f6: ffae3427 fsd fs10,-24(t3)，运行时 S-mode satp=0x8000000000080006 将其映射为虚拟地址 0x26f6）
- `cycle=14440` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_5_debug_pc[49:0]` = `0x26f6`（ROB commit debug_pc=0x26f6，与反汇编 0x800026f6 对应）

### W5 W5 人工复核：首次 vector store fault 的 VLS exception redirect 被改为 flushAfter，旧异常记录未自清

- `cycle=14039` `TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_lsq.storeQueue.exceptionBuffer.io_storeAddrIn_5_valid` = `1`（vector store fault 记录到达 StoreExceptionBuffer：io_storeAddrIn_5_valid=1, robIdx=34, fullva=0x10020）
- `cycle=14041` `TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_lsq.storeQueue.exceptionBuffer.req_fullva[63:0]` = `0x10020`（ExceptionBuffer 选中旧记录 req_valid=1, req_uop_robIdx_value=34, req_fullva=0x10020, io_exceptionAddr_vaddr=0x10020）
- `cycle=14048` `TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.io_redirect_bits_isVlsException` = `1`（MemBlock 收到 VLS exception redirect：io_redirect_valid=1, robIdx=34, isVlsException=1, level=1(flush)）
- `cycle=14049` `TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_redirect_next_bits_r_level` = `0`（MemBlock 寄存后的 redirect 被改写为 level=0(flushAfter), robIdx=34；StoreExceptionBuffer.io_redirect_bits_level=0，无法 self-flush 同一 robIdx=34 的旧记录）
- `cycle=14052` `TOP.SimTop.endpoint.csr.io_bits_stval[63:0]` = `0x10020`（首次 fault CSR 锁存 scause=0xf, sepc=0x26d8, stval=0x10020）

### W6 W6 人工复核：新 scalar store fault 记录到达但未被选中，最终 stval 被旧记录污染

- `cycle=14388` `TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_lsq.storeQueue.exceptionBuffer.io_storeAddrIn_1_valid` = `1`（新 scalar store fault 记录到达 StoreExceptionBuffer：io_storeAddrIn_1_valid=1, robIdx=157, fullva=0x600fa）
- `cycle=14450` `TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.io_redirect_valid` = `1`（第二次 scalar fault redirect：io_redirect_valid=1, robIdx=157, isVlsException=0, level=1(flush)）
- `cycle=14451` `TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_lsq.storeQueue.exceptionBuffer.req_uop_robIdx_value[7:0]` = `0x22`（ExceptionBuffer 收到 robIdx=157, level=1(flush) redirect，且 s2_req_1_uop_robIdx_value=157, s2_req_1_fullva=0x600fa；但 req_valid 仍选中更老的 robIdx=34/fullva=0x10020）
- `cycle=14454` `TOP.SimTop.endpoint.csr.io_bits_stval[63:0]` = `0x10020`（第二次 fault CSR 锁存 scause=0xf, sepc=0x26f6, stval=0x10020；NEMU 期望 stval=0x600fa）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x26f6（S-mode 运行时虚拟地址，对应反汇编物理地址 0x800026f6）来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/id_0_1043.disasm: 800026f6: ffae3427 fsd fs10,-24(t3)；ELF 物理地址 0x800026f6 在 Sv39 S-mode（satp=0x8000000000080006）下映射为运行时虚拟地址 0x26f6 |
| C4 target_pc_in_waveform | `pass` | 在 9 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `pass` | 在 cycle 14454 观察到 scause=0xf, sepc=0x26f6 |
| C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：scause=0xf、sepc=0x26f6、stval=0x10020；issue/日志中的 sepc=0x800026f6 为 ELF 物理地址记法，运行时 S-mode 虚拟地址为 0x26f6，stval=0x10020 与日志 wrong 一致（NEMU right=0x600fa） |
| C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- id_0_1043.elf-nemu C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- 自动脚本完成确定性核对；C3/C6 的 S-mode 虚拟地址与物理地址映射已人工复核，完整流水线因果链仍按 07-wavekit-instruction-trace.md 复核

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 自动 wavekit 分析（C1-C7）的 C3/C6 因 issue 文本使用 ELF 物理地址 0x800026f6、波形使用 S-mode 运行时虚拟地址 0x26f6 而误判；人工复核地址映射与 CSR 后，最终 bug_consistency=consistent（confidence=high），C1-C6 均为 pass，仅 C7 因无 RESULT 自检行而为 unknown。
- C7 unknown 不构成矛盾：C6 已把波形 CSR 的 scause=0xf、sepc=0x26f6、stval=0x10020 与运行日志 wrong=0x10020 以及 NEMU right=0x600fa 直接对齐。
- 地址映射：反汇编中的 ELF 物理地址 0x800026f6（fsd fs10,-24(t3)）在 S-mode Sv39（satp=0x8000000000080006）下运行时虚拟地址为 0x26f6，因此 ROB/sepc 波形观察到 0x26f6；stval 为当前 faulting virtual address，期望 0x600fa，DUT 残留 0x10020。
- 人工复核在完整波形中追踪 StoreExceptionBuffer：首次 vector store fault 记录 robIdx=34/fullva=0x10020 在 cycle 14048 收到 level=1(flush) VLS redirect，cycle 14049 被 MemBlock 改写为 level=0(flushAfter)，因同 robIdx 不满足 RobPtr.needFlush 的 self-flush 条件而残留；cycle 14388 第二次 scalar store fault 的 robIdx=157/fullva=0x600fa 记录到达后，selectOldest 仍选中更老的 robIdx=34，最终 cycle 14454 CSR 锁存 stval=0x10020。
- 本次重跑完整波形 SHA256=f956826d250eb785e31cf2492523abb8a5254314c4637d34eac7cfadb1a17872，与已有完整波形一致，因此上述人工复核对应同一份波形字节。
- 关键窗口 run/wave/id_0_1043.elf-nemu_window.vcd 为选定 40 个信号派生窗口（cycles 13902..14458），包含两次 trap 的 CSR 变化；StoreExceptionBuffer 内部信号仅保留在 workplace 的完整波形 run/wave_full/id_0_1043.elf-nemu.vcd 中（分析后已清理），不进入 deliver。
