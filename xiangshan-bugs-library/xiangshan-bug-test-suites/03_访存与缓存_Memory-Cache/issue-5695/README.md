# #5695 Misaligned accesses to non-idempotent regions raise AddrMisaligned instead of AccessFault — 交付说明

## 结论

- 判定：`reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`ea1c3d0eb5b5811691f8f003237e5df4d3c3b0ec`（issue 未提供精确 commit，按创建日期在 kunminghu-v2 date-inferred，并经隔离精确 commit 构建与运行时 marker 核实）
- CONFIG：`DefaultConfig`（issue 明确）；NUM_CORES：`1`（issue 未说明，由隔离构建参数与运行时单 Core 0 推断）
- 参考模型：`selfcheck`（`--no-diff`，无外部 Spike/NEMU）
- EMU：`matched`，`artifacts/emulator/emu-ea1c3d0eb5b5811691f8f003237e5df4d3c3b0ec-default`（隔离 clean worktree 精确 commit 构建，DefaultConfig / 1 core / trace=vcd，静态链接；构建记录 `artifacts/emulator/build.log`）
- 关键运行结果：`RESULT: LOADCAUSE=0000000000000004 STORECAUSE=0000000000000006 MTVAL=0000000020000001 0000000020000001 TRAPS=0000000000000002 FLAGS=0000000000000001 0000000000000000 0000000000000001 0000000000000000 STATUS=0000000000000000`；平台 HIT GOOD TRAP at pc=0x8000021c

## 目录结构

- `case/`：issue 元数据（`issue.json`）、原始输入副本（`attachments/original_input/`）、评论（`comments.json` / `comments.md`）、程序四件套（`programs/{bin,elf,disasm,src}/repro_mmio_misaligned.*`）及清单 `programs/programs.json`
- `artifacts/emulator/`：精确 commit 的 trace-enabled 静态链接 EMU、构建日志 `build.log`、包内索引 `local_index.json`
- `run/`：`result.json`（最终判定与证据）、`version.json`（提交/EMU 版本证据）、`runs/repro_mmio_misaligned.bin-selfcheck/`（运行日志与结果）、`wave/`（派生关键窗口、事件文本与 `wave_manifest.json`）
- `report/`：`run_report.md`（复现报告）、`spec_analysis.md/json`（RISC-V 规范分析）、`wave_analysis_report.md` / `wave_analysis.json`（波形一致性分析）、`repro_lesson.md`（复现经验）
- `environment/`：版本与依赖记录（由打包脚本生成）
- `validation/`：完整性、可移植性与隔离复跑记录（由打包脚本生成）
- `manifest.json` / `SHA256SUMS`：交付文件清单与校验和（不包含 `run/wave_full/**`）

## 快速校验

```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
python3 <xs-repro-skill-dir>/scripts/finalize_repro.py --check .
```

## 快速复跑

```bash
artifacts/emulator/emu-ea1c3d0eb5b5811691f8f003237e5df4d3c3b0ec-default   -i case/programs/bin/repro_mmio_misaligned.bin   --no-diff --ram-size=256MB -I 100000 -C 60000   --dump-wave-full --wave-path=run/wave_full/repro_mmio_misaligned.bin-selfcheck.vcd
```

期望输出：日志包含 `RESULT: LOADCAUSE=0000000000000004 STORECAUSE=0000000000000006 ... TRAPS=0000000000000002 ... STATUS=0000000000000000` 与 `HIT GOOD TRAP at pc = 0x8000021c`；超时/周期上限：`-C 60000`（约 220 秒，产出约 3.77GB 完整波形，需预留磁盘空间）。完整波形仅用于分析/报告，完成后按策略清理；包内复跑记录见 `validation/reproduce.json`。

## 证据与判定

- 运行时日志：`run/runs/repro_mmio_misaligned.bin-selfcheck/emu.log`（第 4 行 marker `ea1c3d0eb5, dirty: 0`；第 7 行 RESULT 行；第 29829/29830 行 good trap 与指令/周期数）。
- 运行结果与自检：`run/runs/repro_mmio_misaligned.bin-selfcheck/result.json`（`outcome=good_trap`、`exit_code=0`、`timed_out=false`、`selfcheck.matches_expected=true`），完整波形元数据保留在 `run/result.json`、`run/runs/*/result.json` 中（`purged=true`）。
- 报告：`report/run_report.md`；结构化判定：`run/result.json`；完整触发条件合取式与 `完整规则` 见报告首个二级章节及 `case/issue.json:trigger_conditions`。
- 程序证据：四件套 SHA256 与重建记录见 `case/programs/programs.json`；ELF 为从 `.s` 和 `link.ld` 重建的 `reconstructed` ELF，回编译 BIN/ELF/DISASM 逐字节一致。

## RISC-V 规范分析

已进行，见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。依据最新已核验版 RISC-V Privileged Architecture v20260120 §3.6.7 Idempotency PMAs（印刷第 69 页 / PDF 第 76 页），非幂等区域上的非对齐访问“should raise access-fault exceptions rather than address-misaligned exceptions”；运行时与静态 RTL 均显示 mcause=4/6 而非推荐的 5/7，判定 `violation`（置信度 `medium`，因原文为 NOTE 内 `should` 推荐而非强制 `must`）。

## 波形分析

- 完整波形 `run/wave_full/repro_mmio_misaligned.bin-selfcheck.vcd`（3,770,326,162 字节，SHA256 `10a89a960ac1f164c12d4f4b01eb26250001ff7ab796a22d6a97ca9642ffaae2`，`complete=true`）仅用于分析，报告完成后已按策略清理（保留路径、字节数、SHA256、`complete` 与 `purged` 元数据），不进入交付包、`manifest.json` 或 `SHA256SUMS`。
- 波形分析与一致性判定见 `report/wave_analysis_report.md`、`report/wave_analysis.json`：`bug_consistency.verdict = consistent`（置信度 `high`），C1–C7 全部 `pass`；目标 PC `0x80000038`（`lw x5,0(x19)`）在波形中被观察到，cycle 8376 trap CSR 为 `mcause=0x4, mepc=0x80000038, mtval=0x20000001`，cycle 8467 为 `mcause=0x6, mepc=0x80000054`，cycle 18930 UART 输出与日志 RESULT 行一致。
- 派生关键窗口 `run/wave/repro_mmio_misaligned.bin-selfcheck_window.vcd`（49,111 字节，SHA256 `37ca7c6ef0d344ae884b1dca7563d9370a801c467b18c69eef1f2df23a4dc1c6`，cycles 8212..8804）与事件文本 `run/wave/text/repro_mmio_misaligned.bin-selfcheck_events.txt` 位于 `run/wave/`，清单为 `run/wave/wave_manifest.json`（schema_version 2）。

## 已知限制与未验证项

- RTL commit 为按 issue 创建日期（2026-03-17T17:15:16Z）推断的 kunminghu-v2 最新提交 `ea1c3d0eb5b5811691f8f003237e5df4d3c3b0ec`，issue 未给出精确 commit；issue 引用行号与候选提交略有偏移（LoadUnit 1312-1314 vs 1331-1335；StoreUnit 388 vs 403/492）。
- NUM_CORES 未在 issue 中指定，取隔离构建的 1 core 并在结果中标注推断。
- issue 无原始程序附件，`source/program-*.scala` 均为 RTL 片段；程序 `repro_mmio_misaligned` 与 reconstructed ELF 为按 issue 描述构造，非原始附件。
- 采用 selfcheck 模式（`--no-diff`），无外部 Spike/NEMU 参考模型；判定基于 UART RESULT、平台 good trap 与波形一致性。
- 规范条款为 v20260120 §3.6.7 NOTE 内 `should` 推荐，不是强制 `must`；上游修复 PR #5700（`cfd6b14`）仅存在于 kunminghu-v3，且只修复 load 侧。
- 共享 `artifacts/emu` 索引无精确匹配 EMU；本包使用隔离 clean worktree 在精确 commit 构建的静态链接 trace-enabled EMU，未修改共享索引/构建目录，完整构建证据见 `artifacts/emulator/build.log`。

## 文件来源

- 原始材料：`case/attachments/original_input/description.md`、`case/attachments/original_input/metadata.json`（来自 issue 输入目录只读副本）；`case/issue.json`；`case/comments.json` / `case/comments.md`（1 条评论）。
- 构造程序：`case/programs/src/repro_mmio_misaligned.s`、`case/programs/src/link.ld`、`case/programs/src/build.sh`；生成的四件套 `case/programs/{bin,elf,disasm,src}/repro_mmio_misaligned.*`。
- EMU 构建：`artifacts/emulator/build.log`、`artifacts/emulator/emu-ea1c3d0eb5b5811691f8f003237e5df4d3c3b0ec-default`、`artifacts/emulator/local_index.json`。
- 规范与波形分析：`report/spec_analysis_report.md`、`report/spec_analysis.json`、`report/wave_analysis_report.md`、`report/wave_analysis.json`、`run/wave/`。
- 生成元数据：`manifest.json`、`SHA256SUMS`、`environment/`、`validation/`（由 `build_delivery_package.py` / `finalize_repro.py` 生成）。
