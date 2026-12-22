# #6976 StoreQueue: `needCancel` misses the flush-itself case while `vecExceptionFlag` is set — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`f7e05ec27c6b9df47cb4cec69ab5149f5fb10858`；CONFIG：`KunminghuV2Config`；NUM_CORES：`1`
- 参考模型：`selfcheck`；EMU：`artifacts/emulator/emu-f7e05ec27c6b9df47cb4cec69ab5149f5fb10858-KunminghuV2Config`（SHA256 `1b34031216cea037d36dbbf4604c8b02baa5acdf3c810073aa20583d14d597dc`）
- 结论摘要：在精确匹配 commit `f7e05ec27c`、`KunminghuV2Config`、1 core 的 RTL EMU 上，`repro.bin` 在 60,000 周期上限内永久等待（instrCnt=72），`control.bin` 在 4,882 周期内正常 `HIT GOOD TRAP at pc = 0x800001c0`。根因为 `StoreQueue.scala:1496-1500` 在 `vecExceptionFlag.valid` 时用 `isAfter` 判断 cancel，漏掉 redirect 目标等于自身的 self-flush；`fsd` 的 SQ entry 未被取消，且 `waitStoreS2` 仅由自身 STA writeback 清零，最终阻塞后续 `fence rw,rw`。

## 目录结构
- `case/`：原始 issue、附件、程序与可回编译源码；`case/programs/` 包含 `bin/`、`elf/`、`disasm/`、`src/`
- `artifacts/emulator/`：包内精确匹配 RTL EMU、commit/config 证据与构建日志
- `run/`：`result.json`、`version.json`、逐次运行记录 `run/runs/`、已清理完整波形的元数据与交付窗口 `run/wave/`
- `report/`：复现报告 `run_report.md`、波形分析 `wave_analysis_report.md`/`wave_analysis.json`
- `environment/`：运行时版本与依赖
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
# repro: 预期在 60,000 周期上限输出 EXCEEDING CYCLE/INSTR LIMIT（instrCnt=72）
/usr/bin/env -i PATH="$PATH" HOME="$PWD" \
  artifacts/emulator/emu-f7e05ec27c6b9df47cb4cec69ab5149f5fb10858-KunminghuV2Config \
  -i case/programs/bin/repro.bin --no-diff -C 60000

# control: 预期输出 HIT GOOD TRAP at pc = 0x800001c0（instrCnt=184）
/usr/bin/env -i PATH="$PATH" HOME="$PWD" \
  artifacts/emulator/emu-f7e05ec27c6b9df47cb4cec69ab5149f5fb10858-KunminghuV2Config \
  -i case/programs/bin/control.bin --no-diff -C 60000
```

- 运行边界：`--no-diff -C 60000`；无外部参考模型，使用 `repro` 超限与 `control` GOOD TRAP 对照。
- 历史运行结果：`repro.bin` → `limit`（exit 0，114.07 s，instrCnt=72，cycleCnt=60,000）；`control.bin` → `good_trap`（exit 0，12.887 s，instrCnt=184，cycleCnt=4,882）。
- 快速复跑命令不生成完整波形；完整波形历史记录与清理元数据见下文“波形分析”章节。

## 证据与判定
- 结构化结果：`run/result.json`、`run/version.json`、`case/issue.json`、`case/programs/programs.json`
- 复现报告：`report/run_report.md`
- 运行日志：`run/runs/repro-selfcheck/emu.log`（program=`repro.bin`，outcome=`limit`）
- 运行日志：`run/runs/control-selfcheck/emu.log`（program=`control.bin`，outcome=`good_trap`）
- EMU 证据：`artifacts/emulator/build.log`（精确 config、1 core、commit marker `f7e05ec27c, dirty: 0`）
- 判定依据：`repro` 在精确匹配 EMU 上 60,000 周期不结束，`control` 在同一配置下 HIT GOOD TRAP；反汇编显示 `0x800000e8: vsse32.v`、`0x80000100: fsd ft0,0(sp)`、`0x80000170: fence rw,rw`；RTL 中 `StoreQueue.scala:413,579,1152-1156,1496-1500` 与行为链一致。
- 波形分析：`report/wave_analysis_report.md`、`report/wave_analysis.json`、`run/wave/wave_manifest.json`

## RISC-V 规范分析
未进行 RISC-V 规范分析（本 case 是 StoreQueue 在异常期间漏取消 self-flush 导致的微架构 liveness/挂死，不是对单一 RISC-V 规范条文的直接比较）。

## 波形分析
完整波形已在分析期间生成于 `run/wave_full/`（`repro-selfcheck.vcd` 10,353,681,599 bytes，SHA256 `985746e70fcb17ac9f8f9e4eec8171bb7dd4364c9810b54952214c08739e294e`；`control-selfcheck.vcd` 981,565,661 bytes，SHA256 `5257efca037283b81f063296cbc28b40c6ae935aa03d4e8dcc8a6a2d067b70a2`），使用 wavekit 0.8.3 解析，并在报告写完后清理；路径、字节数、SHA256、`complete` 与清理元数据保留在各记录中，完整波形不进入交付包。
交付关键窗口位于 `run/wave/repro-selfcheck_window.vcd`（cycles `4232..5078`），事件文本在 `run/wave/text/`，清单为 `run/wave/wave_manifest.json`，报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`。波形一致性判定 `bug_consistency.verdict=consistent`（置信度 `high`）：`TOP.clock` 上升沿采样，cycle 4757 观察到 S-mode store access fault（`scause=0x7`、`sepc=0x800000e8`、`stval=0x80300000`），cycle 4778 观察到 M-mode illegal instruction trap（`mcause=0x2`、`mepc=0x80000100`、`mtval=0x13027`），对应 `fsd` 在 `FS=Off` 下 decode 异常后的 self-flush。关键窗口只含有限 PC/CSR/UART 信号，未直接观测 `vecExceptionFlag`、`waitStoreS2` 和 SQ commit 指针；内部因果由 RTL 源码与 `repro`/`control` 对照运行支持。

## 已知限制与未验证项
- 独立环境复现：`validation/reproduce.json` 记录 `/dev/shm` 包副本复跑结果（由 `finalize_repro.py` 生成）。
- 原始附件仅含 raw `repro.bin`、raw `control.bin`、`repro.S`、`build.sh`、`README.md` 与 `SHA256SUMS`，没有 ELF 或独立运行日志；包内 `.s`、ELF 与 disasm 为重建产物，两个重建 BIN 均与原始附件 BIN 逐字节一致。
- `control.bin` 的原始独立源码未提供；`case/programs/src/control.s` 按附件说明从 `repro.S` 的 `-DCTL_FSON` 配置恢复，并与原始 `control.bin` 重建结果逐字节核对。
- 无外部参考模型；判定依赖 `repro` 达到周期上限与 `control` 正常 HIT GOOD TRAP 的对照，以及 RTL 源码与波形证据。
- issue metadata 标记 `state=closed` 且未提供评论；本包结论基于 issue 指定 commit 上的实际运行、RTL 源码与波形，不推断关闭原因。
- 波形交付窗口只包含有限 PC/CSR/UART 信号，未直接采样 StoreQueue 内部状态信号。

## 文件来源
- 原始材料：`case/issue.json`、`case/attachments/`（原始 ZIP 与解包内容）、`case/attachments/original_input/`（issue 描述与 metadata）
- 恢复/重建程序：`case/programs/src/repro.s`、`case/programs/src/control.s`、`case/programs/src/repro.orig.S`、`case/programs/src/build.sh`、`case/programs/src/link.ld`；`case/programs/elf/` 中两份 ELF 均为 reconstructed，原始附件仅提供 raw BIN
- 运行产物：`run/runs/*/emu.log`、`run/runs/*/result.json`、`run/wave/` 由本包内 EMU 运行与波形分析生成
- 生成元数据：`manifest.json`、`SHA256SUMS`、`environment/`、`validation/` 由 `xs-repro` 脚本生成
