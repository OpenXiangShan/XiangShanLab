# #6852 [Bug] csrr of minstret/instret is not ordered after older instructions (counters missing from waitForwardInOrderCsrReadList) — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`e7bab53e66dfb3c4a1d11cf9519b0396f8576cae`；CONFIG：`KunminghuV2Config`；NUM_CORES：`1`
- 参考模型：`selfcheck`（程序自带期望表并以 bad trap 结束；附件 Sail 输出仅作期望对照，不依赖 NEMU/Spike 参考库）；EMU：`artifacts/emulator/emu-e7bab53e66dfb3c4a1d11cf9519b0396f8576cae-KunminghuV2Config`（SHA256 `772b62d05e9d9e3a5458d571ba8d24d9e9c1bcfd97fe907e4d645ff87dc14120`）
- 结论摘要：在精确匹配 commit `e7bab53e66`、`KunminghuV2Config`、1 core 的 trace-enabled RTL EMU 上，`instret.bin` 的 A/B/C/D/E 五组 `csrr(instret/minstret)` 差值均非要求的 9（A/B `0x5 0x0 0x0 0x0`，C `0x5 0x5 0x0 0x22`，D/E 全 0），程序打印 `FAIL` 并以 `HIT BAD TRAP at pc=0x80000180` 结束，构成真实运行时 RTL 缺陷。

## 目录结构
- `case/`：原始 issue、附件、解包材料，以及 `instret` 的 `bin/`、`elf/`、`disasm/`、`src/` 四件套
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
# 预期：A-E 差值均非 9，打印 FAIL，最后 HIT BAD TRAP at pc=0x80000180
artifacts/emulator/emu-e7bab53e66dfb3c4a1d11cf9519b0396f8576cae-KunminghuV2Config \
  -i case/programs/bin/instret.bin \
  --no-diff --ram-size=8386560MB -C 2000000
```
- 预期结果：`bad_trap`（退出码 `1`）、A `0x5 0x0 0x0 0x0`、B `0x5 0x0 0x0 0x0`、C `0x5 0x5 0x0 0x22`、D `0x0 0x0 0x0 0x0`、E `0x0 0x0 0x0 0x0`、`FAIL`、`HIT BAD TRAP at pc=0x80000180`、`instrCnt=4648`、`cycleCnt=26499`。
- 运行边界：`-C 2000000`。快速复跑命令不生成完整波形；完整波形历史记录与清理元数据见下文“波形分析”章节。

## 证据与判定
- 复现报告：`report/run_report.md`；结构化结果：`run/result.json`、`run/version.json`、`case/programs/programs.json`
- 主运行日志：`run/runs/instret-selfcheck/emu.log:3-8,27870,27873-27874`（A-E 差值、`FAIL`、commit marker、`HIT BAD TRAP at pc=0x80000180`、`instrCnt=4648, cycleCnt=26499`）
- 反汇编：`case/programs/disasm/instret.disasm`（`0x80000180: .word 0x0005006b` 为 bad-trap 指令）
- RTL 归因：`src/main/scala/xiangshan/backend/fu/NewCSR/CSROoORead.scala:10-38` 的 `waitForwardInOrderCsrReadList` 缺少 `instret/minstret`；`src/main/scala/xiangshan/backend/rename/Rename.scala:290-297` 对不在列表中的 CSRR 不设置 `waitForward/blockBackward`。
- 判定：精确匹配 commit 上的自检失败、反汇编、RTL 路径和规范分析一致，`verdict=reproduced`、`is_rtl_bug=true`、`deliver=true`。

## RISC-V 规范分析
见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。依据 RISC-V Unprivileged Architecture `v20260120 Official Release`，Volume I §6.1 CSR Instructions（印刷页 49 / PDF 页 68）要求读取可能被指令执行副作用修改的 `instret` 时读到本指令执行前的值；§6.1.1 CSR Access Ordering（印刷页 49 / PDF 页 68）要求显式 CSR 读排在所有可能修改该 CSR 的更老指令之后。实际 RTL 允许 `csrr(instret/minstret)` 越过更老指令读值，规范判定 `violation`（置信度 `high`）。

## 波形分析
完整波形在分析期间生成于 `run/wave_full/instret-selfcheck.vcd`（5,081,818,745 bytes，SHA256 `25c9f50fdb624d5418ad78f6bedaaa4e3d133a99ee6a51938c993decf67fe00e`），由 wavekit 0.8.3 按 `TOP.clock` 上升沿解析；报告写完后已清理完整波形并保留路径、字节数、SHA256、`complete` 与清理元数据，完整波形不进入交付包。
交付关键窗口位于 `run/wave/instret-selfcheck_window.vcd`（cycles `26398..26554`），事件文本在 `run/wave/text/`，清单为 `run/wave/wave_manifest.json`，报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`。波形一致性判定 `bug_consistency.verdict=consistent`（置信度 `medium`）：最终 bad-trap PC `0x80000180`、commit PC `0x80000180` 与日志及反汇编一致（cycles `26548..26554`）；但内部 `instret/minstret` CSR 总线未采样，trap CSR 更新也未在窗口内读取到。

## 已知限制与未验证项
- 独立环境复现：由 `finalize_repro.py` 在 `/dev/shm` 隔离包副本中执行并写入 `validation/reproduce.json`。
- 程序为 `selfcheck`，不依赖包内 NEMU/Spike 参考库；附件 Sail 输出仅作为 issue 原始期望对照，本次未重新运行 Sail 模拟器。
- 波形关键窗口未采样内部 `instret/minstret` CSR 总线，也未读取到 trap CSR 更新，因此 `C5`、`C7` 为 `unknown`，一致性置信度为 `medium`；架构计数差值来自程序自检输出和日志。
- issue 还提到 HPM counter 的类似问题，但本 case 只实际运行并核对 `instret/minstret` 程序；未单独运行 HPM 用例。
- 原始附件中解压得到的 Sail 配置名为 `sail.cfg`，见 `case/attachments/extracted/xiangshan-instret-read-order/SAIL_CONFIG_RENAME.md`；原始 tar 与输入目录未修改。
- 未在修复后的 RTL commit 上重建 EMU 做回归验证，也未运行完整架构合规测试套件。

## 文件来源
- 原始材料：`case/issue.json`、`case/attachments/original_input/`、`case/attachments/xiangshan-instret-read-order.tar.gz` 及其 `case/attachments/extracted/xiangshan-instret-read-order/`
- 程序四件套：`case/programs/elf/instret.elf` 与 `case/programs/src/instret.s` 为附件精确副本；`case/programs/bin/instret.bin` 由原 ELF 导出，并与 `build.sh` 从 `instret.s` 重建的 BIN 逐字节一致；重建 ELF 仅链接/ELF 元数据不同
- 运行产物：`run/runs/instret-selfcheck/emu.log`、`run/runs/instret-selfcheck/result.json`、`run/wave/` 由本包内 EMU 运行与波形分析生成
- 生成元数据：`manifest.json`、`SHA256SUMS`、`environment/`、`validation/` 由 `xs-repro` 收尾脚本生成
