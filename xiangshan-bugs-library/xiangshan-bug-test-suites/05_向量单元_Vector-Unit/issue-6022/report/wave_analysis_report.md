# #6022 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形（`run/wave_full/seeds_221_.elf-nemu.vcd`），按 `TOP.clock` 上升沿采样，并复核派生的关键窗口 `run/wave/seeds_221_.elf-nemu_window.vcd` 与事件文本 `run/wave/text/seeds_221_.elf-nemu_events.txt`。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80001348`
- 目标指令：`vlse64.v v16,(s5),a6`（编码 `0b0af807`）
- 时钟/采样沿：`TOP.clock` / `posedge`
- 运行与配置：`run/runs/seeds_221_.elf-nemu/emu.log`；RTL `abd0f867a86b66a92d4fc5d3c6d62944725c747f`；`DefaultConfig`；1 core；NEMU 参考库 `artifacts/references/ready-nemu.so`
- 关键窗口波形：`run/wave/seeds_221_.elf-nemu_window.vcd`（cycles `9433..11390`，time `18866..22780`）
- 完整波形：`run/wave_full/seeds_221_.elf-nemu.vcd`（4,941,147,755 bytes，SHA256 `96075086f9697424cf463dae3337791ad19e3aa41f58d6d1ce2bd3acf58918a0`，`complete=true`；分析/报告完成后已清理，路径/大小/SHA256/清理元数据保留在各 JSON 中，不进入 deliver）

## 覆盖范围

- 程序：`seeds_221_.elf`
- 时间窗口：cycles `9433..11390`，time `18866..22780`
- 已读取信号数：40，包括 8 路 ROB commit-debug PC、CSR trap/状态信号与 UART 信号
- PC 锚点：cycles `11071-11078`（lane 1）与 `11083-11090`（lane 0）在 ROB commit-debug PC 信号中观察到 `0x80001348`
- CSR 复核：在目标窗口前后读取 `mcause`、`mepc`、`mtval`、`mstatus` 的逐周期值

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序与本次运行，不覆盖其他程序或其他配置。
- 保留的关键窗口仅含有限的 PC/CSR/UART 信号，不包含 ROB `valid`、向量寄存器、LSQ/DCache 请求/响应及内部 FSM 信号；因此可确认“目标 PC 出现但未触发 load access fault”的架构/波形事实，但无法仅凭已保留窗口继续给出模块级 hang 的完整微架构因果链。
- 完整波形已按策略在报告完成后清理，当前复核依赖其派生的关键窗口、事件文本与保留的完整波形元数据。
- 未运行完整 RISC-V 架构合规测试套件。

## 关键事件

### W1 目标 PC `0x80001348` 在波形中被观察到

- `cycle=11071..11078`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0] = 0x80001348`
- `cycle=11083..11090`：`TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0] = 0x80001348`
- 这些点是 ROB commit-debug PC 信号上的目标 PC 锚点；日志同时记录 DUT 在 `pc=0x8000133c` 后 15000 cycles 无指令提交（`run/runs/seeds_221_.elf-nemu/emu.log:14`）。

### W2 目标前存在多次 illegal-instruction trap

- 较早窗口的 CSR 快照多次记录 `mcause=0x2`、`mtval` 对应非法指令编码（如 `cycle=11038` 的 `mepc=0x80001338`、`mtval=0x4923a657`）。
- 这与反汇编中 `0x80001338` 的 `vsext.vf2 v12,v18,v0.t` 编码 `4923a657` 对应，说明目标指令之前 DUT 已处于 illegal-instruction 异常处理路径。
- 运行日志 `emu.log:68` 显示最后提交组包含 `pc=0x8000133c` 的 `mulhu s5,t0,t1`，并向 `x21`（`s5`）写入 `0xffff`；随后进入长时间无提交状态。

### W3 目标窗口结束后未出现 load access fault，CSR 保留旧异常状态

- `cycle=11070`：`mcause=0x2`、`mepc=0x8000133c`、`mtval=0x4923a657`、`mstatus=0x8000040a00407fa2`。
- `cycle=11078`：`mcause=0x2`、`mepc=0x8000133c`、`mtval=0x4923a657`、`mstatus=0x8000000a004067aa`。
- 目标窗口内从未观察到 `mcause=0x5` 或 `mepc=0x80001348`；DUT 未将 `vlse64.v` 对非法地址 `0xffff` 的访问转为 load access fault，而是保留先前的 illegal-instruction 异常状态。

### W4 目标 PC 与反汇编指令对应

- `0x80001348`：`0b0af807`，反汇编为 `vlse64.v v16,(s5),a6`（`case/programs/disasm/seeds_221_.disasm:1309`）。
- 因此目标 PC 上执行的确实是对基址 `s5=0xffff` 的 64-bit 常量步长向量 load。

### W5 波形与运行日志和 issue 描述一致

- 运行日志 `emu.log:14` 记录 `No instruction of core 0 commits for 15000 cycles, maybe get stuck`。
- 运行日志 `emu.log:192-195` 在 `pc=0x008000110c` 报四项差异：
  - `mstatus`：right=`0x8000040a00407fa2`，wrong=`0x8000000a004067aa`
  - `mepc`：right=`0x0000000080001348`，wrong=`0x000000008000133c`
  - `mtval`：right=`0x000000000000ffff`，wrong=`0x000000004923a657`
  - `mcause`：right=`0x0000000000000005`，wrong=`0x0000000000000002`
- 波形在 `cycle=11070/11078` 之后保留的 DUT CSR 值（`mcause=0x2`、`mepc=0x8000133c`、`mtval=0x4923a657`、`mstatus=0x8000000a004067aa`）与日志中的 wrong 值逐字段一致；日志中的 right 值正是 issue 期望的 `mcause=5`、`mepc=0x80001348`、`mtval=0xffff`。

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | `reproduced=true` 且 `is_rtl_bug=true`，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC `0x80001348` 来源：`case/issue.json:failing_pc` |
| C3 target_pc_in_disasm | `pass` | 反汇编 `case/programs/disasm/seeds_221_.disasm` 中存在 `80001348: 0b0af807 vlse64.v v16,(s5),a6` |
| C4 target_pc_in_waveform | `pass` | 在 16 个波形事件（cycles 11071-11078、11083-11090）中观察到目标 PC |
| C5 trap_mepc_matches_target | `unknown` | 缺陷复现时 DUT 未在目标 PC 触发 trap，该自动规则不适用；目标窗口结束时 `mepc=0x8000133c`、`mcause=0x2`，与 issue 报告的缺陷现象一致 |
| C6 reported_actual_matches_waveform | `pass` | 波形后期 CSR 与日志报告的实际 DUT 值逐字段一致 |
| C7 uart_matches_run_result | `unknown` | 无自检 `RESULT:` 行；本 issue 为 difftest mismatch，不依赖 UART |
| C8 missing_load_access_fault_matches_issue | `pass` | 目标 PC 出现在 ROB commit-debug 信号中，但窗口内无 `mcause=5`/`mepc=0x80001348`，且日志记录 15000 cycles 无提交与四项 CSR mismatch，与 issue 描述一致 |

## 矛盾项

- 无。

## 结论

波形证据与 issue 报告完全一致：目标 `vlse64.v v16,(s5),a6` 位于 `PC=0x80001348`，前序 `mulhu` 已将 `s5` 置为 `0xffff`；目标 PC 进入 ROB commit-debug 窗口后，DUT 未产生 `mcause=5`、`mepc=0x80001348`、`mtval=0xffff` 的 load access fault，而是长时间停滞后保留旧异常状态 `mcause=0x2`、`mepc=0x8000133c`、`mtval=0x4923a657`，最终在 `pc=0x008000110c` 与 NEMU 发生与 issue 相同的四项 CSR 差异。因此波形与 bug 描述的一致性判定为 `consistent`。

## 完整波形与交付窗口

- `run/wave_full/` 用于保存分析期间的完整波形；本报告完成后已自动清理该文件，并在 `run/runs/`、`run/result.json`、`run/wave/wave_manifest.json` 与本 JSON 对应的 `report/wave_analysis.json` 中保留路径、字节数、SHA256、`complete`、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD、事件文本摘录和 `wave_manifest.json`，随交付包交付。
- 关键窗口是对所选信号按 `TOP.clock` 上升沿采样得到的派生窗口，不是对完整 FST/VCD 做二进制截断得到。

## 备注

- 自动脚本在缺陷复现场景下会把 C5/C6 误判为 fail：它假定 trap 已在目标 PC 发生，且只比较某一早期 CSR 快照。经人工核对 issue 描述、`run/wave/text/seeds_221_.elf-nemu_events.txt` 与 `run/runs/seeds_221_.elf-nemu/emu.log:192-195`，确认目标缺失 load access fault 正是缺陷本身，且波形后期 CSR 与日志中的 DUT 实际值一致。
