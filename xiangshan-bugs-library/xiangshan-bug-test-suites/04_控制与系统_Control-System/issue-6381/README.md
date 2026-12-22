# #6381 With menvcfg.DTE=0, sstatus write clears mstatus.SIE when mstatus.SDT is 1 — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`e12436c7cba86b195deec24981976d78bc263661`；CONFIG：`DefaultConfig`；NUM_CORES：`1`
- 参考模型：`selfcheck`（issue 指出 NEMU/Spike 也可能存在同类 SDT/SIE 缺陷，本次使用 `--no-diff` 程序内自检）
- EMU：`artifacts/emulator/emu-e12436c7cba86b195deec24981976d78bc263661`（SHA256 `94bbacdba9cd5d11b3eae3570a4d10a5a6e9845ed587757946a8d1991546da65`）
- 结论摘要：在匹配 RTL commit 与 `DefaultConfig`/1-core EMU 上运行构造的最小自检程序，输出 `RESULT: 00 00 00 01 00 01 01 ...`：`menvcfg.DTE=0` 且 `mstatus.SDT=1` 时写 `sstatus.SIE=1` 后 `sstatus.SIE=0`、`mstatus.SIE=0`；清 `mstatus.SDT=0` 的对照组写 `sstatus.SIE=1` 正常得到 `sstatus.SIE=1`、`mstatus.SIE=1`。随后自检在 `0x80000122` 触发 `HIT BAD TRAP`。RTL `MachineLevel.scala:576-597` 的 `writeSstatusSDT`/`writeSDT` 链路与波形 CSR 轨迹均证实这是真实运行时 RTL 缺陷。

## 目录结构
- `case/`：原始 issue 信息、构造程序与可回编译源码（`case/programs/src/`、`bin/`、`elf/`、`disasm/`）
- `artifacts/emulator/`：包内匹配 EMU 二进制与构建日志 `build.log`
- `run/`：`result.json`、`version.json`、逐次运行记录 `run/runs/`、交付波形窗口 `run/wave/`（完整波形分析后清理并在元数据中保留路径/字节数/SHA256/purged 信息）
- `report/`：复现报告 `run_report.md`、RISC-V 规范分析 `spec_analysis_report.md` / `spec_analysis.json`、波形分析 `wave_analysis_report.md` / `wave_analysis.json`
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

## 快速复跑

```bash
# sstatus_dte0_sdt1.bin (selfcheck, 预期输出 RESULT: 00 00 00 01 00 01 01 ... 并以 HIT BAD TRAP 结束)
artifacts/emulator/emu-e12436c7cba86b195deec24981976d78bc263661 \
  -i case/programs/bin/sstatus_dte0_sdt1.bin \
  --no-diff --ram-size=256MB -C 200000
```

- 期望输出：`RESULT: 00 00 00 01 00 01 01 00 00 00 00 00 00 00 00 00`，随后 `HIT BAD TRAP at pc = 0x80000122`
- 周期/指令边界：`-C=200000`，历史运行 `instrCnt=781`、`cycleCnt=10939`、耗时 142.526 s
- 快速复跑命令不生成完整波形；完整波形历史记录（约 2.1 GB）与清理元数据见下文“波形分析”章节。
- 重建程序：`case/programs/src/build.sh /tmp/issue6381-build`（Simular RISC-V GCC 16.1.0；已验证重建 BIN/ELF/disasm 与保留文件逐字节一致）

## 证据与判定
- 结构化结果：`run/result.json`、`run/version.json`
- 复现报告：`report/run_report.md`
- 运行日志：`run/runs/sstatus_dte0_sdt1.bin-selfcheck/emu.log`（`program=sstatus_dte0_sdt1.bin`，`model=selfcheck`，`outcome=bad_trap`）
- 程序与重建：`case/programs/programs.json`、`case/programs/src/sstatus_dte0_sdt1.s`、`case/programs/disasm/sstatus_dte0_sdt1.disasm`
- EMU 证据：`artifacts/emulator/build.log`（`--config DefaultConfig`、`--num-cores 1`、`rc=0`）与日志内嵌 marker `Core  0's Commit SHA is: e12436c7cb, dirty: 0`
- 判定依据：`run/result.json` 的 `verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`deterministic_evidence=selfcheck_bad_trap`，以及 `report/run_report.md` 的 AI 语义复核与 RTL 分析。

## RISC-V 规范分析
已进行规范分析，结论为 `violation`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。依据 RISC-V Privileged Architecture v20260120：§3.1.18（手册第 56 页 / PDF 第 63 页）规定 `menvcfg.DTE=0` 时实现表现得如同未实现 `Ssdbltrp`、`sstatus.SDT` 只读 0；§12.1.1.5（手册第 115 页 / PDF 第 122 页）规定只有显式写将 SDT 置 1 时才清 SIE，SDT 已为 0 时写 SIE=1 应可置位。RTL 在 DTE=0 时仍以 `mstatus.SDT=1` 触发 `writeSDT` 清除 `mstatus.SIE`，违反上述要求。

## 波形分析
完整波形 `run/wave_full/sstatus_dte0_sdt1.bin-selfcheck.vcd`（2,176,926,654 bytes，SHA256 `39c033220e462dc672cad68ab6ebac7c462d6292805fddab29e8f8f21b04a319`）在波形分析/报告完成后已清理，并在元数据中保留路径、字节数、SHA256、complete 与 `purged` 信息，不随交付包发布。
交付关键窗口见 `run/wave/sstatus_dte0_sdt1.bin-selfcheck_window.vcd`（cycles 8206..9106），事件文本摘录见 `run/wave/text/sstatus_dte0_sdt1.bin-selfcheck_events.txt`，波形清单见 `run/wave/wave_manifest.json`，分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`。
波形一致性判定：`consistent`（置信度 `high`）；wavekit 0.8.3 在目标 PC `0x80000022` 与 CSR 快照中确认 DTE=0、mstatus.SDT=1 时写 sstatus.SIE 后 SIE 仍为 0，而清 SDT 的对照写可置 SIE=1，且波形 UART 输出与日志 `RESULT:` 行一致。

## 已知限制与未验证项
- 独立环境复现：`validation/reproduce.json` 状态为 `not_run`，尚未执行独立环境验收。
- issue 输入目录只有描述、metadata 与源码片段，没有预编译 `.bin`/`.elf`；`case/programs/` 中的程序为依据 issue 触发条件与 RTL 构造的最小自检程序，已记录构造来源与重建一致性。
- 本次未使用 Spike/NEMU 参考模型：issue 明确说明参考模型也可能存在同类 SDT/SIE 缺陷，因此采用 `--no-diff` 程序内自检与 bad trap 终止信号判定。
- 完整波形约 2.1 GB，在波形分析/报告完成后已清理，仅保留路径、字节数、SHA256、complete 与 `purged` 元数据；交付包仅包含派生关键窗口，不包含完整波形。
- 波形自动分析只读取有限的 PC/CSR/UART 信号，未对完整流水线内部每一级信号逐拍追踪；波形一致性判定为 `bug_consistency.verdict=consistent`，C5 trap 对应关系因自检 bad trap 位于 `0x80000122` 而非触发 PC 保持 `unknown`。
- `metadata.json` 标明 `has_comments=false`；issue 输入目录没有评论文件，未抓取 GitHub 评论。

## 文件来源
- 原始材料：`case/issue.json`（来自 issue-6381 输入 `description.md`、`metadata.json` 与源码片段）。
- 构造程序与源码：`case/programs/src/sstatus_dte0_sdt1.s`、`case/programs/src/link.ld`、`case/programs/src/build.sh`；生成的 `bin/`、`elf/`、`disasm/` 与重建结果一致；详见 `case/programs/programs.json`。
- RTL 证据：XiangShan `e12436c7cba86b195deec24981976d78bc263661` 的 `src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:576-597`、`src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala` 中 `MstatusBundle`/`MEnvCfg` 字段定义。
- EMU 与运行产物：包内 `artifacts/emulator/emu-e12436c7cba86b195deec24981976d78bc263661`、`artifacts/emulator/build.log`、`run/runs/sstatus_dte0_sdt1.bin-selfcheck/` 来自本次 xs-repro 运行记录；`run/wave/` 由 `wave_analyze.py` 从完整波形派生。
- RISC-V 规范：RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release（§3.1.18、§12.1.1.5、Chapter 17），详见 `report/spec_analysis_report.md`。
- `manifest.json`、`SHA256SUMS`、`environment/` 与 `validation/` 由 `xs-repro/scripts/build_delivery_package.py` 生成。
