# #6602 vl=0 unit-stride vector loads (vle8/16/32/64.v, masked and unmasked) wrongly set mstatus.VS to Dirty on kunminghu-v2 — residual load path of #6561 — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`f86f50b834c26597426b5ede7c25afaff84d11ce`；CONFIG：`MinimalConfig`；NUM_CORES：`1`（issue 未显式指定核数，按 verified EMU 构建/运行证据推断）
- 参考模型：`nemu`（ready-to-run 子模块 `5a63554d67d7a73b404938f80c1b8e92476f7638`，NEMU commit `b9801f058e14d28a860ef32d0d692fedce46ed67`）；EMU：`artifacts/emulator/emu-f86f50b834c26597426b5ede7c25afaff84d11ce-MinimalConfig`（SHA256 `0588f5b521a747681330b056cb37b2316c6b87e8fa7e2f53a3804378f8660aa2`）
- 结论摘要：`poc.elf` 在 `PC 0x80000038` 执行 `vl=0` 的 `vle64.v v0,(t1)` 后，difftest 报告 `mstatus`/`sstatus` 差异（`right=0x0000000a00000400/0x0000000200000400`，`wrong=0x8000000a00000600/0x8000000200000600`），随后 `ABORT at pc=0xffff2efa24e3c5ae`，`instrCnt=21`、`cycleCnt=1488`，与 issue 差异签名一致；`--no-diff` 运行到达 `HIT GOOD TRAP at pc = 0x80000054`（exit B，VS 变为 Dirty）。波形确认 `cycle=1520` 写入 VS=Clean 后，`cycle=1541` 目标指令提交同拍置 Dirty + SD=1。RTL 根因在 `Rename.scala:369-386` 的 `dirtyVs`（PR #6570 已修复 store 路径，未覆盖 load）；规范 v20260120 允许不精确跟踪 VS，因此不是 ISA 违背，而是真实 RTL 精度/difftest 缺陷。

## 目录结构
- `case/`：原始 issue 元数据/描述/附件、`original_logs/poc_diff_signature.txt`、`programs/elf/poc.elf`、`programs/bin/poc.bin`、反汇编与可回编译源码（`src/poc.S`、`link.ld`、`build.sh`）
- `artifacts/emulator/`：包内 RTL EMU、构建证据 `build.log`（`--config MinimalConfig`、`--num-cores 1`、`rc=0`）与包内 `local_index.json`
- `artifacts/references/`：包内 NEMU 参考模型库 `ready-nemu.so`
- `run/`：`version.json`、`result.json`、逐次运行记录 `run/runs/poc.elf-nemu/` 与 `run/runs/poc.elf-nodiff/`、派生关键窗口 `run/wave/`（完整波形在分析与报告完成后自动清理，仅保留元数据）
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
# poc.elf (nemu difftest, outcome=diff_mismatch)
artifacts/emulator/emu-f86f50b834c26597426b5ede7c25afaff84d11ce-MinimalConfig \
  -i case/programs/elf/poc.elf \
  --diff artifacts/references/ready-nemu.so \
  --ram-size=256MB -I 100000 -C 100000

# poc.elf (no-diff selfcheck, outcome=good_trap at exit B 0x80000054)
artifacts/emulator/emu-f86f50b834c26597426b5ede7c25afaff84d11ce-MinimalConfig \
  -i case/programs/elf/poc.elf \
  --no-diff --ram-size=256MB -I 100000 -C 100000
```

- 历史运行结果：difftest `diff_mismatch`（exit code 1，`instrCnt=21`，`cycleCnt=1488`，ABORT at `0xffff2efa24e3c5ae`，耗时 3.214s）；`--no-diff` `good_trap`（exit code 0，`instrCnt=26`，`cycleCnt=1515`，`HIT GOOD TRAP at pc = 0x80000054`，耗时 3.758s）。
- 快速复跑命令不生成完整波形；完整波形历史记录与清理元数据见下文“波形分析”章节。
- 复跑时需保持 `case/programs/elf/poc.elf`、`artifacts/emulator/emu-f86f50b834...-MinimalConfig` 与 `artifacts/references/ready-nemu.so` 的相对位置。
- 重建程序：`case/programs/src/build.sh <output-dir>`（需 RISC-V GCC 15.2.0 或兼容工具链；重建 BIN 与反汇编逐字节一致）。

## 证据与判定
- 结构化结果：`run/result.json`（`verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`deterministic_evidence=diff_mismatch`）与 `run/version.json`
- 复现报告：`report/run_report.md`（含 AI 语义复核、RTL 分析、两次运行对照）
- 本次 difftest 运行日志：`run/runs/poc.elf-nemu/emu.log`（`outcome=diff_mismatch`）；`result.json` 记录 `mstatus/sstatus` right/wrong 值
- 本次 `--no-diff` 自检日志：`run/runs/poc.elf-nodiff/emu.log`（`outcome=good_trap`，exit B `0x80000054`）
- 原始证据：`case/original_logs/poc_diff_signature.txt`、`case/attachments/issue-6602/description.md`、`metadata.json`、`source/`、`case/issue.json`
- EMU 证据：`artifacts/emulator/build.log` 记录 `--config MinimalConfig`、`--num-cores 1`、`make complete`/`rc=0`；运行时 marker 为 `Core  0's Commit SHA is: f86f50b834, dirty: 0`。共享 `artifacts/emu/index.json` 在本构建完成前仍标记 `in_progress`，包内 `artifacts/emulator/local_index.json` 记录 verified 状态，未修改共享索引或只读 `build/`。
- RTL 根因证据：`src/main/scala/xiangshan/backend/rename/Rename.scala:369-386`、`src/main/scala/xiangshan/backend/rob/Rob.scala:720-728,835`、`src/main/scala/xiangshan/backend/fu/CSR.scala:1059-1064` @ `f86f50b834`；相关修复 `db2a9c26b424ba7733abe11a66db83835548a5a4`（PR #6570，仅 store 路径）
- 判定依据：精确 commit/config/cores 的 trace-enabled EMU 运行复现 issue 差异签名；`--no-diff` 自检独立确认 VS=Dirty；波形关键窗口对齐目标 PC 与 CSR 变化；程序 BIN/反汇编可逐字节重建；issue 为 open 的有效 bug report。

## RISC-V 规范分析
- 已完成规范分析，总体判定 `implementation_defined`（置信度 `high`）：v20260120 Volume I §31.3.2 明确允许实现随时将 `mstatus.VS` 从 Initial/Clean 改为 Dirty（精确设置是优化），Volume II §3.1.6.7 也允许不精确跟踪；因此本行为不构成 ISA 违背，但属于 XiangShan 与 NEMU difftest 精确对齐上的真实 RTL 精度缺陷。
- 详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析
- 完整波形 `run/wave_full/poc.elf-nemu.vcd`（277,734,876 bytes，SHA256 `259d1bbad307121cafb5a8f3f5a7bbcef8851de0a8c4bd199eccde2ad60bd12f`）与 `run/wave_full/poc.elf-nodiff.vcd`（281,993,740 bytes，SHA256 `243f1100732632f6ef169a0ff343a23c70230817599b028491c2b6ef9eba5593`）在分析/报告完成后已从 `run/wave_full/` 删除，仅保留路径、字节数、SHA256、complete 与 purge 元数据；完整波形不进入交付包。
- 交付包包含由 wavekit 0.8.3 从两份完整波形分别派生的关键窗口 `run/wave/poc.elf-nemu_window.vcd`（cycles `1375..1542`）与 `run/wave/poc.elf-nodiff_window.vcd`（cycles `1375..1570`）、事件摘录 `run/wave/text/poc.elf-nemu_events.txt` / `poc.elf-nodiff_events.txt` 以及 `run/wave/wave_manifest.json`。
- 波形一致性判定 `consistent`（置信度 `high`），目标 PC `0x80000038` 在 cycles `1525..1542` 被观察到，`cycle=1520` 为 Clean 基线、`cycle=1541` 目标提交同拍变为 Dirty + SD=1；详见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

## 已知限制与未验证项
- 独立环境复现：`validation/reproduce.json` 状态 `not_run`，尚未执行脱离原仓库的独立环境验收。
- NUM_CORES 未在 issue 中显式给出；按 verified MinimalConfig/1-core EMU、构建日志 `--num-cores 1` 与单 Core 0 日志采用 1 core。
- issue 未附预编译 ELF；`case/programs/src/` 由 issue 内联源与链接脚本构建，重建 BIN/反汇编逐字节一致，重建 ELF 仅 6 字节嵌入对象文件名差异。
- 本次使用 `--ram-size=256MB`，程序访问范围 `0x80000000-0x80001000`，不影响 `mstatus.VS` 行为。
- `metadata.json` 标明 `has_comments=false`；未抓取 GitHub 评论。
- NEMU 参考库 commit 来自 ready-to-run 子模块提交说明，库哈希已校验，但二进制内嵌 commit 无法从独立 NEMU 仓库对象验证。
- 规范分析未运行完整合规套件；未核对 Hypervisor V=1 路径。
- difftest 报告中的 `0xffff2efa24e3c5ae` 为 mismatch/ABORT PC，不是程序指令地址；目标 PC 以 `0x80000038` 为准。

## 文件来源
- 原始材料：`case/issue.json`、`case/attachments/issue-6602/`（`metadata.json`、`description.md`、`source/`）、`case/original_logs/poc_diff_signature.txt`、`case/programs/elf/poc.elf`（由 `source/program-03.S` 构建）。
- 程序与源码：详见 `case/programs/programs.json`；`case/programs/bin/poc.bin`、`case/programs/disasm/poc.disasm` 与 `case/programs/src/` 由源与构建脚本生成。
- 运行产物、EMU、参考模型与日志来自本次 xs-repro 运行记录；`run/wave/` 与 `report/wave_analysis*` 由 wavekit 0.8.3 从完整波形派生并补充人工复核，详见 `report/wave_analysis_report.md`。
- RTL 证据：XiangShan `f86f50b834c26597426b5ede7c25afaff84d11ce` 的 `src/main/scala/xiangshan/backend/rename/Rename.scala`、`src/main/scala/xiangshan/backend/rob/Rob.scala`、`src/main/scala/xiangshan/backend/fu/CSR.scala`；相关修复 `db2a9c26b424ba7733abe11a66db83835548a5a4`（PR #6570，store 路径）。
- 规范依据：RISC-V Unprivileged/Privileged Architecture v20260120；`report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- `manifest.json`、`SHA256SUMS`、`environment/` 与 `validation/` 由 `xs-repro/scripts/build_delivery_package.py` 生成。
