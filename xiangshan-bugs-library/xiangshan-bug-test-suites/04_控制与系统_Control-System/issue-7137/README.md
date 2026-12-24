# #7137 [Bug][Trigger] Sdtrig mcontrol6 truncates PC/vaddr/tdata2 to VAddrBits (50b) and zero-extends 46b vs 60b in MemTrigger.highBitsEq — 交付说明

## 结论

- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`；`issue_validity=valid`；`semantic_verdict=matches_issue`
- RTL commit：`015cc225bb165353b4deab0673ba0fbfe4643587`；CONFIG：`DefaultConfig`；NUM_CORES：`1`；EMU：`matched`（`artifacts/emulator/emu-015cc225bb165353b4deab0673ba0fbfe4643587`，SHA256 `17f5d748fbce1776b2f74b4b676b28a2f4582c905c17c1cac41b587f2673f5b6`）
- 参考模型：`selfcheck`（`--no-diff`，UART `RESULT` 自检；未使用外部 Spike/NEMU 参考库）
- 核心 bug：`TriggerCmp`（`Trigger.scala:239-249`）只比较 `VAddrBits=50` 位的 `vaddr`/`tdata2` 切片，`BaseTriggerIO.fromLoadStore.vaddr` 为 `UInt(VAddrBits.W)` 且 `LoadUnit.scala:1158` 把 64 位 `triggerVa` 送入该端口，`Debug.scala` 的 `highBitsEq`/`DcacheLineBitsEq` 也按 `VAddrBits` 切片；结果 mcontrol6 地址匹配在 `tdata2` 高 bits[63:50] 非零时 EQ 发生 50 位别名、GE/LT 在 `tdata2>=2^50` 时反相，导致断点异常错误触发或遗漏。
- 规范分析：`violation`（RISC-V Debug Specification v1.0 §5.7.12，置信度 `high`）；波形一致性：`consistent`（置信度 `high`）

## 目录结构

- `case/`：原始 issue 描述/元数据/附件（`case/attachments/issue-7137/`）、`case/issue.json`、构造程序四件套（`case/programs/bin|elf|disasm|src/`）与 `case/programs/programs.json`
- `artifacts/`：包内精确匹配 EMU 二进制、构建日志与 commit/config 证据（`artifacts/emulator/`）；无需外部参考库
- `run/`：运行版本与结果（`run/version.json`、`run/result.json`）、每次运行记录（`run/runs/`）、完整波形清理元数据与派生关键窗口（`run/wave/`）
- `report/`：复现报告 `report/run_report.md`、RISC-V 规范分析 `report/spec_analysis_report.md`/`spec_analysis.json`、波形分析 `report/wave_analysis_report.md`/`wave_analysis.json`、可选 `report/repro_lesson.md`
- `environment/`：记录运行环境与依赖的主机/包信息（`environment/versions.json`、`dependencies.json`）
- `validation/`：完整性、可移植性与独立环境复跑记录（`validation/integrity.json`、`portability.json`、`reproduce.json`）

## 快速校验

```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

`manifest.json` 与 `SHA256SUMS` 由打包工具生成，不包含 `run/wave_full/**`；若存在/生成完整波形仅用于本地分析，不进入交付。

## 快速复跑

在包根目录执行（使用相对路径，需可写当前目录；完整波形约 2.44 GB，分析后请清理）：

```bash
mkdir -p run/wave_full
artifacts/emulator/emu-015cc225bb165353b4deab0673ba0fbfe4643587 \
  -i case/programs/bin/repro_mcontrol6_width.bin \
  --no-diff --ram-size=256MB -I 100000 -C 60000 \
  --dump-wave-full \
  --wave-path=run/wave_full/repro_mcontrol6_width.bin-selfcheck.vcd
```

期望输出签名：

```text
RESULT: T0=1 T1=1 T2=0 T3=1 TRAPS=0000000000000003 BUG_REPRODUCED
```

终态应为 `HIT GOOD TRAP at pc = 0x80000640`；程序自检匹配 `^RESULT: .* BUG_REPRODUCED$` 且 outcome 为 `good_trap`。周期上限 `-C 60000`、指令上限 `-I 100000`，运行超时记录为 3600 s（本次实际 39.754 s，exit_code=0）。本次运行的完整环境与独立复跑记录见 `validation/reproduce.json`。

## 证据与判定

- 运行 ID：`repro_mcontrol6_width.bin-selfcheck`；日志 `run/runs/repro_mcontrol6_width.bin-selfcheck/emu.log`（L1 为 UART `RESULT` 行，L29896 为 `Core  0's Commit SHA is: 015cc225bb, dirty: 0`，L29899 为 `HIT GOOD TRAP at pc = 0x80000640`，L29900 为 `instrCnt = 1,067, cycleCnt = 12,096, IPC = 0.088211`）
- 判定依据：对 EA=0x80001000 的 probe load，规范要求 T0(EQ, tdata2=0x80001000)=1、T1(GE, tdata2=2^50)=0、T2(LT, tdata2=2^50)=1、T3(EQ, tdata2=0x00f0000080001000)=0；实际输出 `T0=1 T1=1 T2=0 T3=1 TRAPS=3`，T1/T3 偷触发、T2 漏触发，与 issue 描述的 50 位截断一致；RTL 源码 `Trigger.scala:239-249`、`Debug.scala` `BaseTriggerIO`/`highBitsEq`、`LoadUnit.scala:1158` 给出机制
- 详细报告：`report/run_report.md`；结构化记录：`run/result.json`、`run/version.json`；反汇编：`case/programs/disasm/repro_mcontrol6_width.disasm`（目标 `0x80000254: ld x7,0(x24)`，机器码 `000c3383`）

## RISC-V 规范分析

已核验官方最新 `The RISC-V Debug Specification, edition v1.0`（PDF `https://docs.riscv.org/reference/debug/v1.0/_attachments/riscv-debug-specification.pdf`，SHA256 `ce2787b25233a6109c9bc767b2bc497798148b721390f72fb9b48ff0ed986fc8`；`/xs-riscv-manual` 覆盖 ISA 卷 v20260120，不含 Debug Specification，因此直接使用官方 v1.0 PDF 并记录版本/章节/印刷页/PDF 页）。总体判定 `violation`（置信度 `high`），涉及 §5.7.12 Match Control Type 6 (mcontrol6 at 0x7a1)（章节标题印刷页 78 / PDF 页 83；`select` 字段印刷页 80 / PDF 页 85；`match` 字段与 XLEN 比较规则印刷页 83 / PDF 页 88）及 §5.7.3 Trigger Data 2 (tdata2 at 0x7a2)（印刷页 68 / PDF 页 73）；issue 文本引用的 “Section 5.7.13” 在 v1.0 中实际为 §5.7.12。详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析

完整波形在分析期间生成于 `run/wave_full/repro_mcontrol6_width.bin-selfcheck.vcd`（2,442,176,373 bytes，SHA256 `1739d29956724e7e96e53bbd62731de29334475ed385178bac8535d2015eea26`，complete=true），已用 wavekit 0.8.3 按 `TOP.clock` 上升沿分析，随后清理完整波形并在 `run/result.json`、`run/runs/.../result.json`、`run/wave/wave_manifest.json`、`report/wave_analysis.json` 保留路径、字节数、SHA256、`complete` 与 `purged`/`purged_at`/`purge_reason` 元数据；完整波形不进入交付。交付的关键窗口与文本摘录在 `run/wave/`（`run/wave/repro_mcontrol6_width.bin-selfcheck_window.vcd`，cycles 8316..9340，time 16632..18680，40 个信号；`run/wave/text/repro_mcontrol6_width.bin-selfcheck_events.txt`），清单见 `run/wave/wave_manifest.json`。分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`；`bug_consistency.verdict=consistent`（置信度 `high`）。目标 PC `0x80000254` 的 trap 快照（cycle 8689，`mcause=0x3`、`mepc=0x80000254`、`mtval=0x80001000`）、T0/T3 trap（8466/8988）与 T2 无 trap 快照、UART RESULT（cycle 12151）与日志一致，人工复核将自动 C6 由 `unknown` 改为 `pass` 并补充 C8-C11。

## 已知限制与未验证项

- 输入 issue 只提供 To Reproduce 描述与 `case/attachments/issue-7137/` 中的描述材料，没有原始 BIN/ELF；`case/programs/elf/repro_mcontrol6_width.elf` 是由构造源码重建的 `reconstructed` ELF，不声称与不存在的原始 ELF 一致。
- issue 未明确给出 CONFIG/NUM_CORES 与参考模型日志；使用共享 verified 索引中 commit/config/core 精确匹配的 015cc225bb DefaultConfig 1-core trace-enabled EMU（threads=16，trace=vcd，difftest/chiseldb 编入但运行时 `--no-diff`），并以 UART 自检裁决，未运行外部 Spike/NEMU 参考库。
- issue 描述使用 S 态 `s=1` 配置；本程序在 M 态以 `M=1`、`LOAD=1`、`mstatus.MIE=1` 触发同一 `TriggerCmp`/`BaseTriggerIO` 50 位比较路径，未覆盖 S 态触发路径；也未覆盖 issue 提到的 PC/execute 触发、向量 `highBitsEq` 46 位 vs 60 位、NAPOT、select=1 数据匹配、chain 与其他 trigger 类型。
- 规范核验基于 RISC-V Debug Specification v1.0（标量 load 地址匹配 select=0 的 EQ/GE/LT 宽度规则）。
- 只运行一个程序、一次运行、单核配置；关键窗口不含 TriggerCmp/trigger 内部信号，机制结论结合 RTL 源码与 T0-T3 行为差异得出；完整波形未随包交付，仅保留清理元数据；独立环境复跑由收尾在 `/dev/shm` 包副本执行，结果以 `validation/reproduce.json` 为准。

## 文件来源

- 原始 issue 材料：`case/attachments/issue-7137/`（`description.md` 等）与 `case/issue.json`
- 构造/生成程序：`case/programs/src/repro_mcontrol6_width.s`、`link.ld`、`build.sh` 为基于 issue 描述构造的可回编译源码；`case/programs/{bin,elf,disasm}/repro_mcontrol6_width.*` 由该源码重建并逐字节自检（见 `case/programs/programs.json`）
- 包内 EMU：`artifacts/emulator/emu-015cc225bb165353b4deab0673ba0fbfe4643587`、`build.log`、`local_index.json`，从共享 verified 索引复制，未修改共享输入或构建目录
- 运行与分析产物：`run/`、`report/`；打包生成的元数据：`manifest.json`、`SHA256SUMS`、`environment/`、`validation/`
