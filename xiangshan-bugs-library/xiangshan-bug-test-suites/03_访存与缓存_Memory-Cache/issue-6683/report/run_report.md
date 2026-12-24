# #6683 PMA non-cacheable DRAM access is issued as a CHI Device transaction and aborts in the memory NCB · reproduced

原始运行判定：`reproduced`（`assertion`；issue 与本次均使用 `--no-diff`，以程序自检与 RTL assertion 为裁决）

RTL 提交 `42f87803d10bc21bbc5df2807a2fc07db6c9dc89` · Config `KunminghuV2Config`/`KunminghuV2Config` · EMU `matched` · `artifacts/emulator/emu-42f87803d10bc21bbc5df2807a2fc07db6c9dc89-KunminghuV2Config`（SHA256 `d5bb009a32bb1dfc29117135b1785f4d36f4fb9c217058809517d7b4a18a7381`）
参考模型：`selfcheck`（`--no-diff`；程序成功路径打印 `HIT GOOD TRAP`，失败路径由 RTL assertion 中止）

候选程序 1 个 · 实际运行 1 次
- `uncache_pma.bin` 反汇编：`case/programs/disasm/uncache_pma.disasm`

## 触发条件合取式

(RTL 提交 42f87803d10bc21bbc5df2807a2fc07db6c9dc89)
∧ (KunminghuV2Config（EnableCHI=true）)
∧ (NUM_CORES=1)
∧ (执行于 M 模式)
∧ (satp=0)
∧ (在修改 PMA 前以可缓存 sd 写脏 0x80100000 所在 cache line)
∧ (pmaaddr0（0x7c8）=0x200401FF，NAPOT 4 KiB 覆盖 0x80100000)
∧ (pmacfg0（0x7c0）=0x1b，R/W/A_NAPOT 且 c=0)
∧ (写入 pmaaddr0/pmacfg0 后执行 fence)
∧ (s0=0x80100000)
∧ (t3=0x2222222222222222)
∧ (执行 PC 0x800000b0 的 sd t3,0(s0))
∧ (访问地址 0x80100000 位于主存地址范围并路由到 memory NCB（非低 2 GiB MMIO 路由）)
∧ (memory NCB 的 acceptMemAttrDevice=false)

完整规则：
(RTL 提交 42f87803d10bc21bbc5df2807a2fc07db6c9dc89) ∧ (KunminghuV2Config（EnableCHI=true）) ∧ (NUM_CORES=1) ∧ (执行于 M 模式) ∧ (satp=0) ∧ (在修改 PMA 前以可缓存 sd 写脏 0x80100000 所在 cache line) ∧ (pmaaddr0（0x7c8）=0x200401FF，NAPOT 4 KiB 覆盖 0x80100000) ∧ (pmacfg0（0x7c0）=0x1b，R/W/A_NAPOT 且 c=0) ∧ (写入 pmaaddr0/pmacfg0 后执行 fence) ∧ (s0=0x80100000) ∧ (t3=0x2222222222222222) ∧ (执行 PC 0x800000b0 的 sd t3,0(s0)) ∧ (访问地址 0x80100000 位于主存地址范围并路由到 memory NCB（非低 2 GiB MMIO 路由）) ∧ (memory NCB 的 acceptMemAttrDevice=false) ⇒ 该非缓存 store 以 Normal Non-cacheable CHI 属性（device=0）完成且不命中旧缓存行，程序按顺序继续自检并通过打印 `HIT GOOD TRAP`，不触发 `illegal MemAttr asserted: Device`

## 运行环境与配置

- RTL：`42f87803d10bc21bbc5df2807a2fc07db6c9dc89`。附件 `ISSUE.md` 明确记录复现环境为 Hunt release v2-42f87803-df72f83a922f、source `42f87803d10bc21bbc5df2807a2fc07db6c9dc89`（clean）；`description.md` 的 Possible cause 另提 `f86f50b834` 作为代码阅读线索，未用于本次运行。
- CONFIG / NUM_CORES：`KunminghuV2Config` / 1 core。共享 EMU 索引在 42f87803 下只有 `DefaultConfig`，而 `DefaultConfig` 不包含 `WithCHI`（`EnableCHI=false`），无法进入 CHI memory NCB 路径；因此本次在隔离 `/dev/shm` 中构建同 commit、同 config、1-core 的 trace-enabled EMU，并将二进制与 `build.log` 打包到 `artifacts/emulator/`。`build.log` 记录 `--config KunminghuV2Config`、`enableCHI: true`、`--num-cores 1`、`CommitIDModule SHA=42f87803d1`、`build_exit=0`；EMU 内嵌 marker 为 `Core  0's Commit SHA is: 42f87803d1, dirty: 0`。
- 参考模型：issue 与本次均使用 `--no-diff`，不使用 NEMU/Spike 库。issue 说明 `--no-diff` 与 `--diff` 停在同一指令；本次以原始附件程序自检和 RTL 断言为裁决，属于 `selfcheck`。
- 运行参数：`artifacts/emulator/emu-42f87803d10bc21bbc5df2807a2fc07db6c9dc89-KunminghuV2Config -i case/programs/bin/uncache_pma.bin --no-diff --ram-size=256MB -I 200000 -C 200000 -s 0`；正式运行通过项目 `tools/run_emu.py` 调用，并强制输出完整波形到 `run/wave_full/uncache_pma-selfcheck.vcd`。

## 运行结果

- `uncache_pma.bin`（`raw`，`source/xs-rt-020-pma.zip:xs-rt-020-pma/case.bin`）× `selfcheck` → `assertion`（退出码 1，未超时，`instrCnt=50`，`cycleCnt=4,423`）
  - `run/runs/uncache_pma-selfcheck/emu.log` L5：`Core  0's Commit SHA is: 42f87803d1, dirty: 0`
  - L10：`Core 0: ABORT at pc = 0x800000cc`
  - L11：`Core-0 instrCnt = 50, cycleCnt = 4,423, IPC = 0.011305`
  - L14-L15：`Assertion failed: illegal MemAttr asserted: Device`，定位到 `NCBUpstreamRXREQ.scala:1058` 的 `assert(!debugWireIllegalMemAttr, ...)`
  - 运行结果与 issue 报告的 ABORT PC、instrCnt、cycleCnt 与 assertion 文本逐项一致。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.99）；issue 有效性：`valid`；是否为真实 RTL bug：`true`
- Issue 期望：将主存页 `0x80100000`（4 KiB NAPOT）在 PMA 中配置为 `c=0` 后，发往 memory NCB 的 CHI 属性应为 Normal Non-cacheable（`device=0`），load/store 应按程序顺序完成且不命中旧缓存行；程序应通过自检并打印 `HIT GOOD TRAP`，不应触发 `illegal MemAttr asserted: Device`。
- 实际观察：在 `42f87803` / `KunminghuV2Config`（`EnableCHI=true`）/ 1-core EMU 上运行原始附件 `uncache_pma.bin`，程序先在 `0x800000b0: sd t3,0(s0)` 发起 PMA `c=0` 后的首个非缓存 store，随后在 `0x800000cc` 处 ABORT（instrCnt=50、cycleCnt=4423），并触发 `Assertion failed: illegal MemAttr asserted: Device`。完整波形在 cycle 4475/4476 直接观测到 memory NCB 的 `Addr=0x80100000`、`Opcode=0x1c`（`WriteNoSnpPtl`）、`MemAttr=0x2`（Device）、`Size=3`（8B）请求以及 `debug_IllegalMemAttr_Device=1`。
- 理由：运行签名与 issue 完全一致；完整波形直接证明了被拒绝的是发往 memory NCB 的 Device 属性请求。RTL 链条中 PMA `c=0` 被设为 `mmio`，StoreUnit/LoadUnit 将其传播为 `memBackTypeMM`，MMIOBridge 据此将 `memAttr.device` 置 1，而 memory NCB 默认 `acceptMemAttrDevice=false`，因此触发断言。
- 替代解释：已排除程序错误、参考模型差异与配置不匹配：运行的是 issue 原始附件 `case.bin`，本地 GCC 13.3.0 重建 BIN 与原附件逐字节一致；EMU commit、`KunminghuV2Config`（`EnableCHI=true`）、1 core 均与附件 `ISSUE.md` 一致；issue 与本次均使用 `--no-diff`，断言由 RTL 内部 NCB 触发，不是 NEMU/Spike 分歧。

## RTL 分析与最小复现

- 触发路径：程序在 M-mode 设置 `mtvec` 后先用可缓存写弄脏 `0x80100000` 的 cache line；随后写入 `pmaaddr0=0x200401FF`、`pmacfg0=0x1b`，把该 4 KiB 页设为 R/W、NAPOT、`c=0`；`fence` 之后执行 `0x800000b0: sd t3,0(s0)`（8 字节非缓存 store），紧接着的 `0x800000b4: ld t4,0(s0)`、`0x800000b8: sd t4,32(s0)` 等依赖 load/store 本应验证顺序与数据一致性。
- 观测：`0x800000b0` 发起的 memory NCB 请求被 RTL 断言中止，程序最终报告 `Core 0: ABORT at pc = 0x800000cc`（`0x800000cc: li s2,0`，是 issue 报告的终止 PC；真正触发请求的 store 在 `0x800000b0`）。完整波形中 cycle 4475 出现 `uNCB200.io_chi_rxreq_flitv=1`，地址 `0x80100000`、Opcode `0x1c`（`WriteNoSnpPtl`）、MemAttr `0x2`（Device）、Size `3`（8B）；cycle 4476 进入 `uRXREQ` 后 `debug_IllegalMemAttr=1`、`debug_IllegalMemAttr_Device=1`，与 `emu.log` L14-L15 的断言一致。
- RTL 根因（commit `42f87803d10bc21bbc5df2807a2fc07db6c9dc89`；`coupledL2` 子模块 `55d8e69c`，`openLLC` 子模块 `9e6f7820`）：
  - `src/main/scala/xiangshan/backend/fu/PMA.scala:217`：`resp.mmio := !cfg.c`，将 PMA `c=0` 标记为 MMIO/非缓存。
  - `src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:469-470` 与 `LoadUnit.scala:1223`：`s2_mmio` 依赖 `s2_pmp.mmio`，并令 `s2_memBackTypeMM = !s2_pmp.mmio`，把 PMA 结果传播到 L2。
  - `coupledL2/src/main/scala/coupledL2/tl2chi/MMIOBridge.scala:119,264-268`：`isBackTypeMM` 取自请求的 `MemBackTypeMM`，`txreq.bits.memAttr.device = !isBackTypeMM`，导致主存非缓存访问被编码为 CHI Device。
  - `src/main/scala/top/Top.scala:123-157,521-524`：`chi_llcBridge_opt`（memory LLC OpenNCB）使用默认 `acceptMemAttrDevice=false`，`chi_mmioBridge_opt`（MMIO OpenNCB）显式设为 `true`；路由映射只把低 2 GiB `AddressSet(0x0L, 0x00007fffffffL)` 送到 MMIO NCB，`0x80100000` 因此进入 memory NCB。
  - `openLLC/openNCB/src/main/scala/openncb/NCBParameters.scala:179-193`：`acceptMemAttrDevice` 默认 `false`，且注释明确 CHI SN-F 端口不允许 Device；`openLLC/openNCB/src/main/scala/openncb/logical/NCBUpstreamRXREQ.scala:1045-1059` 在 Device 且 `!paramNCB.acceptMemAttrDevice` 时触发 `assert(!debugWireIllegalMemAttr, s"illegal MemAttr asserted: ${memAttr.get.displayName}")`。
- 最小复现：附件 `uncache_pma.bin` 已是针对该问题的原始最小复现程序；本次未构造额外程序，仅保留并重建验证原程序。

## 程序重建验证

- 原始附件 `case/attachments/issue-6683/` 包含 `xs-rt-020-pma.zip` 中的 raw BIN、`uncache_pma.S`、`link.ld` 与 `ISSUE.md`；附件未提供原始 ELF，因此 `case/programs/elf/uncache_pma.elf` 与 `case/programs/disasm/uncache_pma.disasm` 是本地重建/反汇编产物，并与 BIN 同源。
- 使用本地 `riscv64-unknown-linux-gnu-gcc 13.3.0`、`-march=rv64gcv -mabi=lp64d -nostdlib -nostartfiles -static -fno-pic -fno-pie -no-pie -mcmodel=medany -Wl,--build-id=none -T link.ld` 重建：
  - `uncache_pma.bin` SHA256 `643c4ca2146c9b04fddf7c83aff1184e9bf5330bde94eca2d0af891ec34f8129` —— 与原附件**逐字节一致**（`cmp -s` 退出 0，SHA256 相同）。
  - 重建 ELF 的 SHA256 为 `6e97f9e08be6d942d77ee45c195711b9442a27409f8ea567350e559b69cf9ab6`；ELF 是重建产物，不声称与不存在的原始 ELF 一致。详见 `case/programs/rebuild.log`。

## RISC-V 规范分析

- 规范判定：`violation`（置信度 `high`）。依据 Privileged Architecture v20260120 §3.6（印刷页 64 / PDF 71）、§3.6.1（65 / 72）、§3.6.6（68 / 75、69 / 76）：cacheability 不应自行改变主存/I/O 分类，non-cacheable 访问必须由存储器本身满足；PMA 拒绝应表现为 access-fault 或 imprecise bus-error，而不是内部断言中止。
- 本案中软件只将主存页 `0x80100000` 的 PMA 设为 `c=0`，实现却通过 `resp.mmio := !cfg.c`、`memBackTypeMM` 与 `MMIOBridge` 将其编码为 CHI Device；memory NCB 以 `debug_IllegalMemAttr_Device=1` 拒绝并断言，访问未完成，构成规范违背。手册不规定 CHI `MemAttr`/NCB 内部编码，结论针对架构可见结果与主存/I/O 分类语义。详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析

- 使用 wavekit 0.8.3 对完整波形 `run/wave_full/uncache_pma-selfcheck.vcd`（873,289,271 bytes，SHA256 `c75f9ee06a1704dcecc631f80677187b73a6f4a08ecb1acb1f1d5d6c7491a424`）按 `TOP.clock` posedge 采样，生成关键窗口 `run/wave/uncache_pma_window.vcd`（11,234 bytes，SHA256 `095952811d8ca46635ed2311a4f626e70b054e06ab6b6ab06e98261469630ffa`，cycles `4440..4477`，57 个显式信号）、事件文本 `run/wave/text/uncache_pma_events.txt`、`run/wave/wave_manifest.json`、`report/wave_analysis.json` 与 `report/wave_analysis_report.md`。
- 波形一致性判定：`consistent`（置信度 `high`）。C1/C2/C3/C4/C6 为 `pass`；C5（trap CSR）与 C7（自检 UART RESULT 行）因本次是 RTL 内部 assertion abort、程序在 `HIT GOOD TRAP` 前中止而不适用，保留 `unknown`，不构成矛盾。
- 关键波形证据：
  - cycle 4456：`0x800000cc` 在 ROB item 1（`info_1_commit_v=1`、`info_1_commit_w=0`），而 `io_commits_commitValid_0=0`，说明目标 PC 尚未退休；ROB item 0 为 `0x800000c8`（较老的 `lbu`）。
  - cycles 4458..4477：ROB head 停在 `0x800000b0`（`sd t3,0(s0)`），`commit_v=1`、`commit_w=0`、`commitValid_0=0`；cycle 4472 短暂出现年轻推测项 `0x80000108`，但没有退休，随后 head 回到 `0x800000b0`。
  - cycle 4475：`uNCB200.io_chi_rxreq_flitv=1`，`Addr=0x80100000`、`Opcode=0x1c`（`WriteNoSnpPtl`）、`MemAttr=0x2`（Device）、`Size=3`（8B）。
  - cycle 4476：`uRXREQ.regRXREQ_flitv=1` 寄存同一请求，`debug_IllegalMemAttr=1`、`debug_IllegalMemAttr_Device=1`，与 `emu.log` L14-L15 的 `illegal MemAttr asserted: Device` 一致。
- 完整波形在分析和报告完成后已按策略清理，并保留路径、字节数、SHA256、`complete` 与清理元数据；deliver 只包含派生关键窗口与事件文本。详见 `report/wave_analysis_report.md`。

## 已知限制

- issue published Hunt Verilator EMU 的 SHA256（`9f402402...`）本地不可得；共享索引只有 42f87803 的 `DefaultConfig`（`EnableCHI=false`），无法复现 memory NCB 路径，因此本次在隔离 `/dev/shm` 构建同 commit、同 `KunminghuV2Config`、1-core 的 trace-enabled EMU（SHA256 `d5bb009a...`），源码 commit/config/core 完全匹配，二进制哈希与 published 不同。
- issue 与本次均使用 `--no-diff`，无 NEMU/Spike 参考模型库；裁决依赖原始程序的 `HIT GOOD TRAP` 自检与 RTL assertion。
- 附件只提供 raw BIN 与源码，未提供原始 ELF；ELF/disasm 是本地 GCC 13.3.0 重建/反汇编产物，BIN 与附件逐字节一致。
- 未验证修复后行为、放宽 memory NCB 的 `acceptMemAttrDevice` 或调整 PMB/`memBackTypeMM` 编码的副作用；未运行完整 RISC-V 架构合规测试。
- 未对 ROB/StoreUnit/MMIOBridge 全路径逐级波形打点；RTL 根因由波形 NCB/RXREQ 直接证据与源码行号交叉印证。C5/C7 因 assertion 场景不适用保留 `unknown`。

## 结论

在 RTL commit `42f87803d10bc21bbc5df2807a2fc07db6c9dc89`、`KunminghuV2Config`（`EnableCHI=true`）1-core trace-enabled EMU 上，issue #6683 的原始附件程序稳定复现 `Core 0: ABORT at pc = 0x800000cc`、`instrCnt=50`、`cycleCnt=4,423` 和 `Assertion failed: illegal MemAttr asserted: Device`。完整波形直接确认 memory NCB 收到 `Addr=0x80100000`、`Opcode=0x1c`（WriteNoSnpPtl）、`MemAttr=0x2`（Device）、`Size=3` 的 CHI 请求并在 RXREQ 触发 `debug_IllegalMemAttr_Device=1`，与 RTL 根因链一致。因此判定 `reproduced`、`is_rtl_bug=true`、`deliver=true`。

产物目录 `.` · [result.json](../run/result.json) · [spec_analysis.json](spec_analysis.json) · [spec_analysis_report.md](spec_analysis_report.md) · [wave_analysis.json](wave_analysis.json) · [wave_analysis_report.md](wave_analysis_report.md)
