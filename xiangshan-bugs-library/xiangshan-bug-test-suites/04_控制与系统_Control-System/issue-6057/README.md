# #6057 Illegal-instruction `mtval` uses a younger instruction encoding instead of the faulting instruction — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`b381818d9242cd587d9e9ebf8567ad62bfd1d15b`；CONFIG：`DefaultConfig`；NUM_CORES：`1`
- 参考模型：`spike`；EMU：`artifacts/emulator/emu-b381818d9242cd587d9e9ebf8567ad62bfd1d15b`（SHA256 `fd43ea69ea59746ec6466f92f089f84c7d9bfc1817565370d8be97a63e9f4cc8`）
- 结论摘要：在精确匹配的 RTL b381818d（DefaultConfig, 1 core）EMU 上运行 issue 原始镜像，于非法指令 PC=0x8000101c（0x002026f3）复现 `mtval` 被写成更年轻指令 0xc02cf5d3（PC+8）而非故障指令编码；与 issue 日志、波形及规范一致。维护者评论确认该 bug 并由 PR #6084 修复。

## 目录结构
- `case/`：原始 issue、评论、程序与可回编译源码
- `artifacts/emulator/`：包内 RTL EMU 与构建证据
- `artifacts/references/`：包内 `ready-spike.so` 与 host shim
- `run/`：`result.json`、`version.json`、运行记录 `run/runs/`、诊断记录 `run/diagnostics/`、关键窗口波形 `run/wave/` 与 `run/wave/wave_manifest.json`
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
# 有效复现（主机需静态 EMU 的 host EH TLS shim）
/usr/bin/env LD_LIBRARY_PATH=artifacts/references/host-shim artifacts/emulator/emu-b381818d9242cd587d9e9ebf8567ad62bfd1d15b -i case/programs/bin/mtval_wrong_instruction_repro.bin --diff artifacts/references/ready-spike.so -I 100000 -C 60000
```

期望输出：`mtval different at pc = 0x0080001014, right = 0x00000000002026f3, wrong = 0x00000000c02cf5d3`，随后 `ABORT at pc = 0x8000103a`（`instrCnt=33, cycleCnt=8532`）。超时/周期上限：`-I 100000`、`-C 60000`。不加载 host shim 的诊断运行在 guest 进入 Spike 异常路径时退出 139，记录保存在 `run/diagnostics/`。

## 证据与判定
- 运行日志：`run/runs/mtval_wrong_instruction_repro-spike/emu.log`（L55 异常点、L90 mtval mismatch、L91 ABORT、L92 counters）
- 诊断记录：`run/diagnostics/mtval_wrong_instruction_repro-spike-unmodified/emu.log`、`run/diagnostics/unmodified_spike_tls_crash.gdb.log`
- 波形：`run/wave/mtval_wrong_instruction_repro-spike_window.vcd`（cycle 8581：`mcause=0x2`、`mepc=0x8000101c`、`mtval=0xc02cf5d3`）
- 结构化结果：`run/result.json`、`run/version.json`
- 复现报告：`report/run_report.md`
- 判定依据：`run/result.json`、波形分析 C5/C6、RISC-V 规范分析与维护者评论/修复提交；`is_rtl_bug=true`，`deliver=true`。

## RISC-V 规范分析
- 规范判定：`violation`（置信度 `high`）；详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- Volume II §3.1.16（手册第 52-53 页 / PDF 第 59-60 页）：非法指令异常时 `mtval` 可以为 0；若非零，必须包含故障指令 `0x002026f3` 的编码位。本轮写入 `0xc02cf5d3`（PC+8 的年轻指令），违反规范。

## 波形分析
- 完整波形在分析期间生成于 `run/wave_full/`（1,673,326,164 bytes），报告完成后已清理并保留 SHA256/字节数/清理元数据，完整波形不进入交付。
- 关键窗口：`run/wave/mtval_wrong_instruction_repro-spike_window.vcd`、`run/wave/wave_manifest.json`。
- 分析报告：`report/wave_analysis_report.md`、`report/wave_analysis.json`。
- 一致性判定：`consistent`（`high`）；波形 cycle 8581 的 `mcause=0x2`、`mepc=0x8000101c`、`mtval=0xc02cf5d3` 与运行日志和 issue 描述一致。

## 已知限制与未验证项
- 独立环境复现：`validation/reproduce.json` 由 `finalize_repro.py` 执行隔离复跑并刷新。
- issue 报告的 Spike commit `40a76fd18e7bea5b8a29b4f12b195f14ec7c4958` 本地不可用；本次使用与 RTL `b381818d` 精确对应的 ready-to-run Spike `611a62b7cee89447ae722b1fb5e55bf9b9ff4297` 产物。
- 静态链接 EMU 直接加载 `ready-spike.so` 会因 host libstdc++ 异常 TLS 退出 139；`artifacts/references/host-shim/libstdc++.so.6` 仅修复 host EH globals，不改变 EMU、Spike 或 guest 语义。
- `metadata.json` 列出的 `xiangshan_difftest_mtval_mismatch.log` 未在本地 issue 输入中提供；issue 描述与保留附件包含关键日志片段，结论不依赖该文件。

## 文件来源
- 原始材料：`case/issue.json`、`case/comments.json`、`case/comments.md`、`case/programs/`（来自 `source/mtval_wrong_instruction_repro.zip`）。
- 程序与源码：详见 `case/programs/programs.json`；`case/programs/src/` 保留可回编译源码与链接脚本，重建 ELF/BIN 与原附件逐字节一致。
- `run/`、`report/`、`environment/`、`manifest.json`、`SHA256SUMS` 与 `validation/` 为本次 xs-repro 串行重跑和分析产物。
