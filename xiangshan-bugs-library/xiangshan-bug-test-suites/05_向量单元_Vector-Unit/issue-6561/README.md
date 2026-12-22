# #6561 Incorrect `mstatus.VS` Dirty update for `vl=0` vector memory instructions — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`b36a1a2a575b4a531e98c89b734c7f5bbbe5e81b`；CONFIG：`DefaultConfig`；NUM_CORES：`1`（issue 未显式指定核数，按 verified EMU 构建/运行证据推断）
- 参考模型：`nemu`（ready-to-run 子模块 `5a63554d67d7a73b404938f80c1b8e92476f7638`，NEMU commit `b9801f058e14d28a860ef32d0d692fedce46ed67`）；EMU：`artifacts/emulator/emu-b36a1a2a575b4a531e98c89b734c7f5bbbe5e81b`（SHA256 `aa293e90082dd273c98a6b69aaeb46da6bc6645322a8617191c7805b7e5f3725`）
- 结论摘要：`seeds_28_.elf` 在 `PC 0x80001034` 执行 `vl=0` 的 `vsseg4e32.v` 后，difftest 在 `pc=0x0080000154` 报 `mstatus`/`sstatus` 差异（`right=0x0000000a0004058a/0x0000000200040502`，`wrong=0x8000000a0004078a/0x8000000200040702`），随后 `ABORT at pc=0x80000154`，`instrCnt=350`、`cycleCnt=9397`，与原始日志一致。波形确认 `cycle=8896` 写入 VS=Clean 后，`cycle=9450` 目标指令提交同拍置 Dirty + SD=1。RTL 根因在 `Rename.scala:369-382` 的 `dirtyVs`；上游 PR #6570 修复 vector store 路径，vector load 残留见 #6602。规范 v20260120 允许不精确跟踪 VS，因此不是 ISA 违背，而是真实 RTL 精度/difftest 缺陷。

## 目录结构
- `case/`：原始 issue 元数据/描述/附件、`original_logs/seeds_28_.log`、`programs/elf/seeds_28_.elf`、反汇编与可回编译无损源码（`src/seeds_28_.s`、`link.ld`、`build.sh`）
- `artifacts/emulator/`：包内 RTL EMU 与构建证据 `build.log`（`--config DefaultConfig`、`--num-cores 1`、`rc=0`）
- `artifacts/references/`：包内 NEMU 参考模型库 `ready-nemu.so`
- `run/`：`version.json`、`result.json`、逐次运行记录 `run/runs/seeds_28_.elf-nemu/`、派生关键窗口 `run/wave/`（完整波形仅保留在 workplace 的 `run/wave_full/`）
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
# seeds_28_.elf (nemu difftest, outcome=diff_mismatch)
artifacts/emulator/emu-b36a1a2a575b4a531e98c89b734c7f5bbbe5e81b \
  -i case/programs/elf/seeds_28_.elf \
  --diff artifacts/references/ready-nemu.so \
  --ram-size=256MB -I 100000 -C 100000
```

- 历史运行结果：difftest `diff_mismatch`（exit code 1，`instrCnt=350`，`cycleCnt=9397`，ABORT at `0x80000154`，耗时 142.868s）。
- 快速复跑命令不生成完整波形；完整波形历史记录与清理元数据见下文“波形分析”章节。
- 复跑时需保持 `case/programs/elf/seeds_28_.elf`、`artifacts/emulator/emu-b36a1a2a57...` 与 `artifacts/references/ready-nemu.so` 的相对位置。

## 证据与判定
- 结构化结果：`run/result.json`（`verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`deterministic_evidence=diff_mismatch`）与 `run/version.json`
- 复现报告：`report/run_report.md`（含 AI 语义复核、RTL 分析、原始日志对照）
- 本次运行日志：`run/runs/seeds_28_.elf-nemu/emu.log`（`outcome=diff_mismatch`）；`result.json` 记录 `mstatus/sstatus` right/wrong 值
- 原始日志：`case/original_logs/seeds_28_.log`（L4 marker，L188-L191 mismatch 与 ABORT、`instrCnt=350, cycleCnt=9,397`）
- 原始证据：`case/attachments/issue-6561/description.md`、`metadata.json`、`commit-log.md`、`commit-log.diff`、`case/issue.json`
- EMU 证据：`artifacts/emulator/build.log` 记录 `--config DefaultConfig`、`--num-cores 1`、`make complete`/`rc=0`；运行时 marker 为 `Core  0's Commit SHA is: b36a1a2a57, dirty: 0`
- RTL 根因证据：`src/main/scala/xiangshan/backend/rename/Rename.scala:369-382`、`src/main/scala/xiangshan/backend/rob/Rob.scala:720-726,835`、`src/main/scala/xiangshan/backend/fu/CSR.scala:1059-1064` @ `b36a1a2a57`；上游修复 `db2a9c26b424ba7733abe11a66db83835548a5a4`（PR #6570）
- 判定依据：精确 commit/config/cores 的 trace-enabled EMU 运行复现原始 difftest 差异；波形关键窗口对齐目标 PC 与 CSR 变化；程序 BIN 可回编译且逐字节一致；issue 为 `type: bug/confirmed`，上游已修复。

## RISC-V 规范分析
- 已完成规范分析，总体判定 `implementation_defined`（置信度 `high`）：v20260120 Volume I §31.3.2 明确允许实现随时将 `mstatus.VS` 从 Initial/Clean 改为 Dirty（精确设置是优化），Volume II §3.1.6.7 也允许不精确跟踪；因此本行为不构成 ISA 违背，但属于 XiangShan 与 NEMU difftest 精确对齐上的真实 RTL 精度缺陷。
- 详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析
- 完整波形 `run/wave_full/seeds_28_.elf-nemu.vcd`（1,862,649,471 bytes，SHA256 `036e36b8ce2c3c96d5f489fa1f8fcf96de34791938768e8485bdc1202b9ec13a`）仅保留在 workplace，不进入交付包。
- 交付包包含由 wavekit 0.8.3 派生的关键窗口 `run/wave/seeds_28_window.vcd`（cycles `8769..9451`）、事件摘录 `run/wave/text/seeds_28_events.txt` 与 `run/wave/wave_manifest.json`。
- 波形一致性判定 `consistent`（置信度 `high`）；详见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

## 已知限制与未验证项
- 独立环境复现：`validation/reproduce.json` 状态 `not_run`，尚未执行脱离原仓库的独立环境验收。
- NUM_CORES 未在 issue 中显式给出；按 verified DefaultConfig/1-core EMU、构建日志 `--num-cores 1` 与单 Core 0 日志采用 1 core。
- 原始运行日志使用默认大 RAM；本次使用 `--ram-size=256MB`，程序访问范围 `0x80000000-0x80102000` 不受影响，difftest 结果与原始日志逐项一致。
- issue 附件仅含预编译 ELF；`case/programs/src/` 由 ELF 生成无损汇编/链接脚本/构建脚本，重建 BIN 逐字节一致，重建 ELF 仅 `.riscv.attributes`/符号元数据不同。
- `metadata.json` 标明 `has_comments=false`；未抓取 GitHub 评论。
- NEMU 参考库 commit 来自 ready-to-run 子模块提交说明，库哈希已校验，但二进制内嵌 commit 无法从独立 NEMU 仓库对象验证。
- 规范分析未运行完整合规套件；未追溯 issue 所引旧版手册句子来源。

## 文件来源
- 原始材料：`case/issue.json`、`case/attachments/issue-6561/`（`metadata.json`、`description.md`、`commit-log.*`、`source/`）、`case/original_logs/seeds_28_.log`、`case/programs/elf/seeds_28_.elf`（来自 `source/seeds_28_.zip`）。
- 程序与源码：详见 `case/programs/programs.json`；`case/programs/disasm/seeds_28_.disasm` 与 `case/programs/src/` 由原始 ELF 生成/重建。
- 运行产物、EMU、参考模型与日志来自本次 xs-repro 运行记录；`run/wave/` 与 `report/wave_analysis*` 由 wavekit 0.8.3 从完整波形派生并补充人工复核，详见 `report/wave_analysis_report.md`。
- RTL 证据：XiangShan `b36a1a2a575b4a531e98c89b734c7f5bbbe5e81b` 的 `src/main/scala/xiangshan/backend/rename/Rename.scala`、`src/main/scala/xiangshan/backend/rob/Rob.scala`、`src/main/scala/xiangshan/backend/fu/CSR.scala`；上游修复 `db2a9c26b424ba7733abe11a66db83835548a5a4`。
- 规范依据：RISC-V Unprivileged/Privileged Architecture v20260120；`report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- `manifest.json`、`SHA256SUMS`、`environment/` 与 `validation/` 由 `xs-repro/scripts/build_delivery_package.py` 生成。
