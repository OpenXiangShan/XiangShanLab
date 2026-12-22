# #7186 TrapTvalMod 同槽位 flushItself 泄漏推测目标 — 交付说明

## 结论

- 判定：`reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`3c75c53c90d86bcff671db46bfe981d3d2845c6f`；CONFIG：`DefaultConfig`；NUM_CORES：`1`
- 参考模型：`selfcheck`（UART `RESULT` 自检；原始 Spike 参考日志保存在 `case/attachments/issue-7186/source/xstop_vs_spike.log`）
- EMU：`artifacts/emulator/emu-3c75c53c90d86bcff671db46bfe981d3d2845c6f`（SHA256 `75c521c49743062774a365ab32824b3586175a5095c7442c0fd6a8ba60150029`，`status=matched`，`config_match=true`，`commit_verified=true`）
- 主要签名：`run/runs/repro_traptval.bin-selfcheck/emu.log:3` 输出 `c1/c2` 均为 `0xCAFEBABE00002000`，`c3` 为 `0xDEADBEEF00001000`，`irq_sepc=0x800001b4`，`fail=3 BUG_REPRODUCED`
- 根因：`TrapTvalMod.scala:39` 的 `clearFromFlush` 仅检查严格 `robIdx.isBeforeSlot(robIdx)` 或 `io.clear`，遗漏同槽位 `flushItself`；随后 stale 推测目标经 `fetchMalTval` 写入架构 `sepc/stval`
- 维护者反馈：issue 评论引用修复 PR #7193；交付包状态由 `finalize_repro.py` 严格校验与 `/dev/shm` 隔离复跑门禁确认

## 目录结构

- `case/`：原始 issue 元数据、评论、附件与适配后的可回编译程序；四件套位于 `case/programs/{bin,elf,disasm,src}/`
- `artifacts/`：精确匹配的 trace-enabled EMU 二进制与 `build.log` / `local_index.json`
- `run/`：运行记录 `run/runs/`、派生波形窗口 `run/wave/` 与波形清单 `run/wave/wave_manifest.json`；完整波形 `run/wave_full/` 仅用于分析，完成后清理并保留元数据
- `report/`：`report/run_report.md`、`report/spec_analysis_report.md` / `.json`、`report/wave_analysis_report.md` / `.json` 与 `report/repro_lesson.md`
- `environment/`：记录运行环境、当前主机与依赖信息
- `validation/`：完整性、可移植性与隔离复跑记录

## 快速校验

在包根目录执行：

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

期望结果：`SHA256SUMS` 全部 `OK`，`build_delivery_package.py --check .` 输出 `errors: 0` 且 `result: PASS`。

## 快速复跑

在包根目录执行（运行约 158 秒）：

```bash
artifacts/emulator/emu-3c75c53c90d86bcff671db46bfe981d3d2845c6f \
  -i case/programs/bin/repro_traptval.bin \
  --no-diff \
  -C 30000
```

期望输出签名（UART，`emu.log` 前几行）：

```text
RESULT:  c1=000000000000000C,CAFEBABE00002000,CAFEBABE00002000 c2=000000000000000C,CAFEBABE00002000,CAFEBABE00002000 c3=000000000000000C,DEADBEEF00001000,DEADBEEF00001000 irq_sepc=00000000800001B4 fail=3 BUG_REPRODUCED
```

终态应为 `HIT GOOD TRAP at pc = 0x800003dc`、退出码 `0`、`instrCnt=2920`、`cycleCnt=25178`、`IPC=0.115974`。注意：打包 EMU 的 AM trap 退出路径在 `a0=3` 时仍会打印 `HIT GOOD TRAP`，因此判定必须以 UART `RESULT` 行为主，不能以 `HIT BAD TRAP` 判断。超时上限为 `1800s`，周期上限参数为 `-C 30000`。

快速复跑命令不生成完整波形；完整波形历史记录（约 3.7 GB）与清理元数据见下文“波形分析”章节。

## 证据与判定

- 运行：`run/runs/repro_traptval.bin-selfcheck/emu.log`（L3 为 UART `RESULT`；L35334 为 commit marker `3c75c53c90, dirty: 0`；L35337-35338 为终态与计数器）
- 运行记录：`run/runs/repro_traptval.bin-selfcheck/result.json`（`outcome=good_trap`、`exit_code=0`、`timed_out=false`、`matches_expected=true`）
- 配置证据：`artifacts/emulator/build.log` 记录 `--config DefaultConfig`、`--num-cores 1`、`SHA=3c75c53c90`、`dirty=0`、`make complete`、`unshare/make rc=0`
- 反汇编：`case/programs/disasm/repro_traptval.disasm`：`0x800001b4` 为 `jalr x0,0(x9)`（推测目标 `0xDEADBEEF00001000`）；`0x800001b8` 是 `case3_arch_jalr` 标签（`auipc`/`addi`），实际架构 `jalr x0,0(x18)` 位于 `0x800001c0`（目标 `0xCAFEBABE00002000`）
- 判定：Case 1/2 对照正确，Case 3 在 STIP `flushItself` 后把 stale 推测目标写入 `sepc/stval`，与 `TrapTvalMod.scala:39` 及 `case/attachments/issue-7186/source/fix.diff` 一致；详见 `report/run_report.md`

## RISC-V 规范分析

- 规范判定：`violation`（置信度 `medium`）；详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`
- 已按 `$riscv-manual` 核验官方 `v20260120` 最新正式版（2026-12-20）：Volume II §12.4.1（Sv39 非规范地址页错误）、§12.1.8（code 12 = Instruction page fault）、§3.1.8（S-mode 委托 trap 的 `sepc/stval`）、§12.1.7/§12.1.9（`sepc/stval` 与 WARL 非法地址转换限制）、§2.3.3（WARL 确定性）；Volume I §1.7（EEI trap 精确性）
- 要点：`scause=12` 正确；但 Case 3 的 `sepc/stval=0xDEADBEEF00001000` 来自被同槽位 `flushItself` 冲刷的推测 `jalr`，不是架构取指失败目标 `0xCAFEBABE00002000`。由于两地址均为非规范地址，WARL 转换自由度使置信度为 `medium`，但写入未提交推测状态并非对架构 faulting address 的合法转换

## 波形分析

- 完整波形捕获：使用 trace-enabled EMU 在 `run/wave_full/repro_traptval.bin-selfcheck.vcd` 生成完整 VCD；分析期间大小为 `3,657,301,853` bytes，SHA256 `6f61892ec9a6d281d5e396d45a6ee7b08199eab9d4471a923a0e859129316193`，`complete=true`
- 分析与清理：使用 wavekit `0.8.3` 分析后，按策略清理 `run/wave_full/**`，仅在运行记录、`run/wave/wave_manifest.json` 和 `report/wave_analysis.json` 中保留路径、字节数、SHA256、`complete`、`purged`、`purged_at`、`purge_reason` 等元数据；完整波形不进入 `deliver/`、`manifest.json` 或 `SHA256SUMS`
- 交付窗口：`run/wave/repro_traptval.bin-selfcheck_window.vcd`（cycles `8673..10026`，选定信号的派生窗口，非二进制截断）与 `run/wave/text/repro_traptval.bin-selfcheck_events.txt`，清单 `run/wave/wave_manifest.json`
- 一致性判定：`bug_consistency.verdict=consistent`（置信度 `high`），C1–C7 全部通过；详见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`

## 已知限制与未验证项

- 独立环境复现：交付前由 `finalize_repro.py` 在 `/dev/shm` 复制包并校验 `SHA256SUMS` 后执行隔离复跑，结果记录于 `validation/reproduce.json`；不得用未执行复跑的记录替代
- 程序来源：原始附件仅提供 `repro_traptval.S` 与 `link.ld`；包内 BIN/ELF/disasm 由适配后的 `.s` 重建，ELF 标记 `elf_kind=reconstructed`，不是缺失的原始预编译 ELF；隔离重建与保留文件逐字节一致
- EMU 运行方式：使用 `--no-diff` 与 UART `RESULT` 自检，未在本次运行中调用 Spike/NEMU 共享库；原始 Spike 参考日志作为附件保留
- 打包 EMU 的 AM trap 退出码路径有已知缺陷（`a0=3` 仍输出 `HIT GOOD TRAP`），因此主证据为 UART `RESULT` 行
- 规范覆盖限制：复现使用非规范 Sv39 目标，`sepc/stval` 的 WARL 非法地址转换自由度存在；未运行“合法虚拟地址但取指页错误”对照变体，未在包内重建修复后 RTL EMU，未执行完整 ACT4 审计
- 完整波形：交付包不包含 `run/wave_full/**`；仅保留清理元数据与 `run/wave/` 派生窗口

## 文件来源

- 原始 issue 材料：`case/issue.json`、`case/comments.json`、`case/comments.md`、`case/attachments/issue-7186/`（含 `description.md`、`source/repro_traptval.S`、`source/link.ld`、`source/xstop_vs_spike.log`、`source/fix.diff` 等）
- 恢复/适配源码：`case/programs/src/repro_traptval.s`（由原始附件适配，保留关键地址与触发序列，增加 UART 自检与 AM trap 退出）、`case/programs/src/link.ld`、`case/programs/src/build.sh`
- 重建程序：`case/programs/bin/repro_traptval.bin`、`case/programs/elf/repro_traptval.elf`、`case/programs/disasm/repro_traptval.disasm`（均可由 `case/programs/src/` 重建，且 BIN/ELF/disasm 逐字节一致）
- 生成证据与元数据：`artifacts/emulator/`、`run/`、`report/`、`environment/`、`validation/`、`manifest.json`、`SHA256SUMS`
