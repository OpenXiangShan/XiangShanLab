# #6969 BitmapCache: flush-cycle refill sets bcv but not the data — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`e716c765824900ff78816b92ac827fd4aa2cab35`；CONFIG：`DefaultConfig`；NUM_CORES：`1`
- 参考模型：`selfcheck`；EMU：`artifacts/emulator/emu-e716c765824900ff78816b92ac827fd4aa2cab35`（SHA256 `9818442cafbeb45f1947ecf3289ff9b848d1ec83ab6484dad30aefba666840c1`）
- 结论摘要：在精确匹配 commit `e716c76582`、`DefaultConfig`、1 core 的 RTL EMU 上，`bcv-d0.bin` 在 `check_ld` 的 `0x80000188` 未触发预期的 load access fault，而是以 `HIT GOOD TRAP at pc = 0x80000224` 结束（预期为 `0x80000218`）。根因是 `BitmapCache` 在 flush 周期用时钟门控阻止 SRAM 写入，却仍执行 refill 更新的 `bitmapReplace.access` 与 `bcv` 置位；BCLEAR 只清 `bcv`，旧 SRAM bitmap word 在后续 flush-cycle refill 后复活并放行已撤销页面。

## 目录结构
- `case/`：原始 issue、附件 `bcv-e716c76.tar.gz`、解包程序与 4 个程序的四件套 `bin/`、`elf/`、`disasm/`、`src/`
- `artifacts/emulator/`：包内精确匹配 RTL EMU、commit/config 证据与构建日志
- `run/`：`result.json`、`version.json`、逐次运行记录 `run/runs/`、已清理完整波形的元数据与交付窗口 `run/wave/`
- `report/`：复现报告 `run_report.md`、波形分析 `wave_analysis_report.md`/`wave_analysis.json`、复现经验 `repro_lesson.md`
- `environment/`：运行时版本与依赖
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

## 快速复跑

```bash
/usr/bin/env -i PATH="$PATH" HOME="$PWD" \
  artifacts/emulator/emu-e716c765824900ff78816b92ac827fd4aa2cab35 \
  -i case/programs/bin/bcv-d0.bin --no-diff -C 200000
```

- 运行边界：`--no-diff -C 200000`，超时上限 3600 s；历史运行耗时 1334.567 s，`instrCnt=14,292`、`cycleCnt=59,812`。
- 预期复现签名：`Core 0: HIT GOOD TRAP at pc = 0x80000224`；该 PC 对应 stale-hit 退出分支，而架构正确的全检查通过退出 PC 为 `0x80000218`。同时应观察到 commit marker `e716c76582, dirty: 0`。
- 快速复跑命令不生成完整波形；完整波形历史记录与清理元数据见下文“波形分析”章节。

## 证据与判定
- 结构化结果：`run/result.json`、`run/version.json`、`case/issue.json`、`case/programs/programs.json`
- 复现报告：`report/run_report.md`
- 运行日志：`run/runs/bcv-d0-selfcheck/emu.log`（commit marker `e716c76582, dirty: 0`；`HIT GOOD TRAP at pc = 0x80000224`；`instrCnt = 14,292, cycleCnt = 59,812`）
- 原始附件对照：`case/attachments/bcv-e716c76/bcv-e716c76/README.md` 记录 `bcv-d0.bin` 预期退出 PC `0x80000218`、实际退出 PC `0x80000224`
- 判定依据：精确匹配 EMU 上的实际退出 PC 与 issue 附件签名一致；反汇编 `case/programs/disasm/bcv-d0.disasm:125` 显示 `0x80000188: ld t1,0(s0)`；RTL `src/main/scala/xiangshan/cache/mmu/BitmapCheck.scala:452,503-515` 与上游修复 PR #7004 共同确认 flush 周期 SRAM 写与 `bcv` 更新不同步
- 波形分析：`report/wave_analysis_report.md`、`report/wave_analysis.json`、`run/wave/wave_manifest.json`

## RISC-V 规范分析
未进行 RISC-V 规范分析（本 case 的核心缺陷是 XiangShan 自定义 Bitmap/BCLEAR 缓存的一致性维护错误，不是 RISC-V 标准条文的直接违背；`MPRV`/`Sv39` 仅作为访问触发上下文）。

## 波形分析
完整波形已在分析期间生成于 `run/wave_full/bcv-d0-selfcheck.vcd`（10,173,419,608 bytes，SHA256 `c611393107e79af8a90d6632fca3bb16d43fbe9240d2dcbfbe26869fd393b1bd`），使用 wavekit 0.8.3 在 `TOP.clock` 上升沿采样分析；报告写完后已清理完整波形，路径、字节数、SHA256、`complete` 与清理元数据保留在各记录中，完整波形不进入交付包。
交付关键窗口位于 `run/wave/bcv-d0-selfcheck_window.vcd`（cycles `8245..11245`），事件文本在 `run/wave/text/bcv-d0-selfcheck_events.txt`，清单为 `run/wave/wave_manifest.json`，报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`。波形一致性判定 `bug_consistency.verdict=consistent`（置信度 `high`）：目标 PC `0x80000188` 在反汇编中为 `ld t1,0(s0)`，波形在 cycle 11348、12077、12775、13490 观察到 `mcause=0x5`、`mepc=0x80000188` 的 trap 快照。关键窗口仅包含有限的 PC/CSR/UART 信号；C6/C7 自动检查为 `unknown`，内部 bitmap SRAM/bcv 因果链由 RTL 源码、程序退出 PC 与上游修复共同支持。

## 已知限制与未验证项
- 独立环境复现：`validation/reproduce.json` 记录 `finalize_repro.py` 在 `/dev/shm` 包副本中实际复跑的结果。
- 实际运行 1 个代表程序 `bcv-d0.bin`；`bcv-d1`、`bcv-d2`、`bcv-u1` 的完整四件套随包保留，但其行为仅引用原始附件 `README.md`，未在当前会话单独重跑。
- 原始附件仅提供 4 个 raw BIN 与 README，没有原始 ELF 或完整汇编源码；包内 `.s`、ELF 与 disasm 为重建产物，4 个重建 BIN 均与原始附件 BIN 逐字节一致，ELF 明确标记为 reconstructed。
- 包内无带 bitmap checking 的 NEMU 参考库；本轮使用 `--no-diff` 与程序退出 PC 自检，并对照附件 README 的 expected/actual 表。
- 原始 issue 引用 v3 commit `8b15f06520` 的源码行号；本轮精确匹配 EMU 为 `e716c76582`，对应逻辑位于 `BitmapCheck.scala:452` 与 `:503-515`，机制一致，PR #7004 的修复 diff 同样移除 clock gate 条件中的 `!flush`。
- issue metadata 标记 `state=closed` 且未提供评论；结论仅基于 issue 文本、附件、精确匹配 commit 上的运行、RTL 源码、波形与上游 PR 证据。

## 文件来源
- 原始材料：`case/issue.json`、`case/attachments/bcv-e716c76.tar.gz`、`case/attachments/bcv-e716c76/`、`case/attachments/original_input/`
- 恢复/重建程序：`case/programs/src/bcv-*.s`、`case/programs/src/bcv-reference-snippet.orig.S`、`case/programs/src/build.sh`、`case/programs/src/link.ld`；`case/programs/elf/` 中 4 份 ELF 均为 reconstructed，原始附件仅提供 raw BIN
- 运行产物：`run/runs/bcv-d0-selfcheck/emu.log`、`run/runs/bcv-d0-selfcheck/result.json`、`run/wave/` 由本包内 EMU 运行与波形分析生成
- 生成元数据：`manifest.json`、`SHA256SUMS`、`environment/`、`validation/` 由 `xs-repro` 脚本生成
