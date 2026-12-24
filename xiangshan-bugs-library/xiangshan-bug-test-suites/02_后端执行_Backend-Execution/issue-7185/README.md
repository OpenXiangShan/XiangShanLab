# #7185 BranchUnit: hardcoded backend fault flags and missing hasBackendFault redirect gate truncate upper bits of epc/tval/htval — 交付说明

## 结论

`reproduced=true`，`is_rtl_bug=true`，`deliver=true`。在精确匹配 kunminghu-v2 RTL commit `be04022a013780b1c6d81b6dfff0cc9804aa7dd2`、配置 `DefaultConfig`、1 核的 trace-enabled EMU 上实际运行 `--no-diff` 自检程序 `branchunit_fault_selfcheck.bin`：退出码 1、`HIT BAD TRAP at pc = 0x80000320`（instrCnt=306, cycleCnt=10,959），失败掩码 `s2=2`（仅 Case 2）。波形与 RTL 分析确认 `BranchUnit.scala:53,65-67` 未检查完整 branch target 的指令地址错误、`redirect.valid` 仅由 mispredict 门控；warm-BPU 预测命中时完整 64 位目标 `0xfffffffffffffc00` 未进入 `TrapTvalMod`，截断 PC 经 `CSREvent.genTrapVA` 零扩展，实际记录 `scause=0x14, sepc=0x3fffffffc00, stval=0x3fffffffc00, htval=0x1ffffffffff00`（期望 `sepc=stval=0xfffffffffffffc00, htval=0x3fffffffffffff00`）。参考模型为 `selfcheck`（无外部 Spike/NEMU）。详细判定见 `report/run_report.md` 与 `run/result.json`。

## 目录结构

- `case/`：issue 元数据与描述快照（`case/issue.json`）、附件（`case/attachments/issue-7185-gist/`，含 `repro_branchunit.S`、`link.ld`、`fix.diff`）、程序四件套 `case/programs/{bin,elf,disasm,src}/branchunit_fault_selfcheck.*` 与 `case/programs/programs.json`。
- `artifacts/emulator/`：精确匹配 EMU 二进制与构建证据（`metadata.json`、`local_index.json`、`build.log`、`commit.txt`、`submodules.txt`、`difftest_profile.json`、`emu.sha256`），共享构建目录只读使用。
- `run/`：`result.json`、`version.json`、一次运行记录 `run/runs/branchunit_fault_selfcheck-selfcheck/`，以及派生关键窗口与事件文本 `run/wave/`（含 `wave_manifest.json`）；完整波形已按流程清理并保留元数据。
- `report/`：`run_report.md`、`spec_analysis_report.md`、`spec_analysis.json`、`wave_analysis_report.md`、`wave_analysis.json`、`repro_lesson.md`。
- `environment/`、`validation/`、`manifest.json`、`SHA256SUMS`：收尾生成的版本/依赖、完整性与可移植性/独立复跑记录。

## 快速校验

在包根目录执行：

```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

交付严格校验（收尾后对交付副本执行）：

```bash
python3 <xs-repro-skill-dir>/scripts/finalize_repro.py --check .
```

## 快速复跑

在包根目录执行（约 33 秒，须用 trace-enabled EMU 生成完整波形，`--no-diff` 自检）：

```bash
artifacts/emulator/emu-be04022a013780b1c6d81b6dfff0cc9804aa7dd2 \
  -i case/programs/bin/branchunit_fault_selfcheck.bin \
  --no-diff -C 200000 --dump-wave-full \
  --wave-path=run/wave_full/branchunit_fault_selfcheck-selfcheck.vcd
```

期望结果：退出码 1，日志 `Core 0: HIT BAD TRAP at pc = 0x80000320`，`Core-0 instrCnt = 306, cycleCnt = 10,959`；程序自检失败掩码 `s2=2`（仅 Case 2），Case 2 记录 `scause=0x14, sepc=0x3fffffffc00, stval=0x3fffffffc00, htval=0x1ffffffffff00`；Case 4/5 及 kmhv2 下被 RedirectGenerator 重算修正的 Case 1/3 为正确值。运行命令行与环境见 `run/runs/branchunit_fault_selfcheck-selfcheck/`；完整波形约 2.2 GB，分析后已清理。

## 证据与判定

- 运行记录：`run/runs/branchunit_fault_selfcheck-selfcheck/emu.log` 与 `result.json`；日志包含 `Core  0's Commit SHA is: be04022a01, dirty: 0`、`Core 0: HIT BAD TRAP at pc = 0x80000320`、`Core-0 instrCnt = 306, cycleCnt = 10,959`。
- 反汇编：`case/programs/disasm/branchunit_fault_selfcheck.disasm`；通过分支 `0x80000328: li a0,0` / `0x8000032c: .word 0x0005006b`，失败分支 `0x8000031c: addi a0,s2,8` / `0x80000320: .word 0x0005006b`。
- 波形关键证据：`report/wave_analysis_report.md` 与 `report/wave_analysis.json`。关键窗口 cycles 8918..10721 内观测到目标 PC `0x404` 与 Case 2 trap CSR 更新 `scause=0x14, sepc=0x3fffffffc00, stval=0x3fffffffc00, htval=0x1ffffffffff00`（cycle 9266），并观测到完整值对照（如 cycle 9089 `sepc=stval=0xfffffffffffffc00, htval=0x3fffffffffffff00`）；C1/C2/C4/C5/C6 pass，C3/C7 unknown。
- RTL 根因：`BranchUnit.scala:53` `redirect.valid := io.out.valid && dataModule.io.mispredict`、`:65-67` 硬编码 `backendIAF/IPF/IGPF := false.B`；`:37-45,64` 截断 pc；对比 `JumpUnit.scala:35-49` 在 jumpTarget 上做 check*Fault 并以 `(needRedirect || hasBackendFault)` 门控。`TrapTvalMod.scala:27-48` tval 仅在 hasBackendFault 时更新；`CSREvent.scala:76-116` 对 Sv39x4/Sv48x4 零扩展。kmhv2 `RedirectGenerator.scala:36-44` 对 EXU redirect 重算 fullTarget fault flags，修正 Case1/3；v3 `266718a7` 无此块。修复 diff 在 `case/attachments/issue-7185-gist/fix.diff`（未运行）。
- 判定与语义复核详见 `report/run_report.md`、`report/wave_analysis_report.md` 与 `run/result.json`；完整校验记录见 `validation/reproduce.json`。

## RISC-V 规范分析

规范判定 `overall_verdict=violation`（高置信度），基于 `/xs-riscv-manual` 已核验最新正式版 Privileged Architecture v20260120：§12.1.7 sepc、§12.1.9 stval、§15.2.8 htval、§15.5.2 Guest-Page Faults、§12.4.1/§12.5.1 Sv39/Sv48 canonical 地址规则。完整目标 `0xfffffffffffffc00` 是合法 canonical 虚拟地址，硬件截断为零扩展值是规范违例。详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析

运行在 `run/wave_full/` 采集完整 VCD 波形（2,209,385,821 字节，SHA256 `c7fa988d3a9fef325d31050958c311192c3aa119c203faed72705932051aa983`，`complete=true`），使用 wavekit 0.8.3 分析生成 `run/wave/` 派生关键窗口与事件文本后已清理完整波形，路径、字节数、SHA256、`complete` 及 `purged`/`purged_at`/`purge_reason` 元数据保留在 `run/result.json`、各 run `result.json`、`run/wave/wave_manifest.json` 与 `report/wave_analysis.json` 中。波形一致性判定 `bug_consistency.verdict=consistent`（confidence `high`），无矛盾项，详见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`；交付包仅包含 `run/wave/` 关键窗口，永不包含 `run/wave_full/**`。

## 已知限制与未验证项

- Issue 仅提供 gist 的 `.S` 与 `link.ld` 源码（以及 Verilator 构建日志片段），未提供原始 BIN/ELF；包内 `branchunit_fault_selfcheck.{bin,elf,disasm}` 由适配后的 `.s` 构建，四件套 SHA256 见 `case/programs/programs.json`，不声称与不可得的原始二进制一致。适配仅改变终止方式（tohost → 固定 `.word 0x0005006b` TRAP）和失败码聚合（s2 5-bit 掩码，a0=s2+8>=9 → BAD TRAP），五个 case 的架构 CSR 期望核对不变。
- 本次为 `--no-diff` selfcheck，不使用 Spike/NEMU 参考库；issue 表格称 kmhv2 下 Case 1/3 也失败，但本包在精确 commit 实测仅 Case 2 失败，原因已核对为 kmhv2 `RedirectGenerator.scala:36-44` 的 fullTarget back-end fault 重算修正了 mispredict Case 1/3，而 v3 commit `266718a7` 无此重算块，与 issue 的 v3 表格一致；核心 BranchUnit 缺陷仍被 Case 2 运行时复现。
- 修复版 RTL（issue gist `fix.diff` 描述）未在本包运行；未运行 kunminghu-v3 commit `266718a739ffcc3472c3ecf0d9852ec35aa636aa` 的精确 EMU；未获取 issue 评论（metadata `has_comments=false`）。
- 波形 C3（目标 PC 0x404 不在静态反汇编，因为它是复制到 GPA 0x404 的 `ecall` 指令）与 C7（无 UART RESULT 行）记为 `unknown`，不影响一致性判定。
- 独立环境复跑状态：`validation/reproduce.json`（收尾生成）。

## 文件来源

- issue 输入：只读输入目录 `2026_issue/global_issue/kmhv2/issue-7185/` 的 `metadata.json`、`description.md`、`source/program-01.scala`、`source/program-02.txt`；快照与附件整理于 `case/issue.json` 与 `case/attachments/issue-7185-gist/`（`repro_branchunit.S`、`link.ld`、`fix.diff`）。
- 程序：`case/programs/src/branchunit_fault_selfcheck.s`（由 gist `repro_branchunit.S` 适配，说明见文件头与 `programs.json`）、`src/link.ld`、`src/build.sh`；四件套 `case/programs/{bin,elf,disasm,src}/branchunit_fault_selfcheck.*` 及哈希记录在 `case/programs/programs.json` 与 `run/result.json:programs`。
- EMU：来自共享只读 `artifacts/emu/` 精确匹配 trace-enabled EMU（commit `be04022a013780b1c6d81b6dfff0cc9804aa7dd2`、`DefaultConfig`、`NUM_CORES=1`、`EMU_THREADS=8`、VCD），复制/记录元数据于 `artifacts/emulator/`；未修改共享索引与构建目录。
- RTL 源码引用来自 commit `be04022a013780b1c6d81b6dfff0cc9804aa7dd2` 的 BranchUnit/JumpUnit/RedirectGenerator/CSREvent/TrapTvalMod/Bundle；规范引用来自官方 RISC-V ISA Manual v20260120。
