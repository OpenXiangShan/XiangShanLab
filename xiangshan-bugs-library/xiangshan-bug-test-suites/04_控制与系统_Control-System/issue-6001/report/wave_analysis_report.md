# #6001 波形分析 · PASS

本分析使用 `wavekit` 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样，并对关键信号做人工因果复核。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80000180`（`csrr a0,stopi`，机器码 `0xdb002573`）
- 期望行为：M-mode 注入 `mvip.SEIP=1` 且无外部 EIC 时，SEI 优先级应为 256；与优先级 5 的 SSI 竞争时 SSI 胜出，`stopi` 应报告 `IID=1, IPRIO=5`
- 实际波形：SEI 候选被错误编码为 `greaterThan255=0, isZero=0, prioNum=0`；与 SSI 竞争后 `stopi` 切换为 `IID=9, IPRIO=0`（读回 `0x90000`），与 issue 报告和自检输出一致
- 关键窗口波形：`run/wave/aia-sei-riscv64-xs_window.vcd`（cycles `8566..9110`）
- 完整波形：`run/wave_full/aia-sei-riscv64-xs-selfcheck-2.vcd`（5,604,008,106 bytes，SHA256 `22bd803c5da87688940b4cecc41416deaa736b0f0bed64046785b16360d3e8ec`，`complete=true`；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 触发 RTL 提交：`abd0f867a86b66a92d4fc5d3c6d62944725c747f`；修复对照提交：`4bece77adfda491d393e697ce8d5734492b0a359`

## 覆盖范围

- 程序：`aia-sei-riscv64-xs.bin`（`selfcheck` 自检程序）
- EMU：`artifacts/emulator/emu-abd0f867a86b66a92d4fc5d3c6d62944725c747f`（SHA256 `9a0b806ed0f357251e04eac0ec4b1d74b617adae074ef9a7e6e6bf518da36736`），CONFIG=`DefaultConfig`，1 core，trace-enabled
- 时间窗口：cycles `8566..9110`，time `17132..18220`
- 已读取信号数：54，覆盖 ROB 提交 PC、`sireg`/`sip`/`sie`/`mvip`、`hsipriosSort_27`/`28`、`hsipriosReg_3`、`stopi` 以及 UART 输出等
- 反汇编：`case/programs/disasm/aia-sei-riscv64-xs.disasm:80000180`

## 关键事件

### W1 目标 PC 0x80000180 在波形中被观察到

- `cycle=8716..8738`：ROB 提交 `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_*_debug_pc[49:0]` 持续等于 `0x80000180`，共 22 个提交事件。
- 该 PC 对应反汇编 `80000180: db002573 csrr a0,stopi`。

### W2 目标指令之后的 ecall trap（与目标指令本身无关）

- `cycle=8772`：`mcause=0x9, mepc=0x800001e0, privilegeMode=0x3`，为后续程序的 `ecall` 退出路径。
- `cycle=8810`：`mepc=0x8000027a`，同样是后续 `ecall`。
- 目标指令 `0x80000180` 在 cycles `8716..8738` 已正常提交且未触发异常；上述 trap 不改变对 `stopi` 读取值的判定。

### W3 注入条件与使能状态

- `cycle=8589`：`siregRData[63:0]=0x500`（`siselect/iprio` 读取），`io_in_sie_SSIE=1`、`io_in_sie_SEIE=1`。
- `cycle=8606`：`io_in_sip_SSIP=1`，SSI 候选优先级 `hsipriosSort_28_prioNum=5`。
- `cycle=8623`：`io_in_sip_SEIP=1`，`mip.mvip_SEIP=1`，该 SEI 来自 M-mode 软件注入，波形中没有外部 EIC 提供的 SEI 来源。

### W4 目标 PC 与反汇编指令对应

- `cycle=8716`：`disasm` = `db002573`（`csrr a0,stopi`）。

### W5 M-mode 注入 SEI 被错误编码为 prioNum=0

- `cycle=8623`：`hsipriosSort_27_greaterThan255=0`、`hsipriosSort_27_isZero=0`、`hsipriosSort_27_prioNum=0`。
- 按照 AIA §5.4.1，M-mode 注入且无 APLIC/IMSIC 来源的 SEI 应被赋予优先级 256；RTL 没有把该情形标记为 `greaterThan255`，反而输出 `prioNum=0`。

### W6 错误的 SEI 优先级抢占 SSI，stopi 随之翻转

- `cycle=8607`：`hsipriosReg_3_idx=0x1c`（SSI）、`hsipriosReg_3_prioNum=5`、`stopi_IID=1`、`stopi_IPRIO=5`。
- `cycle=8624`：`hsipriosReg_3_idx=0x1b`（SEI）、`hsipriosReg_3_prioNum=0`、`stopi_IID=9`、`stopi_IPRIO=0`。
- 由于 `prioNum=0 < 5`，RTL 的 `minSelect` 错误选中 SEI，`stopi` 从 `IID=1/IPRIO=5` 变为 `IID=9/IPRIO=0`，目标程序读回的 `stopi` 为 `0x90000`。

### W7 目标指令提交期间停驻错误 stopi，完整波形 UART 与日志一致

- `cycle=8716..8738`：`0x80000180 csrr a0,stopi` 提交期间，`stopi` 保持错误值 `IID=9/IPRIO=0`。
- 从完整波形提取的 UART 输出与 `run/runs/aia-sei-riscv64-xs-selfcheck/emu.log` 四行完全一致：

```text
[*] observed sip=0x202 sie=0x202
[*] observed stopi=0x90000 iid=9 iprio=0
[*] spec expects iid=1 iprio=5 when SSI(prio=5) competes with software-only SEI(prio=256)
=== BUG CONFIRMED? ===
```

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | `reproduced=true` 且 `is_rtl_bug=true`，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC `0x80000180` 来源：`cli:--target-pc` |
| C3 target_pc_in_disasm | `pass` | 反汇编 `80000180: db002573 csrr a0,stopi` |
| C4 target_pc_in_waveform | `pass` | 在 22 个提交事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `pass` | 目标指令正常提交；cycles 8772/8810 的 trap 是后续 `ecall`（`mepc=0x800001e0`/`0x8000027a`），不是目标指令异常 |
| C6 reported_actual_matches_waveform | `pass` | 波形直接观测到 SEI `greaterThan255=0/isZero=0/prioNum=0` 以及 `stopi IID 1->9, IPRIO 5->0`，与 issue 和自检 `stopi=0x90000` 一致 |
| C7 uart_matches_run_result | `pass` | 完整波形 UART 四行与 `emu.log` 完全一致，包含 `=== BUG CONFIRMED? ===` |

### 一致性结论

波形观察到的 `stopi` 翻转、SEI 优先级编码错误与 `=== BUG CONFIRMED? ===` 输出，和 issue 描述的“M-mode 注入 SEI 被编码为 priority 0 而非 256，从而错误抢占其他中断”完全一致，未发现与结论冲突的波形证据。

## RTL 因果链

- 缺陷提交 `abd0f867a86b66a92d4fc5d3c6d62944725c747f`：
  - `src/main/scala/xiangshan/backend/fu/NewCSR/InterruptFilter.scala:97-101`：SEI 分支的 `greaterThan255` 仅取 `stopei.IPRIO[10:8]`，未识别 M-mode `mvip.SEIP` 注入且无外部 EIC 的情形。
  - `src/main/scala/xiangshan/backend/fu/NewCSR/InterruptFilter.scala:173-179`：在双方 `!isZero && !greaterThan255` 时按 `prioNum` 最小值选择；SEI 的 `prioNum=0` 因此胜过 SSI 的 `prioNum=5`。
- 修复提交 `4bece77adfda491d393e697ce8d5734492b0a359`：新增 `injectSEI` / `SEIfromEIC`，对注入且非 EIC 来源的 SEI 设置 `greaterThan255=1`。

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序 `aia-sei-riscv64-xs.bin`。
- 自动脚本只读取有限的 PC/CSR/中断优先级/UART 信号；完整流水线逐级因果链未用外部形式化工具证明。
- 关键窗口 `run/wave/` 为选定信号的派生 VCD，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。
- 未使用 Spike/NEMU 参考模型独立复核（附件 PoC 为内置自检程序，运行使用 `--no-diff`）。

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 完整波形生命周期与清理元数据记录在 `run/wave/wave_manifest.json`、`run/result.json` 与 `report/wave_analysis.json`。

## 备注

- 无。
