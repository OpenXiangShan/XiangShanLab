# #6502 NMIE=0 时 delegated S-mode 异常触发 critical error — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`2acbf327cf7fb514593acc00d4c41117ec499e08`；CONFIG：`DefaultConfig`；NUM_CORES：`1`（issue 未显式指定核数，按 verified EMU 索引、`build.log --num-cores 1` 与单 Core 0 日志推断）
- 参考模型：`selfcheck`（`--no-diff`）；EMU：`artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08`（SHA256 `646257d6364c4ea9ddc7386f4a2e69bb7087eb3d6af1d0df62bc78f47c5ba6fb`）
- 结论摘要：在匹配 RTL `2acbf327cf` 的 DefaultConfig 1-core EMU 上，phase1（`NMIE=1`）的 delegated S-mode `ecall` 正常进入 `stvec` 并输出 `P1:OK`；清除 `mnstatus.NMIE` 后，phase2 在 PC `0x800000e4` 执行同一 delegated `ecall`，RTL 错误地锁存 `criticalErrorState` 并冻结 ROB 提交，运行以 12,000 周期上限结束（`instrCnt=220`），未输出 `RESULT: OK`。根因是 `NewCSR` 使用全局 `NMIE` 门控 `trapEntryHSEvent`，且 `csr_dbltrp_inMN` 未按异常来源特权级限定。

## 目录结构
- `case/`：原始 issue 元数据/描述/附件、原始日志 `original_logs/nmie0-deleg-poc_nodiff.log`、构造型最小程序 `nmie0_deleg_minimal.bin/.elf`、反汇编与可回编译源码（`src/nmie0_deleg_minimal.s`、`link.ld`、`build.sh`）
- `artifacts/emulator/`：包内 RTL EMU 与构建证据 `build.log`（`--config DefaultConfig`、`--num-cores 1`、`rc=0`）
- `run/`：`version.json`、`result.json`、逐次运行记录 `run/runs/nmie0_deleg_minimal.bin-selfcheck/`、派生关键窗口 `run/wave/`（完整波形仅保留在 workplace 的 `run/wave_full/`）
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
# nmie0_deleg_minimal.bin (selfcheck, outcome=limit)
artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08 \
  -i case/programs/bin/nmie0_deleg_minimal.bin \
  --no-diff \
  -I 100000 \
  -C 12000
```

- 历史运行结果：`outcome=limit`（exit code 0，`instrCnt=220`，`cycleCnt=12000`，耗时 181.693s）；日志输出 `P1:OK`、`P2:NMIE=0`，未输出 `RESULT: OK`。
- 快速复跑命令不生成完整波形；完整波形历史记录与清理元数据见下文“波形分析”章节。
- 复跑时需保持 `case/programs/bin/nmie0_deleg_minimal.bin` 与 `artifacts/emulator/emu-2acbf327cf...` 的相对位置。

## 证据与判定
- 结构化结果：`run/result.json`（`verdict=reproduced`、`reproduced=true`、`program_reproduced=true`、`is_rtl_bug=true`、`deliver=true`）与 `run/version.json`
- 复现报告：`report/run_report.md`（含 AI 语义复核、RTL 分析、原始日志对照）
- 本次运行日志：`run/runs/nmie0_deleg_minimal.bin-selfcheck/emu.log`（`outcome=limit`；L5 SHA marker，L8 `P1:OK`，L9 `P2:NMIE=0`，L29831-L29832 cycle limit）
- 原始日志：`case/original_logs/nmie0-deleg-poc_nodiff.log`（原始 300,000 周期 PoC 同样停在 delegated S-mode ecall 后，不再输出）
- 原始证据：`case/attachments/issue-6502/description.md`、`case/attachments/issue-6502/metadata.json`、`case/issue.json`
- EMU 证据：`artifacts/emulator/build.log` 记录 `--config DefaultConfig`、`--num-cores 1`、`rc=0`；运行时 marker 为 `Core  0's Commit SHA is: 2acbf327cf, dirty: 0`
- RTL 根因证据：`src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:802-805,1519-1522`、`src/main/scala/xiangshan/backend/fu/NewCSR/TrapHandleModule.scala:70,86-90`、`src/main/scala/xiangshan/backend/rob/Rob.scala:769-770`、`src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:429-433,605-606` @ `2acbf327cf`
- 判定依据：精确 RTL/配置/核数匹配、最小程序在 RTL EMU 上执行触发同类冻结、规范与波形证据一致、波形一致性检查为 `consistent`。

## RISC-V 规范分析
- 规范判定：`violation`（置信度 `high`）；详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- Volume II §3.1.6.2（手册第 33 页 / PDF 第 40 页）：`However, a trap that occurs when executing in M-mode with mnstatus.NMIE set to 0 is an unexpected trap.`
- Volume II §3.1.8（手册第 42 页 / PDF 第 49 页）：`medeleg` 位将 S/U-mode trap 委托给 S-mode handler，并写 `scause`/`sepc`。
- Volume II §8.3（手册第 92 页 / PDF 第 99 页）：`When NMIE=0, all interrupts are disabled.`
- Volume II §8.5（手册第 93 页 / PDF 第 100 页）：NMIE=0 的异常特殊处理限定于 executing in M-mode。
- 结论：S-mode delegated `ecall` 既不在 M-mode 触发，也不进入 M-mode，NMIE=0 不应触发 critical error。

## 波形分析
使用 wavekit 0.8.3 对完整波形执行分析，生成 `run/wave/nmie0_deleg_minimal_window.vcd`（cycles `10238..10717`，time `20476..21434`）、`run/wave/text/nmie0_deleg_minimal_events.txt`、`run/wave/wave_manifest.json`、`report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

- 波形一致性判定：`consistent`（置信度 `high`）。C1-C7 均为 `pass`，无矛盾项。
- 人工复核：phase1 cycle `8478`（NMIE=1）正常产生 `trapEntryHSEvent`（`valid=1`、`cause=0x9`、`trapPc=0x80000058`）；phase2 cycle `10419`（NMIE=0）`trapToHS=1`、`handleTrapUnderHS=1`、`in_causeNO_ExceptionCode=0x9`、`in_trapPc=0x800000e4`，但 `trapEntryHSEvent.valid=0`；cycle `10420` `criticalErrorState=1`、`rob.io_csr_criticalErrorState=1`、`rob.blockCommit=1`，cycles `10420..12000` 的 `rob.io_commits_isCommit` 与 `rob.io_commits_commitValid_0` 恒为 0；完整 UART 仅输出 `P1:OK\nP2:NMIE=0\n`，无 `RESULT: OK`。
- 完整波形 `run/wave_full/nmie0_deleg_minimal.bin-selfcheck.vcd`（2,399,491,842 bytes，SHA256 `ba4e7a246971d9268029f60e43c57e32f214dc6782f54ff71a5c73ad8d770e94`）仅保留在 workplace，不随交付包发布；交付包包含派生关键窗口 `run/wave/`、事件摘录与 `run/wave/wave_manifest.json`。关键窗口为所选信号派生窗口，不声称通过二进制截断工具从完整 VCD 直接裁剪。

## 已知限制与未验证项
- 独立环境复现：`validation/reproduce.json` 初始状态为 `not_run`，尚未执行脱离原仓库的独立环境验收。
- issue 未显式指定 NUM_CORES；本次按 verified DefaultConfig/1-core EMU 索引、`build.log --num-cores 1` 与单 Core 0 运行日志采用 1 core。
- 原始附件 `nmie0-deleg-poc` 使用 300,000 周期上限，完整波形体积超出本地磁盘容量；本次保留原始附件与日志，并运行等效的最小自检程序 `nmie0_deleg_minimal`（12,000 周期上限）。
- 未在 Spike 上重跑本最小程序；Spike 参考来自 issue 描述，规范结论直接依据本地 v20260120 手册原文。
- 未覆盖 M-mode 中 NMIE=0 触发 critical error 的预期路径、非委托 S/U→M 异常、U-mode 与 VS-mode 路径。
- 完整波形约 2.40 GB，只保留在 workplace 的 `run/wave_full/`；交付包仅包含派生关键窗口与文本摘录。
- `metadata.json` 标明 `has_comments=false`；未抓取 GitHub 评论。

## 文件来源
- 原始材料：`case/issue.json`、`case/attachments/issue-6502/`、`case/original_logs/nmie0-deleg-poc_nodiff.log`。
- 程序与源码：详见 `case/programs/programs.json`；`case/programs/bin/nmie0_deleg_minimal.bin`、`case/programs/elf/nmie0_deleg_minimal.elf`、`case/programs/disasm/nmie0_deleg_minimal.disasm` 与 `case/programs/src/` 由本次构造并经回编译逐字节校验。
- 运行产物、EMU 与日志来自本次 xs-repro 运行记录；`run/wave/` 与 `report/wave_analysis*` 由 `wave_analyze.py` 从完整波形派生并补充人工复核。
- RTL 证据：XiangShan `2acbf327cf7fb514593acc00d4c41117ec499e08` 的 `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala`、`TrapHandleModule.scala`、`MachineLevel.scala` 与 `src/main/scala/xiangshan/backend/rob/Rob.scala`。
- 规范依据：RISC-V Privileged Architecture v20260120；`report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- `manifest.json`、`SHA256SUMS`、`environment/` 与 `validation/` 由 `xs-repro/scripts/build_delivery_package.py` 生成。
