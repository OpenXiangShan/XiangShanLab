# #5943 Incorrect `mtval` for faulting `vsse16.v` on kunminghu-v2 — 交付说明

## 结论

- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`f3cc750109cc2a0ff6c12a920221f1a5a324bc75`；CONFIG：`MinimalConfig`；NUM_CORES：`not recorded`
- 参考模型：`nemu`；EMU：`artifacts/emulator/emu-f3cc750109cc2a0ff6c12a920221f1a5a324bc75`（SHA256 `c883b5f0a006b687d66182b21afb5e1348b9baf4daab21a55d2e2323e2e759e1`）
- 结论摘要：复现 vsse16.v 触发 store access fault 时 mtval=0x31（期望 0x19）的真实 RTL 缺陷；根因是 StoreExceptionBuffer.selectOldest 环形 sqIdx 排序错误，上游已由 PR #6108（9045e06331）修复。

## 目录结构

- `case/`：原始 issue、评论、程序与可回编译源码
- `artifacts/emulator/`：包内 RTL EMU 与构建证据（如适用）
- `artifacts/references/`：包内参考模型库与 host shim（如适用）
- `run/`：`result.json`、`version.json`、逐次运行记录 `run/runs/`、波形与波形文本 `run/wave/`（如适用）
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

## 快速复跑

```bash
# seeds_894_.elf (nemu, outcome=diff_mismatch)
artifacts/emulator/emu-f3cc750109cc2a0ff6c12a920221f1a5a324bc75 -i case/programs/elf/seeds_894_.elf --diff artifacts/references/ready-nemu.so -C 200000
```

- 历史运行结果：seeds_894_.elf(nemu): `diff_mismatch`
- 周期/指令边界：cycleCnt=18342, instrCnt=2047

## 证据与判定

- 结构化结果：`run/result.json`、`run/version.json`
- 复现报告：`report/run_report.md`
- 运行日志：`run/runs/seeds_894_.elf-nemu/emu.log`（program=`seeds_894_.elf`, model=`nemu`, outcome=`diff_mismatch`）
- EMU 证据：`artifacts/emulator/build.log`
- 判定依据：`run/result.json` 的 `verdict`、`reproduced`、`is_rtl_bug`、`evidence`/`rtl_bug_reason` 与逐次运行日志。

## RISC-V 规范分析

- 规范判定：`violation`（置信度 `high`）；详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- Volume II §3.1.16 Machine Trap Value (mtval) Register（手册第 52 页 / PDF 第 59 页）：若在 load/store access-fault 上写入非零 `mtval`，则必须为 faulting virtual address；本次 `mtval=0x31` 是 element 24 地址，而应报告的 trap 元素地址为 `0x19`。
- Volume I §31.17/§31.17.1 Precise vector traps（手册第 369-370 页 / PDF 第 388-389 页）：精确向量 trap 必须锚定在发生 trap 的元素上，`vstart` 之前的元素必须已完成；全元素 fault 时无法越过 element 0 在 element 24 报告 trap。
- Volume I §31.7.5 Vector Constant-Stride Instructions（手册第 306 页 / PDF 第 325 页）：`vsse16.v` 为 16-bit 常数步长 store，`s3=0x19`、`t4=1`、`vl=25`，因此 element 0 地址为 `0x19`、element 24 地址为 `0x31`。

## 波形分析

完整波形在分析期间生成于 `run/wave_full/`（2,728,973,311 bytes，SHA256 `02d100936f3017da2c9911281e84fde43008df757bff0d8ac9f05a7745d2e1fb`），使用 wavekit 完成分析后已清理，原始路径、字节数与 SHA256 保留在清理元数据中；交付关键窗口见 `run/wave/seeds_894_.elf-nemu_window.vcd`，事件文本见 `run/wave/text/`，波形清单见 `run/wave/wave_manifest.json`，分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`。波形一致性判定 `consistent`（置信度 `high`）。

## 已知限制与未验证项

- 独立环境复现：`validation/reproduce.json` 状态为 `pass`，已从 `/dev/shm` 隔离包副本完成复跑与 SHA256 校验。
- issue 附件 testcase.zip 仅含预编译 seeds_894_.elf，无源码；已保留原始 ELF 并从其 LOAD 段生成 raw BIN。反汇编恢复的 seeds_894_.s 经 build.sh 重建后导出 BIN 与原 BIN 逐字节一致（SHA256 a23af523a62be6d58e07a8890caabcc234650fdf2e960731556accdd9b6e8d35），但重建 ELF 因符号表/RISC-V 属性元数据不同不与原 ELF 逐字节一致（重建 1ce6e8e93a0c2dfb846248615754f6c15c32d6d9f38559bc41f8e10410c11336 vs 原 b97093606ec12e03d63d92a7916594e53f7dd0a28f82207898a84a1900cb8ad7）。
- 固定 build 目录中的 emu-f3cc750109cc2a0ff6c12a920221f1a5a324bc75 为 DefaultConfig；issue 报告与维护者评论确认该问题仅在 MinimalConfig（StoreQueueSize=20, VSMergeBufferSize=8）下稳定复现，因此本次使用 worktree f3cc750-minimal 中按 MinimalConfig 构建的 EMU（内嵌 commit f3cc750109, dirty: 0，SHA256 c883b5f0a006b687d66182b21afb5e1348b9baf4daab21a55d2e2323e2e759e1）。
- 维护者评论指出该问题由 2bec9bddf90fa1ddd2690f344ef3f34e4346bb9e（PR #5292）引入，并已由 9045e0633128bd6486859a6bbe97f96633a5da4f（PR #6108）修复。

## 文件来源

- 原始材料：`case/issue.json`、`case/comments.json`、`case/comments.md`、`case/attachments/`（如存在）。
- 程序与源码：详见 `case/programs/programs.json`；`case/programs/src/` 保留可回编译源码或恢复源码。
  - `seeds_894_.elf`：origin=`source/testcase.zip:seeds_894_.elf`
- 运行产物、EMU、参考模型与日志来自原 xs-repro 运行记录；EMU/参考模型已复制或移动到包内 `artifacts/`。
- `manifest.json`、`SHA256SUMS`、`environment/` 与 `validation/` 由 `xs-repro/scripts/build_delivery_package.py` 生成。
