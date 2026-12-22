# #6500 WFI 唤醒后后继 load/store/CSR/fence 抢先执行且 mepc != wfi+4 — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`2e148b41d52307bb90d0e7812462dacd90bc8b33`；CONFIG：`DefaultConfig`；NUM_CORES：`1`
- 参考模型：`selfcheck`（`--no-diff` 自检）；EMU：`artifacts/emulator/emu-2e148b41d52307bb90d0e7812462dacd90bc8b33`（SHA256 `a3b90572eae792981dbf62a65cd1ef21bffbec8d641002e868af75d17e8baed2`）
- 结论摘要：在匹配 RTL/Config/核数的 trace-enabled EMU 上运行构造的最小自检程序 `wfi-ld-min.bin`，复现了 `wfi` 被 enabled MTI 唤醒后后继 2 字节 `c.ld` 在 trap 前提交、`mepc=0x80000052`（`wfi+6`，规范要求 `wfi+4=0x80000050`）且 `ld_flag=0` 的运行时 RTL 缺陷。
- 波形一致性：`bug_consistency.verdict = consistent`（置信度 `high`），满足自动交付门禁。

## 目录结构
- `case/`：原始 issue 元数据与附件、原始日志、保留程序与可回编译源码
- `artifacts/emulator/`：精确匹配的 EMU 二进制与 `build.log` 构建证据
- `run/`：`version.json`、`result.json`、逐次运行记录 `run/runs/`、派生关键窗口 `run/wave/`（含 `wave_manifest.json`）与 workplace-only 完整波形 `run/wave_full/`
- `report/`：`run_report.md`、`spec_analysis_report.md`/`spec_analysis.json`、`wave_analysis_report.md`/`wave_analysis.json`
- `environment/`：记录运行与当前主机版本、依赖及外部路径
- `validation/`：完整性、可移植性与独立复跑记录（`reproduce.json` 当前为 `not_run`）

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
artifacts/emulator/emu-2e148b41d52307bb90d0e7812462dacd90bc8b33 \
  -i case/programs/bin/wfi-ld-min.bin --no-diff --ram-size=8386560MB \
  -I 5000 -C 20000
```

- 期望结果行：`RESULT: mcause=0x8000000000000007 mepc_wfi=6 ld_flag=0 BUG_REPRODUCED`
- 期望终止事件：`HIT BAD TRAP at pc = 0x8000011c`（退出码 1）；本次运行 `instrCnt=800`、`cycleCnt=12079`，耗时 219.328 秒。
- 边界说明：`-I 5000 -C 20000` 为指令/周期上限，本次在到达上限前因故意 bad trap 正常终止。快速复跑命令不生成完整波形；完整波形历史记录与清理元数据见下文“波形分析”章节。

## 证据与判定
- 结构化结果：`run/result.json`（`verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`）；版本/EMU 匹配：`run/version.json`。
- 复现报告：`report/run_report.md`。
- 运行日志：`run/runs/wfi-ld-min-selfcheck/emu.log`（L5 `Core  0's Commit SHA is: 2e148b41d5, dirty: 0`；L8 `RESULT: mcause=0x8000000000000007 mepc_wfi=6 ld_flag=0 BUG_REPRODUCED`；L29830 `HIT BAD TRAP at pc = 0x8000011c`；L29831 `instrCnt=800, cycleCnt=12079`）。
- EMU 证据：`artifacts/emulator/emu-2e148b41d52307bb90d0e7812462dacd90bc8b33` 与 `artifacts/emulator/build.log`（`DefaultConfig`、`--num-cores 1`、`trace=1`；`CommitIDModule` SHA `2e148b41d5`、`dirty=0`；构建完成记录）。
- 判定依据：issue 期望 `mepc=wfi+4=0x80000050` 且 load 在 handler 置 `flag=1` 后读到 `ld_flag=1`；实测 `mepc=0x80000052`（`wfi+6`）且 `ld_flag=0`，与 issue 及原始附件日志（`case/original_logs/emu_nodiff_trimmed.log` L27、L47、L52）一致；RTL 根因见 `report/run_report.md` 的 `RTL 分析与最小复现`。

## RISC-V 规范分析
- 规范判定：`violation`（置信度 `high`；手册版本 RISC-V Privileged Architecture v20260120 Official Release）。
- §3.3.3 Wait for Interrupt（手册第 62 页 / PDF 第 69 页）要求：hart 因 WFI 停顿并被 enabled interrupt 唤醒时，trap 在下一条指令接收且 `mepc = pc + 4`。本运行 `mcause=0x8000000000000007` 证实唤醒源为已使能的 Machine timer interrupt，故该强制要求适用。
- 详细映射与原文引用见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析
- 使用 wavekit 0.8.3 解析完整波形 `run/wave_full/wfi-ld-min-selfcheck.vcd`（2,403,902,046 bytes，SHA256 `5a06ebb3d0b98f4697e462038056584dff3ee16137942dd5ff822cb3a50870d1`）；完整波形只保留在 workplace，不进入交付包。
- 交付包内的派生关键窗口为 `run/wave/wfi-ld-min_window.vcd`（cycles `8612..9214`，40 个选定信号，SHA256 `4408ab7201acda167fd67fe7d0048c23d6af23ebd2fe26cf475025cc605a5663`），事件文本为 `run/wave/text/wfi-ld-min_events.txt`，来源记录为 `run/wave/wave_manifest.json`。
- 一致性结论：`bug_consistency.verdict = consistent`（置信度 `high`）；C4 在 37 个 `rob_commit` 事件中观察到 `0x80000052`，C5/C6 在 cycle 8773 观察到 `mcause=0x8000000000000007`、`mepc=0x80000052`，C7 的 UART 输出与 `RESULT` 行一致。`0x80000052` 是实际 trap `mepc`（`nop`），架构期望 trap PC 为 `0x80000050`（`c.ld`），两者 2 字节差值即本 bug。
- 详见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

## 已知限制与未验证项
- 独立环境复验：`validation/reproduce.json` 状态为 `not_run`，尚未执行脱离原仓库/环境的独立复跑验收。
- 原始附件日志 `case/original_logs/emu_nodiff_trimmed.log` 的 L4 Commit SHA marker 为 `2acbf327cf`，与 issue Environment 声明的 `2e148b4` 不同；本次复现使用经 `build.log` 与运行时 marker 验证的 `2e148b41d5` EMU，未将原始日志当作 `2e148b4` 的直接运行日志。
- issue 未显式给出 NUM_CORES；按 verified DefaultConfig/1-core EMU index 行、`build.log` 的 `--num-cores 1`、运行时单 Core 0 与 XiangShan 默认 `NUM_CORES=1` 采用 1 core（记录在 `run/version.json`）。
- 原始附件程序 `csr-misc-poc-riscv64-xs.bin` 完整保留，但本次未重跑其 182,769 instr / 531,111 cycles 全量测试；实际执行的是按 issue 最小触发条件构造的自检程序 `wfi-ld-min.bin`（800 instr / 12,079 cycles），覆盖 `wfi ; c.ld ; nop` 核心场景，未逐一覆盖原始附件的 `sd`/`csrr`/`fence`/`ld x3`、delay sweep 与 `vset`/`AMO` 路径。
- 采用 `--no-diff` 自检，未使用 NEMU/Spike 参考库；difftest 本身不比较中断 take-point；未运行 RISC-V 架构合规套件。
- 原始附件无 ELF：`case/programs/elf/csr-misc-poc-riscv64-xs.elf` 由重建 `.s` 经 `rebuild-original.sh` 确定性生成（SHA256 `7c12c7fd44706e2e92e779e3375a7513d3d8682f36260c59db9061d12dca00b9`），不声称与原缺失 ELF 一致；`wfi-ld-min.elf` 为构造程序 `wfi-ld-min.s` 的确定性构建产物。早期临时构建 `wfi-ld-min.elf` 曾因 GCC 随机临时 `.o` 名相差 6 字节，现已通过固定对象名消除并验证 `cmp -s`，BIN 未变化，未重跑 EMU。
- issue metadata 标明 `has_comments=false`；未抓取或伪造 GitHub 评论。

## 文件来源
- 原始 issue 材料：`case/issue.json`、`case/attachments/issue-6500/`（`description.md`、`metadata.json`、`source/` 下的源码与附件 zip）、`case/original_logs/ISSUE.md` 与 `case/original_logs/emu_nodiff_trimmed.log`。
- 程序与源码：`case/programs/programs.json` 索引全部保留程序；`case/programs/bin/` 含原始附件 BIN `csr-misc-poc-riscv64-xs.bin` 与构造的最小复现 BIN `wfi-ld-min.bin`；`case/programs/src/` 含原始 C 源码与 Makefile、由附件反汇编恢复的可回编译 `.s`、最小程序 `.s`/`link.ld`/`build.sh`/`rebuild-original.sh`。
- EMU 与构建证据：`artifacts/emulator/emu-2e148b41d52307bb90d0e7812462dacd90bc8b33` 与 `artifacts/emulator/build.log`。
- 运行记录与波形：`run/` 下由本次实际运行和 wavekit 分析生成；完整波形 `run/wave_full/wfi-ld-min-selfcheck.vcd` 仅保存在 workplace。
- 元数据：`manifest.json`、`SHA256SUMS`、`environment/` 与 `validation/` 由 `xs-repro/scripts/build_delivery_package.py` 生成。
