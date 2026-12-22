# #6540 stval mismatch on a scalar store page fault after a vector store page fault (S-mode) — kunminghu-v2 — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`5d393413277b3fab3043be145a1d48710586babf`；CONFIG：`DefaultConfig`；NUM_CORES：`1`（issue 未显式指定核数，按 Makefile 默认值、verified EMU 索引、`build.log --num-cores 1` 与单 Core 0 日志推断）
- 参考模型：`nemu`（ready-to-run 子模块 `5a63554d67d7a73b404938f80c1b8e92476f7638`，NEMU commit `b9801f058e14d28a860ef32d0d692fedce46ed67`；`commit_verified=false`，`provenance_verified=true`）；EMU：`artifacts/emulator/emu-5d393413277b3fab3043be145a1d48710586babf`（SHA256 `489e237dc79e7e5db286f5859953ccc479c39cdffd9540f083859a3fb2499883`）
- 结论摘要：在匹配 RTL `5d39341327` 的 DefaultConfig 1-core EMU 与 NEMU 参考模型下，S-mode 程序先于 `0x800026d8` 的 `vse32.v v26,(t1)`（运行时 VA `0x26d8`，`t1=0x10020`）触发 Store page fault，随后于 `0x800026f6` 的 `fsd fs10,-24(t3)`（运行时 VA `0x26f6`，`t3-24=0x600fa`）再次触发 Store page fault；第二次 fault 的 `scause=0xf`、`sepc=0x26f6` 正确，但 DUT `stval=0x10020` 仍为首次 fault 的旧地址，NEMU 期望 `0x600fa`。difftest 报 `stval different at pc = 0xffffffffffe001d8, right = 0x00000000000600fa, wrong = 0x0000000000010020` 后 ABORT，`instrCnt=3,021, cycleCnt=14,404, IPC=0.209733`，与原始日志一致。RTL 根因是 VLS exception redirect 被降级为 `flushAfter` 导致 `StoreExceptionBuffer` 旧记录残留；上游提交 `195b433c32` 明确 `Fixes #6540`。

## 目录结构
- `case/`：原始 issue 元数据/描述/附件、原始日志 `original_logs/stock_repro_5d393413.log`、`id_0_1043.elf`/`.bin`、反汇编与可回编译源码（`src/id_0_1043.s`、`link.ld`、`build.sh`）
- `artifacts/emulator/`：包内 RTL EMU 与构建证据 `build.log`（`--config DefaultConfig`、`--num-cores 1`、`rc=0`）
- `artifacts/references/`：包内 NEMU 参考模型库 `ready-nemu.so`
- `run/`：`version.json`、`result.json`、逐次运行记录 `run/runs/id_0_1043.elf-nemu/`、派生关键窗口 `run/wave/`（完整波形仅保留在 workplace 的 `run/wave_full/`）
- `report/`：`run_report.md`、`spec_analysis_report.md` / `spec_analysis.json`、`wave_analysis_report.md` / `wave_analysis.json`
- `environment/`：版本与依赖清单
- `validation/`：完整性、可移植性与独立复跑记录

## 快速校验

```bash
sha256sum -c SHA256SUMS
CHECKER="${XS_REPRO_TOOL:-}"
dir="$PWD"
while [ -z "$CHECKER" ] && [ "$dir" != "/" ]; do
  [ ! -f "$dir/tool/build_delivery_package.py" ] || CHECKER="$dir/tool/build_delivery_package.py"
  dir="$(dirname "$dir")"
done
[ -n "$CHECKER" ] || CHECKER="$HOME/.codex/skills/xs-repro/scripts/build_delivery_package.py"
test -f "$CHECKER" || { echo "build_delivery_package.py not found" >&2; exit 1; }
python3 "$CHECKER" --check .
```

- `SHA256SUMS` 覆盖交付包内除 `run/wave_full/**` 外的文件；`manifest.json` 记录角色、哈希和入口。

## 快速复跑

```bash
# id_0_1043.elf (nemu difftest, outcome=diff_mismatch)
artifacts/emulator/emu-5d393413277b3fab3043be145a1d48710586babf \
  -i case/programs/elf/id_0_1043.elf \
  --diff artifacts/references/ready-nemu.so \
  -I 100000 \
  -C 60000
```

- 历史运行结果：difftest `diff_mismatch`（exit code 1，`instrCnt=3,021`，`cycleCnt=14,404`，ABORT at `0xffffffffffe001d8`，逐次运行记录耗时 300.096s；顶层 `run/result.json` 的 `seconds=234.015`）。
- 快速复跑命令不生成完整波形；完整波形历史记录与清理元数据见下文“波形分析”章节。
- 复跑时需保持 `case/programs/elf/id_0_1043.elf`、`artifacts/emulator/emu-5d39341327...` 与 `artifacts/references/ready-nemu.so` 的相对位置；如需调整运行上限，可调整 `-I`/`-C` 参数。

## 证据与判定
- 结构化结果：`run/result.json`（`verdict=reproduced`、`reproduced=true`、`program_reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`deterministic_evidence=diff_mismatch`）与 `run/version.json`
- 复现报告：`report/run_report.md`（含 AI 语义复核、RTL 分析、原始日志对照）
- 本次运行日志：`run/runs/id_0_1043.elf-nemu/emu.log`（`outcome=diff_mismatch`）；`result.json` 记录 `stval right=0x600fa, wrong=0x10020`
- 原始日志：`case/original_logs/stock_repro_5d393413.log`（L69 第二次 trap，L96 REF 状态 `scause=0xf, sepc=0x26f6, stval=0x600fa`，L193 mismatch，L195 `instrCnt=3,021, cycleCnt=14,404`）
- 原始证据：`case/attachments/issue-6540/description.md`、`case/attachments/issue-6540/metadata.json`、`case/issue.json`
- EMU 证据：`artifacts/emulator/build.log` 记录 `--config DefaultConfig`、`--num-cores 1`、`rc=0`；运行时 marker 为 `Core  0's Commit SHA is: 5d39341327, dirty: 0`
- RTL 根因证据：`src/main/scala/xiangshan/mem/MemBlock.scala:401-403,1427`、`src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala:187`、`src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:73-144,229`、`src/main/scala/xiangshan/backend/rob/RobBundles.scala:210-213` @ `5d39341327`；上游修复 `195b433c321c50f4db1417050adb619e29897816`（`fix(MemBlock): split VLS exception redirect by flush level (#6548)`，`Fixes #6399, #6482, #6540`）
- 判定依据：精确 RTL/配置/核数匹配、原始 ELF 在 RTL EMU 上触发同类 diff mismatch、规范与波形证据一致、波形一致性检查为 `consistent`（high）。

## RISC-V 规范分析
- 规范判定：`implementation_defined`（置信度 `high`）；详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- Volume II §12.1.8 Supervisor Cause (scause) Register（手册第 121 页 / PDF 第 128 页，Table 37）：exception code 15 = Store/AMO page fault；本次两次 trap 均正确报告 `scause=0xf`。
- Volume II §12.1.7 Supervisor Exception Program Counter (sepc) Register（手册第 119 页 / PDF 第 126 页）：trap 进入 S-mode 时 `sepc` 写入异常指令虚拟地址；第二次 trap `sepc=0x26f6` 正确（对应 ELF 物理地址 `0x800026f6`）。
- Volume II §12.1.9 Supervisor Trap Value (stval) Register（手册第 121 页 / PDF 第 128 页）：平台规定哪些异常向 `stval` 写入信息、哪些可恒为零；若非零写入，则对于 page fault 必须包含当前 faulting virtual address。本平台 NEMU 明确选择写入 `0x600fa`，DUT 输出 `0x10020` 是 `StoreExceptionBuffer` 旧记录残留导致的平台契约违背；就 ISA 文本本身而言 `stval` 是否要求非零属实现定义行为，因此总体规范判定为 `implementation_defined`。

## 波形分析
使用 wavekit 0.8.3 对完整波形执行分析，生成 `run/wave/id_0_1043_window.vcd`（cycles `13950..14458`，time `27900..28916`）、`run/wave/text/id_0_1043_events.txt`、`run/wave/wave_manifest.json`、`report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

- 波形一致性判定：`consistent`（置信度 `high`）。C1-C6 均为 `pass`；C7 `uart_matches_run_result` 为 `unknown`（difftest 无 `RESULT:` 自检行），不构成矛盾。
- 地址映射：反汇编/ELF 物理地址 `0x800026f6`（`fsd fs10,-24(t3)`）在 S-mode Sv39（`satp=0x8000000000080006`）下运行时虚拟地址为 `0x26f6`，因此波形 ROB `debug_pc` 与 `sepc` 观察到 `0x26f6`；`stval` 为虚拟地址。
- 人工复核：cycle `14039` 首次 fault 的 `robIdx=34, fullva=0x10020` 进入 `StoreExceptionBuffer`；cycle `14048` VLS exception redirect 输入 `level=1(flush), robIdx=34`，cycle `14049` 被 MemBlock 改为 `level=0(flushAfter)`，旧记录未 self-flush；cycle `14388` 第二次 fault 新记录 `robIdx=157, fullva=0x600fa` 到达，cycle `14451` `selectOldest` 仍选中更老的 `robIdx=34`；cycle `14052`/`14454` CSR 分别锁存 `scause=0xf, sepc=0x26d8, stval=0x10020` 与 `scause=0xf, sepc=0x26f6, stval=0x10020`。
- 完整波形 `run/wave_full/id_0_1043.elf-nemu.vcd`（3,198,519,227 bytes，SHA256 `f956826d250eb785e31cf2492523abb8a5254314c4637d34eac7cfadb1a17872`）仅保留在 workplace，不随交付包发布；交付包包含派生关键窗口 `run/wave/`、事件摘录与 `run/wave/wave_manifest.json`。关键窗口为所选信号派生窗口，不声称通过二进制截断工具从完整 VCD 直接裁剪。

## 已知限制与未验证项
- 独立环境复现：`validation/reproduce.json` 初始状态为 `not_run`，尚未执行脱离原仓库的独立环境验收。
- issue 未显式指定 NUM_CORES；本次按 Makefile 默认 `NUM_CORES=1`、verified DefaultConfig/1-core EMU、`build.log --num-cores 1` 与单 Core 0 运行日志采用 1 core。
- 原始附件仅提供预编译 ELF，无原始源码；`case/programs/src/id_0_1043.s` 由 ELF 反汇编编码无损重建，回编译 BIN 逐字节一致，重建 ELF 仅 `.comment`/`.riscv.attributes`/符号表等元数据不同。
- 原始日志为 `dirty: 1` 构建，本次 verified EMU 为同一 RTL commit 的 `dirty: 0` 构建；已记录为 provenance warning。
- NEMU 参考库来自 RTL `5d39341327` 的 ready-to-run 子模块 `5a63554d67d7a73b404938f80c1b8e92476f7638`；包内 `ready-nemu.so` 与其 blob SHA256 完全一致，但 NEMU 二进制无法独立验证 commit，故 `commit_verified=false`。
- 完整波形约 3.2 GB，只保留在 workplace 的 `run/wave_full/`；交付包仅包含派生关键窗口与文本摘录。
- `metadata.json` 标明 `has_comments=false`；未抓取 GitHub 评论。
- 规范层面 `stval` 是否要求非零属平台定义；本报告按本平台 NEMU 期望记录为 `0x600fa`，未在独立平台配置下另行验证；未覆盖其他虚拟内存映射或非 Sv39 配置下的同类污染。

## 文件来源
- 原始材料：`case/issue.json`、`case/attachments/issue-6540/`（`metadata.json`、`description.md`、`source/xs_v2_stale_stval_attachments.tar.gz`、`program-01.txt`、`program-02.txt`、`program-03.txt`）、`case/original_logs/stock_repro_5d393413.log`、`case/programs/elf/id_0_1043.elf`。
- 程序与源码：详见 `case/programs/programs.json`；`case/programs/bin/id_0_1043.bin`、`case/programs/disasm/id_0_1043.disasm` 与 `case/programs/src/` 由原始 ELF 生成/重建。
- 运行产物、EMU、参考模型与日志来自本次 xs-repro 运行记录；`run/wave/` 与 `report/wave_analysis*` 由 `wave_analyze.py` 从完整波形派生并补充人工复核。
- RTL 证据：XiangShan `5d393413277b3fab3043be145a1d48710586babf` 的 `src/main/scala/xiangshan/mem/MemBlock.scala`、`src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala`、`src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala`、`src/main/scala/xiangshan/backend/rob/RobBundles.scala`；上游修复 `195b433c321c50f4db1417050adb619e29897816`。
- 规范依据：RISC-V Privileged Architecture v20260120；`report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- `manifest.json`、`SHA256SUMS`、`environment/` 与 `validation/` 由 `xs-repro/scripts/build_delivery_package.py` 生成。
