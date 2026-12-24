# #7027 LoadUnit: NC/IO loads hang on a DCache corruption error — 交付说明

## 结论

- issue：#7027（XiangShan `kunminghu-v2`，OpenXiangShan/XiangShan）
- 判定：`verdict=reproduced`、`is_rtl_bug=true`、`program_reproduced=true`、`deliver=true`
- 精确匹配运行环境：RTL 提交 `9c53db086a3b5bfe7a95a57e18de0e9662d64a38`、`KunminghuV2Config`、1 core、trace-enabled VCD EMU（threads 16、difftest 0、NO_DIFF=1），SHA256 `59860729d32be62f26bc6134315f4c0a237416f9b04c6c26b2d1310f244b3c12`
- 结论摘要：在构造的 `nc-err.bin` / `io-err.bin` 中，CtrlUnit 注入 L1D TL corrupt 后，cacheable 重载触发一次 cause 19（UART `r 01`），随后 S 模式 PBMT=NC/IO 首次 alias load 不再退休、无 `v` 完成行，复现 issue 挂起；`NOINJ` 对照 `nc-control.bin` / `io-control.bin` 正常完成并打印 `v 0000000000000000 00 00`。根因与修复说明见 `report/run_report.md`（核心bug、RTL 分析、AI 语义复核、波形分析）。
- 原始附件 `nc-first-pass-err.zip` 在输入中缺失且 URL 返回 HTTP 404；四个程序为依据 issue 描述构造的最小复现/对照程序，四件套与重建验证均在包内。

## 目录结构

- `case/issue.json`：issue 元数据、期望/实际行为、候选 commit、精确配置、顺序 `trigger_conditions`。
- `case/attachments/issue-7027/`：输入目录只读复制的 `description.md`、`metadata.json`、`source/program-01..03.scala` 及 `attachment_manifest.json`（记录原附件 HTTP 404）。
- `case/programs/{bin,elf,disasm,src}/`：四个同 stem 四件套 `nc-err`、`nc-control`、`io-err`、`io-control`（`.bin/.elf/.disasm/.s`）与 `src/build.sh`、`src/link.ld`；SHA256 与重建信息见 `case/programs/programs.json`。
- `artifacts/emulator/`：包内精确匹配 EMU `emu-9c53db086a3b5bfe7a95a57e18de0e9662d64a38`、`build.log`、`local_index.json`、`metadata.json`、`commit.txt`、`submodules.txt`、`difftest_profile.json`、`emu.sha256`。
- `artifacts/references/`：保留空目录（`reference_model=selfcheck`，无外部参考库路径）。
- `run/version.json`：commit/config/core 匹配与 EMU 证据。
- `run/result.json`：机器可读结果、程序哈希、4 次运行记录、波形摘要与 `wave` 字段。
- `run/runs/<run-id>/{command.json,environment.json,emu.log,result.json}`：四次运行（`nc-err-selfcheck`、`nc-control-selfcheck`、`io-err-selfcheck`、`io-control-selfcheck`）。
- `run/wave/`：由完整波形派生的关键窗口 `*_window.vcd`、事件摘录 `text/*_events.txt`、`wave_manifest.json`。
- `run/wave_full/`：完整波形仅存在于 workplace 分析阶段，分析/报告完成后清理；交付包不含 `run/wave_full/**`，仅在记录中保留路径、字节数、SHA256、`complete` 与清理元数据。
- `report/run_report.md`：复现报告；`report/wave_analysis_report.md` / `report/wave_analysis.json`：波形分析报告；`report/repro_lesson.md`：复现经验。
- `environment/{versions.json,dependencies.json}`、`validation/{integrity.json,portability.json,reproduce.json}`、`manifest.json`、`SHA256SUMS`：环境、完整性、可移植性、隔离复跑与包校验元数据。

## 快速校验

```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
python3 <xs-repro-skill-dir>/scripts/finalize_repro.py --check .
```

- 包内不含 `run/wave_full/**`；`SHA256SUMS` 与 `manifest.json` 覆盖交付文件。
- 隔离复跑记录在 `validation/reproduce.json`（`/dev/shm` 包副本校验 SHA256SUMS 后强制完整波形复跑），最终状态以 `finalize_repro.py` 输出为准。

## 快速复跑

在交付包根目录（所有程序与 EMU 均为包内相对路径）执行：

```bash
# 错误程序（预期打印 S / r 01 / n，之后无 v 行）
./artifacts/emulator/emu-9c53db086a3b5bfe7a95a57e18de0e9662d64a38 -i case/programs/bin/nc-err.bin --no-diff -C 15000
./artifacts/emulator/emu-9c53db086a3b5bfe7a95a57e18de0e9662d64a38 -i case/programs/bin/io-err.bin --no-diff -C 15000

# NOINJ 对照（预期打印 S / r 00 / n / v 0000000000000000 00 00）
./artifacts/emulator/emu-9c53db086a3b5bfe7a95a57e18de0e9662d64a38 -i case/programs/bin/nc-control.bin --no-diff -C 15000
./artifacts/emulator/emu-9c53db086a3b5bfe7a95a57e18de0e9662d64a38 -i case/programs/bin/io-control.bin --no-diff -C 15000
```

- 如需强制采集完整波形，可追加 `--dump-wave-full --wave-path=run/wave_full/<run-id>.vcd`；隔离复跑由 `isolated_rerun.py` 自动追加该参数，不通过 `--extra-arg` 传入。
- 精确匹配 EMU 以 `NO_DIFF=1` / `-DCONFIG_NO_DIFFTEST` 构建，日志无 `HIT GOOD TRAP` / `EXCEEDING CYCLE/INSTR LIMIT` 终止行；通过 UART 输出、自检正则与 commit marker `Core  0's Commit SHA is: 9c53db086a, dirty: 0` 判定。
- 重建程序：`case/programs/src/build.sh <output-dir>`；四个 BIN/ELF 已与包内文件逐字节对比一致。

## 证据与判定

- 输入证据：`case/attachments/issue-7027/description.md`、`metadata.json`、`source/program-01..03.scala`；issue 描述引用 `LoadUnit.scala:1647-1651`、`:1374`、`:1582`、`:1643` 与 `LoadQueueUncache.scala:364`；Environment 指定 XiangShan `9c53db086a`、`KunminghuV2Config`、1 core、Verilator emu、difftest disabled。
- EMU 精确匹配证据：`artifacts/emulator/local_index.json`、`artifacts/emulator/build.log`（worktree `HEAD=9c53db086a3b5bfe7a95a57e18de0e9662d64a38`、`make CONFIG=KunminghuV2Config emu NUM_CORES=1 EMU_TRACE=1 EMU_THREADS=16 WITH_CHISELDB=1 WITH_CONSTANTIN=0 NO_DIFF=1`、`-DNUM_CORES=1 -DCONFIG_NO_DIFFTEST -DEMU_THREAD=16 --trace --threads 16`、`[CommitIDModule] SHA=9c53db086a dirty=0`、`exit=0`）与运行日志 commit marker。
- 运行证据：`run/runs/nc-err-selfcheck/emu.log`、`nc-control-selfcheck/emu.log`、`io-err-selfcheck/emu.log`、`io-control-selfcheck/emu.log` 及各自 `result.json`；UART 自检 `matches_expected=true`，退出码 0，无启动错误。
- 波形证据：`report/wave_analysis.json` 判定 `bug_consistency.verdict=consistent`（置信度 `high`，4 runs）；窗口波形与事件摘录在 `run/wave/`；四份完整波形 SHA256 与清理元数据保留在 `run/wave/wave_manifest.json`、`report/wave_analysis.json`、`run/result.json:wave` 与 `run/runs/*/result.json`。
- 判定：`reproduced=true`、`is_rtl_bug=true`、`program_reproduced=true`、`deliver=true`；`semantic_verdict=matches_issue`、`issue_validity=valid`。详见 `report/run_report.md` 与 `run/result.json`。

## RISC-V 规范分析

未进行 RISC-V 规范分析。本案例是 XiangShan LoadUnit/LoadQueueUncache 的进展性缺陷：PBMT=NC/IO load 首趟遇到 L1D 同物理行 delayed corruption 时，实现既不完成访问也不报告异常或重放；复现依赖实现私有 CtrlUnit pseudo-ECC 注入，未提出规范条款主张，因此未生成 `report/spec_analysis_report.{md,json}`。

## 波形分析

- 使用 wavekit 0.8.3（`scripts/wave_analyze.py`）分析全部 4 个 run 的完整波形；一致性判定 `consistent`（`high`），无 fail 或 contradiction。
- 每个 run 的 C1-C5 均 `pass`：`reproduced && is_rtl_bug`、目标 PC 解析、目标 PC 在 disasm、目标 PC 在波形 ROB commit 事件中观察到、trap CSR `mepc`/`mcause` 与目标 PC 匹配（err 目标 `0x80000180`：cycle 5322 `mcause=0x13`、`mtval=0x80500000`；control 目标 `0x800001fc`：cycle 6005/6023 `mcause=0x9`）。C6/C7 为 `unknown`（issue 未以 CSR 赋值形式给出实际值，且无自检 RESULT 行/波形 UART 信号）。
- 关键窗口：`run/wave/nc-err-selfcheck_window.vcd`（cycles 5027..6172）、`run/wave/nc-control-selfcheck_window.vcd`（5844..6357）、`run/wave/io-err-selfcheck_window.vcd`（5027..6172）、`run/wave/io-control-selfcheck_window.vcd`（5862..6375）；事件摘录在 `run/wave/text/`，清单在 `run/wave/wave_manifest.json`，报告为 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。
- 完整波形 `run/wave_full/` 仅用于 workplace 分析，分析/报告完成后清理并保留路径、字节数、SHA256、`complete`、`purged`/`purged_at`/`purge_reason`；交付包不包含 `run/wave_full/**`。

## 已知限制与未验证项

- 原附件 `nc-first-pass-err.zip` 不可得（HTTP 404），issue 原始四个 BIN/ELF 未运行；本包四个程序为构造最小复现/对照程序（`kind=constructed`），已通过独立重建验证 BIN/ELF 逐字节一致，issue 原图结果仅作为输入证据对照。
- 运行上限使用 `-C 15000`（issue 原图使用 `-C 200000`）以控制完整波形体积；err 程序在 15000 cycles 内未出现 `v` 完成行并满足自检，control 均在上限前完成。未在 200000 cycles 下重复采集完整波形。
- 使用的精确匹配 EMU 为 trace-enabled VCD 变体（threads 16、difftest 0、chiseldb 1、constantin 0），与 issue 的 diff disabled 行为一致；因 `-DCONFIG_NO_DIFFTEST`，无 `HIT GOOD TRAP`/`EXCEEDING` 打印，而采用 UART 自检与 commit marker。
- issue metadata 标明 `has_comments=false`，未抓取评论。
- 波形自动检查 C6/C7 为 `unknown`，完整流水线因果链由报告 RTL 分析与日志/波形事件人工核对，自动化脚本未证明全部内部信号因果。
- 共享 `artifacts/emu` 索引/构建目录和 issue 输入目录全程只读，未修改。
- 未进行 RISC-V 规范分析（见上节）。

## 文件来源

- issue 输入复制：`case/attachments/issue-7027/{description.md,metadata.json,source/program-01..03.scala}`；外部附件 `nc-first-pass-err.zip` 缺失（HTTP 404），见 `attachment_manifest.json`。
- EMU 与构建证据：共享 `artifacts/emu` verified 行复制到 `artifacts/emulator/`（`emu-9c53...`、`build.log`、`local_index.json`、`metadata.json` 等），仅复制读取，未修改共享目录。
- 构造程序与源码：`case/programs/src/{nc-err,nc-control,io-err,io-control}.s`、`build.sh`、`link.ld` 由本任务依据 issue 描述/源码摘录编写并构建；`bin/elf/disasm` 由该源码与工具链生成。
- 运行与波形产物：`run/runs/`、`run/wave/`、`report/wave_analysis_report.md`、`report/wave_analysis.json` 由精确匹配 EMU、`run_emu.py`、`wave_analyze.py` 生成；`report/run_report.md`、`README.md`、`report/repro_lesson.md` 与 `run/result.json` 由本任务编写；`manifest.json`、`SHA256SUMS`、`environment/`、`validation/` 由收尾工具生成。
