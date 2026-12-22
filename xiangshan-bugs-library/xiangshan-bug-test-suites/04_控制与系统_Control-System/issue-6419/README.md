# #6419 dcsr.stopcount=1 only freezes cycle/instret read values while mcycle/minstret keep incrementing — 交付说明

## 结论

- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`e12436c7cba86b195deec24981976d78bc263661`；CONFIG：`DefaultConfig`；NUM_CORES：`1`
- 参考模型：`selfcheck`（`--no-diff` 程序内自检；通过 JTAG Remote Bitbang 进入 Debug Mode）
- EMU：`artifacts/emulator/emu-e12436c7cba86b195deec24981976d78bc263661`（SHA256 `94bbacdba9cd5d11b3eae3570a4d10a5a6e9845ed587757946a8d1991546da65`）
- 结论摘要：在匹配 RTL commit 与 `DefaultConfig`/1-core EMU 上，经 JTAG 进入 Debug Mode 并设置 `dcsr.stopcount=1` 后，运行 128 次循环。程序输出 `RESULT: dcsr=00000000400004C3 mcycle=0000000000005E4F-0000000000005F26 minstret=00000000000059D1-0000000000005AE2 cycle=0000000000005E46-0000000000005E46 instret=00000000000059D0-00000000000059D0 post_instret=0000000000005B34 BUG_REPRODUCED`：`dcsr.stopcount` 已为 1，但 `mcycle`/`minstret` 持续递增，只有 `cycle`/`instret` 读值被冻结，`dret` 返回后 `instret` 跳到 `0x5B34`。随后自检在 `0x80000174` 触发 `HIT BAD TRAP`。RTL `NewCSR.scala:290-294`、`Unprivileged.scala:132-142,170-180`、`MachineLevel.scala:342-361` 与波形证据均证实这是真实运行时 RTL 缺陷。

## 目录结构

- `case/`：原始 issue 信息、原始附件、构造程序与可回编译源码（`case/programs/src/`、`bin/`、`elf/`、`disasm/`）
- `artifacts/emulator/`：包内匹配 EMU 二进制与构建日志 `build.log`
- `run/`：`result.json`、`version.json`、逐次运行记录 `run/runs/`、交付波形窗口 `run/wave/`，以及仅保留在 workplace 的完整波形 `run/wave_full/`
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

本复现需要 JTAG 进入 Debug Mode，因此 EMU 与 `jtag_driver.py` 必须在同一主机上并发运行。下方命令把日志写到 `/tmp/issue6419-run/emu.log`；历史运行耗时 485.853 秒。

```bash
mkdir -p /tmp/issue6419-run
artifacts/emulator/emu-e12436c7cba86b195deec24981976d78bc263661 \
  -i case/programs/bin/dcsr_stopcount.bin \
  --no-diff --ram-size=256MB -C 200000 \
  --enable-jtag --remote-jtag-port 23334 \
  > /tmp/issue6419-run/emu.log 2>&1 &
EMU_PID=$!

python3 case/programs/src/jtag_driver.py \
  --port 23334 \
  --emu-log /tmp/issue6419-run/emu.log

wait "$EMU_PID" || true
grep -E 'RESULT:|Commit SHA|HIT BAD TRAP|instrCnt' /tmp/issue6419-run/emu.log
```

- 期望输出：`RESULT: dcsr=00000000400004C3 ... BUG_REPRODUCED`，随后 `HIT BAD TRAP at pc = 0x80000174`（EMU 退出码 1 为预期自检终止）。`mcycle`/`minstret` 等计数会随 JTAG 轮询时序小幅变化，判定以 `BUG_REPRODUCED` 与终止 PC 为准。
- 历史运行示例：`RESULT: dcsr=00000000400004C3 mcycle=0000000000005E4F-0000000000005F26 minstret=00000000000059D1-0000000000005AE2 cycle=0000000000005E46-0000000000005E46 instret=00000000000059D0-00000000000059D0 post_instret=0000000000005B34 BUG_REPRODUCED`；本次快速复跑：`mcycle=0000000000005F5F-0000000000006036 minstret=00000000000059E7-0000000000005AF8 cycle=0000000000005F56-0000000000005F56 instret=00000000000059E6-00000000000059E6 post_instret=0000000000005B50`。
- 周期/指令边界：`-C=200000`，历史运行 `instrCnt=26,162`、`cycleCnt=38,077`、耗时 `485.853 s`；本次快速复跑 `instrCnt=26,189`、`cycleCnt=38,604`。
- JTAG 驱动流程：连接 remote bitbang 端口，复位 TAP，等待 UART `BOOT`，写 `dmcontrol.dmactive=1` 与 `PROGBUF0..4` 跳转指令，等待 `READY`，写 `haltreq=1` 并确认 hart halted，写 abstract command `postexec` 执行 `0x80002000` 的 `debug_routine`，等待 UART `D`，清除 `haltreq` 并写 `resumereq=1`，等待 EMU 终止标记后关闭 JTAG。
- 快速复跑命令不生成完整波形；完整波形历史记录（约 8.4 GB，仅保存在 workplace）与清理元数据见下文“波形分析”章节。
- 重建程序：`case/programs/src/build.sh /tmp/issue6419-build`（需要 `riscv64-unknown-elf-gcc`/`objcopy`/`objdump` 在 `PATH` 中，或通过 `RISCV64_UNKNOWN_ELF_TOOLCHAIN` 指定 toolchain bin 目录；BIN 已核对逐字节一致，ELF 指令/数据与 disasm 指令文本一致；ELF `.symtab` 的 GCC 临时对象名和 disasm 首行输出路径会使 ELF/disasm 文件哈希随构建变化）。

## 证据与判定

- 结构化结果：`run/result.json`、`run/version.json`
- 复现报告：`report/run_report.md`
- 运行日志：`run/runs/dcsr_stopcount.bin-selfcheck/emu.log`（`program=dcsr_stopcount.bin`，`model=selfcheck`，`outcome=bad_trap`）
- 程序与重建：`case/programs/programs.json`、`case/programs/src/dcsr_stopcount.s`、`case/programs/src/link.ld`、`case/programs/src/build.sh`、`case/programs/src/jtag_driver.py`、`case/programs/disasm/dcsr_stopcount.disasm`
- EMU 证据：`artifacts/emulator/build.log`（`--config DefaultConfig`、`--num-cores 1`、`rc=0`）与日志内嵌 marker `Core  0's Commit SHA is: e12436c7cb, dirty: 0`
- 判定依据：`run/result.json` 的 `verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`deterministic_evidence=selfcheck_bad_trap`，以及 `report/run_report.md` 的 AI 语义复核与 RTL 分析。

## RISC-V 规范分析

已进行规范分析，结论为 `violation`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。依据 RISC-V Debug Specification 1.0 `dcsr.stopcount`（bit 10），`stopcount=1` 时 Debug Mode 下不得递增任何 hart-local 计数器，包括 `instret`；单 hart 场景下 `cycle` 也应停止。依据 RISC-V Privileged Architecture v20260120 §3.1.10（手册第 46 页 / PDF 第 53 页）和 §3.1.11（手册第 47 页 / PDF 第 54 页），`mcycle`/`minstret` 是机器计数器本体，`cycle`/`instret` 是它们的只读影子。RTL 只冻结影子读值而让计数器本体继续增长，违反上述要求。

## 波形分析

完整波形保留在 workplace 的 `run/wave_full/dcsr_stopcount.bin-selfcheck.vcd`（`8,411,685,551 bytes`，SHA256 `0b6713df9f41819ca759855c24436f569f961392f74417868178e999a5ad741f`），不随交付包发布。

交付关键窗口见 `run/wave/dcsr_stopcount_window.vcd`（cycles `23900..27250`，`440,129 bytes`，SHA256 `6600d1c13301cc923146ed1f0e57e8d72feed3dfed39689d170c21432ce8132e`），事件文本摘录见 `run/wave/text/dcsr_stopcount_events.txt`，波形清单见 `run/wave/wave_manifest.json`，分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`。

波形一致性判定：`consistent`（置信度 `high`）；wavekit 0.8.3 在 `dcsr.stopcount=1` 期间确认 `mcycle`/`minstret` 增长而 `cycle`/`instret` 冻结，并在 `dret` 后观察到 `cycle`/`instret` 跳转到已推进的计数器；波形 UART 输出与日志 `RESULT:` 行一致。C5（trap `mepc` 与目标 PC 对应）因当前窗口未读取 trap CSR 更新而保持 `unknown`，不影响计数器信号直接证据。

## 已知限制与未验证项

- 独立环境复现：`validation/reproduce.json` 状态为 `not_run`，尚未执行独立环境验收。
- issue 输入目录只有描述、metadata、ChiselTest zip 与源码片段，没有预编译 `.bin`/`.elf`；`case/programs/` 中的程序为依据 issue 触发条件与 RTL 构造的最小自检程序，已记录构造来源及 BIN/指令内容的重建一致性。
- 本次未使用 Spike/NEMU 参考模型：采用 `--no-diff` 程序内自检与 bad trap 终止信号判定。
- 完整波形约 8.4 GB，只保留在 `workplace/issue-6419/run/wave_full/`；交付包仅包含派生关键窗口，不包含完整波形。
- 波形自动分析只读取有限的 PC/CSR/UART 信号，未对完整流水线内部每一级信号逐拍追踪；C5 trap 对应关系保持 `unknown`。
- 仅验证 `DefaultConfig`/1-core；未覆盖多 hart 共享 `mcycle`、`mcountinhibit` 预置位或其他 Debug Mode 进入/退出路径。
- `metadata.json` 标明 `has_comments=false`；issue 输入目录没有评论文件，未抓取 GitHub 评论。

## 文件来源

- 原始材料：`case/issue.json`（来自 issue-6419 输入 `description.md`、`metadata.json`、`DebugSpecStopcountTest.scala.zip` 与源码片段）。
- 构造程序与源码：`case/programs/src/dcsr_stopcount.s`、`case/programs/src/link.ld`、`case/programs/src/build.sh`、`case/programs/src/jtag_driver.py`；生成的 `bin/`、`elf/`、`disasm/` 与重建结果一致；详见 `case/programs/programs.json`。
- RTL 证据：XiangShan `e12436c7cba86b195deec24981976d78bc263661` 的 `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:290-294`、`Unprivileged.scala:132-142,170-180`、`MachineLevel.scala:342-361`、`DebugLevel.scala:319`、`wrapper/CSR.scala:161-162`。
- EMU 与运行产物：包内 `artifacts/emulator/emu-e12436c7cba86b195deec24981976d78bc263661`、`artifacts/emulator/build.log`、`run/runs/dcsr_stopcount.bin-selfcheck/` 来自本次 xs-repro 运行记录；`run/wave/` 由 `wave_analyze.py` 从完整波形派生。
- RISC-V 规范：RISC-V Privileged Architecture v20260120（§1.3、§3.1.10、§3.1.11、§12.1.4）与 RISC-V Debug Specification 1.0 `dcsr.stopcount`，详见 `report/spec_analysis_report.md`。
- `manifest.json`、`SHA256SUMS`、`environment/` 与 `validation/` 由 `xs-repro/scripts/build_delivery_package.py` 生成。
