# #7028 波形分析 · PASS（一致）

本分析使用 wavekit 0.8.3（VcdReader）读取 trace-enabled EMU 生成的完整 VCD，按 `TOP.clock` 上升沿采样。逐周期信号证据来自 `run/runs/smbs2_ncbr-nemu/emu.log` 对应的完整波形 `run/wave_full/smbs2_ncbr-nemu.vcd`，并由 `run/wave/smbs2_ncbr-nemu_window.vcd` 窗口提供交付侧摘录。自检运行 `run/wave_full/smbs2_ncbr-selfcheck.vcd` 也完整采集；其 UART 结论取自运行日志，未做额外逐周期信号追踪。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x800002cc`，反汇编 `sd a4,0(t0)`（`case/programs/disasm/smbs2_ncbr.disasm`）
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/smbs2_ncbr-nemu_window.vcd`（cycles `4702..5374`，time `9404..10748`）
- 完整波形（不进入交付包）：
  - `run/wave_full/smbs2_ncbr-nemu.vcd`：1,279,558,044 bytes，SHA256 `9c388671d0ac7858393a2a5097601332992b58d78e307dbc5e9b05cbf1c7c524`，`complete=true`
  - `run/wave_full/smbs2_ncbr-selfcheck.vcd`：4,156,480,678 bytes，SHA256 `3b0c8edc1d54fa7d84907c5ae3bf66ca8d552e0f8ff34d049d70dc692383dddd`，`complete=true`
- 完整波形在分析与报告完成后按策略清理，只保留路径、字节数、SHA256、`complete` 与 `purged`/`purged_at`/`purge_reason` 元数据；不进入 `deliver/`、`manifest.json` 或 `SHA256SUMS`。

## 覆盖范围

- 程序：`smbs2_ncbr.bin`（目标跨 4KiB 页 store，VA `0x100010ffc`，值 `0x8877665544332211`）
- 时间窗口：cycles `4702..5374`，time `9404..10748`
- 已读取信号：ROB 提交（commitValid/commit_v/debug_pc/robIdx/isCommit）、SMB 状态/请求/拆分翻译/redirect/flush/sqControl、SQ 出队指针/crossPageWithHit/crossPageCanDeq/paddr/doDeq/sbuffer 写入
- 运行：`run/runs/smbs2_ncbr-nemu/emu.log`（difftest），`run/runs/smbs2_ncbr-selfcheck/emu.log`（`--no-diff` 自检）

## 关键因果链（逐周期）

### W1 目标指令的真实提交在 cycle 5079

- cycle 5079，ROB slot 0：`io_commits_commitValid_0=1`、`io_commits_info_0_commit_v=1`、`io_commits_isCommit=1`、`debug_pc=0x800002cc`、`robIdx flag=1/value=1`。
- 早先 cycle 4852 等处的同 PC 命中 `commitValid=0`，不是实际提交事件；自动脚本初跑把 PC 出现直接当提交的 W1 已被本人工复核修正。

### W2 SMB 入队目标跨页 store（cycle 5062）

- `req_valid=1`，`req_uop_robIdx_flag=1`、`value=1`，`uopIdx=0`，`sqIdx=0x20`，`vaddr=0x100010ffc`，`mask=0xff`，`cross4KBPageBoundary=1`。

### W3 SMB 正确算出高页翻译地址（cycles 5069–5078）

- cycle 5069：`isCrossPage=1`，低半 vaddr `0x100010ffc`、高半 vaddr `0x100011000`。
- 拆分请求：低半 mask `0xf000`，高半 mask `0xf`。
- 拆分响应：cycle 5072 低半 paddr `0x80048ffc`；cycle 5075 高半 paddr `0x8004a000`。
- cycle 5076：`splitStoreResp_1_paddr=0x8004a000`，`sqControl.paddr=0x8004a000`。
- cycle 5077 `writeBack=1`；cycle 5078 进入 `bufferState=5`（`s_block`），`crossPageCanDeq=1`。
- 目标 store 已于 cycle 5079 提交，但 SMB 因等待 StoreQueue 出队仍留在 `s_block`。

### W4 StoreQueue 缓慢出队（cycles 5007–6124）

- SqPtr 在 cycle 5007 从 `0x0` 增到 `0x1`，到 cycle 5403 才到 `0xc`；目标 `sqIdx=0x20` 一直未出队。
- cycle 6124：`io_sqDeq=1`、`deqPtr=0x20`（目标项）；cycle 6125 指针变为 `0x21`。
- 此时距目标 store 提交（5079）已过去 1045 个周期，期间 ROB 指针推进超过 `RobSize=160`。

### W5 cycle 5416 后续 redirect 错误 flush 已提交 store

- cycle 5416：`io_redirect_valid=1`，redirect `robIdx flag=0/value=0xd`，`reqRedirect=1`，`flush_probe=1`，`s2_needRevoke=0`。
- 目标 store robIdx 为 `(flag=1,value=1)`；与该 redirect 的环形距离为 172，大于 `RobSize=160`。
- `RobBundles.scala:210-212` 的 `needFlush` 使用 `isAfter(this, redirect.bits.robIdx)`；`CircularQueuePtr.scala` 的 `>` 实现为 `differentFlag ^ (this.value > that.value)`，在 entries=160 非 2 的幂、8-bit value 下把已提交的旧项误判为“更年轻”，于是 `needFlush` 错误为真。
- cycle 5417：`flush_probe` 生效，SMB 被清回 `bufferState=0`（`s_idle`），`req_valid=0`、`isCrossPage=0`、`cross4KBPageBoundary=0`、`crossPageCanDeq=0`。此时 SQ 尚未出队目标项，正确高页地址随 SMB 状态丢失。

### W6 cycle 6124–6125 StoreQueue fallback 写错页

- cycle 6124：`crossPageWithHit=0`、`crossPageCanDeq=0`、`doDeq=0`；虽然接口 paddr 线上仍可读到 `0x8004a000`，但 `crossPageWithHit=0` 使 StoreQueue 不采用该高页地址。
- cycle 6125 StoreQueue 发出两个 sbuffer 写入：
  - `sb0`：addr `0x80048ff8`，mask `0xf000`，data `0x44332211000000000000000000000000`，vaddr `0x100010ff8`
  - `sb1`：addr `0x80049000`，mask `0xf`，data `0x887766554433221188776655`，vaddr `0x100011000`
- 高半地址 `0x80049000` 正是 `StoreQueue.scala:1251` fallback：`paddrHigh = Cat(paddrModule.io.rdata(0)[47:3], 0) + 8`；低半 paddr `0x80048ffc` 对齐后 `0x80048ff8 + 8 = 0x80049000`。
- 因此高 4 字节 `0x88776655` 被写到物理相邻页 `0x80049000`，而真正翻译高页 `0x8004a000` 保持不变。

### W7 与运行日志/issue 现象吻合

- `run/runs/smbs2_ncbr-nemu/emu.log` L12–L16：`Mismatch for store commits`，REF addr `0x8004a000` vs DUT addr `0x80049000`，data `0x88776655`，mask `0x0f`，pc `0x800002cc`/`0x80000fec`；随后 ABORT at pc `0x80001468`，exit_code=1。
- `run/runs/smbs2_ncbr-selfcheck/emu.log` L3：`p4433221111111111 q2222222288776655 r3333333333333333`，其中 `q`（PA `0x80049000`）出现 `0x88776655`，`r`（真正的翻译高页 PA `0x8004a000`）保持哨兵 `0x3333333333`；与波形 sb1 写 `0x80049000`、cycle 5075 翻译 paddr 为 `0x8004a000` 完全一致。

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | `run/result.json` 中 `reproduced=true`、`is_rtl_bug=true`，EMU 精确匹配 issue 的 RTL commit/config/cores |
| C2 target_pc_resolved | `pass` | issue 给出 `failing_pc=0x800002cc`（stub_smbs 的 `sd a4,0(t0)`） |
| C3 target_pc_in_disasm | `pass` | `case/programs/disasm/smbs2_ncbr.disasm`: `800002cc: 00e2b023 sd a4,0(t0)` |
| C4 target_pc_in_waveform | `pass` | cycle 5079 slot 0 为真实提交：`commitValid=1`、`commit_v=1`、`isCommit=1`、`robIdx flag=1/value=1` |
| C5 trap_mepc_matches_target | `unknown` | 该缺陷不依赖 trap CSR；`--no-diff` 以 GOOD TRAP 结束，`--diff` 由 difftest ABORT 终止，未出现目标 store 的 trap 事件，不声称 trap CSR 对应目标 PC |
| C6 reported_actual_matches_waveform | `pass` | issue 报告的 REF `0x8004a000`/DUT `0x80049000`、data/mask 与 selfcheck q/r 均由波形 cycle 6125 fallback 与 5075 高页翻译解释 |
| C7 uart_matches_run_result | `unknown` | selfcheck emu.log 与 result 记录一致，但 selfcheck 波形 UART 信号未逐周期人工核对 |

### 矛盾与未验证项

- 矛盾项：无（`contradictions=[]`）。
- 未验证项：C5（无 trap 路径）、C7（selfcheck 波形 UART 未逐周期核对）、完整波形清理后只保留元数据。
- 自动脚本仅做确定性 PC/CSR/UART 核对；本报告已按 `references/07-wavekit-instruction-trace.md` 对 ROB/SMB/SQ 做了逐周期人工因果追踪。

## 完整波形与交付窗口

- `run/wave_full/` 保存分析用完整波形；按策略在分析与报告完成后删除，仅保留路径、字节数、SHA256、`complete` 与 `purged`/`purged_at`/`purge_reason` 元数据。完整波形不进入 `deliver/`、`manifest.json` 或 `SHA256SUMS`。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD `smbs2_ncbr-nemu_window.vcd` 与文本事件摘录，随交付包提供。
- 关键窗口为所选信号的派生窗口，不是通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 波形分析 JSON 见 `report/wave_analysis.json`；完整波形元数据见 `run/wave/wave_manifest.json` 与 `run/result.json`。
- 波形来源运行日志：`run/runs/smbs2_ncbr-nemu/emu.log`、`run/runs/smbs2_ncbr-selfcheck/emu.log`。
