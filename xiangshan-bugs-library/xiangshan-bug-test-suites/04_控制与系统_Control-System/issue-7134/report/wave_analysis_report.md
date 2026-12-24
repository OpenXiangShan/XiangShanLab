# #7134 波形分析 · PASS

本分析使用 `wavekit` 0.8.3 解析本次运行的完整波形，按 `TOP.clock` 上升沿采样，并结合 `csrMod` 写端口、`vsstatus` 内部寄存器、CSR 读回、trap 快照与 UART 输出完成因果复核。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80000074`
- 目标指令：`csrrw	x0,vsstatus,x9`（机器码 `20049073`）
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/repro_vsstatus_sdt.bin-selfcheck_window.vcd`（cycles `8150..9289`，time `16300..18578`，92 个信号，其中 28 个 `csrMod` 内部信号）
- 文本事件摘录：`run/wave/text/repro_vsstatus_sdt.bin-selfcheck_events.txt`
- 完整波形：`run/wave_full/repro_vsstatus_sdt.bin-selfcheck.vcd`（2,586,195,263 bytes，SHA256 `d2d00a492e8410f01b95c6fbcb7f435ce071f82fb8ee0cd7e6a33ee8334ef513`，complete=true，truncated=false；仅用于分析，报告完成后清理并保留路径/字节数/SHA256/complete/purged 元数据，不进入 deliver）

## 覆盖范围与方法

- 运行：`run/runs/repro_vsstatus_sdt.bin-selfcheck/`，程序 `case/programs/bin/repro_vsstatus_sdt.bin`，EMU `artifacts/emulator/emu-3c75c53c90d86bcff671db46bfe981d3d2845c6f`（commit `3c75c53c90d86bcff671db46bfe981d3d2845c6f`，DefaultConfig，1 core，trace=vcd）。
- 波形：完整 VCD 位于 `run/wave_full/`，共 18,154 个采样周期（cycle `0..18153`）；自动脚本先定位目标 PC、trap/CSR 快照和 UART 结果，随后通过 `wave_analyze.py --_single-worker` 传入额外内部信号生成本报告使用的关键窗口。
- 内部信号层次：`TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intRegion.intExuBlock.exuALU0_AluCsrFenceLink.csr.csrMod` 下的 `vsstatus`、`henvcfg`、`menvcfg` 及 CSR 请求/响应端口。
- 关键信号包括：`csrMod.io_in_valid`、`io_in_bits_wen`、`io_in_bits_ren`、`io_in_bits_addr[11:0]`、`io_in_bits_wdata[63:0]`、`io_out_valid`、`io_out_bits_rData[63:0]`、`io_out_bits_regOut[63:0]`、`io_status_privState_PRVM[1:0]`、`io_status_privState_V`；`vsstatus.w_wen`、`w_wdata[63:0]`、`reg_SDT`、`regOut_SDT`、`reg_SIE`、`regOut_SIE`、`henvcfg_DTE`、`menvcfg_DTE`、`rdata[63:0]`、`isVirtMode`；以及 `henvcfg.reg_DTE`/`regOut_DTE`/`w_wen`/`w_wdata` 和 `menvcfg.reg_DTE`/`regOut_DTE`/`w_wen`/`w_wdata`。

## 关键因果证据

### W1 / W4 目标指令在波形中执行，并与反汇编对应

- `cycle=8300` 目标 PC `0x80000074` 出现在 ibuffer/decode 路径；decode 阶段在 cycle `8318..` 观察到同一 PC。
- 反汇编 `case/programs/disasm/repro_vsstatus_sdt.disasm:80000074` 为 `20049073: csrrw x0,vsstatus,x9`，与目标 PC 一致。

### W5 R0：henvcfg.DTE=0 时写 vsstatus 仍把内部 reg.SDT 与 reg.SIE 同时锁存为 1

1. `cycle=8536`：`csrMod.io_in_valid=1`、`io_in_bits_wen=1`、`io_in_bits_addr=0x200`（vsstatus），CSR 端口接受写。
2. `cycle=8537`：`csrMod.vsstatus.w_wen=1`，`vsstatus.w_wdata=0x01000002`（bit24 SDT=1，bit1 SIE=1）。
3. `cycle=8538`：`csrMod.vsstatus.reg_SDT=1`、`reg_SIE=1`，此时 `vsstatus.menvcfg_DTE=1`、`vsstatus.henvcfg_DTE=0`；同一周期组合输出 `regOut_SDT=0`，`io_out_bits_regOut=0x200000002`（SDT 被掩零，但底层存储已经锁存写入值）。

### W6 R0：使能 henvcfg.DTE 后，底层 SDT 暴露并被读回为 0x01000002

1. `cycle=8548`：`csrMod.io_in_bits_wen=1`、`io_in_bits_addr=0x60a`（henvcfg）。
2. `cycle=8549`：`csrMod.henvcfg.w_wen=1`，`w_wdata=0x0800000000000000`；`cycle=8550` `vsstatus.henvcfg_DTE=1`，随后 `vsstatus.regOut_SDT=1`、`vsstatus.rdata=0x201000002`。
3. `cycle=8560`：`csrMod.io_in_bits_ren=1`、`io_in_bits_addr=0x200`；`cycle=8561` `io_out_valid=1`、`io_out_bits_rData=0x201000002`，即 R0 读回 `0x01000002`。

### W7 R2：menvcfg.DTE=0 且 henvcfg.DTE=0 的窗口同样锁存非法状态

1. `cycle=8610`：`io_in_valid=1`、`io_in_bits_wen=1`、`addr=0x200`；`cycle=8611` `vsstatus.w_wen=1`、`w_wdata=0x01000002`。
2. `cycle=8612`：`vsstatus.reg_SDT=1`、`reg_SIE=1`，此时 `vsstatus.menvcfg_DTE=0`、`vsstatus.henvcfg_DTE=0`；组合 `regOut_SDT=0`，说明掩码仍只作用于输出。
3. `cycle=8622..8624` 写 menvcfg（CSR `0x30a`）后 `menvcfg.reg_DTE=1`、`vsstatus.menvcfg_DTE=1`；`cycle=8634..8636` 写 henvcfg（CSR `0x60a`）后 `henvcfg.reg_DTE=1`、`vsstatus.henvcfg_DTE=1`、`regOut_SDT=1`、`rdata=0x201000002`。
4. `cycle=8646` 读 vsstatus（`addr=0x200`、`ren=1`），`cycle=8647` `io_out_valid=1`、`io_out_bits_rData=0x201000002`，R2 读回 `0x01000002`。

### W8 R1：VS 态通过 sstatus 别名读到非法 SDT=1 与 SIE=1

1. `cycle=8720..8722` 再次在 `henvcfg.DTE=0` 窗口写 vsstatus，内部 `reg_SDT=1`、`reg_SIE=1`；`cycle=8732..8734` 使能 `henvcfg.DTE=1` 后 `regOut_SDT=1`、`rdata=0x201000002`。
2. `cycle=8944`：`csrMod.io_status_privState_PRVM=1`、`io_status_privState_V=1`、`vsstatus.isVirtMode=1`（进入 VS 态）。
3. `cycle=8961`：`io_in_valid=1`、`io_in_bits_ren=1`、`io_in_bits_addr=0x100`（sstatus 别名），且 `st.V=1`。
4. `cycle=8962`：`io_out_valid=1`、`io_out_bits_rData=0x201000002`，即 VS 态执行 `csrr t0,sstatus` 实际通过别名读到 `vsstatus=0x01000002`，guest 可见 SDT=1 且 SIE=1。

### W2 / W9：trap 快照与目标写指令的关系

- `cycle=8989` 的 trap/CSR 快照包含：`scause=0xa`、`sepc=0x80000140`、`mstatus=0xa01000180`、`sstatus=0x201000100`、`stvec=0x80000148`、`vsstatus=0x201000002`、`privilegeMode=0x1`；`cycle=8988` 观察到 `st.V` 落回 0。
- `scause=0xa` 与 `sepc=0x80000140` 对应程序在 VS 态故意执行的 `vs_ecall`，不是目标指令 `0x80000074` 的副作用。目标指令是非 trap 的 `csrw`；因此自动检查 C5（要求 trap xepc 等于目标 PC）对本案例不适用，人工复核改为 `unknown`，不构成矛盾。

### W3 / W10：架构结果与运行日志、UART 输出一致

- `cycle=18153`：`TOP.SimTop.difftest_uart_out` 输出  
  `RESULT:  r0=0000000001000002 r1=0000000001000002 r2=0000000001000002 scause=000000000000000A sepc=0000000080000140 BUG_REPRODUCED`  
  与 `run/runs/repro_vsstatus_sdt.bin-selfcheck/emu.log` 的结果行一致，确认 R0/R1/R2 三个子测试均观测到 `0x01000002`。

## RTL 机制对应

缺陷代码位于 RTL commit `3c75c53c90` 的 `src/main/scala/xiangshan/backend/fu/NewCSR/VirtualSupervisorLevel.scala:40-50`：

```scala
val writeSDT = Wire(Bool())
writeSDT := Mux(this.menvcfg.DTE && this.henvcfg.DTE, w.wdataFields.SDT.asBool, 0.U)
when (!(this.menvcfg.DTE && this.henvcfg.DTE)) {
  regOut.SDT := false.B
}
// SDT and SIE is the same as mstatus
when (writeSDT && w.wen ) {
  reg.SIE := false.B
}
```

当 `menvcfg.DTE && henvcfg.DTE` 为假时，`writeSDT` 为 0，`regOut.SDT` 被限幅为 0，但底层 `CSRModule` 的 `reg.SDT` 仍随 `w.wen` 写入，且 `reg.SIE` 没有被清 0。波形中 `cycle=8538`、`8612`、`8722` 正好观测到 `reg_SDT=1` 与 `reg_SIE=1` 同时锁存，而组合 `regOut_SDT=0`；随后 DTE 被置 1 时底层 SDT 暴露为 `regOut_SDT=1`。这与规范中 DTE=0 时 `vsstatus.SDT` 必须为只读零、以及 SDT=1 时 SIE 不得同时为 1 的要求矛盾。

## 一致性检查

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | `reproduced=true` 且 `is_rtl_bug=true`，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC `0x80000074` 来自命令参数 `--target-pc` |
| C3 target_pc_in_disasm | `pass` | `case/programs/disasm/repro_vsstatus_sdt.disasm` 中 `80000074: 20049073 csrrw x0,vsstatus,x9` |
| C4 target_pc_in_waveform | `pass` | 在 58 个波形事件中观察到目标 PC（ibuffer/decode） |
| C5 trap_mepc_matches_target | `unknown` | 目标是非 trap 的 CSR 写；窗口内 trap 是 VS 态故意 `ecall`（`sepc=0x80000140`、`scause=0xa`），不要求等于目标 PC；不构成矛盾 |
| C6 reported_actual_matches_waveform | `pass` | 波形 CSR 快照/读回与运行日志报告的 `0x01000002`、`scause=0xa`、`sepc=0x80000140` 一致 |
| C7 uart_matches_run_result | `pass` | 波形 UART 输出匹配运行日志的 `RESULT: ... BUG_REPRODUCED` 行 |
| C8 manual_vsstatus_internal_write_latch | `pass` | cycle `8537-8538`、`8611-8612` 写使能有效且 `reg_SDT=1`、`reg_SIE=1`，同时 `regOut_SDT=0` |
| C9 manual_dte_enable_exposes_sdt | `pass` | cycle `8550`（R0）与 `8636`（R2）在 DTE 使能后 `regOut_SDT=1`，读回 `0x201000002` |
| C10 manual_vs_sstatus_alias_readback | `pass` | cycle `8944` V=1 进入 VS；cycle `8961-8962` 经 sstatus 别名读回 `0x201000002` |
| C11 manual_trap_pc_is_intentional_ecall | `pass` | cycle `8989` 的 trap 来自故意 `vs_ecall`，目标写指令因果由 W5-W8 直接闭合 |

- 一致性判定：`consistent`
- 置信度：`high`
- 矛盾项：无
- 未验证项：
  - 未逐周期展开前端到 ROB 的完整发射/提交握手；已用 CSR 写端口、内部寄存器、读回、trap CSR 与 UART 证据完成本 issue 的因果闭环。
  - 未运行外部 Spike/NEMU 参考模型；期望值依据最新版 RISC-V 规范分析与 issue 描述。
  - 未覆盖其他 `vsstatus` 字段与双重陷阱异常交付语义。

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后清理完整波形，仅保留路径、字节数、SHA256、`complete`、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD、信号清单与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。
