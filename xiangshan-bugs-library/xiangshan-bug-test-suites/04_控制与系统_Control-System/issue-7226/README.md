# #7226 A chained load trigger can raise a breakpoint when the execute trigger misses - 复现工作区

## 结论

- Issue：`#7226 A chained load trigger can raise a breakpoint when the execute trigger misses`（OpenXiangShan/XiangShan）。
- 判定：`verdict = reproduced`，`reproduced = true`，`program_reproduced = true`，`is_rtl_bug = true`，`deliver = true`。
- 核心bug：execute-only 的 mcontrol6 链首槽（chain=1）写入未驱动 `memTriggerUpdate`，`MemBlock` 本地 slot0 `chain` 保持 0，使 load 触发检查把 slot1 当作独立 `chain=0` trigger，在 execute 地址未命中同一指令时仍产生 `mcause=3` 断点异常。
- 规范判定：`violation`（RISC-V Debug Specification v1.0 §5.7.12 链语义；详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`）。
- 波形判定：两个自检 run 的 `bug_consistency.verdict` 均为 `consistent`（high）；详见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

## 目录结构

```text
case/
  attachments/issue-7226/       # issue 原始 description.md 与 metadata.json（只读副本）
  issue.json                    # issue 元数据、预期/实际行为、commit 选择与 RTL 证据
  programs/
    bin/ elf/ disasm/ src/      # 两个自检程序四件套（chain-spurious、chain-positive）
    programs.json               # 四件套 SHA256、reconstructed ELF 标记、重建信息
artifacts/emulator/              # 匹配的 trace-enabled EMU 及 build.log/元数据（未改共享索引）
run/
  result.json                   # 总体判定、run 记录、程序与波形摘要
  version.json                  # commit/EMU 来源、build.log 证据与候选记录
  runs/<run-id>/                # 每个 run 的 emu.log、result.json、command.json
  wave/                         # 派生关键窗口与事件文本、wave_manifest.json
  wave_full/                    # 完整波形（分析后清理，仅保留清理元数据）
report/
  run_report.md                 # 主报告（结论、RTL 分析、AI 语义复核）
  spec_analysis_report.md/.json # RISC-V 规范分析
  wave_analysis_report.md/.json # 波形分析及 bug_consistency
  repro_lesson.md               # 复现经验
```

## 快速校验

优先查看包内 `manifest.json`、`SHA256SUMS`、`validation/` 与 `environment/`（由收尾工具生成）；严格校验使用收尾工具的 `--check` 模式对 `deliver/issue-7226` 执行，并通过包内 `SHA256SUMS` 核对文件完整性。各 JSON 中的程序、运行、波形与报告均使用包内相对路径。

## 快速复跑

在包根目录执行（包内相对路径；每个 EMU 运行必须采集完整波形）：

```text
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-DefaultConfig -i case/programs/bin/chain-spurious.bin --no-diff --ram-size=256MB -I 100000 -C 60000 --dump-wave-full --wave-path=run/wave_full/chain-spurious-selfcheck.vcd
```

正向对照：

```text
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-DefaultConfig -i case/programs/bin/chain-positive.bin --no-diff --ram-size=256MB -I 100000 -C 60000 --dump-wave-full --wave-path=run/wave_full/chain-positive-selfcheck.vcd
```

从源码重建两个程序：

```text
case/programs/src/build.sh <output-dir>
```

## 证据与判定

- EMU：`artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-DefaultConfig`，SHA256 `0477f631b6aa80601c7fd4b0c7eea3ea909013a70a3a311976e4f42dc653b05c`；`build.log` 与运行日志内嵌 marker 均验证 commit `f2145ad6dd`、dirty=0、`DefaultConfig`、1 core、16 threads、trace-enabled。
- 负向 `run/runs/chain-spurious-selfcheck/`：`HIT GOOD TRAP at pc = 0x80000300`（`mcause=3`、`mepc=0x800000ec`、`mtval=0x80001010` 触发 `bug_triggered` 标记），`instrCnt=107`、`cycleCnt=8649`。
- 正向 `run/runs/chain-positive-selfcheck/`：`HIT GOOD TRAP at pc = 0x80000200`（同一条 `ld` 同时匹配两个链槽后确认断点并到达 `spec_passed`），`instrCnt=107`、`cycleCnt=8655`。
- RTL 缺陷路径（commit `f2145ad6dd8cd2568711123c28ea5859ef1a60f6`）：`src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala:80-133` → `src/main/scala/xiangshan/backend/debug/MemBlock.scala:832-842` → `src/main/scala/xiangshan/backend/debug/Trigger.scala:202-218` → `src/main/scala/xiangshan/mem/ls/load/LoadUnit.scala:1155-1173`。
- 判定依据与逐项解释见 `report/run_report.md`、`run/result.json`、`case/issue.json`。

## RISC-V 规范分析

- 规范依据：The RISC-V Debug Specification v1.0（`https://docs.riscv.org/reference/debug/v1.0/_attachments/riscv-debug-specification.pdf`）；2026-12-23 核对 docs.riscv.org debug 索引重定向到 v1.0；同时 `/xs-riscv-manual` 校验最新 ISA Manual 为 `v20260120`（`latest_verified`，ISA Manual 不含 mcontrol6 定义）。
- 关键条款：§5.7.12 mcontrol6（手册第 78 页 / PDF 第 83 页）要求链中每个 trigger 必须由同一指令匹配；§5.7.12 `chain` 字段（手册第 82 页 / PDF 第 87 页）要求未匹配的 `chain=1` 槽阻止下一索引槽；§5.2 Table 12（手册第 60 页 / PDF 第 65 页）定义 `action=0` 为 breakpoint exception。
- 详细对比与证据见 `report/spec_analysis_report.md`、`report/spec_analysis.json`。

## 波形分析

- 强制波形分析已完成：`report/wave_analysis_report.md` 与 `report/wave_analysis.json` 记录两个 run 均 `bug_consistency.verdict=consistent`（high）。
- 派生关键窗口位于 `run/wave/`：`run/wave/chain-spurious-selfcheck_window.vcd`、`run/wave/chain-positive-selfcheck_window.vcd`，事件文本在 `run/wave/text/`，来源与哈希见 `run/wave/wave_manifest.json`。
- 完整波形位于 `run/wave_full/`（分析完成后清理）；清理记录保留 `bytes`、`sha256`、`complete`、`purged`、`purged_at`、`purge_reason`，完整波形不进入交付包。
- 关键波形证据：slot0 `chain=1` 未产生 `memTriggerUpdate`，`MemBlock.inner_tdata_0_chain` 恒 0；slot1 在 cycle 8570 的 load 地址 `0x80001010` 上独立触发 `triggerCanFireVec_1=1`/`breakPointExp=1`，cycle 8665 记录 `mcause=3`、`mepc=0x800000ec`、`mtval=0x80001010`。

## 已知限制与未验证项

- Issue 无原始程序、ELF 或压缩包附件；`chain-spurious`/`chain-positive` 为按 issue 触发条件构造的最小自检程序，ELF 标记为 `reconstructed`；干净重建后 BIN/ELF/DISASM 与包内一致。
- Issue `Environment` 为 `-`，`CONFIG`/`NUM_CORES` 从只读 kmhv2 静态计划推断为 `DefaultConfig`/1 core/16 threads，已由 `build.log` 与 EMU marker 验证；issue 元数据 `branch` 为 `kunminghu-v3`，且存在 kmhv3 重复 issue 映射到另一 commit `6053167b3e76004d7ebf69cdce7eca906e0e73e0`（不同 lineage）；本审计按指定 kmhv2 输入路径及 kmhv2 静态计划选择 `f2145ad6...`，未运行 kmhv3 commit。
- 未运行修复版 RTL 做双向对照；未运行 Sail/Spike 触发器参考模型；未覆盖其他链长度、timing 组合、虚拟化模式或数据匹配类型。
- C7 UART 自检一致性因程序以 good trap 结束且波形无 RESULT 文本而为 `unknown`，不影响 C1–C6 与整体 `consistent`。

## 文件来源

- `case/attachments/issue-7226/`：由输入 issue 目录只读复制（description.md、metadata.json），未修改 issue 输入目录。
- `case/programs/src/`：本次按 issue 触发条件编写的 `chain-spurious.s`、`chain-positive.s`、`link.ld`、`build.sh`；`bin/`、`elf/`、`disasm/` 由构建脚本生成并验证可逐字节重建。
- `artifacts/emulator/`：从共享只读构建产物复制匹配 commit `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` 的 `DefaultConfig`/1 core/16 threads trace-enabled EMU 及 `build.log`、元数据；未修改共享 `artifacts/emu/` 或索引。
- `run/`、`report/`：本次在精确匹配 EMU 上执行自检运行、采集完整波形、完成波形/规范/语义分析后生成；共享输入与索引保持只读。
