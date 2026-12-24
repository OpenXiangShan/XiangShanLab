# #7094 LoadQueueRAW: rollback selects a committed load when robIdx wraps — 交付说明

## 结论

`reproduced=true`，`is_rtl_bug=true`，`deliver=true`。在精确匹配 issue RTL commit `3624cdcaa6e8db6f969120fb983d800a2d9005d7`、配置 `KunminghuV2Config`、1 核的 trace-enabled EMU 上，使用 `--diff artifacts/references/ready-nemu.so` 实际运行 `raw-age-wrap.bin`，精确复现 issue 报告的断言签名：`Ftq.sv:5753`、`Ftq.sv:5801`、`Rob.sv:90008` 三条断言，`ABORT at pc = 0x80000228`，`instrCnt = 665`，`cycleCnt = 4,594`，`IPC = 0.144754`，日志 `[ERROR][time=4598]` 打印 `Ftq received a redirect after its commit, check backend or replay`、`deqPtr is older than enqPtr!`、`commPtr is before ifuWbPtr!`。波形与 RTL 分析确认 `LoadQueueRAW.scala:183-188` 仅在 stAddrReadySqPtr 越过 sqIdx 或 cancel 时释放表项、提交不释放，且 `LoadQueueRAW.scala:297-299` 的 `isAfter(load.robIdx, store.robIdx)` 未排除已到达 ROB 头的 load；`RobSize=160` 下 load j 与其后 160 条指令的 store S 发生 robIdx wrap，导致已提交 j 被选为 rollback 目标并触发 commit 后 redirect/断言。详细判定见 `report/run_report.md` 与 `run/result.json`。

## 目录结构

- `case/`：issue 元数据与附件（`case/attachments/issue-7094/`）、程序四件套 `case/programs/{bin,elf,disasm,src}/` 及 `programs.json`。
- `artifacts/emulator/`：精确匹配 EMU 二进制、构建日志 `build.log` 与 `local_index.json`（来自共享只读构建目录，未修改共享索引/构建目录）。
- `artifacts/references/ready-nemu.so`：NEMU difftest 参考库及其版本/来源记录（见 `run/version.json`）。
- `run/`：`result.json`、`version.json`、主程序运行记录 `run/runs/raw-age-wrap.bin-nemu/`、派生的关键窗口与事件文本 `run/wave/`（含 `wave_manifest.json`）；完整波形 `run/wave_full/` 仅用于分析，报告完成后清理并保留元数据，不随交付。
- `report/`：`run_report.md`、`wave_analysis_report.md`、`wave_analysis.json`、`repro_lesson.md`。
- `environment/`、`validation/`、`manifest.json`、`SHA256SUMS`：收尾生成的元数据、依赖、可移植性与完整性校验文件。

## 快速校验

在包根目录执行：

```bash
sha256sum -c SHA256SUMS
python3 "$HOME/.claude/skills/xs-repro/scripts/build_delivery_package.py" --check .
```

收尾后对交付副本执行严格校验：

```bash
python3 "$HOME/.claude/skills/xs-repro/scripts/finalize_repro.py" --check .
```

`manifest.json` 与 `SHA256SUMS` 不包含 `run/wave_full/**`；完整波形清理元数据保留在 `run/result.json`、`run/wave/wave_manifest.json` 与 `report/wave_analysis.json`。

## 快速复跑

在包根目录执行（每次约 4-5 分钟；必须使用 trace-enabled EMU 并将完整波形输出到 `run/wave_full/`）：

```bash
artifacts/emulator/emu-3624cdcaa6e8db6f969120fb983d800a2d9005d7 \
  -i case/programs/bin/raw-age-wrap.bin \
  --diff artifacts/references/ready-nemu.so -C 300000 \
  --dump-wave-full \
  --wave-path=run/wave_full/raw-age-wrap.bin-nemu.vcd
```

期望结果：退出码 1，日志 `Assertion failed at Ftq.sv:5753`、`Ftq.sv:5801`、`Rob.sv:90008`，`Core 0: ABORT at pc = 0x80000228`，`Core-0 instrCnt = 665, cycleCnt = 4,594, IPC = 0.144754`，并在日志末尾 `[ERROR][time=4598]` 打印三条 Ftq/Rob 断言文本。实际运行命令行与环境记录见 `run/runs/raw-age-wrap.bin-nemu/command.json`、`environment.json` 与 `result.json`。

`raw-control.bin` 为 issue 附件提供的对照程序，四件套完整保留但本包未运行；issue 报告其在 `--no-diff` 下预期 `HIT GOOD TRAP at pc = 0x80000308`（cycle 29254）。

## 证据与判定

- 运行记录：`run/runs/raw-age-wrap.bin-nemu/emu.log`（L5 提交标记 `Core  0's Commit SHA is: 3624cdcaa6, dirty: 0`；L10-L12 三断言位置；L14-L15 ABORT PC 与计数；L24-L27 三条断言文本）、`result.json`、`command.json`、`environment.json`。
- 反汇编与源码：`case/programs/disasm/raw-age-wrap.disasm`（目标 PC `0x80000228` 为 `beqz t6,80000314 <loop+0x2c8>`；load j 在 `0x80000080`，store S 在 `0x80000300`）；`case/programs/src/raw-age-wrap.s` 与 `raw-control.s`（同源，control 通过 `-DCONTROL` 令 NVS=2）。
- 波形关键证据：`report/wave_analysis_report.md` 与 `report/wave_analysis.json`。cycle 4644/time 9288 LoadQueueRAW `rollbaclValid_probe`、`allRedirect_1_valid`、`io_rollback_1_valid` 为 1，rollback 目标 `robIdx={flag=1,value=0x3d=61}`、`ftqIdx={flag=1,value=0xc}`、`ftqOffset=0xa`，早于 ROB `deqPtr={flag=1,value=0x90=144}`（`isBefore=true`，已提交）；cycle 4646/time 9292 传播为 ROB/FTQ redirect（同目标，FTQ `commPtr={1,0x17}`，redirect ftqIdx `{1,12}` 在其之前）；cycle 4647-4648 满足 FTQ `ifuWbPtr={1,0xd}` 早于 `commPtr={1,0x19}` 及 ROB `enqPtr={1,0x3d}` 与 `deqPtr={0,0}` 两条断言条件。`emu.log` 的 `[ERROR][time=4598]` 与 VCD cycle 4648/time 9296 为不同计数口径，分别记录。
- RTL 根因：`LoadQueueRAW.scala:183-188` 释放条件不含 commit；`:297-299` `entryNeedCheck` 使用 `isAfter`；`StoreQueue.scala:430-438` `IssuePtrMoveStride=4`（三条 `vsse8.v` 48 个 StoreQueue 表项至少 12 周期）；`Parameters.scala:178` `RobSize=160`；上游修复 `050bbe89bf8024dadd59061e0747428abedd56e4`（`Fixes #7094`）新增 `robHeadPtr`/`olderCommittedVec` 排除已到 ROB 头的 load。
- 判定与语义复核详见 `report/run_report.md`、`report/wave_analysis_report.md` 与 `run/result.json`；完整校验记录见 `validation/reproduce.json`。

## RISC-V 规范分析

本案例为内部 LoadQueueRAW 微架构/断言缺陷，根因与架构可见语义无直接冲突，不需要 RISC-V ISA 规范判定；本包未调用 `/xs-riscv-manual`，不包含 `spec_analysis.json` 或 `spec_analysis_report.md`。

## 波形分析

主程序使用 trace-enabled EMU 在 `run/wave_full/raw-age-wrap.bin-nemu.vcd` 采集完整波形（929,638,716 字节，SHA256 `d8f0bd7199ca36f314c88512244e3f114584dff62e8789fd055d576452628aff`，`complete=true`），以 wavekit 0.8.3 按 `TOP.clock` 上升沿分析并生成关键窗口 `run/wave/raw-age-wrap_window.vcd`（cycles 4206..4648 / time 8412..9296，83 个信号）及事件文本 `run/wave/text/raw-age-wrap_events.txt`。波形分析状态 `pass`，`bug_consistency.verdict=consistent`（置信度 `high`，15 项检查含 C1-C7 与 M1-M8，无矛盾项；C5/C7 因断言中止早于 trap CSR/UART 而标 unknown）。分析/报告完成后清理完整波形，仅在 `run/result.json`、`run/wave/wave_manifest.json`、`report/wave_analysis.json` 中保留路径、字节数、SHA256、`complete` 与 `purged`/`purged_at`/`purge_reason` 元数据；`run/wave_full/**` 不进入交付包、`manifest.json` 或 `SHA256SUMS`。详见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

## 已知限制与未验证项

- issue 仅提供原始 `.s` 与 raw BIN，没有原始 ELF；包内两个 ELF 均由验证过的 `.s`/`build.sh`/`link.ld` 重建并标为 `elf_kind=reconstructed`，重建 BIN 与原始附件 BIN 逐字节一致（见 `case/programs/programs.json`）。
- 本包仅实际运行并验证 `raw-age-wrap.bin` 主程序；`raw-control.bin` 保留四件套但未运行，未做对照程序波形与 `HIT GOOD TRAP` 验证。
- NEMU 参考库 `ready-nemu.so` 的 SHA256 与 `3624cdcaa6` 对应 ready-to-run 子模块 `c5a45bc861b64db88e7048a62f6ed350c75639cf` 中 `riscv64-nemu-interpreter-so` 的 git blob SHA256 一致（`provenance_verified=true`），但二进制内无独立可读 commit 字符串，故 `commit_verified=false`。
- 仿真在 VCD 最后采样 cycle 4648/time 9296 后因 Verilator 断言停止，未到达 trap CSR 更新或 UART 自检输出；C5/C7 因此未验证。
- 窗口 VCD 仅包含 83 个选定/探针信号，未直接捕获 load j 的 sqIdx、StoreQueue 内部逐项条目或 store S 地址就绪事件；相关机制依据捕获的 LoadQueueRAW/StoreQueue 指针与 RTL 源码对应。
- `run/runs/raw-age-wrap.bin-nemu/emu.log` 保留原始仿真输出（含构建环境绝对路径）；所有报告、README、JSON 使用包内相对路径，断言位置在结构化记录中归一化为 `<file>.sv:<line>`。
- 修复提交 `050bbe89bf8024dadd59061e0747428abedd56e4` 未在本包运行，修复差异来自本地 git diff 核对。

## 文件来源

- issue 元数据与附件：`case/attachments/issue-7094/`（`description.md`、`metadata.json`、`source/raw-age-wrap.zip` 及复制出的源码/说明文件）；原始 BIN 与 `case/programs/bin/*.bin` 逐字节一致。
- 程序源码与重建：`case/programs/src/*.s`、`build.sh`、`link.ld` 来自 issue 附件并经逐字节重建验证；重建 ELF 标为 reconstructed，SHA256 记录于 `case/programs/programs.json` 与 `run/result.json:programs`。
- EMU：来自项目共享只读 `artifacts/legacy-build/` 的精确匹配 trace-enabled EMU，记录复制于 `artifacts/emulator/`；未修改共享索引与构建目录。
- 参考模型：`artifacts/references/ready-nemu.so` 来自 `3624cdcaa6` 对应的 ready-to-run 子模块；来源与校验信息见 `run/version.json`。
- RTL 源码引用来自 commit `3624cdcaa6e8db6f969120fb983d800a2d9005d7` 的 `LoadQueueRAW.scala`、`StoreQueue.scala`、`LoadQueue.scala`、`Parameters.scala`、`NewFtq.scala`、`Rob.scala` 与 `CircularQueuePtr.scala`。
