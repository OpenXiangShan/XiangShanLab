# #6848 PTW stage1Hit reuses stale fault state and lets an out-of-range GPA read an unrelated page — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`fe2288cb09361b65afa26be3f403520c4b496dbf`；CONFIG：`DefaultConfig`；NUM_CORES：`1`
- 参考模型：NEMU（`artifacts/references/ready-nemu.so`，SHA256 `3e9d63c31d2cd68ec68d55fa9df56ec990ce9a9fd3a8e59709ecb92f21176c40`）；EMU：`artifacts/emulator/emu-fe2288cb09361b65afa26be3f403520c4b496dbf`（SHA256 `6812f6c2df70398b4e50a1d4d291e308c651024571c22c7c694b0cb6a4c39913`）
- 结论摘要：在精确匹配 commit `fe2288cb09`、`DefaultConfig`、1 core 的 trace-enabled RTL EMU 上，`mm007f1b.bin` 在 NEMU difftest 中于 `pc=0x80000548` 报告 `a1 right=0xbad / wrong=0xdead000012345678`、`scause right=0x15 / wrong=0xd`、`htval right=0x8000000000 / wrong=0` 并 ABORT；RTL `PageTableWalker` 的 `stage1Hit` 路径复用 stale `pte_valid/pageFault` 并抑制 `gvpn_gpf`，使越界 GPA 绕过 G-stage 越界检查并返回无关页数据，构成真实运行时 RTL 缺陷。

## 目录结构
- `case/`：原始 issue、附件、解包材料，以及 `mm007f1b` 的 `bin/`、`elf/`、`disasm/`、`src/` 四件套
- `artifacts/emulator/`：精确匹配 RTL EMU 与构建日志；`artifacts/references/`：配套 NEMU 参考库
- `run/`：`result.json`、`version.json`、逐次运行记录 `run/runs/`、完整波形清理元数据与交付关键窗口 `run/wave/`
- `report/`：复现报告 `run_report.md`、RISC-V 规范分析 `spec_analysis_report.md`/`spec_analysis.json`、波形分析 `wave_analysis_report.md`/`wave_analysis.json`
- `environment/`、`validation/`：由 `finalize_repro.py` 生成的运行时依赖、完整性、可移植性与隔离复跑记录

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

## 快速复跑

```bash
# 主复现：匹配 EMU + NEMU difftest，预期在 pc=0x80000548 报 a1/scause/htval 差异并 ABORT
artifacts/emulator/emu-fe2288cb09361b65afa26be3f403520c4b496dbf \
  -i case/programs/bin/mm007f1b.bin \
  --diff artifacts/references/ready-nemu.so \
  --ram-size=8386560MB -C 300000

# no-diff 对照：预期在 50,000 cycle 限制处停在 pc=0x80000680，不打印 MM007F1B DONE
artifacts/emulator/emu-fe2288cb09361b65afa26be3f403520c4b496dbf \
  -i case/programs/bin/mm007f1b.bin \
  --no-diff --ram-size=8386560MB -C 50000
```
- 预期结果：difftest 运行退出码 `1`、`diff_mismatch`、`ABORT at pc=0x80000548`、`instrCnt=2056`、`cycleCnt=11874`；no-diff 运行退出码 `0`、`limit`、`EXCEEDING CYCLE/INSTR LIMIT at pc=0x80000680`、`instrCnt=8201`、`cycleCnt=50000`。
- 运行边界：`-C 300000`（difftest）与 `-C 50000`（no-diff）。快速复跑命令不生成完整波形；完整波形历史记录与清理元数据见下文“波形分析”章节。

## 证据与判定
- 复现报告：`report/run_report.md`；结构化结果：`run/result.json`、`run/version.json`、`case/programs/programs.json`
- 主运行日志：`run/runs/mm007f1b-nemu/emu.log:6,189,194,197,198-199`（commit marker、`a1 right=0xbad / wrong=0xdead000012345678`、`scause right=0x15 / wrong=0xd`、`htval right=0x8000000000 / wrong=0`、`ABORT at pc=0x80000548`、`instrCnt=2056, cycleCnt=11874`）
- no-diff 日志：`run/runs/mm007f1b-nodiff/emu.log:29846,29849-29850`（commit marker、50,000 cycle 限制、`pc=0x80000680`、`instrCnt=8201`）
- 反汇编：`case/programs/disasm/mm007f1b.disasm`（`0x80000548: ld t5,40(t6)`）
- RTL 归因：`src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala:161,173-176,219-229,245-260,323-332` 与 `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:220,363-383,651-660,714-732`；`stage1Hit` 复用 stale `pte_valid/pageFault` 并抑制 `gvpn_gpf`，使 GPA `2^41` 绕过 Sv39x4 G-stage 越界检查。
- 判定：精确匹配 commit 上的 difftest 差异、反汇编、no-diff 对照和 RTL 控制流一致，`verdict=reproduced`、`is_rtl_bug=true`、`deliver=true`。

## RISC-V 规范分析
见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。依据 RISC-V Privileged Architecture `v20260120 Official Release`，Volume II §15.5.1 Guest Physical Address Translation（印刷页 175 / PDF 页 182）：Sv39x4 GPA 的 `63:41` 位必须全为 0，否则应产生 guest-page-fault；§15.5.2 Guest-Page Faults（印刷页 176 / PDF 183）规定 guest-page fault 时 `mtval2/htval` 写 0 或 faulting GPA 右移 2 位。实际 DUT 绕过 G-stage 越界检查并返回无关 magic 数据，规范判定 `violation`（置信度 `high`）。

## 波形分析
完整波形在分析期间生成于 `run/wave_full/mm007f1b-nemu.vcd`（2,442,075,865 bytes，SHA256 `89b7c9ffaf918f472db77baa8e5d5e10ae432f544e1ed13645a08e9905a1698a`）与 `run/wave_full/mm007f1b-nodiff.vcd`（10,044,871,383 bytes，SHA256 `9d4c450d38b7647fa13c3f45df760ae79961f3330c392d3595035bdbeac1bf12`），由 wavekit 0.8.3 按 `TOP.clock` 上升沿解析；报告写完后已清理完整波形并保留路径、字节数、SHA256、`complete` 与清理元数据，完整波形不进入交付包。
交付关键窗口位于 `run/wave/mm007f1b-nemu_window.vcd`（cycles `10941..11928`）与 `run/wave/mm007f1b-nodiff_window.vcd`（cycles `10941..13228`），事件文本在 `run/wave/text/`，清单为 `run/wave/wave_manifest.json`，报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`。波形一致性判定 `bug_consistency.verdict=consistent`（置信度 `high`）：两个 run 均在 `rob_commit` 观察到目标 PC `0x80000548`，并在 cycle 11580 观察到 GPF 状态 `scause=0x15、htval=0x8000000000、stval=0x140008000`，在 cycle 11723 观察到 phase 6/7 后保留的 `scause=0xd、stval=0x80000000`。

## 已知限制与未验证项
- 独立环境复现：由 `finalize_repro.py` 在 `/dev/shm` 隔离包副本中执行并写入 `validation/reproduce.json`。
- 目标 PA `0x80020000` 的归属由源码、内存布局、唯一 magic 值和 no-diff 控制实验推断，不声称波形直接观察到最终总线 PA。
- NEMU 参考库仅记录 SHA256，未记录 NEMU 源提交；原始 issue metadata 标记 `has_comments=false`。
- 波形关键窗口只包含有限 PC/CSR/UART 信号；`C5` 因目标 PC 是 phase 6/7 load PC 而非异常 `mepc` 保持 `unknown`，UART 信号不可用使 `C7` 为 `unknown`。
- no-diff 运行在 50,000 cycle 内未打印 `MM007F1B DONE`，主复现依据是匹配 EMU + NEMU 的 difftest 运行。
- 未在修复后的 RTL commit 上重建 EMU 做回归验证，也未运行完整架构合规测试套件。

## 文件来源
- 原始材料：`case/issue.json`、`case/attachments/original_input/`、`case/attachments/mm007-f1-verification.zip` 及其 `case/attachments/extracted/mm007-f1/`
- 程序四件套：`case/programs/bin/mm007f1b.bin`、`case/programs/elf/mm007f1b.elf` 为原始附件精确副本；`case/programs/src/mm007f1b.s` 与附件源码逐字节一致；`case/programs/src/build.sh` 重建的 BIN 与保留 BIN 逐字节一致，重建 ELF 仅链接/ELF 元数据不同
- 运行产物：`run/runs/*/emu.log`、`run/runs/*/result.json`、`run/wave/` 由本包内 EMU 运行与波形分析生成
- 生成元数据：`manifest.json`、`SHA256SUMS`、`environment/`、`validation/` 由 `xs-repro` 收尾脚本生成
