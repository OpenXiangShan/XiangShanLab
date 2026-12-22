# #6497 mip.LCOFIP counter-overflow request is dropped on concurrent CSR write — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`2e148b41d52307bb90d0e7812462dacd90bc8b33`；CONFIG：`DefaultConfig`；NUM_CORES：`1`（issue 未显式指定核数，按 Makefile 默认值与 verified EMU 构建/运行证据推断）
- 参考模型：`nemu`（ready-to-run 子模块 `e79a6313ecb05b3beb85954baf555bcfe427eae9`，NEMU commit `67da68a2590e3402d81729c7f9103fb1041fff80`）；EMU：`artifacts/emulator/emu-2e148b41d52307bb90d0e7812462dacd90bc8b33`（SHA256 `a3b90572eae792981dbf62a65cd1ef21bffbec8d641002e868af75d17e8baed2`）
- 结论摘要：在匹配 RTL `2e148b41d5` 的 DefaultConfig 1-core EMU 与 NEMU 参考模型下，`mhpmcounter11` 溢出产生的单拍 `mip.lcofiReq` 与 `csrc mip,a2` 的 CSR RMW 碰撞，RMW 的 stale 写回把硬件置位的 `LCOFIP` 清回 0；随后 `mhpmevent11.OF=1` 抑制后续请求，导致请求永久丢失。difftest 在 `PC 0x008000013e` 报 `mip different at pc = 0x008000013e, right=0x2000, wrong=0x0` 后 `ABORT at pc = 0x800002a8`，`instrCnt=12657`、`cycleCnt=43547`，与原始日志逐项一致。RTL 根因位于 `MachineLevel.scala:294-305`（`wen` 优先于单拍 `lcofiReq`、无保持）与 `wrapper/CSR.scala:71-93,104-112`（T0 采样、T1 stale 写回）；上游修复 PR #6522（`280b54bda8fbe9a0c544ecdec9a576371b6c1150`）直接修复该路径。

## 目录结构
- `case/`：原始 issue 元数据/描述/附件、原始日志 `original_logs/`（`emu_diff_nemu.log`、`emu_nodiff_selfcheck*.log`）、`lcofip-lost-poc-riscv64-xs.bin`/`.elf`、反汇编与可回编译源码（`src/lcofip-lost-poc-riscv64-xs.s`、`src/main.c`、`link.ld`、`build.sh`）
- `artifacts/emulator/`：包内 RTL EMU 与构建证据 `build.log`（`--config DefaultConfig`、`--num-cores 1`、`rc=0`）
- `artifacts/references/`：包内 NEMU 参考模型库 `ready-nemu.so`
- `run/`：`version.json`、`result.json`、逐次运行记录 `run/runs/lcofip-lost-poc-riscv64-xs.bin-nemu/`、派生关键窗口 `run/wave/`（完整波形仅保留在 workplace 的 `run/wave_full/`）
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

- `SHA256SUMS` 覆盖交付包内除 `run/wave_full/**` 外的文件；`manifest.json` 记录角色、哈希和入口。

## 快速复跑

```bash
# lcofip-lost-poc-riscv64-xs.bin (nemu difftest, outcome=diff_mismatch)
artifacts/emulator/emu-2e148b41d52307bb90d0e7812462dacd90bc8b33 \
  -i case/programs/bin/lcofip-lost-poc-riscv64-xs.bin \
  --diff artifacts/references/ready-nemu.so \
  -I 60000 -C 60000
```

- 历史运行结果：difftest `diff_mismatch`（exit code 1，`instrCnt=12657`，`cycleCnt=43547`，ABORT at `0x800002a8`，耗时 735.733s）。
- 快速复跑命令不生成完整波形；完整波形历史记录与清理元数据见下文“波形分析”章节。
- 复跑时需保持 `case/programs/bin/lcofip-lost-poc-riscv64-xs.bin`、`artifacts/emulator/emu-2e148b41d5...` 与 `artifacts/references/ready-nemu.so` 的相对位置。

## 证据与判定
- 结构化结果：`run/result.json`（`verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`deterministic_evidence=diff_mismatch`）与 `run/version.json`
- 复现报告：`report/run_report.md`（含 AI 语义复核、RTL 分析、原始日志对照）
- 本次运行日志：`run/runs/lcofip-lost-poc-riscv64-xs.bin-nemu/emu.log`（`outcome=diff_mismatch`）；`result.json` 记录 `mip right=0x2000, wrong=0x0`
- 原始日志：`case/original_logs/emu_diff_nemu.log`（L3 marker，L189 mismatch，L190-L191 ABORT 与 `instrCnt=12,657, cycleCnt=43,547`）
- 原始证据：`case/attachments/issue-6497/description.md`、`case/attachments/issue-6497/metadata.json`、`case/issue.json`
- EMU 证据：`artifacts/emulator/build.log` 记录 `--config DefaultConfig`、`--num-cores 1`、`make complete`/`rc=0`；运行时 marker 为 `Core  0's Commit SHA is: 2e148b41d5, dirty: 0`
- RTL 根因证据：`src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:294-305,350-364`、`src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:1271-1304`、`src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala:71-93,104-112` @ `2e148b41d5`；上游修复 `280b54bda8fbe9a0c544ecdec9a576371b6c1150`（`fix(CSR): prevent LCOFIP loss during CSR RMW (#6522)`）
- 判定依据：精确 RTL/配置/核数匹配、原始失败签名逐项复现、AI 语义复核为有效 RTL bug、波形一致性 `consistent`（high）、规范分析 `violation`（high）

## RISC-V 规范分析
已完成规范分析，总体判定 `violation`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

- Volume II v20260120 §14.1（手册第 148 页 / PDF 第 155 页）：`OF` 在对应 `hpmcounter` 溢出时置 1 并保持到软件写入；本次 `Mhpmevent11.regOut_OF` 在 cycle 43594 置 1 并保持，sticky OF 行为符合规范。
- Volume II §14.2（手册第 149 页 / PDF 第 156 页）：`OF=0` 的计数器溢出必须产生 count-overflow interrupt request，该请求对应 `mip/mie/sip/sie` bit 13；`OF` 置位后最终设置 `LCOFIP`；`OF=1` 时不再产生请求。本次溢出已产生 `lcofiReq=1`，但被同拍 CSR RMW 的 stale 写回清除，`OF=1` 后又无法重发，`LCOFIP` 永久为 0，构成违背。规范允许 “eventually” 的延迟，但不允许已产生请求永久丢失。
- Volume II §3.1（手册第 45 页 / PDF 第 52 页）：`mip.LCOFIP` 应反映由 `mhpmeventn.OF` 置位产生的 local-counter-overflow 请求；本次 `mhpmevent11.OF=1` 而 `mip=0x0`（NEMU 期望 `0x2000`）。
- Volume II §12.1（手册第 118 页 / PDF 第 125 页）：`sip.LCOFIP` 为同一 pending 状态，同样应反映该请求；共享状态被清 0 导致 supervisor 视图也丢失。

## 波形分析
使用 wavekit 0.8.3 对完整波形执行分析，生成 `run/wave/lcofip-lost-poc-riscv64-xs_window.vcd`（cycles `43450..43599`，time `86900..87198`，150 cycles，80 个选定信号）、`run/wave/text/lcofip-lost-poc-riscv64-xs_events.txt`、`run/wave/wave_manifest.json`、`report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

- 波形一致性判定：`consistent`（置信度 `high`）。C1-C4 均为 `pass`，C6 `pass`；C5 `trap_mepc_matches_target` 与 C7 `uart_matches_run_result` 为 `unknown`（无 trap、difftest 无 `RESULT:` 自检行），不构成矛盾。
- 目标 PC：`0x8000013e`（`34463073 csrc mip,a2`），在波形 cycles `43592..43597` 以 `commit_v=1` 提交。
- 人工复核：cycle 43593 `mhpmcounters_8.counterAdd=0x10000000000000005`、`toMhpmeventOF=1`、`Mhpmevent11.regOut_OF=0`、`mip.lcofiReq=1`，同拍 `csrc mip,a2` 在 CSR 单元执行；cycle 43594 `Mhpmevent11.regOut_OF=1`、`mip.regOut_LCOFIP=1`、`endpoint.csr.io_bits_mip=0x2000`，同拍 RMW 的 T1 写回 `mip.w_wen=1`、`mip.w_wdata=0x0`；cycle 43595 stale 写回清 `LCOFIP` 为 0，`endpoint.csr.io_bits_mip=0x0`，此后 `OF=1`、`lcofiReq=0` 保持到 cycle 43599，请求永久丢失。
- 完整波形 `run/wave_full/lcofip-lost-poc-riscv64-xs.bin-nemu.vcd`（8,950,419,174 bytes，SHA256 `56c9595d454c8cf0135e5b2ca5bb45429190f4036f7628e4f02e49708423d91d`）仅保留在 workplace，不随交付包发布；交付包包含派生关键窗口 `run/wave/`、事件摘录与 `run/wave/wave_manifest.json`。关键窗口为所选信号派生窗口，不声称通过二进制截断工具从完整 VCD 直接裁剪。

## 已知限制与未验证项
- 独立环境复现：`validation/reproduce.json` 初始状态为 `not_run`，尚未执行脱离原仓库的独立环境验收。
- issue 未显式指定 NUM_CORES；本次按 Makefile 默认 `NUM_CORES=1`、verified DefaultConfig/1-core EMU 与单 Core 0 运行日志采用 1 core。
- 原始附件提供 nexus-am app 的 `src/main.c` 与 `Makefile`，但不含完整 nexus-am 树；`case/programs/src/lcofip-lost-poc-riscv64-xs.s` 由 ELF 反汇编重建，回编译 BIN 逐字节一致，重建 ELF 仅调试/符号/属性元数据不同。
- NEMU 参考库来自 RTL `2e148b41d5` 的 ready-to-run 子模块 `e79a6313ecb0`；库 SHA256 已校验，但 NEMU 二进制内嵌 commit 无法从独立 NEMU 仓库对象验证。
- 完整波形约 8.95 GB，只保留在 workplace 的 `run/wave_full/`；交付包仅包含派生关键窗口与文本摘录。
- `metadata.json` 标明 `has_comments=false`；未抓取 GitHub 评论。
- 规范分析未运行完整合规套件；失败 difftest 与关键窗口对应 `csrc mip,a2` 路径，PoC 的 sip/vsip 路径未在关键窗口单独逐拍追踪，但 RTL 共享同一 LCOFIP pending 状态，结论一致。

## 文件来源
- 原始材料：`case/issue.json`、`case/attachments/issue-6497/`（`metadata.json`、`description.md`、`poc-README.md`、`commit-log.*`、`source/`）、`case/original_logs/`、`case/programs/bin/lcofip-lost-poc-riscv64-xs.bin` 与 `.elf`（来自 `source/lcofip-lost-poc-results.zip`）。
- 程序与源码：详见 `case/programs/programs.json`；`case/programs/disasm/lcofip-lost-poc-riscv64-xs.disasm` 与 `case/programs/src/` 由原始 ELF 生成/重建。
- 运行产物、EMU、参考模型与日志来自本次 xs-repro 运行记录；`run/wave/` 与 `report/wave_analysis*` 由 wavekit 0.8.3 从完整波形派生并补充人工复核，详见 `report/wave_analysis_report.md`。
- RTL 证据：XiangShan `2e148b41d52307bb90d0e7812462dacd90bc8b33` 的 `src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala`、`src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala`、`src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala`；上游修复 `280b54bda8fbe9a0c544ecdec9a576371b6c1150`。
- 规范依据：RISC-V Privileged Architecture v20260120；`report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- `manifest.json`、`SHA256SUMS`、`environment/` 与 `validation/` 由 `xs-repro/scripts/build_delivery_package.py` 生成。
