# #7134 [Bug][NewCSR] vsstatus.SDT latches writes while DTE=0, exposing illegal (vsstatus.SDT=1 && vsstatus.SIE=1) — 交付说明

## 结论

- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`；`issue_validity=valid`；`semantic_verdict=matches_issue`
- RTL commit：`3c75c53c90d86bcff671db46bfe981d3d2845c6f`；CONFIG：`DefaultConfig`；NUM_CORES：`1`；EMU：`matched`（`artifacts/emulator/emu-3c75c53c90d86bcff671db46bfe981d3d2845c6f`，SHA256 `75c521c49743062774a365ab32824b3586175a5095c7442c0fd6a8ba60150029`）
- 参考模型：`selfcheck`（`--no-diff`，UART `RESULT` 自检；未使用外部 Spike/NEMU 参考库）
- 核心 bug：NewCSR `VirtualSupervisorLevel.scala:40-50` 在 `menvcfg.DTE`/`henvcfg.DTE` 禁用时仅将组合读输出 `regOut.SDT` 掩零，未阻止底层 `CSRModule` 的 `reg.SDT` 锁存写入值且未清除 `reg.SIE`，DTE 恢复后暴露同时 `SDT=1` 与 `SIE=1` 的非法 `vsstatus=0x01000002`，并经 VS 模式 `sstatus` 别名对 guest 可见。
- 规范分析：`violation`（`v20260120`，置信度 `high`）；波形一致性：`consistent`（置信度 `high`）

## 目录结构

- `case/`：原始 issue 描述/元数据/附件（`case/attachments/issue-7134/`）、`case/issue.json`、构造程序四件套（`case/programs/bin|elf|disasm|src/`）与 `case/programs/programs.json`
- `artifacts/`：包内精确匹配 EMU 二进制、构建日志与 commit/config 证据（`artifacts/emulator/`）；无需外部参考库
- `run/`：运行版本与结果（`run/version.json`、`run/result.json`）、每次运行记录（`run/runs/`）、完整波形清理元数据与派生关键窗口（`run/wave/`）
- `report/`：复现报告 `report/run_report.md`、RISC-V 规范分析 `report/spec_analysis_report.md`/`spec_analysis.json`、波形分析 `report/wave_analysis_report.md`/`wave_analysis.json`、可选 `report/repro_lesson.md`
- `environment/`：记录运行环境与依赖的主机/包信息（`environment/versions.json`、`dependencies.json`）
- `validation/`：完整性、可移植性与独立环境复跑记录（`validation/integrity.json`、`portability.json`、`reproduce.json`）

## 快速校验

```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

`manifest.json` 与 `SHA256SUMS` 由打包工具生成，不包含 `run/wave_full/**`；若存在/生成完整波形仅用于本地分析，不进入交付。

## 快速复跑

在包根目录执行（使用相对路径，需可写当前目录；完整波形约 2.59 GB，分析后请清理）：

```bash
mkdir -p run/wave_full
artifacts/emulator/emu-3c75c53c90d86bcff671db46bfe981d3d2845c6f \
  -i case/programs/bin/repro_vsstatus_sdt.bin \
  --no-diff -C 30000 \
  --dump-wave-full \
  --wave-path=run/wave_full/repro_vsstatus_sdt.bin-selfcheck.vcd
```

期望输出签名：

```text
RESULT:  r0=0000000001000002 r1=0000000001000002 r2=0000000001000002 scause=000000000000000A sepc=0000000080000140 BUG_REPRODUCED
```

终态应为 `HIT GOOD TRAP at pc = 0x8000025c`；程序自检匹配 `^RESULT: .* BUG_REPRODUCED$` 且 outcome 为 `good_trap`。周期上限 `-C 30000`，运行超时记录为 2400 s（本次实际 184.069 s，exit_code=0）。本次运行的完整环境与独立复跑记录见 `validation/reproduce.json`。

## 证据与判定

- 运行 ID：`repro_vsstatus_sdt.bin-selfcheck`；日志 `run/runs/repro_vsstatus_sdt.bin-selfcheck/emu.log`（L3 为 UART `RESULT` 行，L35334 为 `Core  0's Commit SHA is: 3c75c53c90, dirty: 0`，L35337 为 `HIT GOOD TRAP at pc = 0x8000025c`，L35338 为 `instrCnt = 1,613, cycleCnt = 18,098, IPC = 0.089126`）
- 判定依据：R0/R1/R2 均读回 `0x01000002`（SDT=1 且 SIE=1），与 issue 报告一致；RTL 源码 `src/main/scala/xiangshan/backend/fu/NewCSR/VirtualSupervisorLevel.scala:40-50` 的掩码只作用于组合输出；规范要求 `menvcfg.DTE==0` 或 `henvcfg.DTE==0` 时 `vsstatus.SDT` 为 read-only zero 且 SDT/SIE 不得同时为 1
- 详细报告：`report/run_report.md`；结构化记录：`run/result.json`、`run/version.json`；反汇编：`case/programs/disasm/repro_vsstatus_sdt.disasm`（`0x80000074: csrrw x0,vsstatus,x9`）

## RISC-V 规范分析

已依据 `/xs-riscv-manual` 在线核验最新正式版 `The RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release`（核验时间 `2026-12-23T11:24:12+08:00`）。总体判定 `violation`（置信度 `high`），涉及 §2.1（印刷页 13 / PDF 页 20）、§3.1.18 menvcfg（印刷页 56 / PDF 页 63）、§15.2.5 henvcfg（印刷页 160 / PDF 页 167）、§15.2.11 vsstatus（印刷页 163 / PDF 页 170）、§12.1.1.5 Double Trap Control（印刷页 115 / PDF 页 122）。详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析

完整波形在分析期间生成于 `run/wave_full/repro_vsstatus_sdt.bin-selfcheck.vcd`（2,586,195,263 bytes，SHA256 `d2d00a492e8410f01b95c6fbcb7f435ce071f82fb8ee0cd7e6a33ee8334ef513`，complete=true），已用 wavekit 0.8.3 按 `TOP.clock` 上升沿分析，随后清理完整波形并在 `run/result.json`、`run/runs/.../result.json`、`run/wave/wave_manifest.json`、`report/wave_analysis.json` 保留路径、字节数、SHA256、`complete` 与 `purged`/`purged_at`/`purge_reason` 元数据；完整波形不进入交付。交付的关键窗口与文本摘录在 `run/wave/`（`run/wave/repro_vsstatus_sdt.bin-selfcheck_window.vcd`，cycles 8150..9289，92 个信号含 28 个 `csrMod` 内部信号；`run/wave/text/repro_vsstatus_sdt.bin-selfcheck_events.txt`），清单见 `run/wave/wave_manifest.json`。分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`；`bug_consistency.verdict=consistent`（置信度 `high`）。人工复核将自动 C5 记 `unknown`（目标 PC 为非 trap CSR 写，窗口内 trap 为故意 `vs_ecall`），并以内部 CSR 写/DTE 使能/VS `sstatus` 别名证据完成因果闭环。

## 已知限制与未验证项

- 输入 issue 只提供 `case/attachments/issue-7134/source/program-01.scala` 与 `program-02.S` 片段，没有原始 BIN/ELF；`case/programs/elf/repro_vsstatus_sdt.elf` 是由构造源码重建的 `reconstructed` ELF，不声称与不存在的原始 ELF 一致。
- issue 未明确给出 CONFIG/NUM_CORES 与参考模型日志；使用共享 verified 索引中 commit/config/core 精确匹配的 3c75c53c90 DefaultConfig 1-core trace-enabled EMU，并以 `--no-diff` UART 自检裁决，未运行外部 Spike/NEMU 参考库。
- 规范分析基于 `v20260120`；未单独实现 issue 表格中的 R3（M/HS 直接 CSR 写），未触发 double-trap 异常交付路径，未验证 `vsstatus` 其他字段（WPRI、FS、VS、XS、SD 等）。
- 只运行一个程序、一次运行、单核配置；完整波形未随包交付，仅保留清理元数据；独立环境复跑由收尾在 `/dev/shm` 包副本执行，结果以 `validation/reproduce.json` 为准。

## 文件来源

- 原始 issue 材料：`case/attachments/issue-7134/`（`description.md`、`issue.json`、`metadata.json`、`timeline.json`、PR #7135/#7136 记录及 `source/program-01.scala`、`source/program-02.S`）与 `case/issue.json`
- 构造/生成程序：`case/programs/src/repro_vsstatus_sdt.s`、`link.ld`、`build.sh` 为基于 issue 片段构造的可回编译源码；`case/programs/{bin,elf,disasm}/repro_vsstatus_sdt.*` 由该源码重建并逐字节自检（见 `case/programs/programs.json`）
- 包内 EMU：`artifacts/emulator/emu-3c75c53c90d86bcff671db46bfe981d3d2845c6f`、`build.log`、`local_index.json`，从共享 verified 索引复制，未修改共享输入或构建目录
- 运行与分析产物：`run/`、`report/`；打包生成的元数据：`manifest.json`、`SHA256SUMS`、`environment/`、`validation/`
