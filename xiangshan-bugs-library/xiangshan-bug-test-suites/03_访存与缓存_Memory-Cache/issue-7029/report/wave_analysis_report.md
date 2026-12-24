# #7029 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`repro-fill71-nemu` `0x800002f0`；`control-fill70-nemu` `0x800002ec`
- 时钟 / 采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：
  - `run/wave/repro-fill71-nemu_window.vcd`（cycles `6545..9545`，201692 bytes，SHA256 `69e205779adc04893fcba2c57a9d00ee00e0643d892eea1ad064051037bfee84`）
  - `run/wave/control-fill70-nemu_window.vcd`（cycles `6545..9545`，234659 bytes，SHA256 `8eaff56fbae0d399081fec3a49e889ddb3daea4ad0221a52001706a8ffb0928f`）
- 完整波形：
  - `run/wave_full/repro-fill71-nemu.vcd`（6044807560 bytes，SHA256 `4cb01431f994620615e8b418762fe511cba192619c61ae669d296646f9d3aa2d`，`complete=true`）
  - `run/wave_full/control-fill70-nemu.vcd`（6888879550 bytes，SHA256 `892370084db9559f94d620eb87dd4d91af89f1bf71d439a8ffaf6777637b2338`，`complete=true`）
  - 完整波形仅用于分析，分析/报告完成后清理并保留路径、字节数、SHA256、complete 与清理元数据，不进入 deliver。
- 反汇编目标指令：`ld	a2, 0x0(t0)`

## 覆盖范围

- 程序：`repro-fill71.bin`、`control-fill70.bin`（均为单核程序）
- 派生关键窗口时间：cycles `6545..9545`，time `13090..19090`（两个 run）
- 深度事件采样窗口：cycles `6500..6750`（两个 run），覆盖 A 的首趟 NC 写回、NC 请求/响应、迟到数据回写、B/C 写回与 ROB 提交
- 全周期 RAR 冲突计数采样：`repro-fill71-nemu` cycles `0..26912`，`control-fill70-nemu` cycles `0..30581`
- 已读取信号数：270（窗口信号含 PC、CSR/HCSR、UART；深度采样补充 VLQ `ldin`/`committed`/`allocated`/`ldWbPtr`/`deqPtr`/`enqPtrExt`、`uncacheBuffer` NC 请求/响应/`ncOut`、`LoadQueueRAR.ldLdViolationCount_probe`、ROB `commitValid`/`debug_pc`/`commit_v`/`commit_w`）

## 未覆盖 / 未验证项

- 只覆盖单核 `repro-fill71.bin` 与 `control-fill70.bin`；双核程序 `repro-2core-fill71.bin`、`control-2core-fill70.bin` 未运行（完整波形空间不足，详见 `report/run_report.md`）。
- 自动脚本原始核对只读取有限的 PC/CSR/UART 信号；本报告补充了人工 wavekit 采样（VLQ、uncacheBuffer、LoadQueueRAR、ROB 端口信号），未在波形内直接探测 LoadQueueUncache 之后 LoadUnit 内部所有流水级细项；NC 数据回写与 `ldin` 的对应关系由波形端口信号与 RTL commit `9c53db086a` 源码交叉核对。
- 关键窗口为选定信号的派生 VCD；完整波形位于 `run/wave_full/`，分析/报告完成后清理并保留元数据，不随 deliver 交付。
- C5（trap CSR）与 C7（自检 RESULT）保持 `unknown`，见下文检查表。

## 关键事件

### R1.W1 / R1.W4 目标 PC 0x800002f0 在波形中被观察到且与反汇编对应

- `cycle=6695` ROB `io_commits_info_5_debug_pc[49:0]` = `0x800002f0`（stage=rob_commit match=exact）；`cycle=6695` 反汇编 `case/programs/disasm/repro-fill71.disasm` 对应 `0002b603 ld a2, 0x0(t0)`。
- 目标 PC 位于程序中的 B（older load，等待 A 的 NC 数据）。

### R1.W5 A 的迟到 NC 数据回写将复用槽位 3 的 B 提前标记 committed

- `cycle=6632`：`uncacheBuffer` 的 `io_req_2` 显示 `pc=0x800001c8, lqIdx=3`；VLQ `io_ldin_2` 显示 `valid=1, updateAddrValid=1, lqIdx=3, isvec=0`。`cycle=6633` VLQ `committed[3]=1`（A 首趟写回）。
- `cycle=6636`：`uncacheBuffer.io_uncache_req` 发起 `addr=0x80300000, id=1, ready=1, cmd=0`；`cycle=6638` `io_uncache_idResp_valid=1`。
- `cycle=6679`：`io_uncache_resp` 返回 `data=0x0123456789abcdef, id=0, corrupt=0, denied=0`；`cycle=6681` `io_ncOut_2` 输出 `data=0x0123456789abcdef, paddr=0x80300000, vaddr=0xc0300000, schedIndex=0`。
- `cycle=6684`：VLQ `io_ldin_2` 再次 `valid=1, updateAddrValid=1, lqIdx=3, isvec=0`（迟到 NC 数据回写携带旧 `lqIdx`）。`cycle=6685` VLQ `committed[3]=1`：此时槽位 3 在复用后已清零，又被迟到 A 回写置位。
- `cycle=6687`：VLQ `ptr=5, deqPtr=5, enqPtrExt=13`，`ldWbPtr` 从 3 跳到 5，越过槽位 3（B）和已提交的槽位 4（C）。
- `cycle=6690`：`uncacheBuffer.io_req_0` 才是 B 的请求 `pc=0x800002f0, lqIdx=3`，VLQ `io_ldin_0` 为 `valid=1, updateAddrValid=1, lqIdx=3, isvec=0`，晚于迟到 A 回写。
- `cycle=6695`：ROB `commitValid` lane5 提交 B（`0x800002f0`），lane6 提交 C（`0x800002f4`）；`cycle=6686` lane0 提交 A（`0x800001c8`）。

### R1.W6 repro-fill71 全周期无有效 ld-ld 冲突脉冲，与 PERF 0 一致

- 完整波形 cycles `0..26912` 上 `LoadQueueRAR.ldLdViolationCount_probe` 仅发生两次变化：`cycle 0` 初始瞬态值 3 → `cycle 1` 值 0；此后直到末尾保持 0。
- `run/runs/repro-fill71-nemu/emu.log:5958` 为 `[PERF] loadQueueRAR: ld_ld_violation, 0`；运行在 `cycleCnt=26857` 以 `HIT GOOD TRAP`、PC `0x80000338` 结束。

### R2.W1 / R2.W4 目标 PC 0x800002ec 在波形中被观察到且与反汇编对应

- `cycle=6695` ROB `io_commits_info_5_debug_pc[49:0]` = `0x800002ec`（stage=rob_commit match=exact）；反汇编 `case/programs/disasm/control-fill70.disasm` 对应 `0002b603 ld a2, 0x0(t0)`。
- 目标 PC 位于对照程序中的 B（older load）。

### R2.W5 对照中 B 分配 lqIdx=2，迟到 A 回写只重写已提交的 C 槽位 3

- `cycle=6632`：A（`0x800001c8`）首趟 `ldin2` 同样为 `updateAddrValid=1, lqIdx=3, isvec=0`；`cycle=6636` NC 请求 `addr=0x80300000, id=1, ready=1, cmd=0`；`cycle=6638` `idResp`；`cycle=6679` 响应 `data=0x0123456789abcdef, id=0, corrupt=0, denied=0`；`cycle=6681` `ncOut2 paddr=0x80300000, vaddr=0xc0300000, schedIndex=0`。
- `cycle=6655`：C（`0x800002f0`）请求 `lqIdx=3`，VLQ `ldin0 valid=1, updateAddrValid=1, lqIdx=3, isvec=0`；`cycle=6656` `committed[3]=1`。
- `cycle=6684`：A 的迟到回写 `ldin2 valid=1, updateAddrValid=1, lqIdx=3, isvec=0` 只重写已提交的 C 槽位 3，不改变指针。
- `cycle=6690`：B（`0x800002ec`）请求 `lqIdx=2`，VLQ `ldin0 valid=1, updateAddrValid=1, lqIdx=2, isvec=0`；`cycle=6691` `committed[2]=1`；`cycle=6693` `ptr=4, deqPtr=4, enqPtrExt=12`，由 2 正常推进到 4。
- `cycle=6695`：ROB `commitValid` lane5 提交 B（`0x800002ec`），lane6 提交 C（`0x800002f0`）；`cycle=6686` lane0 提交 A（`0x800001c8`）。

### R2.W6 control-fill70 全周期有 171 个有效 ld-ld 冲突脉冲，与 PERF 171 一致

- 完整波形 cycles `0..30581` 上 `LoadQueueRAR.ldLdViolationCount_probe` 共发生 344 次变化：初始瞬态 `(cycle 0, 3) → (cycle 1, 0)` 之后有 342 次跳变，即 171 个 `1→0` 有效脉冲。
- 首脉冲为 `cycle 6913=1 → cycle 6914=0`；末脉冲为 `cycle 29137=1 → cycle 29138=0`；波形末尾值为 0。
- `run/runs/control-fill70-nemu/emu.log:5958` 为 `[PERF] loadQueueRAR: ld_ld_violation, 171`；运行在 `cycleCnt=30526` 以 `HIT GOOD TRAP`、PC `0x80000334` 结束。

## RTL 机制核对

`9c53db086a` 中：

- `LoadQueueUncache.scala:364` 将首个无数据的 NC pass 入队（`s2_enqueue` 条件包含 `s2_req(w).nc`）；`LoadUnit.scala:1617` 对该 pass 仍置 `io.lsq.ldin.bits.updateAddrValid`。
- `VirtualLoadQueue.scala:251-258` 在 `!need_rep && need_valid && !isvec` 时按 `loadWbIndex = io.ldin(i).bits.uop.lqIdx.value` 直接 `committed(loadWbIndex) := true.B`，未校验该槽位仍属于同一 load；因此 A 数据返回时（`LoadQueueUncache.scala:205-209` 以保存的 `uop` 含旧 `lqIdx` 送回数据 pass）再次写回会误置复用槽位 3 的 B。
- `VirtualLoadQueue.scala:138,155` 使 `deqLookup` 依据 `allocated && committed` 出队，且 `io.ldWbPtr := deqPtr`，于是 `ldWbPtr` 越过了尚未自身写回的 B 和其后的槽位。
- `LoadQueueRAR.scala:142,200-205` 用 `ldWbPtr` 决定是否入队以及释放（`deqNotBlock = !isBefore(io.ldWbPtr, uop.lqIdx)`）。`ldWbPtr` 提前越过 B/C 后，B 查询时较年轻的同址 load C 已被释放或不再入队，故本应触发的 ld-ld 冲突回滚消失。波形中 repro 的 0 次脉冲与 control 的 171 次脉冲恰好对应这一机制。

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R1.C2 target_pc_resolved | `pass` | 目标 PC 0x800002f0 来源 cli:--target-pc |
| R1.C3 target_pc_in_disasm | `pass` | 反汇编 `case/programs/disasm/repro-fill71.disasm`: `800002f0: ld a2, 0x0(t0)` |
| R1.C4 target_pc_in_waveform | `pass` | 波形中在目标 PC 事件中观察到 0x800002f0 |
| R1.C5 trap_mepc_matches_target | `unknown` | 程序通过自定义 EXIT 指令以 HIT GOOD TRAP 结束；未观察到 trap CSR 更新 |
| R1.C6 reported_actual_matches_waveform | `pass` | 迟到 A NC 回写在 cycle 6684 以 lqIdx=3 置位复用槽位 3 的 B，cycle 6687 ptr 3→5，早于 B 自身 cycle 6690 写回；全周期 RAR 计数无有效脉冲，与 PERF 0 一致 |
| R1.C7 uart_matches_run_result | `unknown` | 日志/UART 仅输出 `i 0000000000000064`，无自检 RESULT 行 |
| R2.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R2.C2 target_pc_resolved | `pass` | 目标 PC 0x800002ec 来源 cli:--target-pc |
| R2.C3 target_pc_in_disasm | `pass` | 反汇编 `case/programs/disasm/control-fill70.disasm`: `800002ec: ld a2, 0x0(t0)` |
| R2.C4 target_pc_in_waveform | `pass` | 波形中在目标 PC 事件中观察到 0x800002ec |
| R2.C5 trap_mepc_matches_target | `unknown` | 程序通过自定义 EXIT 指令以 HIT GOOD TRAP 结束；未观察到 trap CSR 更新 |
| R2.C6 reported_actual_matches_waveform | `pass` | 迟到 A 回写仅重写已提交的 C 槽位 3，B 槽位 2 在 cycle 6690 写回并正常推进；全周期 RAR 计数 171 个脉冲，与 PERF 171 一致 |
| R2.C7 uart_matches_run_result | `unknown` | 日志/UART 仅输出 `i 0000000000000064`，无自检 RESULT 行 |

### 未验证项

- R1.C5 / R2.C5：程序通过自定义 EXIT 指令以 HIT GOOD TRAP 结束，波形中未观察到 trap CSR 更新。
- R1.C7 / R2.C7：运行日志/UART 仅输出 `i 0000000000000064`，无自检 RESULT 行，无法据此交叉核对主要缺陷。
- 波形直接采样 VLQ/uncacheBuffer/RAR/ROB 端口信号；LoadQueueUncache 之后 LoadUnit 内部流水与 VLQ 写回语义由 `9c53db086a` 源码交叉核对，未在波形内单列所有内部流水级信号。

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于分析；分析/报告完成后按策略清理，仅保留路径、字节数、SHA256、`complete`、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包、`manifest.json` 或 `SHA256SUMS`。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 深度分析使用 wavekit 0.8.3 直接读取完整 VCD 的原始信号变化并按 `TOP.clock` 上升沿采样；深度事件窗口为 cycles `6500..6750`，RAR 全周期计数覆盖各 run 完整运行周期。
- 本次分析未运行双核程序；双核读读一致性场景在 `case/attachments/issue-7029/description.md` 中描述，因本机完整波形空间不足（每次约 111 GB）未复现，见 `report/run_report.md` 已知限制。
