# #6482 Stale mtval after consecutive same-direction RVV memory access faults — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`5d393413277b3fab3043be145a1d48710586babf`；CONFIG：`DefaultConfig`；NUM_CORES：`1`（issue 未显式指定核数，按 Makefile 默认值、verified EMU 记录与单 Core 0 日志推断）
- 参考模型：`nemu`（ready-to-run 子模块 `5a63554d67d7a73b404938f80c1b8e92476f7638`，NEMU commit `b9801f058e14d28a860ef32d0d692fedce46ed67`；`commit_verified=false`，`provenance_verified=true`）；EMU：`artifacts/emulator/emu-5d393413277b3fab3043be145a1d48710586babf`（SHA256 `489e237dc79e7e5db286f5859953ccc479c39cdffd9540f083859a3fb2499883`）
- 结论摘要：在匹配 RTL `5d39341327` 的 DefaultConfig 1-core EMU 与 NEMU 参考模型下，`0x80001038` 的 `vle8.v v8,(t6)`（`t6=0x4`）与随后 `0x80001040` 的 `vle8.v v24,(t6)`（`t6=0x8`）均触发 Load access fault；第二次 fault 的 DUT `mtval=0x4`、REF `mtval=0x8`，difftest 报 `mtval different at pc = 0x008000016a` 后 ABORT，`instrCnt=355, cycleCnt=8940`，与原始日志逐项一致。RTL 根因是 VLS exception redirect 被降级为 `flushAfter` 导致 `LoadExceptionBuffer` 旧记录残留；上游提交 `195b433c32` 明确 `Fixes #6482`。

## 目录结构
- `case/`：原始 issue 元数据/描述/附件、原始日志 `original_logs/001_unit__to__unit.log`、`001_unit__to__unit.elf`/`.bin`、反汇编与可回编译源码（`src/001_unit__to__unit.s`、`link.ld`、`build.sh`）
- `artifacts/emulator/`：包内 RTL EMU 与构建证据 `build.log`（`--config DefaultConfig`、`--num-cores 1`、`rc=0`）
- `artifacts/references/`：包内 NEMU 参考模型库 `ready-nemu.so`
- `run/`：`version.json`、`result.json`、逐次运行记录 `run/runs/001_unit__to__unit.elf-nemu/`、派生关键窗口 `run/wave/`（完整波形仅保留在 workplace 的 `run/wave_full/`）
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
# 001_unit__to__unit.elf (nemu difftest, outcome=diff_mismatch)
artifacts/emulator/emu-5d393413277b3fab3043be145a1d48710586babf \
  -i case/programs/elf/001_unit__to__unit.elf \
  --diff artifacts/references/ready-nemu.so \
  -I 100000 \
  -C 60000
```

- 历史运行结果：difftest `diff_mismatch`（exit code 1，`instrCnt=355`，`cycleCnt=8940`，ABORT at `0x8000016a`，耗时 144.468s）。
- 快速复跑命令不生成完整波形；完整波形历史记录与清理元数据见下文“波形分析”章节。
- 复跑时需保持 `case/programs/elf/001_unit__to__unit.elf`、`artifacts/emulator/emu-5d39341327...` 与 `artifacts/references/ready-nemu.so` 的相对位置；如需调整运行上限，可调整 `-I`/`-C` 参数。

## 证据与判定
- 结构化结果：`run/result.json`（`verdict=reproduced`、`reproduced=true`、`program_reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`deterministic_evidence=diff_mismatch`）与 `run/version.json`
- 复现报告：`report/run_report.md`（含 AI 语义复核、RTL 分析、原始日志对照）
- 本次运行日志：`run/runs/001_unit__to__unit.elf-nemu/emu.log`（`outcome=diff_mismatch`）；`result.json` 记录 `mtval right=0x8, wrong=0x4`
- 原始日志：`case/original_logs/001_unit__to__unit.log`（L58/L64 两次 trap，L90 REF 状态，L188 mismatch，L190 `instrCnt=355, cycleCnt=8940`）
- 原始证据：`case/attachments/issue-6482/description.md`、`case/attachments/issue-6482/metadata.json`、`case/issue.json`
- EMU 证据：`artifacts/emulator/build.log` 记录 `--config DefaultConfig`、`--num-cores 1`、`rc=0`；运行时 marker 为 `Core  0's Commit SHA is: 5d39341327, dirty: 0`
- RTL 根因证据：`src/main/scala/xiangshan/mem/MemBlock.scala:401-403,1427`、`src/main/scala/xiangshan/mem/lsqueue/LoadQueue.scala:263,269-281`、`src/main/scala/xiangshan/mem/lsqueue/LoadExceptionBuffer.scala:44-95`、`src/main/scala/xiangshan/backend/rob/RobBundles.scala:210-213`、`src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala:187,214` @ `5d39341327`；上游修复 `195b433c321c50f4db1417050adb619e29897816`（`fix(MemBlock): split VLS exception redirect by flush level (#6548)`，`Fixes #6399, #6482, #6540`）
- 判定依据：精确 RTL/配置/核数匹配、原始失败签名逐项复现、AI 语义复核为有效 RTL bug、波形一致性 `consistent`（high）、规范复核已完成。

## RISC-V 规范分析
已完成规范分析，总体判定 `implementation_defined`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

- Volume II v20260120 §3.1.15（手册第 50 页 / PDF 第 57 页）：exception code 5 = Load access fault；本次两次 trap 的 `mcause=0x5` 正确。
- Volume II §3.1.14（手册第 49 页 / PDF 第 56 页）：trap 进入 M-mode 时 `mepc` 写入异常指令虚拟地址；第二次 trap `mepc=0x80001040` 正确。
- Volume II §3.1.16（手册第 52 页 / PDF 第 59 页）：硬件平台规定哪些异常向 `mtval` 写入信息、哪些可恒为零；若非零写入，则必须为 faulting virtual address。本平台 NEMU 参考模型明确选择写入 `0x8`，DUT 输出 `0x4` 是 `LoadExceptionBuffer` 旧记录残留导致的平台契约违背；就 ISA 文本本身而言 `mtval` 是否要求非零属实现定义行为，因此总体规范判定为 `implementation_defined`。

## 波形分析
使用 wavekit 0.8.3 对完整波形执行分析，生成 `run/wave/001_unit__to__unit.elf-nemu_window.vcd`（cycles `8730..8994`，time `17460..17988`）、`run/wave/text/001_unit__to__unit.elf-nemu_events.txt`、`run/wave/wave_manifest.json`、`report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

- 波形一致性判定：`consistent`（置信度 `high`）。C1-C6 均为 `pass`；C7 `uart_matches_run_result` 为 `unknown`（difftest 无 `RESULT:` 自检行），不构成矛盾。
- 人工复核：cycle `8886` 首次 fault 的 `ldvecFeedback` 以 `robIdx=56, vaddr=0x4` 进入 `LoadExceptionBuffer`；cycle `8895` VLS exception redirect 输入 `level=1(flush), robIdx=56`，cycle `8896` 被 MemBlock 改为 `level=0(flushAfter)`，旧记录 `req_valid=1, robIdx=56, fullva=0x4` 未被 self-flush；cycle `8969` 第二次 fault 新记录 `robIdx=61, fullva=0x8` 到达，`selectOldest` 仍选中更老的 `robIdx=56`；cycle `8982` CSR 锁存 `mcause=0x5, mepc=0x80001040, mtval=0x4`。
- 完整波形 `run/wave_full/001_unit__to__unit.elf-nemu.vcd`（1,780,712,090 bytes，SHA256 `c0a20d21b30b0b145d95e8beff0377db3c58d1c304fa1fb0541b478c31afeb34`）仅保留在 workplace，不随交付包发布；交付包包含派生关键窗口 `run/wave/`、事件摘录与 `run/wave/wave_manifest.json`。关键窗口为所选信号派生窗口，不声称通过二进制截断工具从完整 VCD 直接裁剪。

## 已知限制与未验证项
- 独立环境复现：`validation/reproduce.json` 初始状态为 `not_run`，尚未执行脱离原仓库的独立环境验收。
- issue 未显式指定 NUM_CORES；本次按 Makefile 默认 `NUM_CORES=1`、verified DefaultConfig/1-core EMU 与单 Core 0 运行日志采用 1 core。
- 原始附件 `reproduce_elf.zip` 共含 98 个 ELF（49 个 Vector Load → Vector Load、36 个 Vector Store → Vector Store、7 个 Vector Load → scalar Load、6 个 Vector Store → scalar Store）；本次仅保留并运行原始失败日志对应的 `reproduce_elf/load/001_unit__to__unit.elf`，未逐一运行全部 98 个程序。
- 原始附件仅提供预编译 ELF，无原始源码；`case/programs/src/001_unit__to__unit.s` 由 ELF 反汇编编码无损重建，回编译 BIN 逐字节一致，重建 ELF 仅 `.riscv.attributes`、`.symtab`、`.strtab` 元数据不同。
- NEMU 参考库来自 RTL `5d39341327` 的 ready-to-run 子模块 `5a63554d67d7a73b404938f80c1b8e92476f7638`；包内 `ready-nemu.so` 与其 `riscv64-nemu-interpreter-so` blob SHA256 完全一致，但 NEMU 二进制内嵌 commit 无法从独立 NEMU 仓库对象验证，故 `commit_verified=false`。
- 完整波形约 1.78 GB，只保留在 workplace 的 `run/wave_full/`；交付包仅包含派生关键窗口与文本摘录。
- `metadata.json` 标明 `has_comments=false`；未抓取 GitHub 评论。
- 规范层面 `mtval` 是否要求非零属平台定义；本报告按本平台 NEMU 期望记录为 `0x8`，未在独立平台配置下另行验证；未覆盖虚拟内存开启（`satp!=0`）或 store→store 路径的同类污染。

## 文件来源
- 原始材料：`case/issue.json`、`case/attachments/issue-6482/`（`metadata.json`、`description.md`）、`case/original_logs/001_unit__to__unit.log`、`case/programs/elf/001_unit__to__unit.elf`（来自 `source/reproduce_elf.zip`）。
- 程序与源码：详见 `case/programs/programs.json`；`case/programs/bin/001_unit__to__unit.bin`、`case/programs/disasm/001_unit__to__unit.disasm` 与 `case/programs/src/` 由原始 ELF 生成/重建。
- 运行产物、EMU、参考模型与日志来自本次 xs-repro 运行记录；`run/wave/` 与 `report/wave_analysis*` 由 `wave_analyze.py` 从完整波形派生并补充人工复核。
- RTL 证据：XiangShan `5d393413277b3fab3043be145a1d48710586babf` 的 `src/main/scala/xiangshan/mem/MemBlock.scala`、`src/main/scala/xiangshan/mem/lsqueue/LoadQueue.scala`、`src/main/scala/xiangshan/mem/lsqueue/LoadExceptionBuffer.scala`、`src/main/scala/xiangshan/backend/rob/RobBundles.scala`、`src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala`；上游修复 `195b433c321c50f4db1417050adb619e29897816`。
- 规范依据：RISC-V Privileged Architecture v20260120；`report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- `manifest.json`、`SHA256SUMS`、`environment/` 与 `validation/` 由 `xs-repro/scripts/build_delivery_package.py` 生成。
