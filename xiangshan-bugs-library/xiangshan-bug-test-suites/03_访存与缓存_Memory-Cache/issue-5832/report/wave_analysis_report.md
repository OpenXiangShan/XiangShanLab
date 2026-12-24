# #5832 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样，并在自动检查基础上按 xs-repro/07-wavekit-instruction-trace 完成人工微架构数据通路复核。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x800002fa`（`vl8re64.v v8,(a0)`）
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/program_window.vcd`（cycles `8273..8517`，time `16546..17034`）
- 完整波形：`run/wave_full/program-spike.vcd`（1,522,798,289 字节，SHA256 `5dc1d821f3fbde408596cc39f1cd7b16496384947ab9c24bbda73b459a915f3c`，`complete=true`；仅用于分析，分析/报告完成后清理并在记录中保留路径、字节数、SHA256、`complete` 与 `purged`/`purged_at`/`purge_reason`，不进入 deliver）
- 反汇编指令：`case/programs/disasm/program.disasm` 中 `800002fa: e2857407 vl8re64.v v8,(a0)`

## 覆盖范围

- 程序：`program.bin`
- 时间窗口：cycles `8273..8517`，time `16546..17034`
- 已读取信号数：81（PC 锚点/发射反汇编、rename、ROB、dispatch、ibuffer，以及额外加入的 Sbuffer 写请求与转发、LoadUnit_0/1 `vecldout` 数据通路信号）
- 事件文本：`run/wave/text/program_events.txt`
- 波形清单：`run/wave/wave_manifest.json`

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序与本次运行。
- 自动检查只读取有限的 PC/CSR/UART 信号；自动阶段 C5/C6/C7 为 `unknown`，未在波形中观察到 trap CSR 更新，也没有自检 RESULT/UART 信号。
- 失配后日志打印的 ABORT pc 在原始 issue 为 `0xfffe1653366d752b`、本包运行为 `0xa1261b051ae`，来自失配中止路径上的 trap event，属于不稳定状态，因此不要求 trap CSR/ABORT pc 与目标 PC 一致。
- 关键窗口为选定信号的派生 VCD，不是对完整波形做二进制截断；完整波形位于 `run/wave_full/`，分析/报告完成后清理并保留元数据，不随 deliver 交付。

## 关键事件

### W1 目标 PC 0x800002fa 在波形中被观察到

- `cycle=8419` `TOP.SimTop.cpu.l_soc.core_with_l2.core.frontend.inner_ibuffer.deqEntries_4_bits_pc_addr[48:0]` = `0x4000017d`（stage=ibuffer match=halfword）
- `cycle=8423` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_0_bits_debug_pc[49:0]` = `0x800002fa`（stage=rename match=exact）
- `cycle=8423` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_1_bits_debug_pc[49:0]` = `0x800002fa`（stage=rename match=exact）
- `cycle=8423` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_2_bits_debug_pc[49:0]` = `0x800002fa`（stage=rename match=exact）
- `cycle=8423` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_3_bits_debug_pc[49:0]` = `0x800002fa`（stage=rename match=exact）
- `cycle=8423` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_4_bits_debug_pc[49:0]` = `0x800002fa`（stage=rename match=exact）
- `cycle=8423` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_5_bits_debug_pc[49:0]` = `0x800002fa`（stage=rename match=exact）
- `cycle=8423` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_6_bits_debug_pc[49:0]` = `0x800002fa`（stage=rename match=exact）
- `cycle=8423` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rename.io_out_7_bits_debug_pc[49:0]` = `0x800002fa`（stage=rename match=exact）
- `cycle=8424` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.dispatch.io_fromRename_0_bits_debug_pc[49:0]` = `0x800002fa`（stage=dispatch match=exact）
- `cycle=8424` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.dispatch.io_fromRename_1_bits_debug_pc[49:0]` = `0x800002fa`（stage=dispatch match=exact）
- `cycle=8424` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.dispatch.io_fromRename_2_bits_debug_pc[49:0]` = `0x800002fa`（stage=dispatch match=exact）
- ROB 侧 `io_commits_info_*_debug_pc[49:0]` 与后续提交日志也在 cycles `8455..8467` 观察到目标 PC 0x800002fa。

### W4 目标 PC 与反汇编指令对应

- `cycle=8419` `disasm` = `e2857407`（`vl8re64.v v8,(a0)`）

### W5 Sbuffer 拆分掩码错误与 LoadUnit 读回损坏数据（人工复核）

- `cycle=8460` `inner_sbuffer.io_in_req_0_valid` = `0x1`，`io_in_req_0_bits_vaddr[49:0]` = `0x8fffffc0`，`io_in_req_0_bits_mask[15:0]` = `0xc03f`。
- `cycle=8460` `inner_sbuffer.io_in_req_1_bits_vaddr[49:0]` = `0x8fffffd0`，`io_in_req_1_bits_mask[15:0]` = `0xc03f`。
  - 触发程序在 `0x8fffffce`（`sp=0x8fffffbe`、`sd a1,16(sp)`，`a1=0`）执行 8 字节零存储，跨越 `0x8fffffc0` 开始的 16 字节块 `0x8fffffc0..0x8fffffcf` 与 `0x8fffffd0..0x8fffffdf` 的边界。正确拆分应使用 `0xc000`（`0x8fffffce..0x8fffffcf`）与 `0x003f`（`0x8fffffd0..0x8fffffd5`）掩码；实际 Sbuffer 写请求在两个端口都使用 `0xc03f`，导致 `0x8fffffc0..0x8fffffc5` 六个字节也被清零。
- `cycle=8483` `inner_LoadUnit_1.io_vecldout_valid` = `0x1`，`io_vecldout_bits_vaddr[63:0]` = `0x8fffffc0`，`io_vecldout_bits_vecdata[127:0]` = `0x741d000000000000`。
- `cycle=8484` `inner_LoadUnit_0.io_vecldout_valid` = `0x1`，`io_vecldout_bits_vaddr[63:0]` = `0x8fffffc0`，`io_vecldout_bits_vecdata[127:0]` = `0x741d000000000000`。
- 运行日志 `run/runs/program-spike/emu.log:96` 报告 `v8_high different at pc = 0x00800002fa, right = 0x741d51bb851a03db, wrong = 0x741d000000000000`。错误值 `0x741d000000000000` 与周期 8483/8484 LoadUnit 从 `0x8fffffc0` 读出的损坏 qword 逐字节一致。
- RTL 源码（`XiangShan` 仓库 `src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala`，commit `1e64239649566a1217ea26efad20ace05771cb11`）中：第 1094 行 `unalignMask(i) := VecInit(Seq.fill(VLENB)(false.B)).asUInt >> dataEntries(i).vaddr(3, 0)` 恒为 0；第 1097-1122 行的 `if(i == 0)` 端口 0 分支随后被 `if(i == 1) { ... } else { ... }` 覆盖，使端口 0 落到 `writeSbufferMask(i) := outMask(i)`。两者结合得到波形中观察到的 `0xc03f` 掩码，而正确拆分需要 `0xc000`/`0x003f`。

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x800002fa 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/program.disasm: 800002fa: e2857407 vl8re64.v v8,(a0) |
| C4 target_pc_in_waveform | `pass` | 在 60 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `unknown` | 波形中未读取到 trap CSR 更新；ABORT 行 pc 为不稳定状态，不作为判据 |
| C6 reported_actual_matches_waveform | `unknown` | 自动脚本无法映射 issue 的 v8_high 寄存器/内存值；由 C8 人工微架构链路补足 |
| C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |
| C8 manual_rtl_data_path_propagation | `pass` | 人工复核 Sbuffer cycle 8460 掩码 0xc03f、LoadUnit cycle 8483/8484 从 0x8fffffc0 读出 0x741d000000000000，与日志 wrong 值及 RTL 拆分缺陷一致 |

### 未验证项

- C5 trap_mepc_matches_target: 未读取到 trap CSR 更新；ABORT pc 在原始 issue 与本包运行不同，属于中止路径不稳定 trap event。
- C6 reported_actual_matches_waveform: 自动检查为 unknown；已通过 C8 人工数据通路核对波形内错误值传播。
- C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用。

## 一致性结论

自动 wavekit 检查确认目标 PC 0x800002fa 在 rename/dispatch/ROB 等阶段出现并与反汇编 `vl8re64.v v8,(a0)` 对应（C1-C4 pass）；对 issue 仅报告通用向量寄存器结果、无 trap CSR/UART 的部分，自动检查保留 C5-C7 unknown。按 07-wavekit-instruction-trace 人工复核关键窗口的微架构信号后，C8 证明错误数据首先出现在 StoreQueue→Sbuffer 写入拆分（错误掩码 `0xc03f`），随后 LoadUnit 从 `0x8fffffc0` 读取到 `0x741d000000000000`，与 difftest 日志 `wrong = 0x741d000000000000` 一致，且 RTL 代码 `NewStoreQueue.scala` 的 `unalignMask`/分支覆盖缺陷可解释该掩码。因此 `bug_consistency` 判定为 `consistent`（置信度 `high`），无矛盾项。

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 派生窗口已额外包含 Sbuffer 写请求/转发与 LoadUnit `vecldout` 信号，支撑 C8 人工核对；原始完整波形的路径、大小与 SHA256 见 `run/wave/wave_manifest.json`、`report/wave_analysis.json` 与 `run/result.json:wave`。
