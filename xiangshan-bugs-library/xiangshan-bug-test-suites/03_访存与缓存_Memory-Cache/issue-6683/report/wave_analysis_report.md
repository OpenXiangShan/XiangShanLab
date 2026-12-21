# #6683 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x800000cc`（`0x00000913`，`li s2,0`；issue 报告的 ABORT PC）
- 阻塞 ROB head 的指令：`0x800000b0`（`0x01c43023`，`sd t3,0(s0)`；PMA c=0 后的首个非缓存 store）
- 时钟/采样沿：`TOP.clock` / `posedge`
- 完整波形：`run/wave_full/uncache_pma-selfcheck.vcd`（873,289,271 bytes，SHA256 `c75f9ee06a1704dcecc631f80677187b73a6f4a08ecb1acb1f1d5d6c7491a424`；分析和报告完成后已按策略清理并保留元数据，不进入 deliver）
- 交付关键窗口：`run/wave/uncache_pma_window.vcd`（11,234 bytes，SHA256 `095952811d8ca46635ed2311a4f626e70b054e06ab6b6ab06e98261469630ffa`；cycles `4440..4477`，time `8880..8954`）
- 事件文本摘录：`run/wave/text/uncache_pma_events.txt`

## 方法、覆盖范围与边界

- 工具与方法：使用 wavekit 0.8.3 读取完整 VCD，按 `TOP.clock` 上升沿（posedge）采样；周期号为波形文件中的绝对周期号。
- 程序与运行：`uncache_pma.bin` × `selfcheck`（`--no-diff`），运行记录见 `run/runs/uncache_pma-selfcheck/emu.log`。
- 完整波形：`run/wave_full/uncache_pma-selfcheck.vcd`（873,289,271 bytes；SHA256 `c75f9ee06a1704dcecc631f80677187b73a6f4a08ecb1acb1f1d5d6c7491a424`）。完整波形仅用于本次分析，分析和报告完成后已调用 `purge_full_waves.py` 清理，并在 `run/result.json`、`run/runs/uncache_pma-selfcheck/result.json`、`run/wave/wave_manifest.json` 与 `report/wave_analysis.json` 中保留路径、字节数、SHA256、`complete: true` 与清理元数据。
- 关键窗口：`run/wave/uncache_pma_window.vcd`（11,234 bytes；SHA256 `095952811d8ca46635ed2311a4f626e70b054e06ab6b6ab06e98261469630ffa`），携带 57 个显式信号，覆盖 ROB commit item、memory NCB RXREQ、UART 与 CSR/HCSR。
- 时间窗口：cycles `4440..4477`，time `8880..8954`（38 个上升沿采样点；区间含端点）。
- 窗口性质：关键窗口由完整波形按选定信号派生，不是完整 FST/VCD 的二进制截断；交付包只包含 `run/wave/` 下的派生关键窗口、事件文本和清单。
- 未覆盖项：未验证其它程序、其它 PMA 配置、修复后行为或完整 RISC-V 合规测试；未对 ROB/StoreUnit/MMIOBridge 全路径做逐级全信号打点，RTL 根因由波形直接证据与源码交叉印证。

## 全局时间线

| cycle | time | 事件 | 关键信号与值 | 说明 |
| --- | --- | --- | --- | --- |
| 4456 | 8912 | 目标 PC 进入 ROB item 1，但未退休 | `info_1_debug_pc=0x800000cc`、`info_1_commit_v=1`、`info_1_commit_w=0`、`commitValid_0=0` | 目标 PC 不在 ROB head；本周期无退休 |
| 4458 | 8916 | ROB head 停在首个非缓存 store | `info_0_debug_pc=0x800000b0`、`info_0_commit_v=1`、`info_0_commit_w=0`、`commitValid_0=0` | `sd t3,0(s0)` 等待完成 |
| 4472 | 8944 | 年轻推测项短暂出现在 ROB head | `info_0_debug_pc=0x80000108`，`commitValid_0=0` | 没有退休；下一周期回到 `0x800000b0` |
| 4475 | 8950 | memory NCB 收到 CHI 请求 | `uNCB200.io_chi_rxreq_flitv=1`、`Addr=0x80100000`、`Opcode=0x1c`、`MemAttr=0x2`、`Size=3` | `WriteNoSnpPtl`、Device、8B |
| 4476 | 8952 | RXREQ 寄存请求并检测非法 MemAttr | `regRXREQ_flitv=1`、`MemAttr=0x2`、`debug_IllegalMemAttr=1`、`debug_IllegalMemAttr_Device=1` | 与日志 `illegal MemAttr asserted: Device` 对应 |
| 4477 | 8954 | 断言前最后窗口采样 | `info_0_debug_pc=0x800000b0`、`commit_v=1`、`commit_w=0`、`commitValid_0=0` | ROB head 仍阻塞在 `0x800000b0` |

## 关键事件

### W1 cycle 4456：目标 PC 0x800000cc 在 ROB item 1，但未退休

- `cycle=4456` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_debug_pc[49:0]` = `0x800000cc`（ROB item 1）
- `cycle=4456` `...rob.io_commits_info_1_commit_v` = `0x1`（item 1 有效）
- `cycle=4456` `...rob.io_commits_info_1_commit_w` = `0x0`（item 1 尚未可提交）
- `cycle=4456` `...rob.io_commits_commitValid_0` = `0x0`（本周期 ROB head 未退休）
- `cycle=4456` `...rob.io_commits_info_0_debug_pc[49:0]` = `0x800000c8`（item 0 是更老的 `lbu`；目标 PC 不在 head）

说明：`io_commits_info_*` 是 ROB 提交项快照，不能单独用来判定退休；必须结合 `io_commits_commitValid_0=1`。此处目标 PC 于 cycle 4456 已进入 ROB item 1，但 `commit_w=0` 且 `commitValid_0=0`，不能称为 retire；随后在断言发生前未观察到其退休。

### W2 cycles 4458..4477：ROB head 停在 0x800000b0，等待非缓存 store 完成

- `cycle=4458` `...rob.io_commits_info_0_debug_pc[49:0]` = `0x800000b0`（`sd t3,0(s0)`；PMA c=0 后的首个非缓存 store）
- `cycle=4458` `...rob.io_commits_info_0_commit_v` = `0x1`，`info_0_commit_w` = `0x0`，`io_commits_commitValid_0` = `0x0`
- `cycle=4472` `...rob.io_commits_info_0_debug_pc[49:0]` = `0x80000108`（年轻推测项短暂出现在 head；`commitValid_0` 仍为 `0`）
- `cycle=4473..4477` ROB head 回到 `0x800000b0`，`commit_v=1`、`commit_w=0`、`commitValid_0=0`

该持续阻塞与 cycle 4475 发往 memory NCB 的请求时间吻合，表明 ROB head 在等待该非缓存 store 的访问完成。

### W3 cycle 4475：memory NCB uNCB200 收到 Device 写请求

- `cycle=4475` `TOP.SimTop.cpu.l_soc.chi_llcBridge_opt.uNCB200.io_chi_rxreq_flitv` = `0x1`
- `cycle=4475` `...uNCB200.io_chi_rxreq_flit_Addr[47:0]` = `0x80100000`（位于低 2 GiB MMIO 范围之外，路由到 memory LLC/memory NCB）
- `cycle=4475` `...uNCB200.io_chi_rxreq_flit_Opcode[6:0]` = `0x1c`（`WriteNoSnpPtl`，见 `CHISNFOpcodesREQ.scala:20`）
- `cycle=4475` `...uNCB200.io_chi_rxreq_flit_MemAttr[3:0]` = `0x2`（bit1 为 Device，见 `CHIFieldMemAttr.scala:36-37`）
- `cycle=4475` `...uNCB200.io_chi_rxreq_flit_Size[2:0]` = `0x3`（`Size8B`，对应 8 字节 `sd`）

说明：该请求的 Opcode 是 `WriteNoSnpPtl`（0x1c），不是 `WriteNoSnpFull`（0x1d）；Size=3 与 64 位 store 一致。

### W4 cycle 4476：RXREQ 触发 Device 非法 MemAttr 检查

- `cycle=4476` `...uNCB200.uRXREQ.regRXREQ_flitv` = `0x1`
- `cycle=4476` `...uRXREQ.regRXREQ_flit_Addr[47:0]` = `0x80100000`
- `cycle=4476` `...uRXREQ.regRXREQ_flit_Opcode[6:0]` = `0x1c`
- `cycle=4476` `...uRXREQ.regRXREQ_flit_MemAttr[3:0]` = `0x2`
- `cycle=4476` `...uRXREQ.regRXREQ_flit_Size[2:0]` = `0x3`
- `cycle=4476` `...uRXREQ.debug_IllegalMemAttr` = `0x1`
- `cycle=4476` `...uRXREQ.debug_IllegalMemAttr_Device` = `0x1`
- `run/runs/uncache_pma-selfcheck/emu.log` L14-L15：`Assertion failed: illegal MemAttr asserted: Device`，定位到 `NCBUpstreamRXREQ.scala:1058`

波形中请求字段与 `emu.log` 的断言文本、issue 报告的 `illegal MemAttr asserted: Device` 完全一致；`debug_IllegalMemAttr_Device=1` 直接证明触发原因是 Device 属性被 memory NCB 拒绝。

### W5 反汇编对应关系

- `case/programs/disasm/uncache_pma.disasm` L59：`800000cc: 00000913 li s2,0`（issue 报告的 ABORT PC）
- `case/programs/disasm/uncache_pma.disasm` L52：`800000b0: 01c43023 sd t3,0(s0)`（PMA c=0 后首个非缓存 store）

因此 `0x800000cc` 是 issue 报告的终止 PC（ROB item 1），而真正触发 memory NCB Device 事务并被阻塞在 ROB head 的指令是 `0x800000b0` 的 `sd`。

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | `reproduced=true` 且 `is_rtl_bug=true`，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC `0x800000cc` 来自 `case/issue.json:failing_pc`、`issue_reported_pc` 与 `emu.log` L10 的 ABORT PC |
| C3 target_pc_in_disasm | `pass` | 反汇编 `case/programs/disasm/uncache_pma.disasm:L59`：`800000cc: 00000913 li s2,0` |
| C4 target_pc_in_waveform | `pass` | cycle 4456 在 ROB item 1 观察到 `0x800000cc`，`commit_v=1`、`commit_w=0`、`commitValid_0=0`；未退休 |
| C5 trap_mepc_matches_target | `unknown` | 本次为 RTL 内部 NCB assertion abort，不是 trap/异常路径，波形无对应 trap CSR 更新；不适用且不构成矛盾 |
| C6 reported_actual_matches_waveform | `pass` | cycle 4475/4476 的 memory NCB/RXREQ 明确为 `Addr=0x80100000`、`Opcode=0x1c`（WriteNoSnpPtl）、`MemAttr=0x2`（Device）、`Size=3`（8B），并在 RXREQ 置 `debug_IllegalMemAttr_Device=1`；与日志断言和 issue 描述一致 |
| C7 uart_matches_run_result | `unknown` | 程序在打印 `HIT GOOD TRAP` 前被 assertion 中止，无自检 RESULT/UART 输出；不适用且不构成矛盾 |

### 未验证项

- C5 trap_mepc_matches_target：本次为 RTL 内部 NCB assertion abort，不是 trap/异常路径；波形无对应 trap CSR 更新，不适用并保留 `unknown`。
- C7 uart_matches_run_result：程序在 `HIT GOOD TRAP` 前被 assertion 中止，无自检 RESULT / UART 输出；不适用并保留 `unknown`。
- 未验证修复后行为、放宽 `acceptMemAttrDevice` 或调整 PMB/`memBackTypeMM` 编码的副作用，也未运行完整 RISC-V 合规测试。
- 未对完整 ROB/StoreUnit/MMIOBridge 流水线逐级全信号打点；RTL 根因由波形 NCB/RXREQ 直接证据与源码交叉印证。

## 微架构证据与 Chisel 来源

RTL 提交：`42f87803d10bc21bbc5df2807a2fc07db6c9dc89`（`coupledL2` 子模块 `55d8e69c`，`openLLC` 子模块 `9e6f7820`）。

- `src/main/scala/top/Configs.scala:477-485`：`WithCHI` 设置 `EnableCHI => true`，`KunminghuV2Config` 包含 `WithCHI`；`coupledL2/src/main/scala/coupledL2/L2Param.scala:30` 中 `EnableCHI` 默认 `false`。这解释了为何必须使用 `KunminghuV2Config` 才能进入 CHI memory NCB 路径。
- `src/main/scala/xiangshan/backend/fu/PMA.scala:212-219`：`resp.mmio := !cfg.c`，PMA `c=0` 被标记为 MMIO/非缓存。
- `src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:469-470`：`s2_mmio` 使用 `s2_pmp.mmio`，并设置 `s2_memBackTypeMM = !s2_pmp.mmio`；`LoadUnit.scala:1223` 同样设置 `s2_memBackTypeMM = !s2_pmp.mmio`。PMA c=0 的结果沿存储通路传播到 L2。
- `coupledL2/src/main/scala/coupledL2/tl2chi/MMIOBridge.scala:119,264-268`：`isBackTypeMM` 来自 `req.user.lift(MemBackTypeMM)`；`txreq.bits.memAttr` 中 `device = !isBackTypeMM`，因此对主存非缓存访问生成 `MemAttr` Device。
- `src/main/scala/top/Top.scala:123-157`：`enableCHI && !useExternalLLC` 时创建 memory LLC OpenNCB（`chi_llcBridge_opt`，默认 `acceptMemAttrDevice=false`）和每核 MMIO OpenNCB（`chi_mmioBridge_opt`，显式 `acceptMemAttrDevice=true`）。
- `src/main/scala/top/Top.scala:521-524`：只有低 2 GiB `AddressSet(0x0L, 0x00007fffffffL)` 路由到 MMIO NCB；`0x80100000` 落在 LLC/memory NCB 路由。
- `openLLC/openNCB/src/main/scala/openncb/NCBParameters.scala:179-193`：`acceptMemAttrDevice` 默认 `false`，并说明 CHI SN-F 端口不允许 Device；仅 MMIO NCB 在 `Top.scala` 中显式设为 `true`。
- `openLLC/openNCB/src/main/scala/openncb/logical/NCBUpstreamRXREQ.scala:1045-1059`：Device 且 `!paramNCB.acceptMemAttrDevice` 时生成 `debugWireIllegalMemAttr`，并由 `assert(!debugWireIllegalMemAttr, s"illegal MemAttr asserted: ${memAttr.get.displayName}")` 触发断言。
- `openLLC/openNCB/src/main/scala/openncb/chi/field/CHIFieldMemAttr.scala:28-40`：`BIT_DEVICE = 1`，所以波形 `MemAttr=0x2` 即 Device；`openLLC/openNCB/src/main/scala/openncb/chi/opcode/CHISNFOpcodesREQ.scala:18-20`：`0x1c` 为 `WriteNoSnpPtl`，`0x1d` 为 `WriteNoSnpFull`。

关键代码摘录（与上述行号对应）：

```scala
// src/main/scala/xiangshan/backend/fu/PMA.scala:212-219
def pma_check(cmd: UInt, cfg: PMPConfig) = {
  val resp = Wire(new PMPRespBundle)
  resp.ld := ...
  resp.st := ...
  resp.instr := ...
  resp.mmio := !cfg.c
  resp.atomic := cfg.atomic
  resp
}
```

```scala
// src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:469-470
val s2_mmio = (s2_in.mmio || (Pbmt.isPMA(s2_pbmt) && s2_pmp.mmio)) && RegNext(s1_feedback.bits.hit)
val s2_memBackTypeMM = !s2_pmp.mmio

// coupledL2/src/main/scala/coupledL2/tl2chi/MMIOBridge.scala:264-268
txreq.bits.memAttr := MemAttr(
  allocate = false.B,
  cacheable = false.B,
  device = !isBackTypeMM,
  ewa = if (bufferableNC) (isPageTypeNC || isBackTypeMM) else false.B
)
```

```scala
// openLLC/openNCB/src/main/scala/openncb/logical/NCBUpstreamRXREQ.scala:1045-1059
val debugWireIllegalMemAttr = ValidMux(regRXREQ.flitv, memAttr.get match {
  case CHIFieldMemAttr.Device => {
    memAttr.get.is(regRXREQ) && !paramNCB.acceptMemAttrDevice.B
  }
  ...
})
assert(!debugWireIllegalMemAttr,
  s"illegal MemAttr asserted: ${memAttr.get.displayName}")
```

因果链：程序在 M-mode 先把 `0x80100000` 页当作可缓存主存访问，随后通过 PMA 寄存器将该 4 KiB 页设为 `c=0`；之后执行 `0x800000b0: sd t3,0(s0)`。PMA 将 `c=0` 映射为 `mmio`，StoreUnit 将其传播为 `memBackTypeMM`；MMIOBridge 按 `device=!isBackTypeMM` 生成 CHI Device 属性。由于 `0x80100000` 路由到 memory NCB，而 memory NCB 的 `acceptMemAttrDevice=false`，RXREQ 在 cycle 4476 置 `debug_IllegalMemAttr_Device=1` 并触发 `illegal MemAttr asserted: Device`。这解释了 cycle 4458 之后 ROB head 一直阻塞在 `0x800000b0`，以及 cycle 4475/4476 的波形与日志断言。

## 完整波形与交付窗口

- `run/wave_full/uncache_pma-selfcheck.vcd`：完整运行波形，仅保存在 workplace 用于分析；分析和报告完成后已按策略清理，不进入 `deliver/`、`manifest.json` 或 `SHA256SUMS`。其路径、字节数、SHA256、`complete` 与清理字段保留在各结构化记录中。
- `run/wave/uncache_pma_window.vcd`：从完整波形按显式信号派生的关键窗口，随交付包发布；不是完整文件的二进制截断。
- `run/wave/text/uncache_pma_events.txt`：关键事件文本摘录。
- `run/wave/wave_manifest.json`：完整波形/窗口波形的来源、哈希与窗口元数据。

## 备注

- wavekit 0.8.3 解析 873,289,271 bytes 完整 VCD，按 `TOP.clock` posedge 采样；关键窗口覆盖 cycles `4440..4477`（time `8880..8954`，38 个采样点、57 个显式信号）。
- 本报告中所有 Chisel 引用均使用仓库相对路径并标注 RTL 提交 `42f87803d10bc21bbc5df2807a2fc07db6c9dc89`；`coupledL2`/`openLLC` 为其 gitlink 指向的子模块提交。
- `run/result.json` 的 `wave` 摘要与本报告一致：`status=pass`、`bug_consistency=consistent`、`confidence=high`。
