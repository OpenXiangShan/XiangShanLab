# #7215 [Bug] kunminghu-v2 MemRegCache invalid-entry read after cancelled faulting load — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`f2145ad6dd8cd2568711123c28ea5859ef1a60f6`；CONFIG：`DefaultConfig`；NUM_CORES：`1`
- 参考模型：nemu `de1cb67b1a1d1c946ac0e985b869e04470d1719e`（`artifacts/references/ready-nemu.so`，provenance verified，`commit_verified=false`）
- EMU：`artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-DefaultConfig-c1-tvcd-th16`（SHA256 `0477f631b6aa80601c7fd4b0c7eea3ea909013a70a3a311976e4f42dc653b05c`，commit/config/cores 匹配）
- 运行结果：`repro.bin` 在 `--no-diff` 与 `--diff` 下均触发 `MemRegCache readPorts 4 read a invalid entry`（`RegCacheDataModule.scala:64`）断言；对照 `control_valid_ram.bin` 在 `--no-diff` 下 `HIT GOOD TRAP at pc = 0x80000058`。
- 交付状态：`deliver/issue-7215` 不含完整波形 `run/wave_full/**`；完整性、可移植性与隔离复跑结果见 `validation/`。

## 目录结构
- `case/`：issue 元数据（`issue.json`）、程序四件套（`programs/{bin,elf,disasm,src}`）与 `programs.json`
- `artifacts/`：包内精确匹配 EMU（`emulator/`）与参考模型（`references/ready-nemu.so`）
- `run/`：运行记录与结果（`result.json`、`version.json`、`runs/`）、关键窗口波形与事件文本（`wave/`、`wave/text/`）；完整波形已清理，仅在元数据中保留路径/字节数/SHA256/purged 记录
- `report/`：复现报告（`run_report.md`）、波形分析报告（`wave_analysis_report.md`）、结构化波形结果（`wave_analysis.json`）、复用经验（`repro_lesson.md`）
- `environment/`：版本与依赖记录
- `validation/`：完整性、可移植性与 `/dev/shm` 包副本隔离复跑记录

## 快速校验
```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

## 快速复跑
在包根目录执行（EMU 运行会重新生成完整波形；分析后清理）：

```bash
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-DefaultConfig-c1-tvcd-th16 \
  -i case/programs/bin/repro.bin --no-diff --ram-size=256MB -I 100000 -C 60000 \
  --dump-wave-full --wave-path=repro.bin-nodiff.vcd
```

期望输出：`Assertion failed: MemRegCache readPorts 4 read a invalid entry`，位置 `RegCacheDataModule.scala:64` / `RegCacheDataModule_1.sv:509 assert__assert_4`，随后 `Aborting`（有界参数 `-I 100000 -C 60000`，超时上限 1800 s）。对照运行将 `--no-diff` 改为有效 RAM 程序：

```bash
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-DefaultConfig-c1-tvcd-th16 \
  -i case/programs/bin/control_valid_ram.bin --no-diff --ram-size=256MB -I 100000 -C 60000 \
  --dump-wave-full --wave-path=control_valid_ram.bin-nodiff.vcd
```

期望输出：`Core 0: HIT GOOD TRAP at pc = 0x80000058`（`instrCnt = 28, cycleCnt = 8,443`，退出码 0）。`--diff` 运行将 `--no-diff` 替换为 `--diff artifacts/references/ready-nemu.so`。

## 证据与判定
- `run/runs/repro.bin-nodiff/emu.log`：`Assertion failed: MemRegCache readPorts 4 read a invalid entry`；`RegCacheDataModule.scala:64`；exit 1，outcome `assertion`
- `run/runs/repro.bin-nemu/emu.log`：同一断言；日志确认 difftest 已启用（`The first instruction of core 0 has commited. Difftest enabled.`），无 difftest 分叉后断言中止；exit 1，outcome `assertion`
- `run/runs/control_valid_ram.bin-nodiff/emu.log`：`Core 0: HIT GOOD TRAP at pc = 0x80000058`；exit 0，outcome `good_trap`
- 程序四件套与 SHA256：`case/programs/programs.json`、`run/result.json:programs`；`repro.bin`（`34031331...` / ELF `72562c0c...`）与 `control_valid_ram.bin`（`134d659d...` / ELF `b0c2b5f7...`）重建 BIN 均与保留产物逐字节一致
- 详细分析与判定：`report/run_report.md`；结构化结果：`run/result.json`

## RISC-V 规范分析
未进行 RISC-V 规范分析（本例为内部 RTL 断言失败与微架构缺陷复现，未做 ISA 规范级判定）。

## 波形分析
完整波形在分析期间生成于 `run/wave_full/`，已使用 wavekit `0.8.3` 解析并查询（目标 PC/指令追踪、逐拍 valid/ready/fire、MemRegCache 读写端口与有效位、ROB 写回与 redirect/flush、寄存器源选择）；报告写完后完整波形已清理，原始路径、字节数、SHA256、`complete` 与 `purged/purged_at/purge_reason` 保留在 `run/result.json`、`run/runs/*/result.json`、`run/wave/wave_manifest.json`、`report/wave_analysis.json` 的元数据中，不进入交付包。交付关键窗口波形见 `run/wave/`（`repro.bin-nodiff_window.vcd`、`repro.bin-nemu_window.vcd`、`control_valid_ram.bin-nodiff_window.vcd`）与事件文本 `run/wave/text/`，清单见 `run/wave/wave_manifest.json`。分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`；波形一致性判定 `consistent`（confidence `high`，`contradictions=[]`）。关键因果：8480 `subw` 以 `readRegCache`/`rcIdx=27` 发射，8481 `MemRegCache readPorts 4 addr=11` 且 `v_0..v_11` 全 0，整次运行 MemRegCache 无写入，与 issue 断言文本/端口一致。

## 已知限制与未验证项
- 独立环境复现：由 `scripts/finalize_repro.py` 调用 `scripts/isolated_rerun.py` 在 `/dev/shm` 包副本中执行并写入 `validation/reproduce.json`（收尾前初始状态为 `not_run`，以最终记录为准）。
- 程序来源限制：issue 仅提供汇编源与 linker.ld，未附预编译 ELF/BIN；`case/programs/` 的 BIN/ELF/disasm 均由给定源码与命令隔离重建，重建 BIN 与保留产物逐字节一致。`control_valid_ram.bin` 为本次审计构造的对照程序，不在 issue 原始材料中。
- EMU 配置限制：issue 未给出独立 EMU 的 NUM_CORES；使用共享 verified trace-enabled 变体（`DefaultConfig`、1 core、`EMU_THREADS=16`、`WITH_CHISELDB=1`、`WITH_CONSTANTIN=0`、VCD trace），RTL commit/config/core 数匹配。
- 参考模型限制：NEMU commit 来自 RTL commit 对应 ready-to-run 子模块提交说明与 blob SHA256 关联，二进制内无可读 commit 串，`commit_verified=false`、`provenance_verified=true`。
- 未验证项：仿真实断言中止，未到达 trap CSR（`mcause/mepc/mtval`）更新与 `trap_handler` 执行，也未读出 UART/自检文本；这些架构值未在波形中核对。对照程序的自动目标 PC `0x80000044` 对应 `addi`，其 `lh` 位于 `0x8000004c`。
- 哈希漂移/缺失依赖：以最终 `SHA256SUMS` 与 `validation/` 记录为准。

## 文件来源
- 原始材料：`case/issue.json`、`case/attachments/issue-7215/`（issue 描述、原始汇编源与 linker.ld 等）
- 恢复源码/重建程序：`case/programs/src/repro.s`（来自 issue 原始汇编源，按 `build.sh` 重建）、`case/programs/src/control_valid_ram.s`（审计构造对照，仅改基址）、`case/programs/src/linker.ld`（来自 issue）、`case/programs/src/build.sh`（重建脚本）；四件套 `bin/`、`elf/`、`disasm/`、`src/` 均按同 stem 配对
- 包内运行产物：`artifacts/emulator/`（精确匹配 EMU、build.log、commit/config 证据）、`artifacts/references/ready-nemu.so`
- 生成元数据：`case/programs/programs.json`、`run/result.json`、`run/version.json`、`run/runs/*/`、`run/wave/wave_manifest.json`、`report/wave_analysis.{md,json}`、`report/run_report.md`、`report/repro_lesson.md`、`manifest.json`、`SHA256SUMS`、`environment/*.json`、`validation/*.json`
