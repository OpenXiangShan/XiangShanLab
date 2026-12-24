# #7123 波形分析 · PASS

本分析使用 `wavekit` 0.8.3 解析本次运行的完整波形与派生窗口，按 `TOP.clock` 上升沿采样，并结合 PLIC source 1 配置/pending、PLIC context 0 中断输出、core backend 外部中断输入、`csrMod` 内部 MEIP、IMSIC `eidelivery`/`toCSR_pending`、CSR 读端口、endpoint trap CSR 与 UART 输出完成因果复核。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x800000c8`
- 目标指令：`csrrs	x20,mip,x0`（机器码 `34402a73`）
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/repro_plic_eidelivery_window.vcd`（48,186 bytes，SHA256 `873061c5274d47568ea1b68a39cbc445558572ee169baa770f1070669f358845`，58 个信号，绝对 cycles `5650..6304` / time `11300..12608`）
- 文本事件摘录：`run/wave/text/repro_plic_eidelivery_events.txt`
- 完整波形：`run/wave_full/repro_plic_eidelivery.bin-selfcheck.vcd`（2,685,129,371 bytes，SHA256 `889d917ae9ad539ba67d00e70ea1d3c39e3973a84cf16e8ebfda2fed87c09415`，complete=true；仅用于分析，报告完成后清理并保留路径、字节数、SHA256、complete 与清理元数据，不进入 deliver）

## 覆盖范围与方法

- 运行：`run/runs/repro_plic_eidelivery.bin-selfcheck/`，程序 `case/programs/bin/repro_plic_eidelivery.bin`，EMU `artifacts/emulator/emu-3624cdcaa6e8db6f969120fb983d800a2d9005d7`（commit `3624cdcaa6e8db6f969120fb983d800a2d9005d7`，`XSNoCTopConfig`，1 core，trace=vcd）。
- 波形：完整 VCD 位于 `run/wave_full/`；自动脚本先定位目标 PC、trap/CSR 快照与 UART 结果，随后以 wavekit 对完整波形查询 PLIC/IMSIC/NewCSR 内部信号，并通过 `wave_analyze.py --_single-worker` 传入额外内部信号生成关键窗口。
- 关键窗口包含 58 个信号：原有 ROB debug PC、CSR 读端口、endpoint/hcsr CSR、UART、时钟，以及新增的 `nocMisc.plic.{priority_0,enables_0_0,threshold_0,pending_0,auto_int_out_0_0}`、`core.backend.io_fromTop_externalInterrupt_meip`、`csrMod.{platformIRP_MEIP,fromAIA_meip,mip.regOut_MEIP,mip.rdataFields_MEIP,mip.aiaToCSR_meip}`、`csr.imsic.imsic.intFile.{eidelivery,toCSR_pending}`。
- 说明：manifest/报告与事件文本记录绝对 cycle `5650..6304`；派生窗口 VCD 的时间轴按源码时间重基（窗口内 time `0..1310` 对应绝对 time `11300..12608`，即 `absolute_cycle = 5650 + window_time/2`）。本报告引用绝对 cycle。
- 生成信号索引说明：TLPLIC 由 Chisel 展开生成，vector index 0 对应 PLIC source 1，因此本报告追踪的源 1 信号为 `priority_0` 与 `pending_0`；`enables_0_0[6:0]` bit 0 对应 source 1 使能。

## 关键因果证据

### W5 PLIC source 1 配置、使能与 pending 驱动 context 0 中断输出

1. `cycle=4529`（完整波形查询）：`nocMisc.plic.priority_0[2:0]` 由 0 变为 1，PLIC source 1 priority 配置为 1。
2. `cycle=4585`：`nocMisc.plic.enables_0_0[6:0]` 由 0 变为 1，context 0 使能 source 1（bit 0）；`threshold_0[2:0]` 全程保持 0。
3. `cycle=5650`（窗口起点）：`priority_0=1`、`enables_0_0=1`、`threshold_0=0`，source 1 满足投递条件。
4. `cycle=5739`：`nocMisc.plic.pending_0` 由 0 升为 1 并保持到窗口结束，表明中断生成器 bit 0 已送达 PLIC source 1。
5. `cycle=5740`：`nocMisc.plic.auto_int_out_0_0`（context 0 中断输出）由 0 升为 1 并保持。

### W6 eidelivery=0、IMSIC 路径全 0 时 PLIC 仍置位 mip.MEIP

1. `cycle=5650..6304`：`csr.imsic.imsic.intFile.eidelivery[63:0]` 恒为 0，`intFile.toCSR_pending=0`，`csrMod.fromAIA_meip=0`，`csrMod.mip.aiaToCSR_meip=0`，即 machine-level eidelivery 禁用且 IMSIC 投递路径全程未贡献 MEIP。
2. `cycle=5742`：`core.backend.io_fromTop_externalInterrupt_meip` 由 0 升为 1，PLIC context 0 中断到达 core backend 外部中断输入。
3. `cycle=5743`：`csrMod.platformIRP_MEIP` 由 0 升为 1；同一周期 `csrMod.mip.regOut_MEIP` 与 `csrMod.mip.rdataFields_MEIP` 均由 0 升为 1。
4. `cycle=5993`（读 mip 请求周期）：`eidelivery=0`、`toCSR_pending=0`、`fromAIA_meip=0`、`aiaToCSR_meip=0` 仍成立，而 `platformIRP_MEIP=1`、`mip.regOut_MEIP=1`。这把 MEIP=1 唯一归因于 PLIC `platformIRP.MEIP` 路径，直接对应缺陷代码的无条件逻辑或。

### W7 目标指令读回 mip=0x800、mie=0

1. `cycle=5992..6004`：ROB commit debug PC 共 13 个事件命中目标 PC `0x800000c8`；反汇编 `case/programs/disasm/repro_plic_eidelivery.disasm` 中 `800000c8: 34402a73 csrrs x20,mip,x0`。
2. `cycle=5993`：`csrMod.io_in_valid=1`、`io_in_bits_ren=1`、`io_in_bits_addr[11:0]=0x344`（mip）。
3. `cycle=5994`：`csrMod.io_out_valid=1`、`io_out_bits_rData[63:0]=0x800`，读回 `mip.MEIP`（bit 11）为 1。
4. `cycle=6002`：`csrMod.io_in_valid=1`、`io_in_bits_ren=1`、`io_in_bits_addr[11:0]=0x304`（mie）。
5. `cycle=6003`：`csrMod.io_out_valid=1`、`io_out_bits_rData[63:0]=0x0`，读回 `mie=0`。

### W8 窗口内无 trap 且保持 M-mode

- `cycle=5650` 与 `cycle=6304`：`endpoint.csr.io_bits_mcause=0`、`mepc=0`、`mtval=0`、`privilegeMode=3`（M-mode）、`mstatus=0xa00000000`，窗口内未进入 trap，也未观察到 trap CSR 更新。
- 自动检查 C5 假定 trap `xepc` 等于目标 PC；本 issue 目标指令是非 trap 的 CSR 读，实际无 trap，C5 不适用，人工复核保留 `unknown`，不构成矛盾。
- 程序最终经 AM trap exit 以 `HIT GOOD TRAP at pc = 0x800001a0` 结束（`run/runs/repro_plic_eidelivery.bin-selfcheck/emu.log` L27923，`instrCnt = 1,753, cycleCnt = 13,915, IPC = 0.125979` 见 L27924）。

### W3 / W8 UART 输出与运行结果一致

- `cycle=13970`：`TOP.SimTop.difftest_uart_out` 输出  
  `RESULT:  eidelivery=0000000000000000 pending=0000000000000002 mip=0000000000000800 mie=0000000000000000 BUG_REPRODUCED`
- 与 `run/runs/repro_plic_eidelivery.bin-selfcheck/emu.log` L1 的 RESULT 行一致，证明程序自检观察到 `eidelivery=0`、PLIC `pending=0x2`（source 1）、`mie=0`，且 `mip=0x800`（MEIP=1）。

## RTL 机制对应

缺陷位于 RTL commit `3624cdcaa6`（submodule ChiselAIA `b24aa023aa44632dbfb12c46100b91dceb085b24`）：

```scala
// src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:302
regOut.MEIP := platformIRP.MEIP || aiaToCSR.meip
```

```scala
// src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala:170,234
csrMod.platformIRP.MEIP := csrIn.externalInterrupt.meip
csrMod.fromAIA.meip := imsic.toCSR.pendings(0)
```

```scala
// ChiselAIA/src/main/scala/IMSIC.scala:258,262,324
def fixEIDelivery(x: UInt): UInt = x & 1.U
RegMapDV(0x70, eidelivery, fixEIDelivery)
toCSR.pending := (eidelivery(params.xlen - 1, 1) === 0.U) && eidelivery(0) && (toCSR.topei =/= 0.U)
```

`eidelivery` 写入被截断为 0/1（不支持可选的 `0x40000000` PLIC 直连模式），因此 `eidelivery=0` 时 IMSIC 的 `toCSR.pendings(0)` 为 0，波形中 `fromAIA_meip` 与 `aiaToCSR_meip` 也确实全程为 0；但 `MachineLevel.scala:302` 将 PLIC 的 `platformIRP.MEIP` 与 `aiaToCSR.meip` 直接相或，未用 `eidelivery` 门控 PLIC 路径，导致 PLIC pending 时 `mip.MEIP` 置 1，违反 RISC-V AIA v1.0 §3.8.1/§3.10 中 `eidelivery=0` 表示禁用外部中断投递的语义。

## 一致性检查

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | `reproduced=true` 且 `is_rtl_bug=true`，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC `0x800000c8` 来自命令参数 `--target-pc` |
| C3 target_pc_in_disasm | `pass` | `case/programs/disasm/repro_plic_eidelivery.disasm` 中 `800000c8: 34402a73 csrrs x20,mip,x0` |
| C4 target_pc_in_waveform | `pass` | 在 13 个波形事件中观察到目标 PC（rob_commit cycles 5992..6004） |
| C5 trap_mepc_matches_target | `unknown` | 目标是非 trap CSR 读；窗口内 endpoint trap CSR 保持 0、privilegeMode=3，无 trap 发生，C5 对本次案例不适用；不构成矛盾 |
| C6 reported_actual_matches_waveform | `pass` | 波形 mip 读回 `0x800`、`mip.regOut_MEIP=1`、PLIC `pending_0=1`、`eidelivery=0`，与日志 RESULT 行及 issue 描述一致 |
| C7 uart_matches_run_result | `pass` | 波形 UART 输出匹配运行日志的 `RESULT: ... BUG_REPRODUCED` 行 |
| C8 manual_imsic_eidelivery_zero_path_inactive | `pass` | 窗口内 `eidelivery=0`、`toCSR_pending=0`、`fromAIA_meip=0`、`aiaToCSR_meip=0`，IMSIC 路径未启用 |
| C9 manual_plic_source1_pending_and_interrupt_out | `pass` | source 1 `priority_0=1`、context 0 `enables_0_0=1`、`threshold_0=0`；`pending_0` 于 cycle 5739 升 1，`auto_int_out_0_0` 于 cycle 5740 升 1 |
| C10 manual_platform_meip_bypasses_eidelivery_to_mip | `pass` | cycle 5743 在 IMSIC 路径全 0 时 `platformIRP_MEIP=1` 且 `mip.regOut_MEIP/rdataFields_MEIP=1`；对应 `MachineLevel.scala:302` 无条件逻辑或 |
| C11 manual_csr_mip_readback_0x800_and_mie_zero | `pass` | cycle 5993/5994 读 mip（addr `0x344`）返回 `0x800`；cycle 6002/6003 读 mie（addr `0x304`）返回 `0x0`；与 UART/日志一致 |

- 一致性判定：`consistent`
- 置信度：`high`
- 矛盾项：无
- 未验证项：
  - 未逐周期展开前端到 ROB 的完整发射/提交握手；已用 PLIC 配置/状态、后端中断线、CSR 内部 MEIP、CSR 读回、trap 快照与 UART 证据完成本 issue 的因果闭环。
  - 未运行外部 Spike/NEMU 参考模型；期望值依据 RISC-V AIA v1.0 §3.8.1/§3.10 规范分析与 issue 描述。
  - 未覆盖 S/U/VS 级 eidelivery、PLIC 其他 source/context 以及可选的 `0x40000000` PLIC/APLIC 直连模式；本次运行仅覆盖 M-mode、PLIC source 1 与 context 0。

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后清理完整波形，仅保留路径、字节数、SHA256、`complete`、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD、信号清单与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。
