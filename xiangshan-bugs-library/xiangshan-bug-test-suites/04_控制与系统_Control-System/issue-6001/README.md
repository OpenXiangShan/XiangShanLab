# #6001 [BUG] SEI injected from M‑mode is encoded as priority 0 instead of 256 — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`abd0f867a86b66a92d4fc5d3c6d62944725c747f`；CONFIG：`DefaultConfig`；NUM_CORES：`1`
- 参考模型：`selfcheck`；EMU：`artifacts/emulator/emu-abd0f867a86b66a92d4fc5d3c6d62944725c747f`（SHA256 `9a0b806ed0f357251e04eac0ec4b1d74b617adae074ef9a7e6e6bf518da36736`）
- 结论摘要：附件自检程序复现 M-mode 注入 SEI 被编码为 priority 0（stopi=0x90000 iid=9 iprio=0、BUG CONFIRMED），与 issue 描述的 AIA 优先级编码缺陷一致。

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
# aia-sei-riscv64-xs (selfcheck, outcome=selfcheck_mismatch)
artifacts/emulator/emu-abd0f867a86b66a92d4fc5d3c6d62944725c747f -i case/programs/bin/aia-sei-riscv64-xs.bin --no-diff --ram-size=256MB -I 100000 -C 60000
```

- 历史运行结果：aia-sei-riscv64-xs(selfcheck): `selfcheck_mismatch`
- 周期/指令边界：-I=100000, -C=60000, cycleCnt=27418, instrCnt=5686
- 快速复跑命令不生成完整波形；完整波形历史记录与清理元数据见下文“波形分析”章节。

## 证据与判定
- 结构化结果：`run/result.json`、`run/version.json`
- 复现报告：`report/run_report.md`
- 运行日志：`run/runs/aia-sei-riscv64-xs-selfcheck/emu.log`（program=`aia-sei-riscv64-xs`, model=`selfcheck`, outcome=`selfcheck_mismatch`）
- 判定依据：`run/result.json` 的 `verdict`、`reproduced`、`is_rtl_bug`、`evidence`/`rtl_bug_reason` 与逐次运行日志。

## RISC-V 规范分析
- 规范判定：`violation`（置信度 `high`）。
- 核心依据：AIA 1.0 §5.4.1 规定无 APLIC/IMSIC 来源、由 `mvip.SEIP` 注入的 SEI 优先级编号为 256；RTL 将其编码为 `prioNum=0`，导致与优先级 5 的 SSI 竞争时错误胜出，`stopi` 返回 `IID=9/IPRIO=0`，违反 AIA §5.4.1、Table 12 与 §5.4.2。
- 详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析
- 一致性判定：`consistent`（置信度 `high`），使用 `wavekit` 0.8.3 分析。
- 波形直接观察到注入 SEI 候选 `greaterThan255=0/isZero=0/prioNum=0`，并在与 SSI 竞争后使 `hsipriosReg_3_idx` 由 `0x1c` 切为 `0x1b`、`stopi_IID` 由 `1` 变 `9`、`stopi_IPRIO` 由 `5` 变 `0`；目标 PC `0x80000180` 在 cycles 8716..8738 提交，完整波形 UART 输出与 `emu.log` 一致并报告 `=== BUG CONFIRMED? ===`。
- 关键窗口：`run/wave/aia-sei-riscv64-xs_window.vcd`（cycles 8566..9110）与 `run/wave/text/aia-sei-riscv64-xs_events.txt`。
- 完整波形 `run/wave_full/aia-sei-riscv64-xs-selfcheck-2.vcd` 已在分析完成后清理，仅保留路径、字节数、SHA256、complete 与 `purged` 元数据，不进入 deliver。
- 详见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

## 已知限制与未验证项
- 独立环境复现：`validation/reproduce.json` 初始状态为 `not_run`，尚未执行独立环境验收。
- 历史运行记录未包含 EMU SHA256；已计算并记录包内二进制实际 SHA256 `9a0b806ed0f357251e04eac0ec4b1d74b617adae074ef9a7e6e6bf518da36736`。
- Issue 正文与评论均未给出显式 RTL commit SHA；触发版本 abd0f867 由 kunminghu-v2 分支与 metadata.created_at=2026-05-21T14:55:37Z 推断，并由 EMU 内嵌 marker 及 RTL 缺陷代码确认。
- aia-sei.zip 仅含源码，无预编译 ELF/BIN；本审计使用隔离 nexus-am 副本与 riscv64-unknown-linux-gnu 工具链构建了 aia-sei-riscv64-xs。
- GitHub API 直连超时；评论已通过仓库代理成功抓取（2 条，保存于 case/comments.json 与 case/comments.md）。
- Issue 未指定 difftest 参考模型；附件 PoC 为自检程序，因此使用 --no-diff 运行，未使用 Spike/NEMU 参考库。
- 6001 的原始 ELF 含调试/属性元数据；由 ELF/BIN 恢复的 aia-sei-riscv64-xs.s 经 build.sh 重建后导出 BIN 与原 BIN 逐字节一致（SHA256 a8cf1d5a43fbdf888174b46a17aad426ec0f1ce45a435fe2f097716eb81c0062），但重建 ELF 不与原 ELF 逐字节一致（重建 925161a313750db4a59ae1f430050eda89da8a1e0d66c939df71794a3a60e97c vs 原 07ae978abc46e53ba1f9430546361c10427e1206da8279d5cabc0fd658bf6edd）。
- 迁移打包时历史运行记录未包含 EMU SHA256；包内文件的实际 SHA256 为 9a0b806ed0f357251e04eac0ec4b1d74b617adae074ef9a7e6e6bf518da36736，已写入 run/result.json 与 run/version.json，并标记 sha256_origin。

## 文件来源
- 原始材料：`case/issue.json`、`case/comments.json`、`case/comments.md`、`case/attachments/`（如存在）。
- 程序与源码：详见 `case/programs/programs.json`；`case/programs/src/` 保留可回编译源码或恢复源码。
  - `aia-sei-riscv64-xs`：origin=`aia-sei.zip:aia-sei/{Makefile,src/entry.S,src/main.c}`
- 运行产物、EMU、参考模型与日志来自原 xs-repro 运行记录；EMU/参考模型已复制或移动到包内 `artifacts/`。
- `manifest.json`、`SHA256SUMS`、`environment/` 与 `validation/` 由 `xs-repro/scripts/build_delivery_package.py` 生成。
