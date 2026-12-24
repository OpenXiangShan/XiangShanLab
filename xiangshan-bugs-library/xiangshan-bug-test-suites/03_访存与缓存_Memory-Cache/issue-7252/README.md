# #7252 Cacheable load to non-matching address falsely triggers mcontrol6 Breakpoint exception (mtval != tdata2) on kunminghu-v2 — 交付说明

## 结论

- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`f2145ad6dd8cd2568711123c28ea5859ef1a60f6`；CONFIG：`DefaultConfig`；NUM_CORES：`1`
- 参考模型：NEMU（ready-to-run，`artifacts/references/ready-nemu.so`，sha256 `377727a6fa50e243c491e0e03f9a5706b117ae947c23f9d79e1b106b556f8a20`）；EMU：`artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-DefaultConfig-c1-tvcd-th16`（sha256 `0477f631b6aa80601c7fd4b0c7eea3ea909013a70a3a311976e4f42dc653b05c`）
- 核心问题：LoadUnit 的 mcontrol6 load 地址触发比较无条件使用 TLB 最近一次请求遗留的 `resp.triggerVa`，而 fast replay 路径（`s0_tlb_valid=0`）不重新请求 TLB；victim_ld（pc=0x800000a4，VA=0x80090000）因 dcache bank conflict 重放时复用了更年轻 load 的 triggerVa=0x80091000，被误判命中并提交 Breakpoint（mepc=0x800000a4、mtval=0x80090000）。

## 目录结构

- `case/`：原始 issue 附件（`case/attachments/issue-7252/`）、`case/issue.json`、程序四件套（`case/programs/{bin,elf,disasm,src}/`）、`case/programs/programs.json`
- `artifacts/`：包内精确匹配 EMU（`artifacts/emulator/`，含 `build.log`、`commit.txt`、`difftest_profile.json`、`submodules.txt`、`local_index.json`）与参考模型（`artifacts/references/ready-nemu.so`）
- `run/`：`run/version.json`、`run/result.json`、每 run 记录（`run/runs/<run>/{command,environment,result}.json` 与 `emu.log`）、关键窗口（`run/wave/`，含 `wave_manifest.json` 与 `text/`）；`run/wave_full/` 完整波形已按策略清理并保留清理元数据
- `report/`：`report/run_report.md`、`report/spec_analysis_report.md`、`report/spec_analysis.json`、`report/wave_analysis_report.md`、`report/wave_analysis.json`、`report/repro_lesson.md`
- `environment/`：打包时生成的版本与依赖记录（`versions.json`、`dependencies.json`）
- `validation/`：完整性、可移植性与隔离复跑记录（`integrity.json`、`portability.json`、`reproduce.json`）

## 快速校验

```bash
sha256sum -c SHA256SUMS
python3 <skill-dir>/scripts/build_delivery_package.py --check .
python3 <skill-dir>/scripts/finalize_repro.py --check .
```

## 快速复跑

在包根目录执行（包内相对路径，不依赖外部工作区）：

```bash
# 主程序 NEMU difftest（复现错误 Breakpoint，退出码 1）
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-DefaultConfig-c1-tvcd-th16 \
  -i case/programs/bin/mcontrol6_spurious_victim_ld.bin \
  --diff artifacts/references/ready-nemu.so -C 30000 \
  --dump-wave-full --wave-path=run/wave_full/mcontrol6_spurious_victim_ld-nemu.vcd

# 主程序 --no-diff 自检（进入 fail_victim_spurious 路径）
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-DefaultConfig-c1-tvcd-th16 \
  -i case/programs/bin/mcontrol6_spurious_victim_ld.bin \
  --no-diff -C 30000 \
  --dump-wave-full --wave-path=run/wave_full/mcontrol6_spurious_victim_ld-nodiff.vcd

# 控制程序 NEMU difftest（0 trap、0 diff，退出码 0）
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-DefaultConfig-c1-tvcd-th16 \
  -i case/programs/bin/ctrl_no_trigger_match.bin \
  --diff artifacts/references/ready-nemu.so -C 30000 \
  --dump-wave-full --wave-path=run/wave_full/ctrl_no_trigger_match-nemu.vcd

# 控制程序 --no-diff（0 trap，退出码 0）
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-DefaultConfig-c1-tvcd-th16 \
  -i case/programs/bin/ctrl_no_trigger_match.bin \
  --no-diff -C 30000 \
  --dump-wave-full --wave-path=run/wave_full/ctrl_no_trigger_match-nodiff.vcd
```

- 期望主程序 NEMU difftest 输出：`exception pc 00000000800000a4 inst 0007b303 cause 0000000000000003`；`mepc different ... right = 0x0000000000000000, wrong = 0x00000000800000a4`、`mtval different ... right = 0x0000000000000000, wrong = 0x0000000080090000`、`mcause different ... right = 0x0000000000000000, wrong = 0x0000000000000003`，随后 `Core 0: ABORT`，退出码 1。
- 期望主程序 `--no-diff` 输出：`Core 0: HIT GOOD TRAP at pc = 0x800000f8`（fail_victim_spurious 路径，退出码 0；自定义 trap 指令忽略 a0，需看终止 PC）。
- 期望控制程序输出：NEMU 与 `--no-diff` 均无 difftest 差异，`Core 0: HIT GOOD TRAP at pc = 0x800000bc`，退出码 0。
- 周期上限：`-C 30000`；本包实测 instrCnt/cycleCnt：主程序 nemu 47/8535、nodiff 56/8581；控制程序 nemu 与 nodiff 均 53/8582。完整波形约 1.68 GB/run，注意磁盘空间。
- 若只需快速验证、不采集完整波形，可去掉 `--dump-wave-full --wave-path=...`；但正式复跑必须保留完整波形采集。

## 证据与判定

- 汇总结果：`run/result.json`（`verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`semantic_verdict=matches_issue`、`deterministic_verdict=reproduced`）。
- NEMU difftest 证据：`run/runs/mcontrol6_spurious_victim_ld-nemu/emu.log:60,184-189`（exception pc 0x800000a4、mcause=3、mepc=0x800000a4、mtval=0x80090000，随后 ABORT）。
- 自检证据：`run/runs/mcontrol6_spurious_victim_ld-nodiff/emu.log:29898-29899` 终止于 fail_victim_spurious 路径 0x800000f8；`run/runs/ctrl_no_trigger_match-{nemu,nodiff}/emu.log` 均在 0x800000bc 正常结束且无差异。
- 详细报告：`report/run_report.md`（含 RTL 机制、波形因果链、规范分析与逐 run 结果）。

## RISC-V 规范分析

已进行，详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。总体判定 `violation`（high confidence）：RISC-V Debug Specification v1.0 Chapter 5（手册第 59 页 / PDF 第 64 页）要求仅条件满足的 trigger match/fire；§5.7.12 mcontrol6 `match=0 (equal)` 要求比较值等于 `tdata2`（第 83 页 / PDF 第 88 页），`load=1` 在 load 地址/数据上触发（第 84 页 / PDF 第 89 页），`action=0` 的 `xepc` 指向匹配指令（§5.2 Table 12 第 60 页 / PDF 第 65 页；timing before 第 74 页 / PDF 第 79 页），`mtval` 为导致触发的访问地址（第 78 页 / PDF 第 83 页）。victim_ld 访问 0x80090000 不等于 tdata2 0x80091000，实际却触发 mcause=3、mepc=0x800000a4、mtval=0x80090000。RISC-V ISA Manual v20260120 已由 `/xs-riscv-manual` 校验为最新正式版（Sdtrig 位于独立 Debug Spec）。

## 波形分析

完整波形在分析期间生成于 `run/wave_full/`，报告写完后已清理，原始路径、字节数和 SHA256 保留在各 JSON 的清理元数据中（`purged=true`、`purged_at`、`purge_reason`）；完整波形不进入交付包。交付关键窗口见 `run/wave/`，波形清单见 `run/wave/wave_manifest.json`，分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`。使用 wavekit 0.8.3 分析全部 4 个 run，`bug_consistency.verdict=consistent`（confidence=high，contradictions=[]）；主程序两个 run 均在 cycle 8585 观察到 `mcause=0x3, mepc=0x800000a4, mtval=0x80090000`，控制程序目标 PC 0x800000bc 被观察到且无 trap CSR 更新。人工深度核对逐周期确认 victim_ld 因 S2 dcache bank conflict 进入 fast replay，S1 使用 TLB 遗留的 triggerVa=0x80091000 误报 breakpoint。

## 已知限制与未验证项

- 独立环境复现：`validation/reproduce.json` 记录 `/dev/shm` 包副本隔离复跑状态（由收尾流程生成）。
- 程序来源：issue 仅提供 `.S` 与 `link.ld`，没有预编译 ELF/BIN；包内两个程序均由 `case/programs/src/build.sh` 从 `.s` 生成（`kind=built`，ELF 标为 `reconstructed`），隔离重建的 BIN 与包内 BIN 逐字节一致，ELF 因构建临时路径字节差异不声称逐字节一致。`ctrl_no_trigger_match.s` 是根据 issue description 从 `program-03.S` 单点改动派生的控制程序（`origin` 为 `constructed/issue-7252/ctrl_no_trigger_match.s`），issue `source/` 未单独提供该文件。
- 配置差异：issue 指定 `DefaultConfig`、1 core、Verilator 5.032 emu、NEMU ready-to-run、GCC 14.2.0；包内共享 EMU 为同一 RTL commit/config/cores 的已验证 trace-enabled 构建，构建选项为 `EMU_THREADS=16`、`EMU_TRACE=1`（VCD）、`WITH_CHISELDB=1`、`WITH_CONSTANTIN=0`；包内程序用 GCC 15.2.0 (xPack) 重新编译，指令地址与 issue 一致。issue 未说明线程数/Constantin 选项，存在构建选项差异。
- 参考模型：`artifacts/references/ready-nemu.so` 从 RTL commit 固定的 `ready-to-run` 子模块 blob 提取，sha256 与 ready-to-run 记录一致；NEMU commit 来自提交信息（`75ef4aed42da43fe6da78e020398c072d3e4a3c5`），库内无独立可读 commit 字符串，故 `commit_verified=false`、`provenance_verified=true`。
- 程序自检终止指令：`.4byte 0x0000006b` 的 rs1=x0，emu 将其报告为 HIT GOOD TRAP；主程序是否失败以终止 PC（0x800000f8 为 fail_victim_spurious，预期通过为 0x80000100）和 NEMU difftest 差异判定，而非仅看 HIT GOOD TRAP 字样。
- 控制程序 cycleCnt=8582，与 issue 描述中的 8580 相差 2 周期；instrCnt=53 且 0 trap、0 diff，不影响复现结论。
- 未测试范围：未运行修复版 RTL 对照（issue 无修复 commit）；未覆盖其他 mcontrol6 match/timing/size 组合、非缓存访问、S/U 模式或 `kunminghu-v3` 对比环境。
- 波形限制：关键窗口为选定信号的派生 VCD，不是完整波形的二进制截断；自动脚本只读取有限 PC/CSR/UART 信号，完整流水线因果链由人工按 `report/run_report.md` 与 `report/wave_analysis.json` 复核。

## 文件来源

- 原始材料：`case/issue.json`、`case/attachments/issue-7252/{description.md,metadata.json,source/program-01.S,program-02.txt,program-03.S,program-04.txt,program-05.txt}`（原样复制，未改动）。
- 恢复/重建程序：`case/programs/src/{link.ld,build.sh,mcontrol6_spurious_victim_ld.s,ctrl_no_trigger_match.s}`；`link.ld` 为 issue `source/program-02.txt` 的精确副本，`mcontrol6_spurious_victim_ld.s` 为 issue `source/program-03.S` 的精确副本，`ctrl_no_trigger_match.s` 为按 description 从 `program-03.S` 单点改动派生的控制程序；`case/programs/{bin,elf,disasm}/` 由 `build.sh` 生成。
- 运行产物：`run/runs/*/{command,environment,result}.json`、`run/runs/*/emu.log`、`run/result.json`、`run/version.json`、`run/wave/*`；完整波形 `run/wave_full/*` 已清理，仅保留元数据。
- 生成元数据：`report/*`（除原始 issue 外均为本包生成）、`environment/*`、`validation/*`、`manifest.json`、`SHA256SUMS`（由打包脚本生成）。
