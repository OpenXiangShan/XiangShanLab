# #7261 波形分析

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x800000cc`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/repro_sstateen0.bin-selfcheck_window.vcd`（cycles `8234..8985`）
- 完整波形：`run/wave_full/repro_sstateen0.bin-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 反汇编指令：`csrrsi	x0,sstateen0,1`

## 覆盖范围

- 程序：repro_sstateen0.bin
- 时间窗口：cycles `8234..8985`，time `16468..17970`
- 已读取信号数：90
- 深度分析覆盖：目标 PC 的取指/译码/执行事件、CSR 读写端口（`csrMod.io_in_bits_*`、`csrMod.io_out_bits_*`）、`sstateen0`/`hstateen0`/`mstateen0` 内部寄存器与读掩码、trap CSR 快照、UART 输出。

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序 repro_sstateen0.bin
- 未覆盖整条流水线全部控制/数据信号；深度分析聚焦目标 PC、CSR 读写端口、sstateen0/hstateen0/mstateen0 寄存器、trap CSR 快照与 UART
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### W1 目标 PC 0x800000cc 在波形中被观察到

- `cycle=8384` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_3_bits_pc_addr[48:0]` = `0x40000066`（stage=ibuffer match=halfword）
- `cycle=8385` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_3_bits_pc_addr[48:0]` = `0x40000066`（stage=ibuffer match=halfword）
- 其余 10 条目标 PC 事件见 report/wave_analysis.json:findings[W1].evidence

### W2 约在目标指令窗口内观察到 trap/CSR 状态更新

- `cycle=8685` `csr.hstatus,mstatus,scause,sepc,sstatus,virtMode` = `hstatus=0x200000180, mepc=0x80000094, mstatus=0xa00000180, mtvec=0x80000254, privilegeMode=0x1, scause=0xa, sepc=0x800000e0, sstatus=0x200000100, stvec=0x800000f0, vsscratch=0x405821a45fe87fb5, vsstatus=0x200000000`（）

### W3 波形 UART 输出与运行日志结果行进行了一致性比对

- `cycle=21683` `TOP.SimTop.difftest_uart_out` = `RESULT:  pre=0000000000000000 vs=0000000000000000 post=0000000000000001 hstateen=8000000000000000 mstateen=8000000000000001 scause=000000000000000A sepc=00000000800000E0 BUG_REPRODUCED`（uart_matches_run_result）

### W4 目标 PC 与反汇编指令对应

- `cycle=8384` `disasm` = `10c0e073`（csrrsi	x0,sstateen0,1）

### W5 VS 模式执行目标指令 csrrsi sstateen0,1 时，CSR 写使能与 wdata=1 到达 sstateen0，共享 backing register reg_C 由 0 更新为 1，而读掩码 regOut_C 仍为 0

- `cycle=8645` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.io_in_bits_valid` = `0x1`（VS 模式 CSR 请求 valid=1）
- `cycle=8645` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.io_in_bits_wen` = `0x1`（写使能 wen=1）
- `cycle=8645` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.io_in_bits_addr[11:0]` = `0x10c`（CSR 地址 sstateen0）
- `cycle=8645` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.io_in_bits_src[63:0]` = `0x1`（csrsi 立即数 1）
- `cycle=8645` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.io_status_privState_V` = `0x1`（privState.isVirtual=1（VS 模式））
- `cycle=8646` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.sstateen0.w_wen` = `0x1`（sstateen0 写使能）
- `cycle=8646` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.sstateen0.w_wdata[63:0]` = `0x1`（写入数据 bit0=1）
- `cycle=8646` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.sstateen0.fromHstateen0_C` = `0x0`（hstateen0.C=0，按规范 sstateen0.C 在 VS 下应为只读 0）
- `cycle=8646` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.sstateen0.fromMstateen0_C` = `0x1`（mstateen0.C=1）
- `cycle=8646` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.sstateen0.reg_C` = `0x0`（写前共享 reg.C=0）
- `cycle=8647` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.sstateen0.reg_C` = `0x1`（写后共享 reg.C 变为 1（写路径未按 hstateen0 掩码））
- `cycle=8647` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.sstateen0.regOut_C` = `0x0`（读路径 regOut 仍被 hstateen0.C=0 掩码为 0）

### W6 VS 随后在 0x800000d0 读取 sstateen0 时返回 0（regOut_C=0），尽管共享 reg_C 已为 1；证明读路径掩码正常、缺陷在写路径泄漏

- `cycle=8657` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.io_in_valid` = `0x1`（VS 模式 CSR 读请求 valid=1）
- `cycle=8657` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.io_in_bits_ren` = `0x1`（读使能 ren=1）
- `cycle=8657` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.io_in_bits_addr[11:0]` = `0x10c`（CSR 地址 sstateen0）
- `cycle=8657` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.io_out_bits_rData[63:0]` = `0x0`（VS 读回 0）
- `cycle=8657` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.sstateen0.rdata[31:0]` = `0x0`（sstateen0 rdata=0）
- `cycle=8657` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.sstateen0.regOut_C` = `0x0`（regOut_C=0（hstateen0.C=0 掩码））
- `cycle=8657` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.sstateen0.reg_C` = `0x1`（共享 reg_C 已为 1）
- `cycle=8657` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.io_status_privState_V` = `0x1`（仍处于 VS 模式）

### W7 VS 执行故意 ecall 后陷阱委托回 HS，scause=0xa、sepc=0x800000e0，与报告一致；返回 HS 后 sstateen0.regOut_C 因 privState.isVirtual=0 变为 1

- `cycle=8684` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.io_status_privState_V` = `0x0`（privState.isVirtual 由 1 变 0（返回 HS））
- `cycle=8684` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.sstateen0.regOut_C` = `0x1`（HS 下 regOut 改用 mstateen0 掩码，reg.C=1 可见）
- `cycle=8685` `TOP.SimTop.endpoint.csr.io_bits_scause` = `0xa`（VS ecall 委托到 HS 的 scause）
- `cycle=8685` `TOP.SimTop.endpoint.csr.io_bits_sepc` = `0x800000e0`（故意 ecall 指令 PC）
- `cycle=8685` `TOP.SimTop.endpoint.hcsr.io_bits_virtMode` = `0x0`（virtMode=0）

### W8 HS 在 0x80000108 读取 sstateen0 得到 1，而 hstateen0 仍为 0x8000000000000000（C=0）、mstateen0 仍为 0x8000000000000001（C=1）

- `cycle=8704` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.io_out_bits_rData[63:0]` = `0x8000000000000000`（HS 读 hstateen0 返回 SE0=1,C=0）
- `cycle=8707` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.io_in_valid` = `0x1`（HS CSR 读请求 valid=1）
- `cycle=8707` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.io_in_bits_ren` = `0x1`（读使能 ren=1）
- `cycle=8707` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.io_in_bits_addr[11:0]` = `0x10c`（CSR 地址 sstateen0）
- `cycle=8707` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.io_out_bits_rData[63:0]` = `0x1`（HS 读 sstateen0 返回 bit0=1）
- `cycle=8707` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.sstateen0.rdata[31:0]` = `0x1`（sstateen0 rdata=1）
- `cycle=8707` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.sstateen0.regOut_C` = `0x1`（HS 下 regOut_C=1）
- `cycle=8707` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.sstateen0.reg_C` = `0x1`（共享 reg_C=1）
- `cycle=8707` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.hstateen0.reg_C` = `0x0`（hstateen0.C 保持 0）
- `cycle=8707` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod.mstateen0.reg_C` = `0x1`（mstateen0.C 保持 1）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x800000cc 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/repro_sstateen0.disasm: 800000cc:	10c0e073          	csrrsi	x0,sstateen0,1 |
| C4 target_pc_in_waveform | `pass` | 在 35 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `unknown` | 目标 PC 0x800000cc 是 CSR 写指令 csrrsi x0,sstateen0,1，不产生异常；窗口内唯一 trap 是紧邻的故意 VS ecall（0x800000e0），sepc=0x800000e0 与报告 actual_behavior 一致。C5 的“trap xepc==目标 PC”不适用于本案例，不构成矛盾。 |
| C6 reported_actual_matches_waveform | `pass` | 波形 CSR 值与 issue/日志报告的 RTL 实际行为一致：scause=0xa, sepc=0x800000e0 |
| C7 uart_matches_run_result | `pass` | 波形 UART 输出包含运行日志结果行 `RESULT: pre=0000000000000000 vs=0000000000000000 post=0000000000000001 hstateen=8000000000000000 mstateen=8000000000000001 scause=000000000000000A sepc=00000000800000E0 BUG_REPRODUCED` |

### 矛盾项

- 无。

### 未验证项

- C5 不适用：目标 PC 0x800000cc 为 CSR 写指令而非 trap 指令；窗口内 trap 来自故意 ecall 0x800000e0，sepc=0x800000e0 已与报告一致。
- 未覆盖整条流水线全部信号；已覆盖目标 PC、CSR 读写端口、sstateen0/hstateen0/mstateen0 寄存器、trap CSR 快照与 UART。

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 深度人工复核使用 wavekit 0.8.3 读取完整 VCD（run/wave_full/repro_sstateen0.bin-selfcheck.vcd）中的 CSR 端口与 NewCSR 内部信号；证据 cycles 8384..21683 均在窗口 8234..8985 内（UART 事件 21683 为窗口外派生事件）。
- 信号来源：csrMod 与 sstateen0/hstateen0/mstateen0 路径对应 src/main/scala/xiangshan/backend/fu/NewCSR/SupervisorLevel.scala:174-180、StateEnBundle.scala、NewCSR.scala、CSRModule.scala；trap/UART 信号来自 endpoint.csr/hcsr 与 difftest_uart_out。
