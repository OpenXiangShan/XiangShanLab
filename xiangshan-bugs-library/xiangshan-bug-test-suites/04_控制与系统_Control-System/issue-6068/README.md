# #6068 WFI does not resume execution when some interrupts become pending — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`ad21e8099ed6a16daa4858c29e300435abd56606`；CONFIG：`KunminghuV2Config`；NUM_CORES：`1`
- 参考模型：`selfcheck`；EMU：`artifacts/emulator/emu-ad21e8099ed6a16daa4858c29e300435abd56606-KunminghuV2Config`（SHA256 `a85ec9ecd73cd9c0dcef4874c75827fb71632d63a328b3cfbe31e8c0d43d35d3`）
- 结论摘要：在精确匹配提交 `ad21e8099e` 的 KunminghuV2Config（1 core）EMU 上实际执行 PoC，Case A（mip/mie 路径）20 cycles 唤醒；Case B 通过 `hvictl.VTI=1, IID=16` 注入后 `vstopi=0x00100002` 非零，但 WFI 仍停顿 1,048,591 cycles 直到 2^20 硬件超时。基线 `NewCSR.scala:1144` 的 `wfiEvent` 未检查 `vstopi`，PR #6067 修复补上 `vstopi.IID != 0`，属于真实运行时 RTL bug。

## 目录结构
- `case/`：原始 issue、评论、程序、可回编译源码与独立 Spike 对照摘要
- `artifacts/emulator/`：包内 RTL EMU 与构建证据
- `run/`：`result.json`、`version.json`、逐次运行记录 `run/runs/`、关键窗口波形 `run/wave/` 与 `run/wave/wave_manifest.json`
- `report/`：`run_report.md`、`spec_analysis_report.md`、`spec_analysis.json`、`wave_analysis_report.md`、`wave_analysis.json`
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
# aia-wfi-vstopi-poc.bin (selfcheck, outcome=good_trap; evidence=selfcheck_mismatch)
artifacts/emulator/emu-ad21e8099ed6a16daa4858c29e300435abd56606-KunminghuV2Config \
  -i case/programs/bin/aia-wfi-vstopi-poc.bin \
  --no-diff -I 200000 -C 2000000
```

期望输出：`[A] mip path: WFI resumed in 20 cycles`、`[B] hvictl.VTI path: WFI resumed in 1048591 cycles (vstopi=0x00100002)`、`BUG: vstopi pending but WFI stalled 1048591 cycles to hardware timeout`，随后 `HIT GOOD TRAP at pc = 0x800002b4`（`instrCnt=5434, cycleCnt=1077678`）。逐次运行记录 `outcome=good_trap`（退出码 0）；顶层 `run/result.json` 的复现证据为 `selfcheck_mismatch`。周期/指令边界：`-I=200000`、`-C=2000000`。

## 证据与判定
- 运行日志：`run/runs/aia-wfi-vstopi-poc-selfcheck/emu.log`（L5 commit marker、L8 Case A、L9 Case B、L10 BUG、L27658 HIT GOOD TRAP、L27659 counters）
- 结构化结果：`run/result.json`、`run/version.json`
- 复现报告：`report/run_report.md`
- EMU 证据：`artifacts/emulator/build.log`、`artifacts/emulator/difftest_profile.json`
- 判定依据：`run/result.json`、RISC-V 规范分析、波形一致性判定及维护者评论/修复提交；`is_rtl_bug=true`，`deliver=true`。

## RISC-V 规范分析
- 规范判定：`violation`（置信度 `high`）；详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- AIA §5.5（手册第 66 页 / PDF 第 67 页）要求：任意特权级存在 pending interrupt 时，WFI 必须恢复；H 扩展下 `vstopi != 0` 即表示 VS 级 pending。§6.3.2/§6.3.4（第 72-74 页）说明 `hvictl` 只影响 `vstopi`，不改变 `mip/mie`，且 `vstopi` 非零等价于 VS 级 interrupt pending。

## 波形分析
- 分析工具：wavekit 0.8.3；正常完整波形在 `run/wave_full/` 生成并用于分析，报告完成后已清理，保留 181,353,190,707 bytes、SHA256 `ddbecbfe87d21ba42fa69842a80b7191aef0fdc1af77df032e345fc5ce627673`、`complete=true` 与清理墓碑元数据，完整波形不进入交付。
- 关键窗口：`run/wave/aia-wfi-vstopi-poc-selfcheck_window.vcd`、`run/wave/wave_manifest.json`。
- 分析报告：`report/wave_analysis_report.md`、`report/wave_analysis.json`。
- 一致性判定：`consistent`（`high`）。诊断完整波形显示 cycle 10243 ROB commit lane 0 提交 WFI PC `0x80000254`；`hvictl.VTI=1, IID=0x10` 产生 `vstopi.IID=0x10/IPRIO=0x2`；WFI 期间 `hasWFI=1`、`wfiEvent=0`、`mip/mie=0`、`wfi_cycles` 增至 19757，与日志 1,048,591 cycles 超时一致。

## 已知限制与未验证项
- 独立环境复现：`validation/reproduce.json` 由 `finalize_repro.py` 执行隔离复跑并刷新。
- 原始附件只含源码和日志，无预编译 `.bin/.elf`；本工作区使用隔离 nexus-am 与 riscv64 工具链重建，BIN 重建逐字节一致。
- 本机工具链生成的辅助布局与 issue 日志相差 8 字节，导致 `instrCnt/cycleCnt` 为 `5434/1077678`（issue 为 `6132/1078022`）；关键触发指令序列与 Case A/B 周期签名完全一致。
- 共享 `artifacts/emu` 索引缺少精确 commit+config 的 verified EMU，故在隔离干净 worktree 中从 `ad21e8099e` 重建 `KunminghuV2Config`/1 core；固定 `build/` 与 `artifacts/emu/` 未被修改。
- issue 原始日志 marker 为 `dirty: 1`，隔离干净构建为 `dirty: 0`；二者均对应提交 `ad21e8099e`，且缺陷签名完全复现。
- 深层 WFI/vstopi 因果链来自运行期间不随包交付的 30,000-cycle 诊断完整波形；正常完整波形已按策略清理并保留墓碑元数据。

## 文件来源
- 原始材料：`case/issue.json`、`case/comments.json`、`case/comments.md`、`case/logs/`、`case/programs/`（来自 `source/wfi.gz.tar.gz`）。
- 程序与源码：详见 `case/programs/programs.json`；`case/programs/src/` 保留可回编译源码、链接脚本与构建脚本。
- `run/`、`report/`、`environment/`、`manifest.json`、`SHA256SUMS` 与 `validation/` 为本次 xs-repro 串行重跑和分析产物。
