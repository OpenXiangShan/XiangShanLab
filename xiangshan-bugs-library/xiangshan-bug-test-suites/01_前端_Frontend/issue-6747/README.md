# #6747 Execute breakpoints misfire after MIE/SIE updates — 交付说明

## 结论

- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`；`program_reproduced=true`
- RTL commit：`2acbf327cf7fb514593acc00d4c41117ec499e08`（短 SHA `2acbf327cf`，`kunminghu-v2` 分支）；CONFIG：`DefaultConfig`；NUM_CORES：`1`（由精确提交构建证据和单核日志确定，记录 `config_verified=true`、`config_match=true`）
- 参考模型：Spike，`artifacts/references/ready-spike.so`，SHA256 `45329fdec4c8ae8cfd3f931cdd2636745d0575c6179cc4cc0f90576c340442eb`（`commit_verified=false`，issue 原始参考哈希 `4ef822...` 本地不可得）
- EMU：`artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08-dynamic`，SHA256 `40142976e40d5071cf55bc31d2eb5c9818d2fee3b7e32a49658148af1a662775`，大小 279,862,496 字节；由精确干净 commit 在隔离环境动态构建（`artifacts/emulator/build-dynamic.log`，`[CommitIDModule] SHA=2acbf327cf`、`dirty=0`、rc=0）；共享静态精确提交 EMU 加载动态 Spike 参考时 SIGSEGV，故采用该动态构建（静态构建与日志保留在 `artifacts/emulator/` 供来源核对）
- 核心结论：前端 PreDecode/F3 使用组合 `triggerCanRaiseBpExp`（基于当前 `mstatus.MIE`/`sstatus.SIE`）生成 action=0 执行断点标记，但只改 MIE/SIE 的 `csrs/csrc` 写入不在 `NewCSR.flushPipe` 中，已预取的目标指令保留旧 trigger 标记，造成 0→1 漏触发（A-n0/SA-n0）、1→0 误触发（B-n0/SB-n0），违反 RISC-V Debug Specification 1.0 §5.4 方案 1

## 目录结构

- `case/`：原始 issue 与附件（`case/attachments/issue-6747/`）、`case/issue.json`、9 个程序四件套 `case/programs/{bin,elf,disasm,src}`、`case/programs/programs.json`
- `artifacts/`：包内动态精确提交 EMU、静态构建与构建日志/commit 证据（`artifacts/emulator/`）、Spike 参考库（`artifacts/references/`）
- `run/`：`result.json`、`version.json`、9 个运行目录 `run/runs/<case>-spike/{result.json,emu.log,command.json,environment.json}`；`run/wave/` 为派生的关键窗口 VCD、事件文本与 `wave_manifest.json`；完整波形已清理，仅在 JSON 记录中保留路径/字节数/SHA256/complete/purged 元数据
- `report/`：`run_report.md`、RISC-V 规范分析 `spec_analysis_report.md`/`spec_analysis.json`、波形分析 `wave_analysis_report.md`/`wave_analysis.json`、可复用经验 `repro_lesson.md`
- `environment/`：版本与依赖清单（收尾打包生成）
- `validation/`：完整性、可移植性与隔离 `/dev/shm` 复跑记录（收尾打包生成）

## 快速校验

```bash
sha256sum -c SHA256SUMS
python3 ../../../tools/validate_repro/validate_repro.py .
python3 ../../../tools/validate_repro/validate_repro.py --strict .
```

- 第一条校验包内所有登记文件；后两条按 xs-repro 严格规则检查 `result.json`、程序四件套、运行目录一致性、EMU/参考哈希、波形清理元数据与报告；也可使用 xs-repro 的 `scripts/finalize_repro.py --check .` 做等价严格校验。

## 快速复跑

以下命令均在包根目录执行，使用包内动态精确提交 EMU 与 Spike 参考库；`--ram-size=2GB -I 2000 -C 200000` 与记录运行一致，单次运行超时上限 300 秒：

```bash
artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08-dynamic -i case/programs/bin/A-n0.bin --diff artifacts/references/ready-spike.so --ram-size=2GB -I 2000 -C 200000 --dump-wave-full --wave-path=run/wave_full/A-n0-spike.vcd
artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08-dynamic -i case/programs/bin/B-n0.bin --diff artifacts/references/ready-spike.so --ram-size=2GB -I 2000 -C 200000 --dump-wave-full --wave-path=run/wave_full/B-n0-spike.vcd
artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08-dynamic -i case/programs/bin/SA-n0.bin --diff artifacts/references/ready-spike.so --ram-size=2GB -I 2000 -C 200000 --dump-wave-full --wave-path=run/wave_full/SA-n0-spike.vcd
artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08-dynamic -i case/programs/bin/SB-n0.bin --diff artifacts/references/ready-spike.so --ram-size=2GB -I 2000 -C 200000 --dump-wave-full --wave-path=run/wave_full/SB-n0-spike.vcd
```

- 控制实验用相同命令模板替换程序名与 wave 路径：`C0.bin`、`HS0.bin`、`LDA.bin`、`LDB.bin`、`STA.bin` 对应 `run/wave_full/{C0,HS0,LDA,LDB,STA}-spike.vcd`。
- 期望输出/签名：
  - A-n0：`diff_mismatch`、`ABORT`（exit_code=1），目标 `0x80000030` 被提交，RTL `mcause=0, mepc=0`，参考 `mcause=3, mepc=0x80000030`；
  - B-n0：`diff_mismatch`、`ABORT`（exit_code=1），目标 `0x80000034` 误触发 breakpoint，RTL `mcause=3, mepc=0x80000034, MPIE=0`；
  - SA-n0：`diff_mismatch`、`ABORT`（exit_code=1），目标 `0x80000084` 被提交，RTL `scause=0, sepc=0`，参考 `scause=3, sepc=0x80000084`；
  - SB-n0：`diff_mismatch`、`ABORT`（exit_code=1），目标 `0x80000084` 误触发 delegated breakpoint，RTL `scause=3, sepc=0x80000084, SPIE=0`；
  - C0/HS0/LDA/STA：`diff_mismatch`、`ABORT`（exit_code=1），仅 `t2`（right=1, wrong=0）handler-step 差异，commit trace 在目标处以 cause 3 触发异常；LDB：`limit`（exit_code=0），无 difftest diff，`instrCnt=2000`、`pc=0x80000060`。
- 波形：重跑会在 `run/wave_full/` 生成完整 VCD；本次记录运行完成后已按策略清理完整波形并保留元数据，重跑时重新采集。

## 证据与判定

- 逐次运行记录：`run/runs/A-n0-spike/result.json`、`B-n0-spike`、`SA-n0-spike`、`SB-n0-spike`、`C0-spike`、`HS0-spike`、`LDA-spike`、`LDB-spike`、`STA-spike`，均包含 `outcome`、`exit_code`、`diffs`、`events`、`metrics`、`command`、`wave` 元数据。
- 关键日志：
  - `run/runs/A-n0-spike/emu.log:43`（提交目标 PC）、`:79-87`（trap CSR diffs 与 ABORT）；
  - `run/runs/B-n0-spike/emu.log:42`（目标 PC 处 exception cause 3）、`:77-83`（差异与 ABORT）；
  - `run/runs/SA-n0-spike/emu.log:60`（提交目标 PC）、`:96-105`（委托 breakpoint 缺失 diffs）；
  - `run/runs/SB-n0-spike/emu.log:61`（目标 PC 处 exception cause 3）、`:96-103`（委托 breakpoint 误触发 diffs）；
  - 控制实验参见 `run/runs/{C0,HS0,LDA,STA}-spike/emu.log` 中 exception 行与仅 `t2` diff；`LDB-spike/emu.log:29831-29832` 为 `EXCEEDING CYCLE/INSTR LIMIT`。
- 语义复核摘要：`run/result.json:ai_triage.conclusion=matches_issue`，置信度 `high`；RTL 根因、事件方向、控制实验与替代解释排查见 `report/run_report.md` 的“AI 语义复核”和“RTL 分析”节。
- 规范与波形：`report/spec_analysis_report.md`（Debug Spec 1.0 §5.4，`violation`，high）；`report/wave_analysis_report.md`（`consistent`，high）。
- 程序重建验证：9 个程序四件套与 SHA256 见 `case/programs/programs.json` 与 `run/result.json:programs`；回编译 BIN 均逐字节一致，ELF 因 `.riscv.attributes` 架构字符串差异不逐字节一致（`.text`/`.data` 一致），详见 `programs.json` 的 `rebuild.elf_mismatch`。

## RISC-V 规范分析

已完成，见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

- 说明：`/xs-riscv-manual` 覆盖 RISC-V ISA 手册（非特权/特权卷），不覆盖 Debug Specification；因此控制性规范直接核验官方 RISC-V 文档站发布的 **The RISC-V Debug Specification, Version 1.0, Revised 2025-02-21: Ratified**（2026-12-23 核对），来源与版本如实记录。
- 结论：`violation`（置信度 `high`）。
- 依据：§5.4 Native Triggers 方案 1，印刷页 61–62 / PDF 第 66–67 页（方案 1 在印刷页 62 / PDF 第 67 页）：M 态 `mstatus.MIE=0` 时必须阻止 action=0 trigger 匹配/触发；若 `medeleg[3]=1`，S 态 `sstatus.SIE=0` 时同样阻止；若 `medeleg[3]=1 && hedeleg[3]=1`，VS 态 `vsstatus.SIE=0` 时同样阻止。另核对 §5.2 Actions 与 §5.3 Priority（印刷页 60–63 / PDF 第 65–68 页）。
- 官方 PDF：<https://docs.riscv.org/reference/debug/_attachments/riscv-debug-specification.pdf#page=67>（SHA256 `ce2787b25233a6109c9bc767b2bc497798148b721390f72fb9b48ff0ed986fc8`）。
- 未确认项：VS 态 + `hedeleg[3]=1` 组合未单独运行（issue 附件仅覆盖 M 态与 `medeleg[3]=1` S 态）；未重建/重跑 v3 commit。

## 波形分析

- 完整波形在分析期间生成于 `run/wave_full/`（9 个 run，全部由 trace-enabled EMU 通过 `--dump-wave-full` 捕获），由 `scripts/wave_analyze.py`（wavekit 0.8.3，`TOP.clock` 上升沿）分析全部 9 个 run；分析报告完成后完整波形已清理（共 15,245,796,474 字节），原始路径、字节数、SHA256、`complete=true`、`purged=true`、`purged_at`、`purge_reason` 元数据保留在 `run/result.json`、各 `run/runs/*/result.json`、`run/wave/wave_manifest.json` 与 `report/wave_analysis.json`；完整波形不进入 `deliver/`、`manifest.json` 或 `SHA256SUMS`。
- 交付关键窗口与事件文本见 `run/wave/`（`<run>_window.vcd`、`text/<run>_events.txt`），波形清单见 `run/wave/wave_manifest.json`，分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`。
- 一致性判定：`bug_consistency.verdict=consistent`，置信度 `high`，`status=pass`；9 个 run 均验证目标 PC 出现于波形 PC/ROB 信号且与反汇编指令对应，B-n0/SB-n0 的误 trap CSR 状态、C0/HS0/LDA/STA 的正确触发状态、A-n0/SA-n0 的漏触发提交状态及 LDB 无 trap 状态均与运行日志一致（LDB 因无 trap/CSR 期望单独为 `partially_consistent`，聚合无矛盾项）。

## 已知限制与未验证项

- 隔离环境复现：`validation/reproduce.json` 由收尾脚本在 `/dev/shm` 包副本中执行全部 `reproduced=true` 运行并记录状态。
- 原始 issue 构建状态为 `dirty:1`，未归档构建时补丁；本次使用干净 checkout 的精确提交 `2acbf327cf` 动态重建，复现了核心架构模式，但日志细节（如 B-n0/SB-n0 附加寄存器差异、首次分叉时机、commit trace 是否含汇编助记符）与 issue 附件 dirty 日志不完全相同。
- 共享静态精确提交 EMU（`artifacts/emulator/emu-2acbf327cf...`）加载动态 Spike 参考时因静态/动态 libstdc++ TLS 不匹配 SIGSEGV；实际运行使用隔离干净动态构建（`artifacts/emulator/emu-2acbf327cf...-dynamic`，`dirty=0`，构建日志完整），两者来源与证据均保留在包内。
- 参考模型：issue 原始 Spike `reference_sha256=4ef822...` 本地不可得，使用包内 `artifacts/references/ready-spike.so`（SHA256 `45329fde...`），`commit_verified=false` 已如实记录；该参考在相同程序上的触发行为符合 Debug Spec 1.0。
- 配置推断：issue 未显式给出 CONFIG/NUM_CORES，`DefaultConfig`/1 core 依据精确提交动态构建日志（`CONFIG=DefaultConfig NUM_CORES=1`）与单核运行日志确定，记录 `config_verified=true`、`config_match=true`。
- 程序重建：9 个程序重建 BIN 与原始 BIN 逐字节一致，但重建 ELF 因 `.riscv.attributes` 架构映射字符串不同（原始无 `_zaamo1p0_zalrsc1p0`）不逐字节一致，`.text`/`.data` 载荷一致；该差异已在 `case/programs/programs.json` 明确标注，未宣称 ELF 全等。
- 控制实验：C0/HS0/LDA/STA 保留 issue README 文档化的 handler-step `t2` 比较偏移（right=1, wrong=0），但 commit trace 证明触发结果与参考一致；LDB 在 MIE=0 下不触发且无 difftest diff，因循环运行命中 `-I 2000` 上限；这些探针不直接证明主 bug，仅用于排除对照。
- 波形分析：自动脚本仅读取 40 个有限的 PC/CSR/UART 信号，未证明完整流水线因果链；完整因果解释依赖结合精确提交 RTL 静态分析（见 `report/run_report.md`“RTL 分析”）；完整波形已清理并保留元数据。
- 未单独运行验证 VS 态 + `hedeleg[3]=1` 组合；未重建或重跑 v3 commit `96c3f568f9`。
- 源码包内不包含 XiangShan RTL 源码树；所有 RTL 源码结论基于精确 commit `2acbf327cf7fb514593acc00d4c41117ec499e08` 的 `git show`/`git grep` 核对，可按提交复核。

## 文件来源

- 原始 issue 与附件：`case/issue.json`、`case/attachments/issue-6747/description.md`、`case/attachments/issue-6747/metadata.json`、`case/attachments/issue-6747/source/program-01.txt`、`case/attachments/issue-6747/source/sdtrig-reproducer.zip`（附件压缩包，包含 9 个 case 的 `program.img`/`program.elf`/`program.S` 及 README/环境记录）。
- 程序与源码：`case/programs/programs.json`；9 个同 stem 四件套 `case/programs/{bin,elf,disasm,src}/{A-n0,B-n0,SA-n0,SB-n0,C0,HS0,LDA,LDB,STA}.*`，其中 `bin/*.bin` 为附件原始 BIN，`src/*.s` 为附件原始 `program.S`，`disasm/*.disasm` 由对应 ELF 生成，链接脚本 `case/programs/src/link.ld`；重建差异见 `programs.json` 的 `rebuild.elf_mismatch`。
- EMU 与构建证据：`artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08-dynamic`、`artifacts/emulator/build-dynamic.log`、`artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08`、`artifacts/emulator/build.log`、`artifacts/emulator/commit.txt`、`artifacts/emulator/emu.sha256`、`artifacts/emulator/local_index.json`。
- 参考模型：`artifacts/references/ready-spike.so`（本地可用 Spike 参考库，SHA256 已记录）。
- 运行与报告：`run/result.json`、`run/version.json`、`run/runs/<case>-spike/`、`run/wave/`、`report/run_report.md`、`report/spec_analysis_report.md`、`report/spec_analysis.json`、`report/wave_analysis_report.md`、`report/wave_analysis.json`、`report/repro_lesson.md`。
- 生成元数据：`manifest.json`、`SHA256SUMS`、`environment/`、`validation/` 由 xs-repro `scripts/finalize_repro.py` 收尾生成。
