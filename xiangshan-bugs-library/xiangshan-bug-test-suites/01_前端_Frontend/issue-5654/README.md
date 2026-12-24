# #5654 `ifuWbPtr` pointer not updated in FTQ — 交付说明

## 结论

- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`；原始自检 outcome `good_trap`（`selfcheck`，`matches_expected=true`）
- RTL commit：`ab5c6ce36326ff5a915808865f1fc52b5730cc94`；CONFIG：`DefaultConfig`；NUM_CORES：`1`
- 参考模型：`selfcheck`（issue 未指定 Spike/NEMU；程序按 RISC-V Sv39 规范用 UART `RESULT:` 行自检，运行 `--no-diff`）
- EMU：`artifacts/emulator/emu-ab5c6ce36326ff5a915808865f1fc52b5730cc94-DefaultConfig`（静态 trace-enabled ELF，SHA256 `ae95ee59b3f466f12f1be58297fbc1685bf3fbdb54cd8cf092c19e68403ee819`，内嵌标记 `Core 0's Commit SHA is: ab5c6ce363, dirty: 0`，status `matched`）
- 核心问题：kmhv3 FTQ 的 `ifuWbPtr` 在重定向时未更新，使 `backendExceptionPtr` 恒为 0、`isBackendException` 恒不命中新 FTQ 表项；后端对非规范 Sv39 取指目标 `0x0000010040001000` 的指令页故障被丢弃，流水线按低 39 位别名 VA `0x40001000` 取指并执行 `ecall`，架构上以 `mcause=9, mepc=0x40001000` 陷入而非规范要求的 `mcause=12`。
- 规范判定：`violation`（high confidence，见 `report/spec_analysis_report.md`）
- 波形一致性：`consistent`（high confidence，见 `report/wave_analysis_report.md`）

## 目录结构

- `case/`：issue 元数据、评论、空附件清单、构造程序的四件套与可回编译源码（`case/programs/{bin,elf,disasm,src}/repro.*`）
- `artifacts/`：包内匹配 EMU、隔离构建日志与来源记录（`artifacts/emulator/`）
- `run/`：运行记录、版本、结果与派生波形窗口（`run/runs/`、`run/wave/`、`run/result.json`、`run/version.json`）
- `report/`：复现报告、RISC-V 规范分析、波形分析
- `environment/`、`validation/`：版本与依赖、完整性与隔离复跑记录

## 快速校验

```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

`manifest.json` 与 `SHA256SUMS` 不包含 `run/wave_full/**` 完整波形（完整波形已清理，仅保留元数据）。

## 快速复跑

```bash
mkdir -p run/wave_full
timeout 60 artifacts/emulator/emu-ab5c6ce36326ff5a915808865f1fc52b5730cc94-DefaultConfig \
  -i case/programs/bin/repro.bin \
  --no-diff --ram-size=256MB \
  -I 10000 -C 20000 \
  --dump-wave-full --wave-path=run/wave_full/repro-selfcheck-rerun.vcd
```

期望输出（退出码 0）：UART 行 `RESULT: BUG_REPRODUCED mcause=0000000000000009 mepc=0000000040001000 mtval=0000000000000000`，随后 `Core 0: HIT GOOD TRAP at pc = 0x800002a0`，`Core-0 instrCnt = 1,071, cycleCnt = 13,096, IPC = 0.081781`。本地实测本次完整运行约 54 秒（`duration_seconds=53.968`，含 VCD 写出）；外层 60 秒超时仅作示例，慢机器可适当放宽。复跑会生成完整波形，验证后可按策略清理。

## 证据与判定

- 运行：`run/runs/repro-selfcheck/emu.log`（命令、环境与结果见同目录 `command.json`、`environment.json`、`result.json`）；`RESULT:` 在日志第 7 行，GOOD TRAP/计数在第 31858-31859 行
- 报告：`report/run_report.md`、`report/spec_analysis_report.md`、`report/wave_analysis_report.md`
- RTL 根因：`src/main/scala/xiangshan/frontend/ftq/Ftq.scala:88,129,244-248,259,302-310`、`src/main/scala/xiangshan/backend/fu/wrapper/JumpUnit.scala:47-61`、`src/main/scala/xiangshan/backend/CSREvent.scala:76-116`
- 语义复核：`run/result.json:ai_triage.verdict=matches_issue`（confidence 0.98），`is_rtl_bug=true`，`reproduced=true`。

## RISC-V 规范分析

使用 `/xs-riscv-manual` 校验最新正式版 Privileged Architecture `v20260120`：Volume II §12.4.1 Addressing and Memory Protection（printed p.136 / PDF p.143）要求 Sv39 指令取指地址 bits 63–39 全等于 bit 38，否则必须页故障；§3.1.15 Table 16（printed p.50 / PDF p.57）定义异常码 12=Instruction page fault、9=Environment call from S-mode；§3.1.14（printed p.49 / PDF p.56）规定 mepc 记录异常指令虚拟地址；§3.1.16（printed p.52 / PDF p.59）允许 mtval 写 0 或故障虚拟地址。结论为 `violation`（high confidence）：非规范目标未触发取指页故障而执行别名页 `ecall`，导致 `mcause=9, mepc=0x40001000`；`mtval=0` 属规范允许的实现选择，未单独判为违背。

## 波形分析

完整波形生成于 `run/wave_full/repro-selfcheck-2.vcd`（bytes `1907535434`，SHA256 `224b5c49e62d10a4e692a7589da0d34bd4c4d3c03c7650425e17624292c1a1cd`，`complete=true`，`truncated=false`），使用 wavekit 0.8.3 按 `TOP.clock` posedge 分析后已清理（`purged=true`，`purged_at=2026-12-23T18:31:23+08:00`，`purge_reason=analysis_and_report_complete`），并在 `run/result.json`、`run/runs/repro-selfcheck/result.json`、`run/wave/wave_manifest.json`、`report/wave_analysis.json` 保留完整元数据，不进入 `deliver/`、`manifest.json`、`SHA256SUMS`。交付关键窗口为 `run/wave/repro-selfcheck_window.vcd`（cycles 8751..9201，bytes 101705，SHA256 `37c4975b642680f6bbfab45a6f95863cd8ea6e49d41798fa9082654b4fb9ea39`，64 个默认信号的派生窗口，非二进制截断）与事件文本 `run/wave/text/repro-selfcheck_events.txt`。波形与日志/issue 一致性：`bug_consistency.verdict=consistent`（confidence `high`）；深层探针确认 cycle 8752 `backendException=ExceptionType.Pf` 但 `isBackendException` 恒 0、cycle 8883-8888 完整非规范 VA `0x10040001000` 进入流水线并提交 `ecall`（0x73）、cycle 8901 trap CSR 与日志一致、cycle 13150 UART 输出匹配。

## 已知限制与未验证项

- issue 输入仅有 `description.md` 与 `metadata.json`，`source_files`/`archive_files` 为空，无原始程序或附件；`case/programs/{bin,elf,disasm}` 均由构造的 `case/programs/src/repro.s` 在隔离临时目录重建，无原始 ELF/BIN 可比对，四件套同 stem 完整且重建逐字节一致。
- issue 未指定 CONFIG/NUM_CORES；本包按 `inferred_default` 使用 `DefaultConfig`、`NUM_CORES=1`，EMU 为隔离临时构建的 trace-enabled 静态 ELF（`artifacts/emulator/build_provenance.json` 记录构建参数、工具链与来源；未修改共享 EMU 索引/构建目录）。
- 参考模型为自检（`selfcheck`），非 Spike/NEMU 外部参考；架构期望由 RISC-V Sv39 规范与程序 UART/CSR 输出判定。程序期望 `mtval=target`，而实际 `mtval=0` 按规范属允许实现选择；缺陷结论由 `mcause=9` 与别名页 `ecall` 执行本身成立，不依赖 `mtval`。
- 未运行修复提交 `ec493a5f649b0c7b7789a76915b3d99a85c29dfc` 的对照程序；issue 评论确认 bug 与修复 PR #6235。
- 波形深层探针（`ftq.backendException`、`ifuPtr`、`isBackendException`、cfVec/redirect/ROB instr 等 11 个信号）在清理前完整波形上读取，未包含在 64 信号派生窗口 VCD 中；内部寄存器 `ifuWbPtr`/`backendExceptionPtr` 被优化不在 VCD，其机制由 RTL 源码与波形输出证据联合确认。
- 仅覆盖当前构造程序与 Sv39 S-mode 非规范指令取指路径，未覆盖 Sv48/Sv57、VS 模式或其他重定向路径。

## 文件来源

- 原始材料：`case/issue.json`、`case/comments.json`、`case/comments.md`、`case/attachments/manifest.json`（无附件）
- 构造程序：`case/programs/src/repro.s`、`repro.ld`、`build.sh`；四件套 `case/programs/bin/repro.bin`、`elf/repro.elf`、`disasm/repro.disasm`、`src/repro.s`
- 构建与运行：`artifacts/emulator/`（EMU、`build.log`、`build_provenance.json`、`local_index.json`）、`run/version.json`、`run/runs/repro-selfcheck/`、`run/result.json`
- 分析报告：`report/run_report.md`、`report/spec_analysis.json`、`report/spec_analysis_report.md`、`report/wave_analysis.json`、`report/wave_analysis_report.md`、`report/repro_lesson.md`
- 衍生元数据：`manifest.json`、`SHA256SUMS`、`environment/`、`validation/`、`run/wave/`
