# #7308 MMU: sinval.vma drops retried iTLB port 2 miss in PTWFilter and deadlocks the core — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`；`semantic_verdict=matches_issue`
- RTL commit：`f2145ad6dd8cd2568711123c28ea5859ef1a60f6`；CONFIG：`KunminghuV2Config`；NUM_CORES：`1`
- 参考模型：`nemu`；EMU：`artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0`（SHA256 `a753b1818a720461098ccc2916c4f8204311b8d06a2ab801c67f4f870ac63346`）
- 核心结论：跨页非缓存取指在 iTLB port 2 的 miss 请求被 `sinval.vma` 的延迟 `flush_mmu` 同拍重试时，PTWFilter 用陈旧的 `tlb_req(2).valid` 去重将其丢弃且 flush 不清理该 valid，导致 iTLB 永久保持 `miss_v=1`/`miss_req_v=0`、无 PTW 响应，IFU 卡在 `m_tlbResp` 并令核心永久死锁。

## 目录结构
- `case/`：原始 issue 元数据、附件（`case/attachments/issue-7308/`）、三个程序及四件套（`case/programs/{bin,elf,disasm,src}/`）与 `programs.json`
- `artifacts/`：包内 EMU（`artifacts/emulator/`）与参考模型（`artifacts/references/ready-nemu.so`）
- `run/`：四次运行记录（`run/runs/`）、版本记录（`run/version.json`）、结果（`run/result.json`）、派生关键窗口与清单（`run/wave/`）、完整波形（分析后已清理，元数据保留）
- `report/`：复现报告 `report/run_report.md`、波形分析 `report/wave_analysis_report.md` / `report/wave_analysis.json`
- `environment/`：版本与依赖记录
- `validation/`：完整性、可移植性与独立复跑记录

## 快速校验
```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

## 快速复跑
```bash
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0 -i case/programs/bin/sinval-port2-deadlock.bin --diff artifacts/references/ready-nemu.so --ram-size=256MB -I 100000 -C 30000 --dump-wave-full --wave-path=run/wave_full/sinval-port2-deadlock.bin-nemu.vcd
```
期望输出：`No instruction of core 0 commits for 15000 cycles, maybe get stuck`，随后 `Core 0: ABORT at pc = 0x800000cc`（instrCnt 5,146，cycleCnt 21,592）；超时/周期上限：`-C 30000`、`-I 100000`。

无 difftest 对照复跑：
```bash
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0 -i case/programs/bin/sinval-port2-deadlock.bin --no-diff --ram-size=256MB -I 100000 -C 30000 --dump-wave-full --wave-path=run/wave_full/sinval-port2-deadlock.bin-nodiff.vcd
```
期望输出：`Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x800000cc`（instrCnt 5,146，cycleCnt 30,000）。

正常对照复跑（两个对照均 PASS 并 good trap）：
```bash
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0 -i case/programs/bin/control-pma.bin --diff artifacts/references/ready-nemu.so --ram-size=256MB -I 100000 -C 30000 --dump-wave-full --wave-path=run/wave_full/control-pma.bin-nemu.vcd
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0 -i case/programs/bin/control-delay50.bin --diff artifacts/references/ready-nemu.so --ram-size=256MB -I 100000 -C 30000 --dump-wave-full --wave-path=run/wave_full/control-delay50.bin-nemu.vcd
```
期望输出：`PASS`，`Core 0: HIT GOOD TRAP at pc = 0x800003d8`，instrCnt 5,203，cycleCnt 分别为 7,065 / 7,133。

## 证据与判定
- 主运行（NEMU difftest）：`run/runs/sinval-port2-deadlock.bin-nemu/emu.log` L9 stuck、L187 `ABORT at pc = 0x800000cc`、L188 `instrCnt = 5,146, cycleCnt = 21,592`。
- 主运行（`--no-diff`）：`run/runs/sinval-port2-deadlock.bin-nodiff/emu.log` L27922 `EXCEEDING CYCLE/INSTR LIMIT at pc = 0x800000cc`、L27923 `instrCnt = 5,146, cycleCnt = 30,000`。
- 对照：`run/runs/control-pma.bin-nemu/emu.log`（L1 `PASS`、L27925 good trap、L27926 instrCnt 5,203 / cycleCnt 7,065）；`run/runs/control-delay50.bin-nemu/emu.log`（L1 `PASS`、L27925 good trap、L27926 instrCnt 5,203 / cycleCnt 7,133）。
- 详细报告：`report/run_report.md`；结构化结果：`run/result.json`；版本与来源：`run/version.json`。

## RISC-V 规范分析
未进行 RISC-V 规范分析。本 issue 为内部微架构死锁，复现判定与根因不依赖规范条文。

## 波形分析
四个运行均采集完整波形于 `run/wave_full/`（主 run 3,986,677,554 B、nodiff 5,392,589,990 B、control-pma 1,576,554,656 B、control-delay50 1,588,080,746 B），使用 wavekit 0.8.3（时钟 `TOP.clock`，posedge 采样）完成分析；报告写完后完整波形已清理，原始路径、字节数和 SHA256 保留在 `report/wave_analysis.json`、`run/wave/wave_manifest.json`、`run/result.json` 的清理元数据中。交付关键窗口见 `run/wave/`（四份 `*_window.vcd` 与 `wave_manifest.json`），分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`；波形一致性判定 `consistent`（`confidence=high`，`status=pass`）。波形证实死锁链为 cycle 6632 IFU MMIO 重翻译 port 2 请求 → 6633 miss → 6634 `flush_mmu` 同拍重试被 PTWFilter 丢弃 → 6635 起 `miss_v=1`/`miss_req_v=0` 且无 VPN `0x80021` PTW 响应，IFU 停在 `m_tlbResp`、ROB 停止提交；日志 `0x800000cc` 为 ROB lane 1 陈旧调试值，`difftest_trap_hasTrap=0` 全程。

## 已知限制与未验证项
- 独立环境复现：`validation/reproduce.json` 状态由收尾流程生成。
- 构建选项差异：本包使用同 RTL commit/config/core 数的共享 verified EMU 变体（`EMU_THREADS=0`、VCD trace、`WITH_CONSTANTIN=0`）；issue 描述为 `EMU_THREADS=8`、FST、`WITH_CONSTANTIN=1`。RTL commit、CONFIG、NUM_CORES 精确匹配。
- 参考模型：`ready-nemu.so` 来自 ready-to-run 子模块 blob 关联（`provenance_verified=true`），二进制内无可读 commit 字符串，`commit_verified=false`。
- 重建程序：原始附件仅提供 raw BIN 与共享汇编源，无 ELF；包内三个 ELF/disasm 由验证过的 `.s` 重建（`elf_kind=reconstructed`），重建 BIN 与原始附件 BIN 逐字节一致。
- 哈希漂移：`manifest.json`、`SHA256SUMS` 与 `validation/integrity.json` 由收尾流程重新生成；完整波形已按政策清理。
- 规范分析未进行；完整波形分析基于关键控制/数据信号，未读取全部网表信号。

## 文件来源
- 原始材料：`case/issue.json`、`case/attachments/issue-7308/`（`description.md`、原始附件 zip 解包内容：三个 raw BIN、共享 `sinval-port2-deadlock.S`、`link.ld`、`build.sh`）。
- 恢复源码/重建程序：`case/programs/src/{sinval-port2-deadlock,control-pma,control-delay50}.s`（共享源文件头追加对应构建宏）、`case/programs/elf/*.elf` 与 `case/programs/disasm/*.disasm`（由对应 `.s` 重建）。
- 生成元数据：`case/programs/programs.json`、`run/result.json`、`run/version.json`、`run/wave/wave_manifest.json`、`report/wave_analysis.json`、`report/*.md`、`environment/`、`validation/`、`manifest.json`、`SHA256SUMS`。
