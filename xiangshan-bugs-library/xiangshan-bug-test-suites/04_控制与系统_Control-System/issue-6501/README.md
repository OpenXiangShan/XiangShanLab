# #6501 `csrw minstret, X` followed by `csrr` reads X+1 — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`2acbf327cf7fb514593acc00d4c41117ec499e08`；CONFIG：`DefaultConfig`；NUM_CORES：`1`（issue 未显式指定核数，按 verified EMU 记录、build.log 与单 Core 0 日志推断）
- 参考模型：`selfcheck`（带明确 `RESULT: BUG minstret=X+1` 期望签名；NEMU 存在相同 X+1 偏差且 difftest 不比较 `minstret`）；EMU：`artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08`（SHA256 `646257d6364c4ea9ddc7386f4a2e69bb7087eb3d6af1d0df62bc78f47c5ba6fb`）
- 结论摘要：最小程序在匹配 RTL `2acbf327cf` 上执行 `csrw minstret, 0x1000; csrr t1, minstret`，目标 `csrr` 于 PC `0x8000000c` 读到 `0x1001`，输出 `RESULT: BUG minstret=X+1` 并触发预期的 `HIT BAD TRAP`（`instrCnt=226, cycleCnt=10,715`）。完整波形显示写指令自身退休增量被加回 `minstret`；上游提交 `b2a4d86d06` 明确 `Fixes #6501`。

## 目录结构
- `case/`：原始 issue 元数据/描述/附件、原始日志 `original_logs/minstret-write_emu_nodiff_trimmed.log`、最小程序 `minstret_write_minimal` 的 ELF/BIN/反汇编与可回编译源码 `src/minstret_write_minimal.s`、`link.ld`、`build.sh`
- `artifacts/emulator/`：包内 RTL EMU 与构建证据 `build.log`（`--config DefaultConfig`、`--num-cores 1`、`rc=0`）
- `run/`：`version.json`、`result.json`、运行记录 `run/runs/minstret_write_minimal.bin-selfcheck/`、派生关键窗口 `run/wave/`（完整波形仅保留在 workplace 的 `run/wave_full/`）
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
# minstret_write_minimal.bin (selfcheck, outcome=bad_trap)
artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08 \
  -i case/programs/bin/minstret_write_minimal.bin \
  --no-diff \
  -I 100000 \
  -C 12000
```

- 期望签名：`RESULT: BUG minstret=X+1`，随后 `HIT BAD TRAP at pc = 0x8000002c`；历史运行 `exit_code=1`、`instrCnt=226`、`cycleCnt=10715`、耗时 148.051 秒。
- 快速复跑命令不生成完整波形；完整波形历史记录与清理元数据见下文“波形分析”章节。
- 复跑时需保持 `case/programs/bin/minstret_write_minimal.bin` 与 `artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08` 的相对位置；如需调整运行上限，可调整 `-I`/`-C` 参数。

## 证据与判定
- 结构化结果：`run/result.json`（`verdict=reproduced`、`reproduced=true`、`program_reproduced=true`、`is_rtl_bug=true`、`deliver=true`）与 `run/version.json`
- 复现报告：`report/run_report.md`（含 AI 语义复核、RTL 分析、原始日志对照）
- 本次运行日志：`run/runs/minstret_write_minimal.bin-selfcheck/emu.log`；`result.json` 记录 `selfcheck.matches_expected=true`、`outcome=bad_trap`
- 原始日志与附件：`case/original_logs/minstret-write_emu_nodiff_trimmed.log`、`case/attachments/issue-6501/`、`case/issue.json`
- EMU 证据：`artifacts/emulator/build.log` 记录 `--config DefaultConfig`、`--num-cores 1`、`rc=0`；运行时 marker 为 `Core  0's Commit SHA is: 2acbf327cf, dirty: 0`
- RTL 根因证据：`src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:353-361`、`src/main/scala/xiangshan/backend/rob/Rob.scala:1248-1254`、`src/main/scala/xiangshan/backend/CtrlBlock.scala:768`、`src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:613` @ `2acbf327cf`；上游修复 `b2a4d86d0661460275b2ec41592c03b493361426`（`fix(csr): prevent minstret from counting its own writing instruction (#6501)`，`Fixes #6501`）
- 判定依据：精确 RTL/配置/核数匹配，最小程序自检签名与原始日志一致，完整波形确认写指令自身 +1 的因果链，规范分析为 `violation`，上游修复明确对应本 issue。

## RISC-V 规范分析
已进行规范分析，总体判定 `violation`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

- Volume II v20260120 §3.1.10 Hardware Performance Monitor（手册第 46 页 / PDF 第 53 页）：`Any CSR write takes effect after the writing instruction has otherwise completed.` 因此 `csrw minstret, X` 后下一条 `csrr` 应读取 `X`，而 DUT 读取 `X+1`。

## 波形分析
使用 wavekit 0.8.3 对完整波形执行分析，生成 `run/wave/minstret_write_minimal_window.vcd`（cycles `8180..8636`，time `16360..17272`）、`run/wave/text/minstret_write_minimal_events.txt`、`run/wave/wave_manifest.json`、`report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

- 波形一致性判定：`consistent`（置信度 `high`）。C1-C4、C6、C7 为 `pass`；C5 为 `unknown`（`HIT BAD TRAP` 不产生 trap CSR 更新），不构成矛盾。
- 人工复核：完整波形中 cycle 8323 `w_wen=1, w_wdata=0x1000`，cycle 8324 `reg_ALL=0x1000`，cycle 8326 提交写指令 `0x80000008`，cycle 8327 `robCommit.instNum=1`，cycle 8328 `reg_ALL=0x1001`，cycle 8330 目标 `csrr` 读取 `rdata=0x1001`。
- 完整波形 `run/wave_full/minstret_write_minimal.bin-selfcheck.vcd`（2,119,883,468 bytes，SHA256 `387ad8b6d3b29da090f557e7f3e9861cc72bbe230e4b9a6eb4f240142d489b2a`）仅保留在 workplace，不随交付包发布；交付包包含派生关键窗口 `run/wave/`、事件摘录与 `run/wave/wave_manifest.json`。关键窗口为所选信号派生窗口，不声称通过二进制截断工具从完整 VCD 直接裁剪。

## 已知限制与未验证项
- 独立环境复现：`validation/reproduce.json` 初始状态为 `not_run`，尚未执行脱离原仓库的独立环境验收。
- issue 未显式指定 NUM_CORES；本次按 verified DefaultConfig/1-core EMU、build.log `--num-cores 1` 与单 Core 0 运行日志采用 1 core。
- 原始 nexus-am 程序在原始日志中耗时 157,672 cycles 且完整波形超出当前存储预算；本次构造最小 M-mode 程序 `minstret_write_minimal` 在 10,715 cycles 触发同一 X+1 行为，原始二进制保留在 `case/attachments/issue-6501/source/`。
- 未在本次环境单独执行 Spike；规范判定基于 v20260120 手册原文与 issue 的 Spike 描述；未覆盖 `mcycle`/`mhpmcounter3-31` 或 read-side retirement lag。
- `metadata.json` 标明 `has_comments=false`；未抓取 GitHub 评论。
- 完整波形约 2.12 GB，只保留在 workplace 的 `run/wave_full/`；交付包仅包含派生关键窗口与文本摘录。

## 文件来源
- 原始材料：`case/issue.json`、`case/attachments/issue-6501/`（`metadata.json`、`description.md`、原始 zip 与解压文件）、`case/original_logs/minstret-write_emu_nodiff_trimmed.log`。
- 构造的最小程序：详见 `case/programs/programs.json`；`case/programs/src/minstret_write_minimal.s`、`link.ld`、`build.sh` 可无损重建 `case/programs/elf/minstret_write_minimal.elf` 与 `case/programs/bin/minstret_write_minimal.bin`（ELF/BIN 均逐字节一致）。
- 运行产物、EMU 与日志来自本次 xs-repro 运行记录；`run/wave/` 与 `report/wave_analysis*` 由 `wave_analyze.py` 从完整波形派生并补充人工复核。
- RTL 证据：XiangShan `2acbf327cf7fb514593acc00d4c41117ec499e08` 的 `src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala`、`src/main/scala/xiangshan/backend/rob/Rob.scala`、`src/main/scala/xiangshan/backend/CtrlBlock.scala`、`src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala`；上游修复 `b2a4d86d0661460275b2ec41592c03b493361426`。
- 规范依据：RISC-V Privileged Architecture v20260120；`report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- `manifest.json`、`SHA256SUMS`、`environment/` 与 `validation/` 由 `xs-repro/scripts/build_delivery_package.py` 生成。
