# #6661 Invalid PTE with G=1 is cached as a global PTE — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`09453ff8f44e9d2b526e6149c60e1dc3f08c7192`；CONFIG：`MinimalConfig`；NUM_CORES：`1`
- 参考模型：`selfcheck`（并以离线 Spike 日志对照规范期望 `RESULT: 01 5a`）；EMU：`artifacts/emulator/emu-09453ff8f44e9d2b526e6149c60e1dc3f08c7192-MinimalConfig`（SHA256 `27e028b0f6fb70a872510afcdbaa2ac28989975075f7446a4f909aab5972e7a3`）
- 结论摘要：在精确匹配 commit/config/cores 的 RTL EMU 上运行原始附件 `t47_pte_g_stale_fault.bin` 与 `t49_pte_g_cross_asid.bin`，两者均输出 `RESULT: 02 00`（两次 page fault、未读到 `0x5a`），而 issue/Spike 期望 `RESULT: 01 5a`（一次 page fault 后成功读到 `0x5a`）。RTL 的 `PageTableCache` 将 V=0,G=1 叶 PTE 的原始 G 位当作 global 标记，使 ASID 限定 SFENCE.VMA 跳过该缓存项（t47），并在切换 ASID 后仍命中旧 fault（t49）。

## 目录结构
- `case/`：原始 issue、程序附件、反汇编、可回编译源码与 `programs.json`
- `artifacts/emulator/`：包内匹配 EMU 二进制、`build.log` 与 `local_index.json`
- `run/`：`result.json`、`version.json`、逐次运行记录 `run/runs/`、派生关键窗口 `run/wave/` 与 Spike 日志；完整波形在 workplace `run/wave_full/` 捕获，分析完成后清理并保留路径、字节数、SHA256 与 purge 元数据
- `report/`：复现报告 `run_report.md`、RISC-V 规范分析 `spec_analysis_report.md`/`spec_analysis.json`、波形分析 `wave_analysis_report.md`/`wave_analysis.json` 与复用经验 `repro_lesson.md`
- `environment/`：版本与依赖清单（由打包脚本生成）
- `validation/`：完整性、可移植性与独立复跑记录（由打包/独立复跑脚本生成）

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
# t47_pte_g_stale_fault.bin: 期望 UART 打印 RESULT: 02 00（复现 RTL bug 签名）
artifacts/emulator/emu-09453ff8f44e9d2b526e6149c60e1dc3f08c7192-MinimalConfig \
  -i case/programs/bin/t47_pte_g_stale_fault.bin --no-diff --ram-size=256MB -C 200000

# t49_pte_g_cross_asid.bin: 期望 UART 打印 RESULT: 02 00（复现 RTL bug 签名）
artifacts/emulator/emu-09453ff8f44e9d2b526e6149c60e1dc3f08c7192-MinimalConfig \
  -i case/programs/bin/t49_pte_g_cross_asid.bin --no-diff --ram-size=256MB -C 200000
```
期望输出：两个程序均打印 `RESULT: 02 00 ...` 并以 `HIT GOOD TRAP at pc = 0x800000be` 结束（`t47: instrCnt=943, cycleCnt=7615`；`t49: instrCnt=951, cycleCnt=7635`）；超时/周期上限：`-C 200000`。

## 证据与判定
- 结构化结果：`run/result.json`、`run/version.json`
- 复现报告：`report/run_report.md`
- 运行日志：`run/runs/t47-selfcheck/emu.log`、`run/runs/t49-selfcheck/emu.log`
- Spike 对照日志：`run/t47_pte_g_stale_fault.spike.log`、`run/t49_pte_g_cross_asid.spike.log`
- EMU 证据：`artifacts/emulator/build.log`、`artifacts/emulator/local_index.json`
- 判定依据：`run/result.json` 的 `verdict`/`reproduced`/`is_rtl_bug`/`deterministic_evidence`、逐次运行 UART 输出与波形分析。

## RISC-V 规范分析
已进行规范分析，结论 `violation`（置信度 `medium`）：手册允许缓存 V=0 PTE，但 V=0 时其余位为 don't-care，G 位不能为无效 PTE 赋予 global mapping 语义；将缓存 fault 标为 global 会使其绕过 ASID 限定 SFENCE.VMA 并跨 ASID 复用。详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析
完整波形 `run/wave_full/t47-selfcheck.vcd` 与 `run/wave_full/t49-selfcheck.vcd` 已在波形成因分析与报告完成后按策略清理，运行记录保留路径、字节数、SHA256、`complete=true` 与 purge 元数据，不随交付包发布；交付关键窗口见 `run/wave/t47-selfcheck_window.vcd`、`run/wave/t49-selfcheck_window.vcd`，事件文本见 `run/wave/text/t47-selfcheck_events.txt`、`run/wave/text/t49-selfcheck_events.txt`，波形清单见 `run/wave/wave_manifest.json`，分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`。两个 run 的波形一致性判定均为 `consistent`（置信度 `high`）：目标 PC `0x80000248`（`lbu s6,0(s7)`）在波形中观察到，cycle 2703 出现 `mcause=0xd, mepc=0x80000248, mtval=0x80200000`，UART 波形与日志 `RESULT: 02 00` 一致。

## 已知限制与未验证项
- 独立环境复现：`validation/reproduce.json` 状态 `pass`，已在 `/dev/shm` 包副本中仅使用包内相对路径复跑并通过；`t47-selfcheck` 耗时 `15.046s`，`t49-selfcheck` 耗时 `13.889s`，两个 run 均 PASS。
- issue 分支文本写 `kunminghu-v2`，但 Environment 给出的精确 commit `09453ff8f44e` 实际位于 `origin/kunminghu-v3` 等分支；本次运行使用 Environment 明确给出的精确 commit，原 v2 分支参考 `e7bab53e66dfb3c4a1d11cf9519b0396f8576cae` 未用于运行。
- 两个程序均以 `common_xs.S` 的 `XSTrap` 结束，`run_emu.py` 将其末态标为 `good_trap`；复现判定依据是程序退出前的 UART `RESULT: 02 00` 与 Spike 期望 `RESULT: 01 5a` 的差异，而非 difftest/末态 good trap。bundled NEMU 与 RTL 行为一致，因此未将 difftest 作为成功判据。
- 自动波形分析已同时覆盖 t47 与 t49 两份完整波形，并分别生成关键窗口与事件文本；报告中的 C6 仍为 `unknown`（issue 未给出可映射到 CSR 的 RTL 实际值），不构成矛盾。
- 规范分析置信度为 medium：手册明确允许缓存 V=0 PTE，但未逐字规定 cached invalid PTE 的内部标签格式；判定基于 V=0 时 G 为 don't-care 的规范语义。
- 未运行完整 RISC-V 架构合规测试套件，仅核对与本 issue 直接相关的 §12.2、§12.3、§12.4 与两个附件程序。

## 文件来源
- 原始材料：`case/issue.json`、`case/description.md`、`case/metadata.json`、`case/attachments/xs_invalide_g_pte.zip`
- 程序与源码：`case/programs/programs.json` 索引 2 个附件程序；`case/programs/src/` 保留原始 `common_xs.S`、`paging.S`、`link.ld`、`build.sh` 及可回编译 `.s` 文件（`t47_pte_g_stale_fault.s`、`t49_pte_g_cross_asid.s`），重建结果与原附件 BIN/ELF 逐字节一致，详见 `case/programs/rebuild.log`
- 运行产物、EMU 与日志：来自本次 xs-repro 运行记录；EMU 二进制与构建证据已复制到 `artifacts/emulator/`
- 生成元数据：`manifest.json`、`SHA256SUMS`、`environment/`、`validation/` 由 `xs-repro` 打包与独立复跑脚本生成
