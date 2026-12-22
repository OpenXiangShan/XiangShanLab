# #6851 [Bug] Trigger on a vector load/store element writes the first active byte of the flow to mtval, not the element's address — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`e7bab53e66dfb3c4a1d11cf9519b0396f8576cae`；CONFIG：`KunminghuV2Config`；NUM_CORES：`1`
- 参考模型：`selfcheck`（程序自带期望表并以 bad trap 结束；附件 Sail 输出仅作期望对照，不依赖 NEMU/Spike 参考库）；EMU：`artifacts/emulator/emu-e7bab53e66dfb3c4a1d11cf9519b0396f8576cae-KunminghuV2Config`（SHA256 `772b62d05e9d9e3a5458d571ba8d24d9e9c1bcfd97fe907e4d645ff87dc14120`）
- 结论摘要：在精确匹配 commit `e7bab53e66`、`KunminghuV2Config`、1 core 的 trace-enabled RTL EMU 上，`vtrig.bin` 的 A/G 控制通过，B/C/D/E/F 的 `mcause=3` 与 `vstart` 正确但 `mtval` 均写成所在 flow 的首个 active byte；程序打印 `FAIL` 并以 `HIT BAD TRAP at pc=0x80000302` 结束，构成真实运行时 RTL 缺陷。

## 目录结构
- `case/`：原始 issue、附件、解包材料，以及 `vtrig` 的 `bin/`、`elf/`、`disasm/`、`src/` 四件套
- `artifacts/emulator/`：精确匹配 RTL EMU 与构建日志
- `run/`：`result.json`、`version.json`、逐次运行记录 `run/runs/`、完整波形清理元数据与交付关键窗口 `run/wave/`
- `report/`：复现报告 `run_report.md`、RISC-V 规范分析 `spec_analysis_report.md`/`spec_analysis.json`、波形分析 `wave_analysis_report.md`/`wave_analysis.json`
- `environment/`、`validation/`：由 `finalize_repro.py` 生成的运行时依赖、完整性、可移植性与隔离复跑记录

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
# 预期：A/G ok，B/C/D/E/F WRONG，打印 FAIL，最后 HIT BAD TRAP at pc=0x80000302
artifacts/emulator/emu-e7bab53e66dfb3c4a1d11cf9519b0396f8576cae-KunminghuV2Config \
  -i case/programs/bin/vtrig.bin \
  --no-diff --ram-size=8386560MB -C 2000000
```
- 预期结果：`bad_trap`（退出码 `1`）、`B/C/D/E/F WRONG`、`FAIL`、`HIT BAD TRAP at pc=0x80000302`、`instrCnt=9823`、`cycleCnt=71770`。关键错误值：B 期望 `buf+0x8` 实际 `buf+0x0`；C 期望 `buf+0x18` 实际 `buf+0x10`；D 期望 `buf+0x8` 实际 `buf+0x4`；E/F 期望 `buf+0x8` 实际 `buf+0x0`。
- 运行边界：`-C 2000000`。快速复跑命令不生成完整波形；完整波形历史记录与清理元数据见下文“波形分析”章节。

## 证据与判定
- 复现报告：`report/run_report.md`；结构化结果：`run/result.json`、`run/version.json`、`case/programs/programs.json`
- 主运行日志：`run/runs/vtrig-selfcheck/emu.log:3-10,27872,27875-27876`（A/G ok、B/C/D/E/F WRONG、`FAIL`、commit marker、`HIT BAD TRAP at pc=0x80000302`、`instrCnt=9823, cycleCnt=71770`）
- 反汇编：`case/programs/disasm/vtrig.disasm`（`0x80000302: .word 0x0005006b` 为 bad-trap 指令）
- RTL 归因：`src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1150-1154,1431,1864`、`StoreUnit.scala:405-409` 与 `VMergeBuffer.scala:123,285-287,299`；trigger offset 已正确用于 `vstart`，但异常地址仍取 flow 的 `fullva`/首个 active byte。
- 判定：精确匹配 commit 上的自检失败、反汇编、RTL 路径和附件 Sail 期望一致，`verdict=reproduced`、`is_rtl_bug=true`、`deliver=true`。

## RISC-V 规范分析
见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。依据 RISC-V Privileged Architecture `v20260120 Official Release`，Volume II §3.1.16 Machine Trap Value (mtval) Register（印刷页 52 / PDF 页 59）：当 breakpoint 等异常发生在 load/store 且 `mtval` 被写为非零值时，`mtval` 必须包含 faulting virtual address。实际 RTL 在 `mcause=3` 且 `vstart` 正确的情况下，把 `mtval` 写成 flow 首个 active byte，规范判定 `violation`（置信度 `high`）。

## 波形分析
完整波形在分析期间生成于 `run/wave_full/vtrig-selfcheck.vcd`（12,967,292,736 bytes，SHA256 `b1366ae95ae034e00f82775e817873c94771b1fa11acff4649e774873f40d2cd`），由 wavekit 0.8.3 按 `TOP.clock` 上升沿解析；报告写完后已清理完整波形并保留路径、字节数、SHA256、`complete` 与清理元数据，完整波形不进入交付包。
交付关键窗口位于 `run/wave/vtrig-selfcheck_window.vcd`（cycles `7337..10337`），事件文本在 `run/wave/text/`，清单为 `run/wave/wave_manifest.json`，报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`。波形一致性判定 `bug_consistency.verdict=consistent`（置信度 `high`）：在 `rob_commit` 观察到 bad-trap PC `0x80000302`，并在 cycles `7487/16847/26256/37329/46691` 观察到 `mcause=0x3` 的 trap CSR 更新，其中 `mtval` 与 flow 首地址型的错误输出一致。

## 已知限制与未验证项
- 独立环境复现：由 `finalize_repro.py` 在 `/dev/shm` 隔离包副本中执行并写入 `validation/reproduce.json`。
- 程序为 `selfcheck`，不依赖包内 NEMU/Spike 参考库；附件 Sail 输出仅作为 issue 原始期望对照，本次未重新运行 Sail 模拟器。
- `mcontrol6`/Sdtrig 的逐条规范细项未在本轮独立复核，规范分析主要依据 mtval 寄存器要求、程序自检的 `vstart/mtval` 对照，以及附件原始规范引文；详见 `not_verified`。
- 波形关键窗口只包含有限 PC/CSR/UART 信号；`C5` 因目标 PC 是 bad-trap PC 而非异常 `mepc` 为 `unknown`，`C7` 因无 UART 信号为 `unknown`。
- 原始附件中解压得到的 Sail 配置名为 `sail.cfg`，见 `case/attachments/extracted/xiangshan-vector-trigger-tval/SAIL_CONFIG_RENAME.md`；原始 tar 与输入目录未修改。
- 未在修复后的 RTL commit 上重建 EMU 做回归验证，也未运行完整架构合规测试套件。

## 文件来源
- 原始材料：`case/issue.json`、`case/attachments/original_input/`、`case/attachments/xiangshan-vector-trigger-tval.tar.gz` 及其 `case/attachments/extracted/xiangshan-vector-trigger-tval/`
- 程序四件套：`case/programs/elf/vtrig.elf` 与 `case/programs/src/vtrig.s` 为附件精确副本；`case/programs/bin/vtrig.bin` 由原 ELF 导出，并与 `build.sh` 从 `vtrig.s` 重建的 BIN 逐字节一致；重建 ELF 仅链接/ELF 元数据不同
- 运行产物：`run/runs/vtrig-selfcheck/emu.log`、`run/runs/vtrig-selfcheck/result.json`、`run/wave/` 由本包内 EMU 运行与波形分析生成
- 生成元数据：`manifest.json`、`SHA256SUMS`、`environment/`、`validation/` 由 `xs-repro` 收尾脚本生成
