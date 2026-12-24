# #6848 PTW stage1Hit reuses stale fault state and lets an out-of-range GPA read an unrelated page · reproduced

核心bug:PTW stage1Hit 路径复用过期 pte_valid/pageFault 状态，使越界 GPA 绕过 G-stage 越界检查并返回无关页数据。

原始 difftest 判定：`reproduced`（`difftest_mismatch_at_0x80000548_a1_scause_htval`）

RTL 提交 `fe2288cb09361b65afa26be3f403520c4b496dbf` · Config `DefaultConfig`/`DefaultConfig` · EMU `matched` · `artifacts/emulator/emu-fe2288cb09361b65afa26be3f403520c4b496dbf`
参考模型：NEMU（`artifacts/references/ready-nemu.so`，SHA256 `3e9d63c31d2cd68ec68d55fa9df56ec990ce9a9fd3a8e59709ecb92f21176c40`；NEMU 源提交未记录）

候选程序 1 个 · 实际运行 2 次
- `mm007f1b.bin` 反汇编：`case/programs/disasm/mm007f1b.disasm`

## 触发条件合取式

(DefaultConfig)
∧ (1 core)
∧ (RTL commit=fe2288cb09361b65afa26be3f403520c4b496dbf)
∧ (vsatp=Sv39（0x8000000000080060）)
∧ (初始 hgatp=Bare（mode=0，VMID=0）)
∧ (VA=0x140000000 的 VS 4KiB leaf 映射到 PPN=0x20000000（GPA=2^41）)
∧ (hgatp=Bare 下访问 VA=0x140000000 读值为 0 并生成 onlyStage1 PageTableCache 条目)
∧ (hgatp 切换为 Sv39x4（0x8000000000080050，VMID=0）)
∧ (执行地址特定 hfence.gvma t3,zero（t3=0x1000）)
∧ (onlyStage1 缓存条目在地址特定 HFENCE.GVMA 后未被清除)
∧ (访问 VA=0x80000000 因 VS root PTE 的 V=0 产生 stage-1 page fault)
∧ (该次 walk 留下 pte_valid=1 与 pageFault=1)
∧ (再次访问 VA=0x140000000 命中缓存 stage-1 翻译（io_req_bits_stage1Hit=1）)
∧ (请求携带 GPA=2^41（gvpn=0x20000000，GPA[63:41] 非零）)
∧ (stage1Hit 路径复用 stale 的 pte_valid=1 与 pageFault=1)
∧ (stage1Hit 路径抑制 gvpn_gpf)
∧ (G-stage 页表将 GPA[41:30]=1024 映射到含 0xdead000012345678 的 PA 0x80020000)

完整规则：
(DefaultConfig) ∧ (1 core) ∧ (RTL commit=fe2288cb09361b65afa26be3f403520c4b496dbf) ∧ (vsatp=Sv39（0x8000000000080060）) ∧ (初始 hgatp=Bare（mode=0，VMID=0）) ∧ (VA=0x140000000 的 VS 4KiB leaf 映射到 PPN=0x20000000（GPA=2^41）) ∧ (hgatp=Bare 下访问 VA=0x140000000 读值为 0 并生成 onlyStage1 PageTableCache 条目) ∧ (hgatp 切换为 Sv39x4（0x8000000000080050，VMID=0）) ∧ (执行地址特定 hfence.gvma t3,zero（t3=0x1000）) ∧ (onlyStage1 缓存条目在地址特定 HFENCE.GVMA 后未被清除) ∧ (访问 VA=0x80000000 因 VS root PTE 的 V=0 产生 stage-1 page fault) ∧ (该次 walk 留下 pte_valid=1 与 pageFault=1) ∧ (再次访问 VA=0x140000000 命中缓存 stage-1 翻译（io_req_bits_stage1Hit=1）) ∧ (请求携带 GPA=2^41（gvpn=0x20000000，GPA[63:41] 非零）) ∧ (stage1Hit 路径复用 stale 的 pte_valid=1 与 pageFault=1) ∧ (stage1Hit 路径抑制 gvpn_gpf) ∧ (G-stage 页表将 GPA[41:30]=1024 映射到含 0xdead000012345678 的 PA 0x80020000) ⇒ 结果属于允许集合：旧 Bare 映射读值 0 或新 Sv39x4 下的 guest-page fault（scause=21、htval=0x8000000000），不得返回 0xdead000012345678

## 运行结果

- `mm007f1b.bin`（raw，`case/attachments/mm007-f1-verification.zip:mm007-f1/bin/mm007f1b.bin`）× NEMU → `diff_mismatch`（退出码 1，148.345 s，instrCnt=2056，cycleCnt=11874）
  - 日志：`run/runs/mm007f1b-nemu/emu.log`
  - `Core  0's Commit SHA is: fe2288cb09, dirty: 0`
  - `pc=0x0080000548`：`a1 right=0x0000000000000bad / wrong=0xdead000012345678`
  - `pc=0x0080000548`：`scause right=0x0000000000000015 / wrong=0x000000000000000d`
  - `pc=0x0080000548`：`htval right=0x0000008000000000 / wrong=0x0000000000000000`
  - `Core 0: ABORT at pc = 0x80000548`；`Core-0 instrCnt = 2,056, cycleCnt = 11,874, IPC = 0.173151`
- `mm007f1b.bin`（raw，同一程序）× selfcheck/no-diff → `limit`（退出码 0，1037.573 s，instrCnt=8201，cycleCnt=50000）
  - 日志：`run/runs/mm007f1b-nodiff/emu.log`
  - 打印 `MM007F1B START`，未打印 `MM007F1B DONE`
  - `Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x80000680`；`Core-0 instrCnt = 8,201, cycleCnt = 50,000`

## AI 语义复核

- 结论：`matches_issue`（置信度 0.97）
- 是否为真实 RTL bug：`true`（依据：在精确匹配 commit `fe2288cb09`、`DefaultConfig`、1 core 的 RTL EMU + NEMU 上实际复现 `a1/scause/htval` 差异，RTL `stage1Hit` 路径存在 stale fault 状态复用并抑制 `gvpn_gpf`，no-diff 对照在 50,000 cycle 内停在 `0x80000680` 且未打印 DONE。）
- Issue 期望：同 VMID `hgatp` Bare→Sv39x4 切换及不足的地址特定 `HFENCE.GVMA` 后，目标 GPA `2^41` 只能得到旧 Bare 映射（读 0）或新 Sv39x4 下的 guest-page fault（`scause=21`、`htval=0x8000000000`），不得出现任意第三映射。
- 实际观察：difftest 在 `pc=0x80000548` 报告 `a1` 返回 `0xdead000012345678`，而 NEMU 期望 `0xbad`；`scause` 为旧的 `0xd` 而期望 `0x15`，`htval` 为 0 而期望 `0x8000000000`，随后 ABORT（`instrCnt=2056`、`cycleCnt=11874`）。
- 理由：`PageTableWalker` 的 `stage1Hit` 路径复用前次 walk 残留的 `pte_valid`/`pageFault`，抑制 `gvpn_gpf`；`PageTableCache` 复用 shared tag 缓存响应，使缓存 stage-1 翻译绕过 G-stage 越界检查并返回 magic 数据。固定输入、内存布局和唯一 magic 值排除了旧 Bare 映射解释。
- 替代解释：未发现程序错误或纯 fence 语义差异。省略完整 fence 只允许在旧/new 映射之间选择，不能授权读到第三物理页面；但 PA `0x80020000` 的归属来自源码、布局和唯一数据推断，不声称波形直接观察到最终总线 PA。
  - 证据：`run/runs/mm007f1b-nemu/emu.log:6,189,194,197,198-199`；`run/runs/mm007f1b-nodiff/emu.log:29846,29849-29850`；`case/programs/disasm/mm007f1b.disasm`（`0x80000548: ld t5,40(t6)`）

## RTL 分析

- `src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala:161,173-176,219-229,245-260,323-332`：`stage1Hit` 路径复用上一次 walk 遗留的 `pte_valid/pageFault`，在 `gvpn_gpf` 判断前抑制了 G-stage 越界检查。
- `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:220,363-383,651-660,714-732`：stage-1 缓存共享 tag 响应复用，使 GPA `2^41` 的 cached stage-1 翻译进入错误路径。
- 结果：目标 GPA 在 Sv39x4 下超出 `63:41` 必须全零的范围，却没有触发 guest-page fault；程序读到 `0xdead000012345678`，而非旧 Bare 映射的 0 或新模式下的 GPF。
- 本 case 使用 issue 附件中的原始程序四件套，未额外构造新程序；BIN 与 ELF 为附件精确副本，`build.sh` 重建 BIN 与保留 BIN 逐字节一致，重建 ELF 仅链接/ELF 元数据不同。

## RISC-V 规范分析

- 结论：`violation`（置信度 `high`）。
- 依据：RISC-V Privileged Architecture `v20260120 Official Release`，Volume II §15.5.1 Guest Physical Address Translation（印刷页 175 / PDF 页 182）要求 Sv39x4 GPA 的 `63:41` 位必须全为 0，否则产生 guest-page-fault；§15.5 Two-Stage Address Translation（印刷页 174 / PDF 页 181）与 §15.5.2 Guest-Page Faults（印刷页 176 / PDF 页 183）规定 G-stage 越界及 `htval` 语义。DUT 未触发 GPF 并返回无关页数据，构成规范违背。
- 详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析

- 完整波形由 trace-enabled EMU 生成于 `run/wave_full/mm007f1b-nemu.vcd`（2,442,075,865 bytes，SHA256 `89b7c9ffaf918f472db77baa8e5d5e10ae432f544e1ed13645a08e9905a1698a`）和 `run/wave_full/mm007f1b-nodiff.vcd`（10,044,871,383 bytes，SHA256 `9d4c450d38b7647fa13c3f45df760ae79961f3330c392d3595035bdbeac1bf12`），使用 wavekit 0.8.3 解析；报告完成后已清理并保留路径、字节数、SHA256、`complete` 与清理元数据，完整波形不进入 deliver。
- 交付关键窗口：`run/wave/mm007f1b-nemu_window.vcd`（cycles `10941..11928`）、`run/wave/mm007f1b-nodiff_window.vcd`（cycles `10941..13228`）；事件文本位于 `run/wave/text/`，清单为 `run/wave/wave_manifest.json`。
- 波形一致性判定：`consistent`（置信度 `high`）。两个 run 均在 `rob_commit` 观察到目标 PC `0x80000548`；cycle 11580 观察到 `scause=0x15`、`htval=0x8000000000`、`stval=0x140008000`，cycle 11723 观察到 phase 6/7 后保留的 `scause=0xd`、`stval=0x80000000`。
- 限制：目标 PC `0x80000548` 是 phase 6/7 目标 load 的 PC 而非异常 `mepc`，因此 `C5` 为 `unknown`；波形不直接观察最终总线 PA，`C7` 因无 UART 信号为 `unknown`。完整分析见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

## 结论

`reproduced`：在精确匹配 commit `fe2288cb09`、`DefaultConfig`、1 core 的 RTL EMU + NEMU 上，`mm007f1b.bin` 复现了 PTW `stage1Hit` 复用 stale fault 状态、绕过 GPA `2^41` 的 G-stage 越界检查并返回无关页数据的行为；difftest 差异、反汇编、no-diff 对照、RTL 分析和规范分析一致，`is_rtl_bug=true`、`deliver=true`。

产物目录 . · [result.json](../run/result.json)
