# #7108 LoadUnit: a load with a corrupt refill forward and a same-cycle nuke is written back twice and never commits — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`3624cdcaa6e8db6f969120fb983d800a2d9005d7`；CONFIG：`KunminghuV2Config`；NUM_CORES：`1`
- 参考模型：`selfcheck`（issue 指定 `--no-diff`，通过 UART/trap 计数签名与周期上限自检）
- EMU：`artifacts/emulator/emu-3624cdcaa6e8db6f969120fb983d800a2d9005d7`（SHA256 `87cef6a82b9c2fd27c0783272c51960ce2c8a5491a0150e0ed07b6f757c864b0`，trace-enabled VCD）
- RISC-V 规范分析：未进行（本缺陷为实现内部 LoadUnit/ROB 一致性问题，未作规范违背主张；无 `report/spec_analysis_*` 文件）；波形一致性：`consistent`（`report/wave_analysis_report.md`）

## 目录结构
- `case/`：原始 issue 元数据/描述、附件副本、六个程序及可回编译源码
  - `case/issue.json`、`case/attachments/issue-7108/`
  - `case/programs/{bin,elf,disasm,src}/` 与 `case/programs/programs.json`
- `artifacts/`：包内精确匹配 EMU、构建日志、commit/config 证据
- `run/`：`run/result.json`、`run/version.json`、三次运行日志与结果、`run/wave/` 关键窗口和 `wave_manifest.json`（完整波形仅分析期间在 `run/wave_full/`，已清理且不交付）
- `report/`：`run_report.md`、`repro_lesson.md`、`wave_analysis_report.md`/`.json`
- `environment/`：`versions.json`、`dependencies.json`
- `validation/`：`integrity.json`、`portability.json`、`reproduce.json`

## 快速校验
```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

## 快速复跑
在包根目录执行（均使用包内相对路径，`-C 10000` 为指令上限，单次约 150–170 秒）：

```bash
artifacts/emulator/emu-3624cdcaa6e8db6f969120fb983d800a2d9005d7 -i case/programs/bin/min-fwd-err.bin --no-diff -C 10000
artifacts/emulator/emu-3624cdcaa6e8db6f969120fb983d800a2d9005d7 -i case/programs/bin/min-control-noerr.bin --no-diff -C 10000
artifacts/emulator/emu-3624cdcaa6e8db6f969120fb983d800a2d9005d7 -i case/programs/bin/min-control-nonuke.bin --no-diff -C 10000
```

如需重新采集完整波形，在对应命令后追加 `--dump-wave-full --wave-path=run/wave_full/<run>.vcd`（约 1.5–1.9 GB/run；交付包不包含 `run/wave_full/`）。

期望输出：
- `min-fwd-err.bin`：打印 `S`、`R`、`A 04 0017d3` 后无 trap/`E` 输出，`EXCEEDING CYCLE/INSTR LIMIT at pc = 0x800000f0`（退出码 0，instrCnt=395，cycleCnt=10000）
- `min-control-noerr.bin`：`A 04 001758`、`E 000 000`，`HIT GOOD TRAP at pc = 0x800001a8`（退出码 0，instrCnt=494，cycleCnt=7456）
- `min-control-nonuke.bin`：`A 04 0017d3`、`tE 001 000`，`HIT GOOD TRAP at pc = 0x800001d8`（退出码 0，instrCnt=518，cycleCnt=7727）

## 证据与判定
- 运行：`run/runs/min-fwd-err-selfcheck/emu.log`、`run/runs/min-control-noerr-selfcheck/emu.log`、`run/runs/min-control-nonuke-selfcheck/emu.log`
- 结构化结果：`run/result.json`、`run/runs/*/result.json`、`case/programs/programs.json`
- 判定：`reproduced`，`is_rtl_bug=true`，`deliver=true`；在精确匹配 RTL commit/config/1-core 的 trace-enabled EMU 上，最小构造的尝试 4 程序挂起，完整波形直接显示双写回与 ROB `uopNum` 回绕；两个控制分别去掉 corrupt 与 nuke 后均正常完成
- 核心机制：`LoadUnit.scala:1262-1263` 的 `s2_exception` 未纳入 `LoadUnit.scala:1373-1375` 中仅由转发产生的 `hardwareError`，`s2_real_exception=1` 仍满足 `s2_safe_writeback`（`LoadUnit.scala:1387`）并在 s3 写回（`LoadUnit.scala:1658`）；同时 `s2_troublem` 为真（`LoadUnit.scala:1334-1357`）且 same-cycle `s2_nuke` 选中 `s2_nuke_fast_rep`，`s3_late_writeback_error`（`LoadUnit.scala:1731-1733`）对 miss 为 0，故同周期还发出 `io_fast_rep_out.valid`（`LoadUnit.scala:1851`）。重放 uop 携带 `exceptionVec(19)`（`LoadUnit.scala:1444`），第二次 s2 时 `s2_exception=1` 不再 replay 却再次写回；`Rob.scala:1053-1056` 的 flush 分支对每次写回无下界检查地递减 7 位 `uopNum`，1→0→127 回绕后 `RobBundles.scala:99` 的 `isWritebacked` 永不成立、表项永不提交、核心挂起。波形证据见 `report/wave_analysis_report.md`
- 完整报告：`report/run_report.md`

## RISC-V 规范分析
未进行可选 RISC-V 规范分析，也未创建 `report/spec_analysis_report.md`/`report/spec_analysis.json`。本 issue 依赖实现定义的伪 ECC 注入（corrupt 转发，hardware error/cause 19），核心期望是 LoadUnit 在一次写回与 fast replay 间互斥并保证 ROB 表项提交，未主张任何 RISC-V 规范条文违背。

## 波形分析
完整波形在分析期间生成于 `run/wave_full/`（三个 run 均 `complete=true`），使用 wavekit 0.8.3 按 `TOP.clock` 上升沿解析并完成自动与人工 LoadUnit/ROB 深度分析；报告写完后已清理完整波形，原始路径、字节数、SHA256、`complete` 及清理元数据保留在各 JSON 记录中，完整波形不进入交付包。交付关键窗口见 `run/wave/`，清单见 `run/wave/wave_manifest.json`，分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`；波形一致性判定 `consistent`（置信度 `high`，人工检查 R1.C8/R1.C9/R1.C10、R2.C8/R2.C9、R3.C8/R3.C9）。

## 已知限制与未验证项
- 独立环境复现：由收尾阶段在 `/dev/shm` 包副本执行隔离复跑，状态见 `validation/reproduce.json`。
- 本包使用与 issue 同 RTL commit/config/1 core 的 trace-enabled VCD EMU（`threads=0`、`difftest=1` 构建），运行参数与 issue 一致为 `--no-diff`；构建选项差异不影响 RTL commit/config/core 数量匹配。
- 原始附件只有三个 raw BIN、`fwd-err.S`、`build.sh`、`README.md`、`SHA256SUMS`，未提供 ELF；包内原始三个程序的 ELF/disasm 由附件 `.s` 重建并标记 `elf_kind=reconstructed`，三个重建 BIN 与原 BIN 逐字节一致。
- 原始三个全尺寸附件程序（`fwd-err.bin` 需 700000 周期，`control-noerr.bin`/`control-nonuke.bin` 需约 188097/211437 周期，完整 VCD 成本约 50–180 GB）保留在包内但未运行；包内最小构造 `min-fwd-err.bin` 与两个控制程序验证相同的 LoadUnit 机制与控制合取，且 `min-fwd-err` 的挂起签名与 issue 原始 `fwd-err` 尝试 4 结构一致。
- `metadata.json` 标明 `has_comments=false`，未抓取或生成评论文件。
- `min-fwd-err` 目标指令 0x80000254 未提交（ROB 表项 101 永不提交），自动 C4 保持 unknown；经人工 LoadUnit 双写回与 ROB 回绕/commitValid/deqPtr 深度追踪覆盖，不作为矛盾。

## 文件来源
- 原始材料：`case/issue.json`（来自输入 `metadata.json`）、`case/attachments/issue-7108/description.md`、`case/attachments/issue-7108/attachment/`（`load-fwd-err-replay.zip` 的 `README`、`SHA256SUMS`、`build.sh`、`fwd-err.S`、`fwd-err.bin`、`control-noerr.bin`、`control-nonuke.bin`）
- 恢复/重建程序：`case/programs/src/fwd-err.s`（原 `fwd-err.S` 原样）、`control-noerr.s`（追加 `#define NOINJ 1`）、`control-nonuke.s`（追加 `#define NONUKE 1`）；`case/programs/elf/` 与 `case/programs/disasm/` 为由 `.s` 重建的产物；`case/programs/bin/` 中原始三个 BIN 为原始附件 BIN 且与重建结果逐字节一致
- 最小构造程序：`case/programs/src/min-fwd-err.s`、`min-control-noerr.s`、`min-control-nonuke.s`（从原 `fwd-err.S` 保留地址 `Y_4=0x80500100`/`Z_4=0x80602100` 与 attempt 4 序列的最小版本），对应 `elf/`、`disasm/`、`bin/` 均由 `case/programs/src/build.sh` 生成
- 生成元数据：`case/programs/programs.json`、`run/version.json`、`run/result.json`、`report/*`、`run/wave/*`、`manifest.json`、`SHA256SUMS`、`environment/*`、`validation/*`
