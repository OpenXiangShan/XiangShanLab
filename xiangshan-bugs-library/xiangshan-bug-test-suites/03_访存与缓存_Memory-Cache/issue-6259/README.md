# #6259 Variant of HLV.WU ignores SPVP=VU effective privilege for final PMP checks found on NEMU — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`7be121c71ff0534982ee0521e0b7fe8f2605a67c`；CONFIG：`DefaultConfig`；NUM_CORES：`1`
- 参考模型：`nemu,selfcheck`；EMU：`artifacts/emulator/emu-7be121c71ff0534982ee0521e0b7fe8f2605a67c`（SHA256 `440c23b59a7057a29f1bb98c98ce29f29d73aabbaa4c267e8d0d88011e4d1b18`）
- 结论摘要：在匹配 RTL commit 7be121c71f（DefaultConfig、1 core、EMU 内嵌 marker 与 build log 均验证一致）上运行原始自检 PoC，复现了 issue 描述的全部 pre-fix 失败签名：HLV.WU 在 M-mode/hstatus.SPVP=VU 下对未锁定 deny PMP 页仍返回 0x5ec3e7 且 trap_count=0/mcause=0/mtval=0，随后打印 BUG REPRODUCED 并在 0x800003c2 以 HIT BAD TRAP 结束；锁定 PMP entry0 后控制 HLV.WU 才触发 mcause=5。NEMU reference 因同样忽略 SPVP 而保持 difftest 静默，符合 issue 说明。RTL 源码链路与后续修复提交 04c0d157ef (#6250) 证实这是真实运行时 RTL 缺陷。

## 目录结构
- `case/`：原始 issue、评论、程序与可回编译源码
- `artifacts/emulator/`：包内 RTL EMU 与构建证据（如适用）
- `artifacts/references/`：包内参考模型库与 host shim（如适用）
- `run/`：`result.json`、`version.json`、逐次运行记录 `run/runs/`、波形与波形文本 `run/wave/`（如适用）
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
# bug-6126-hlv-spvp-pmp-riscv64-xs.bin (nemu, outcome=bad_trap)
artifacts/emulator/emu-7be121c71ff0534982ee0521e0b7fe8f2605a67c -i case/programs/bin/bug-6126-hlv-spvp-pmp-riscv64-xs.bin --diff artifacts/references/ready-nemu.so -C 200000
```

- 历史运行结果：bug-6126-hlv-spvp-pmp-riscv64-xs.bin(nemu): `bad_trap`（本次重跑耗时 `1039.394 s`）
- 周期/指令边界：cycleCnt=82384, instrCnt=22664
- 快速复跑命令不生成完整波形；完整波形历史记录与清理元数据见下文“波形分析”章节。

## 证据与判定
- 结构化结果：`run/result.json`、`run/version.json`
- 复现报告：`report/run_report.md`
- 运行日志：`run/runs/bug-6126-hlv-spvp-pmp-riscv64-xs-nemu/emu.log`（program=`bug-6126-hlv-spvp-pmp-riscv64-xs.bin`, model=`nemu`, outcome=`bad_trap`）
- EMU 证据：`artifacts/emulator/build.log`
- 判定依据：`run/result.json` 的 `verdict`、`reproduced`、`is_rtl_bug`、`evidence`/`rtl_bug_reason` 与逐次运行日志。

## RISC-V 规范分析
- 规范判定：`violation`（置信度 `high`）
- 报告：`report/spec_analysis_report.md`、`report/spec_analysis.json`
- 依据：RISC-V Privileged Architecture v20260120 §15.3.1、§15.2、§15.4 与 §3.7。`HLV.WU` 在 M-mode 且 `hstatus.SPVP=0` 时应按 VU 有效权限执行，并命中未锁定 PMP deny 页 `0x80100000` 触发 load access fault（`mcause=5`, `mtval=0x80100000`）；实际返回 `0x5ec3e7` 且 `trap_count=0`，构成规范性违背。

## 波形分析
- 一致性判定：`consistent`（置信度 `high`）
- 报告：`report/wave_analysis_report.md`、`report/wave_analysis.json`；关键窗口：`run/wave/bug-6126-hlv-spvp-pmp-riscv64-xs-nemu_window.vcd`；波形成文与事件摘录：`run/wave/text/`；清单：`run/wave/wave_manifest.json`
- 证据：完整波形（`16,956,178,111` bytes，SHA256 `5d8389a0f67af0deee188c346ca1ca6b6ebb3b711dd2966792bf34317689952f`）中，目标 `HLV.WU` PC `0x8000029a` 在 ROB commit 观察到 2 次；控制组 `HLV.WU`（PC `0x80000320`）在 `cycle=65612` 观察到 `mcause=0x5, mepc=0x80000320, mtval=0x80100000`；波形 UART 输出包含 `BUG REPRODUCED: HLV.WU ignored SPVP=VU for PMP check`，与运行日志 L19 一致（人工复核将 C7 提升为 `pass`）。
- 完整波形已在报告完成后 purge，仅保留路径、字节数、SHA256、complete 与清理元数据，不进入 deliver。

## 已知限制与未验证项
- 独立环境复现：由 `finalize_repro.py` 执行并写入 `validation/reproduce.json`；本次重跑后尚待 finalize 执行。
- issue 正文未显式给出 CONFIG/NUM_CORES；采用 7be121c71f Makefile 默认值 DefaultConfig/NUM_CORES=1，并由 verified EMU index 与成功 build log 交叉验证。索引另有 MinimalConfig/1-core 候选但未使用。
- hlv-spvp-variant.zip 仅含 raw BIN 与 difftest.log，没有 ELF 或原始源码；已从实际二进制与反汇编重建可回编译 .s，隔离重建 BIN 与原 BIN 逐字节一致。现有 `case/programs/elf/bug-6126-hlv-spvp-pmp-riscv64-xs.elf` 由重建 .s 与 `build.sh` 确定性生成（SHA256 `7f25c21121bafc75294dcc010bf096445e44bec38cb2da02a605dbba63b0446d`），不声称与原缺失 ELF 一致。
- NEMU reference 与 DUT 共享同一 SPVP 最终 PMP 检查缺陷，本次 difftest 未报 mismatch 符合 issue 说明；复现依据为程序自检输出 BUG REPRODUCED 与随后主动触发的 HIT BAD TRAP。
- 自动波形分析的 C5/C6 为 `unknown`（目标指令本身不 trap，trap 出现在后续锁定 PMP 控制组）；人工复核确认 UART 自检结果行与运行日志一致，将 C7 提升为 `pass`，整体判定 `consistent`。
- metadata.json 标明 has_comments=false；issue 无评论文件，未抓取评论。

## 文件来源
- 原始材料：`case/issue.json`、`case/comments.json`、`case/comments.md`、`case/attachments/`（如存在）。
- 程序与源码：详见 `case/programs/programs.json`；`case/programs/src/` 保留可回编译源码或恢复源码。
  - `bug-6126-hlv-spvp-pmp-riscv64-xs.bin`：origin=`source/hlv-spvp-variant.zip:bug-6126-hlv-spvp-pmp-riscv64-xs.bin`
- 运行产物、EMU、参考模型与日志来自原 xs-repro 运行记录；EMU/参考模型已复制或移动到包内 `artifacts/`。
- 本次重跑与分析产物：`run/runs/bug-6126-hlv-spvp-pmp-riscv64-xs-nemu/`、`run/wave/`、`report/run_report.md`、`report/spec_analysis_report.md`、`report/spec_analysis.json`、`report/wave_analysis_report.md`、`report/wave_analysis.json`。
- `manifest.json`、`SHA256SUMS`、`environment/` 与 `validation/` 由 `xs-repro/scripts/build_delivery_package.py` 生成。
