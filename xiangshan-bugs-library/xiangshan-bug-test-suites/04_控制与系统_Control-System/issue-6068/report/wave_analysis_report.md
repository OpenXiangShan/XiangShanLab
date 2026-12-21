# #6068 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿（`posedge`）采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80000254`（`wfi`，编码 `0x10500073`）
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/aia-wfi-vstopi-poc-selfcheck_window.vcd`（cycles `1077232..1077732`）
- 完整波形：`run/wave_full/aia-wfi-vstopi-poc-selfcheck.vcd`（181,353,190,707 bytes，SHA256 `ddbecbfe87d21ba42fa69842a80b7191aef0fdc1af77df032e345fc5ce627673`，`complete=true`）；分析/报告完成后已清理并保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入 deliver
- 反汇编指令：`80000254: 10500073 wfi`

## 覆盖范围

- 程序：`aia-wfi-vstopi-poc.bin`
- EMU 运行：`run/runs/aia-wfi-vstopi-poc-selfcheck/emu.log`（`ad21e8099e`、`KunminghuV2Config`、1 core、no-diff）
- 交付关键窗口：cycles `1077232..1077732`，time `2154464..2155464`，读取 40 个选定 PC/CSR/UART 信号
- 深层因果核对：运行期间另以 30,000-cycle 诊断完整波形读取 `hvictl`、`vstopi`、`hasWFI`、`wfi_cycles`、`wfiEvent`、`mip`、`mie` 与 ROB commit 信号；诊断波形不随包交付

## 关键事件

### W1 目标 WFI 在 ROB commit lane 0 提交

- `cycle=10243` `rob.io_commits_commitValid_0=1`，`rob.io_commits_info_0_debug_pc=0x80000254`，确认进入 WFI 的指令锚点与 issue `failing_pc` 一致。

### W2 WFI 执行期间 wfiEvent 始终为 0，wfi_cycles 持续增长

- `cycle=10243` `hasWFI=1`、`io_status_wfiEvent=0`；`cycle=10244` `wfi_cycles=1`。
- `cycle=30000` 诊断运行结束时 `hasWFI=1`、`io_status_wfiEvent=0`、`wfi_cycles=19757`（`0x4d2d`），说明 WFI 未被正常事件唤醒。
- 正常运行在 2^20 计数后由 `wfi_timeout` 强制退出，日志记录 Case B 停顿 `1048591 cycles`（`run/runs/aia-wfi-vstopi-poc-selfcheck/emu.log:9-10`）。

### W3 hvictl.VTI 注入形成非零 vstopi，但不改变 mip/mie

- `cycle=10140` `hvictl.regOut_VTI` 变为 `1`，`hvictl.regOut_IID[11:0]` 变为 `0x10`。
- `cycle=10141` `intrMod.io_out_vstopi_IID[11:0]` 变为 `0x10`，`io_out_vstopi_IPRIO[7:0]` 变为 `0x2`，对应日志 `vstopi=0x00100002`。
- WFI 期间 `cycle=30000` 时 `mip.rdata=0`、`mie.rdata=0`、`stopi_IID=0`、`vstopi.IID=0x10`、`io_status_wfiEvent=0`。即 `vstopi` 非零而旧 `wfiEvent` 仍为 0，与 RTL `NewCSR.scala:1144` 未检查 `vstopi.IID` 直接一致。

### W4 目标 PC 与反汇编对应

- `case/programs/disasm/aia-wfi-vstopi-poc.disasm:171`：`80000254: 10500073 wfi`。
- 同程序 `80000230: 60979073 csrw hvictl,a5`、`80000248: eb002673 csrr a2,vstopi`，证明 Case B 先配置 `hvictl` 并读得非零 `vstopi`，再执行目标 WFI。

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC `0x80000254` 来自 `case/issue.json:failing_pc` 并与反汇编一致 |
| C3 target_pc_in_disasm | `pass` | `80000254: 10500073 wfi` |
| C4 target_pc_in_waveform | `pass` | 诊断完整波形 cycle 10243 ROB commit lane 0 提交 PC=`0x80000254` |
| C5 trap_mepc_matches_target | `unknown` | 本案例为 WFI 非 trap 恢复问题，不适用 |
| C6 reported_actual_matches_waveform | `pass` | WFI 期间 `hasWFI=1`、`wfiEvent=0`、`vstopi.IID=0x10`、`mip/mie=0`、`wfi_cycles` 增至 19757，与日志 Case B 1048591 cycles 超时一致 |
| C7 uart_matches_run_result | `unknown` | 正常运行日志与 BUG 签名一致；诊断波形未进入交付，故不据此标 pass |

## 完整波形与交付窗口

- `run/wave_full/` 保存本次正常运行完整波形用于波形分析；报告完成后已按策略删除，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付；关键窗口是所选信号的派生窗口，不声称通过二进制截断工具从完整 VCD 直接裁剪。
- 深层 WFI/vstopi 价值来自运行期间临时诊断完整波形；该诊断波形与信号清单不随交付包提供，交付关键窗口仍满足 provenance 与一致性门禁。

## 备注

- 无阻断性矛盾或反证；波形证据与 issue 描述、运行日志、反汇编及 RTL 缺陷路径一致。
