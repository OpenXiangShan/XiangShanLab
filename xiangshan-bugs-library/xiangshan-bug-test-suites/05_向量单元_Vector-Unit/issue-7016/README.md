# #7016 [kunminghu-v2] vle8ff.v incorrectly modifies vl when element 0 raises a page fault — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`e520652de55eb6823bc0d419207f32391cb3d89b`；CONFIG：`DefaultConfig`；NUM_CORES：`1`
- 参考模型：`selfcheck`；EMU：`artifacts/emulator/emu-e520652de55eb6823bc0d419207f32391cb3d89b`（SHA256 `7e48a6dd6c164050aefc03734d807c3378398172544897830e726ef3ea981e23`）
- 结论摘要：在精确匹配 commit `e520652de5`、`DefaultConfig`、1 core 的 RTL EMU 上，`u_inv15.bin` 输出 `C=0xd`、`T=0x40000ff1`、`V=0`、`H=S=0xf` 并正常 `HIT GOOD TRAP at pc = 0x80000174`，而同配置对照 `ctl_u_ok.bin` 输出 `H=S=0x10`。根因是 `VMergeBuffer` 在 FOF load 后到达 element 异常时把 `vl` 裁剪为 15，元素 0 随后异常时未恢复 `originVl`，导致进入 trap 与 `mret` 后的架构 `vl` 被错误改写。

## 目录结构
- `case/`：原始 issue、附件与日志、9 个程序的四件套 `bin/`、`elf/`、`disasm/`、`src/`
- `artifacts/emulator/`：包内精确匹配 RTL EMU、commit/config 证据与构建日志
- `run/`：`result.json`、`version.json`、逐次运行记录 `run/runs/`、已清理完整波形的元数据与交付窗口 `run/wave/`
- `report/`：复现报告 `run_report.md`、RISC-V 规范分析 `spec_analysis_report.md`/`spec_analysis.json`、波形分析 `wave_analysis_report.md`/`wave_analysis.json`、复现经验 `repro_lesson.md`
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
# 失败变体：预期 H=S=000000000000000f（vl 被错误裁剪为 15），并 HIT GOOD TRAP at pc = 0x80000174
/usr/bin/env -i PATH="$PATH" HOME="$PWD" \
  artifacts/emulator/emu-e520652de55eb6823bc0d419207f32391cb3d89b \
  -i case/programs/bin/u_inv15.bin --no-diff -I 300000 -C 30000

# 对照变体：预期 H=S=0000000000000010（vl 保持 16），并 HIT GOOD TRAP at pc = 0x80000174
/usr/bin/env -i PATH="$PATH" HOME="$PWD" \
  artifacts/emulator/emu-e520652de55eb6823bc0d419207f32391cb3d89b \
  -i case/programs/bin/ctl_u_ok.bin --no-diff -I 300000 -C 30000
```

- 运行边界：`--no-diff -I 300000 -C 30000`；无包内 NEMU 参考库，使用自检断言 `C/T/V/H/S` 输出，并以原始附件 NEMU difftest 日志作对照。
- 预期输出签名：`u_inv15.bin` → `C=000000000000000d`、`T=0000000040000ff1`、`V=0000000000000000`、`H=000000000000000f`、`S=000000000000000f`；`ctl_u_ok.bin` → `C=000000000000000d`、`T=0000000040000ff1`、`V=0000000000000000`、`H=0000000000000010`、`S=0000000000000010`；两者均 `HIT GOOD TRAP at pc = 0x80000174`。
- 历史运行结果：`u_inv15.bin` → `good_trap`（exit 0，26.83 s，instrCnt=794，cycleCnt=13,234）；`ctl_u_ok.bin` → `good_trap`（exit 0，29.089 s，instrCnt=792，cycleCnt=13,277）。
- 快速复跑命令不生成完整波形；完整波形历史记录与清理元数据见下文“波形分析”章节。

## 证据与判定
- 结构化结果：`run/result.json`、`run/version.json`、`case/issue.json`、`case/programs/programs.json`
- 复现报告：`report/run_report.md`
- 运行日志：`run/runs/u_inv15-selfcheck/emu.log`（program=`u_inv15.bin`，outcome=`good_trap`，`H=S=0xf`）
- 运行日志：`run/runs/ctl_u_ok-selfcheck/emu.log`（program=`ctl_u_ok.bin`，outcome=`good_trap`，`H=S=0x10`）
- 原始附件 NEMU difftest：`case/attachments/logs/kunminghu-v2/u_inv15.diff.log:184`（`vl different at pc = 0x2b60132e6430, right = 0x10, wrong = 0xf`）
- EMU 证据：`artifacts/emulator/build.log`（`DefaultConfig`、1 core、commit marker `e520652de5, dirty: 0`）
- 判定依据：精确匹配 EMU 上的失败/对照运行差异；反汇编 `case/programs/disasm/u_inv15.disasm:81-82,100`；RTL `VMergeBuffer.scala:90-93,127,291-307` 与 `VfofBuffer.scala:63,124-134`；上游修复 PR #7020。
- 波形分析：`report/wave_analysis_report.md`、`report/wave_analysis.json`、`run/wave/wave_manifest.json`

## RISC-V 规范分析
见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。依据 RISC-V Unprivileged ISA Manual `v20260120 Official Release`，Volume I §31.7.7 Unit-stride Fault-Only-First Loads（印刷页 308 / PDF 页 327）：element 0 发生异常并 trap 时 `vl` 不得修改。实际 RTL 将 `vl` 从 16 改为 15，规范判定 `violation`（置信度 `high`）。

## 波形分析
完整波形已在分析期间生成于 `run/wave_full/`（`u_inv15-selfcheck.vcd` 2,691,465,465 bytes，SHA256 `b3c9d36cca87835df8914a113390f4aa3e4a08940179aead979f782924236512`；`ctl_u_ok-selfcheck.vcd` 2,699,674,470 bytes，SHA256 `e1615180b0a1b56705ad59085d824494477d19d1fb4cb2ea6c6b86cbda26ca32`），使用 wavekit 0.8.3 解析，并在报告写完后清理；路径、字节数、SHA256、`complete` 与清理元数据保留在各记录中，完整波形不进入交付包。
交付关键窗口位于 `run/wave/u_inv15-selfcheck_window.vcd`（cycles `8574..9271`）与 `run/wave/ctl_u_ok-selfcheck_window.vcd`（cycles `8574..9312`），事件文本在 `run/wave/text/`，清单为 `run/wave/wave_manifest.json`，报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`。波形一致性判定 `bug_consistency.verdict=consistent`（置信度 `high`）：`TOP.clock` 上升沿采样，两个 run 均在 cycle 8724..8731 的 `rob_commit` 观察到目标 PC `0x800000fe`（`vle8ff.v v8,(a1)`），并分别在 cycle 8863（`u_inv15`）与 cycle 8904（`ctl_u_ok`）观察到 `mcause=0xd`、`mepc=0x800000fe`、`mtval=0x40000ff1` 的 trap CSR 快照。关键窗口只含有限 PC/CSR/UART 信号，未包含 `vl` CSR 信号；`vl=15` 与 `vl=16` 由程序自检输出与原始附件 NEMU difftest 日志给出。

## 已知限制与未验证项
- 独立环境复现：`validation/reproduce.json` 记录 `/dev/shm` 包副本复跑结果（由 `finalize_repro.py` 生成）。
- 无包内 NEMU 参考库；本次运行使用 `--no-diff` 与自检断言复核 `C/T/V/H/S` 输出，原始附件 NEMU difftest 日志仅作对照证据。
- 9 个附件程序中实际重跑 2 个代表程序（`u_inv15`、`ctl_u_ok`）；其余 7 个四件套随包保留但未在当前会话单独重跑，其行为参考原始附件日志。
- 原始附件仅提供 raw BIN 与宏参数化 `fof_repro.S`；包内 `.s`、ELF 与 disasm 为重建产物，9 个重建 BIN 均与原始附件 BIN 逐字节一致，ELF 明确标记为 reconstructed。
- issue metadata 标记 `state=open` 且 `has_comments=false`；结论严格基于 issue 描述、精确匹配 commit 上的实际运行、RTL 源码、规范与波形证据，以及上游修复提交佐证。
- 交付窗口未直接采样 `vl`、`VMergeBuffer` 内部状态或向量寄存器；内部因果链由 RTL 源码与失败/对照运行支持。

## 文件来源
- 原始材料：`case/issue.json`、`case/attachments/`（原始 `vle8ff_vl_repro.zip`、解包 BIN、源码、构建脚本、日志与 `original_input/`）
- 恢复/重建程序：`case/programs/src/*.s`（按 `build.sh` 宏配置展开）、`case/programs/src/fof_repro.orig.S`、`case/programs/src/build.sh`、`case/programs/src/link.ld`；`case/programs/elf/` 中 9 份 ELF 均为 reconstructed，原始附件仅提供 raw BIN
- 运行产物：`run/runs/*/emu.log`、`run/runs/*/result.json`、`run/wave/` 由本包内 EMU 运行与波形分析生成
- 生成元数据：`manifest.json`、`SHA256SUMS`、`environment/`、`validation/` 由 `xs-repro` 脚本生成
