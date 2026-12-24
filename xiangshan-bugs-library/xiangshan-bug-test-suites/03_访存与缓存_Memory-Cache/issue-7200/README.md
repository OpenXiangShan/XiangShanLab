# #7200 Faulting V=1 PTE with G=1 retained as global in TLB/PageTableCache — 交付说明

## 结论

- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`9a65d57ba2a7b3dab3152485bdfb28a62542f54b`（`kunminghu-v3`）；CONFIG：`DefaultConfig`；NUM_CORES：`1`；EMU_THREADS：`8`；trace：`vcd`
- 参考模型：`selfcheck`（`--no-diff` 自检）；Spike `02b1dc182164bb73b19b050676dd89f0834f8b2e` 仅作原 probe 12 场景的架构对照
- EMU：`artifacts/emulator/emu-9a65d57ba2a7b3dab3152485bdfb28a62542f54b-DefaultConfig-c1-tvcd-th8`（SHA256 `90ad10cc2cc08addd447bae91a820f1a8167590f28d0edf10a444fc82375bcf3`）
- 实际运行：在精确匹配 trace-enabled EMU 上以 `--no-diff` 运行构造的最小复现程序 `case/programs/bin/probe-min.bin`，输出 `OBS done fails=0 g1bug=2 g0ok=1 c3ok=3`，退出码 0，`HIT GOOD TRAP at pc = 0x8000003c`（`instrCnt = 21,905`，`cycleCnt = 24,783`）；两个 G=1 场景第二次 load 仍 `mcause=13`，G=0 对照成功，完整 `SFENCE.VMA x0,x0` 后全部恢复。

## 目录结构

- `case/`：issue 元数据、附件（`case/attachments/issue-7200/`）、原附件程序 `probe.bin` 与构造最小复现程序 `probe-min.bin` 的四件套 `case/programs/{bin,elf,disasm,src}/` 及 `programs.json`。
- `artifacts/emulator/`：精确匹配 EMU 二进制、元数据与构建日志证据（`build.log`、`local_index.json`）；共享索引与构建目录只读使用。
- `run/`：`result.json`、`version.json`、运行记录 `run/runs/probe-min-selfcheck/`，派生关键窗口与事件文本 `run/wave/`（含 `wave_manifest.json`）；`run/wave_full/` 已完成清理，仅保留清理元数据。
- `report/`：`run_report.md`、`spec_analysis_report.md`、`spec_analysis.json`、`wave_analysis_report.md`、`wave_analysis.json`、`repro_lesson.md`。
- `environment/`、`validation/`、`manifest.json`、`SHA256SUMS`：收尾生成的版本、依赖、可移植性、独立复跑与完整性元数据。

## 快速校验

在包根目录执行：

```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

交付严格校验（收尾后对交付副本执行）：

```bash
python3 <xs-repro-skill-dir>/scripts/finalize_repro.py --check .
```

## 快速复跑

在包根目录执行（需使用 trace-enabled EMU 并生成完整波形，`--no-diff` 自检；观察耗时约 134 秒）：

```bash
artifacts/emulator/emu-9a65d57ba2a7b3dab3152485bdfb28a62542f54b-DefaultConfig-c1-tvcd-th8 \
  -i case/programs/bin/probe-min.bin \
  --no-diff --ram-size=128MB -C 400000 --dump-wave-full \
  --wave-path=run/wave_full/probe-min-selfcheck.vcd
```

期望结果：退出码 0，日志首行 `OBS done fails=0 g1bug=2 g0ok=1 c3ok=3`，结尾 `Core 0: HIT GOOD TRAP at pc = 0x8000003c`，`Core-0 instrCnt = 21,905, cycleCnt = 24,783`；周期上限 `-C 400000`，本次审计超时上限 7200 秒。完整波形分析后应清理，不进入交付包。

原附件 `case/programs/bin/probe.bin` 仍保留四件套；其 trace-enabled 完整波形运行在本次审计期间未在包内产出最终结果，因此本次实际运行对象为 `probe-min.bin`。

## 证据与判定

- 运行记录：`run/runs/probe-min-selfcheck/emu.log`（首行 `OBS done fails=0 g1bug=2 g0ok=1 c3ok=3`；L35334 `Core  0's Commit SHA is: 9a65d57ba2, dirty: 0`；L35337 `Core 0: HIT GOOD TRAP at pc = 0x8000003c`；L35338 `Core-0 instrCnt = 21,905, cycleCnt = 24,783, IPC = 0.883872`）、`run/runs/probe-min-selfcheck/result.json`、`run/result.json`。
- 反汇编：`case/programs/disasm/probe-min.disasm` 中目标 faulting load 为 `80001180: 00053503 ld a0,0(a0)`；三个 trial 分别覆盖跨 ASID G=1、修复 ASID1 + `SFENCE.VMA x0,ASID1` G=1、G=0 对照。
- RTL 根因：`MMUBundle.scala:840-850` 的 `pm.g := perm.g && perm.v` 与 `PageTableCache.scala:1009,1048` 的 `l0g`/`spg` 未排除 `perm.pf`；`MMUBundle.scala:155-157` 允许 `perm.g` 跨 ASID 匹配；`TLBStorage.scala:122-146` 的 ASID 定向 `SFENCE.VMA` 跳过 `g(i)==1` 条目。故障响应因此被当作 global 缓存并逃过定向 fence，造成重复虚假 page fault。
- 原附件与 Spike：`case/attachments/issue-7200/attachment/v3_repro/logs/parsed.json` 记录原 `probe.bin` 12 场景中六个 G=1 `klass=2`、六个 G=0 `klass=1`；`case/logs/spike_probe.log` 与 `case/logs/spike_summary.log` 记录原 `probe.elf` 目标 load 37 次、初始 PF13 12 次、后续成功 25 次（含 24 个 b/c load 与 identity 对照）。
- 判定与语义复核详见 `report/run_report.md`、`report/wave_analysis_report.md` 与 `run/result.json`；完整校验记录见 `validation/reproduce.json`。

## RISC-V 规范分析

规范判定 `overall_verdict=violation`（置信度 high），依据 The RISC-V Instruction Set Manual, Volume II: Privileged Architecture `v20260120 Official Release`（经 `/xs-riscv-manual` 核验为 `latest_verified`）：
- §12.2.1（手册第 128 页 / PDF 第 135 页）：ASID 定向 `SFENCE.VMA` 必须使该 ASID 的缓存条目失效，仅真正的 global mapping 例外。
- §12.3.1（手册第 132 页 / PDF 第 139 页）：G 位只标记所有地址空间共有的合法 global mapping。
- §12.3.2（手册第 134 页 / PDF 第 141 页）：faulting PTE 按步骤 3/4/5 只产生 page fault，不建立 translation。
- §12.3.2（手册第 135 页 / PDF 第 142 页）：缓存命中仅在 ASID 匹配或条目确属 global mapping 时成立；§12.4.1（手册第 137 页 / PDF 第 144 页）Sv39 使用同一算法。

详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析

完整波形在分析期间采集于 `run/wave_full/probe-min-selfcheck.vcd`（4,564,715,325 字节，SHA256 `60097eafe384cbd1bd4e158a3dbbc843fdab0da1db36f38d87e38c84d6e5066a`，`complete=true`），使用 wavekit 0.8.3 分析并生成派生窗口后已清理（`purged=true`，`purged_at=2026-12-23T13:11:43+08:00`，`purge_reason=analysis_and_report_complete`），原始路径、字节数、SHA256、`complete` 与清理元数据保留在 `run/result.json`、`run/runs/probe-min-selfcheck/result.json`、`run/wave/wave_manifest.json` 与 `report/wave_analysis.json`。交付关键窗口见 `run/wave/probe-min-selfcheck_window.vcd`（833,902 字节，cycles 13074..16074）及 `run/wave/text/probe-min-selfcheck_events.txt`，清单见 `run/wave/wave_manifest.json`，分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`；波形一致性判定 `consistent`（high，C1-C6 pass，C7 unknown 因无标准 RESULT/UART 行）。完整波形不进入交付包。

## 已知限制与未验证项

- 实际运行对象是本次审计构造的最小三场景程序 `probe-min.bin`（源码 `case/programs/src/probe-min.c`），不是 issue 原始附件程序；`probe-min.elf` 由源码编译生成并标为 `reconstructed`，`probe-min.s` 为字节级重建表示，重建 BIN 与 `probe-min.bin` 逐字节一致。
- 原附件 `probe.bin`/`probe.elf` 原样保留在 `case/programs/`；原 `probe.s` 是从原始 ELF 加载字节重建的等价汇编，重建 BIN 与原始 BIN 逐字节一致，但重建 ELF 在非加载元数据（symtab/strtab/.riscv.attributes/.comment 等）上与原始 ELF 不同，包内保留原始 ELF；原 `probe.bin` 的 trace-enabled 完整波形运行未在本次包内完成。
- issue 未显式写 `NUM_CORES`；`required_cores=1` 由精确匹配的共享 verified 索引行与 `artifacts/emulator/build.log` 的 `NUM_CORES=1` 共同确认，属推断配置。
- 本次运行使用 `--no-diff` 自检，不使用 NEMU/Spike 作为 difftest 参考库；Spike 对照仅基于原 `probe.elf` 的 12 场景程序，不能作为 `probe-min.bin` 的 difftest。
- 修复版 RTL 未在本包运行；`run/version.json:fix_commit` 为 `null`。
- 未运行完整 RISC-V 架构合规/ACT4 套件；未测试 Svvptc 等可选扩展。波形自动分析仅覆盖有限 PC/CSR/UART 信号，C7 因无标准 RESULT/UART 行为 `unknown`；完整因果链结合 RTL 源码与波形窗口人工核对。
- 独立环境复跑状态：`validation/reproduce.json`（收尾生成）。

## 文件来源

- 原始材料：`case/issue.json`、`case/comments.json`（issue 无评论，仅在需要时记录）、`case/attachments/issue-7200/`（含 `description.md`、`metadata.json`、原始 `xs_fault_pte_global_repro.zip` 与解压附件）。
- 程序：原 `probe.bin`/`probe.elf` 来自 issue 附件 `v3_repro/`，`probe.s` 由原始 ELF 加载字节字节级重建（`case/programs/src/probe.s`、`link.ld`、`build.sh`）；`probe-min.bin` 由本次构造源码 `case/programs/src/probe-min.c` 与 `case/programs/src/original/common/` 编译，`probe-min.s` 为对应字节级重建；详细 SHA256 与重建验证记录见 `case/programs/programs.json` 与 `run/result.json:programs`。
- EMU：来自项目共享只读 `artifacts/legacy-build/` 的精确匹配 trace-enabled EMU，包内 `artifacts/emulator/` 保留二进制、`build.log` 与元数据；未修改共享索引与构建目录。
- RTL 源码引用来自 commit `9a65d57ba2a7b3dab3152485bdfb28a62542f54b` 的 `MMUBundle.scala`、`PageTableCache.scala`、`TLBStorage.scala`；规范引用来自官方 RISC-V ISA Manual v20260120；报告与元数据为本次审计生成。
