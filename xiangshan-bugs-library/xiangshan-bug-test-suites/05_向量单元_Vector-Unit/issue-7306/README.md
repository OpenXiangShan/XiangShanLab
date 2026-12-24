# #7306 LoadQueueReplay: vector load fault past oldest window livelocks under TLB need_gpa — 交付说明

## 结论

- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`f2145ad6dd8cd2568711123c28ea5859ef1a60f6`（短 SHA `f2145ad6dd`）；CONFIG：`KunminghuV2Config`；NUM_CORES：1
- 参考模型：NEMU（`nemu`，`artifacts/references/ready-nemu.so`，ready-to-run 子模块 `05f8ea688bfae924d1189edd8aaec05b5e2f5ab8`，关联 NEMU commit `de1cb67b1a1d1c946ac0e985b869e04470d1719e`）
- EMU：`artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0`（SHA256 `a753b1818a720461098ccc2916c4f8204311b8d06a2ab801c67f4f870ac63346`，trace-enabled VCD，`EMU_THREADS=0`，`WITH_CHISELDB=1`，`WITH_CONSTANTIN=0`，difftest=1）
- 主结论：向量 load 故障元素 el4 的 `lqIdx=L+4` 超出 LoadQueueReplay `OldestSelectStride=4` 的 oldest 选择窗口；在 TLB `need_gpa` 阻断非 `getGpa` refill、Repeater load_filter 被 48 条年轻冷标量 load 占满时，el4 的 `getGpa` PTW 请求永不完成重放，核心永久 livelock，不送达 Load Guest Page Fault trap。
- 交付状态：`deliver/issue-7306` 为 workplace 包的交付副本（不含 `run/wave_full/**`）；隔离 `/dev/shm` 复跑记录见 `validation/reproduce.json`。

## 目录结构

- `case/`：原始 issue（`issue.json`）、原始附件（`attachments/issue-7306/`）、三个程序的四件套（`programs/{bin,elf,disasm,src}`）与 `programs.json`
- `artifacts/`：精确匹配的 EMU（`emulator/`，含 `metadata.json`、`build.log`）与 NEMU 参考库（`references/ready-nemu.so`）
- `run/`：`version.json`、`result.json`、三个 run 的 `runs/<run-id>/{command.json,environment.json,emu.log,result.json}`、关键窗口 `wave/`（`*_window.vcd`、`text/`、`wave_manifest.json`）；`wave_full/` 为分析期完整波形，收尾时已清理，元数据保留
- `report/`：`run_report.md`、`repro_lesson.md`、`spec_analysis_report.md`、`spec_analysis.json`、`wave_analysis_report.md`、`wave_analysis.json`
- `environment/`：`versions.json`、`dependencies.json`
- `validation/`：`integrity.json`、`portability.json`、`reproduce.json`

## 快速校验

```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

完整收尾校验可运行 `finalize_repro.py --check <package-dir>`（等价于 `build_delivery_package.py --check` + `validate_repro.py --strict`）。

## 快速复跑

在包根目录执行（需 trace-enabled EMU 与 `run/wave_full/` 可写；每个 run 均需采集完整波形）：

```bash
# 主程序：预期 livelock + difftest mismatch，ABORT at pc=0x800015d4，无 UART
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0 \
  -i case/programs/bin/vload-need-gpa-livelock.bin \
  --diff artifacts/references/ready-nemu.so --ram-size=256MB -C 250000 \
  --dump-wave-full --wave-path=run/wave_full/vload-need-gpa-livelock.bin-nemu.vcd

# 对照 1（故障元素 el3）：预期 good_trap，UART C=...15 V=c0003000 G=30000c00 W=1
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0 \
  -i case/programs/bin/control-elem3.bin \
  --diff artifacts/references/ready-nemu.so --ram-size=256MB -C 250000 \
  --dump-wave-full --wave-path=run/wave_full/control-elem3.bin-nemu.vcd

# 对照 2（N_YOUNG=0）：预期 good_trap，UART C=...15 V=c0004000 G=30001000 W=1
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0 \
  -i case/programs/bin/control-no-young.bin \
  --diff artifacts/references/ready-nemu.so --ram-size=256MB -C 250000 \
  --dump-wave-full --wave-path=run/wave_full/control-no-young.bin-nemu.vcd
```

- 主程序期望签名：`emu.log` 出现 `No instruction of core 0 commits for 15000 cycles, maybe get stuck`、commit trace 停在 `commit group [15]: pc 00800015b0 cmtcnt 2`、difftest 在 `pc=0x800015d4` 报 6 项差异（`mode` 3 vs 1、`mstatus` `0x800004ca00000e00` vs `0x8000004a00000680`、`mepc` `0x800015b8` vs `0x800013cc`、`v` 0 vs 1、`v4_low` 0 vs `0xb67162e344c73348`、`vstart` 4 vs 0）、`ABORT`，`exit_code=1`、`outcome=diff_mismatch`、`instrCnt=144282`、`cycleCnt=69907`。
- 对照期望签名：`exit_code=0`、`outcome=good_trap`、`HIT GOOD TRAP at pc = 0x800020b0`；`control-elem3` `instrCnt=145008/cycleCnt=60250`，`control-no-young` `instrCnt=145007/cycleCnt=60103`。
- 超时/周期上限：`-C 250000`（250,000 指令周期上限）；三 run 实际 instrCnt 约 14.4 万，单次运行耗时约 22–40 分钟（含完整 VCD 写盘）。
- 隔离复跑：`python3 <xs-repro-skill-dir>/scripts/isolated_rerun.py <package-dir>` 会在 `/dev/shm` 副本中按上述命令强制完整波形复跑，结果记录在 `validation/reproduce.json`。

## 证据与判定

- 运行记录：
  - `run/runs/vload-need-gpa-livelock.bin-nemu/emu.log`（L4 commit SHA、L9 stuck、L29 commit trace、L187-L192 difftest diffs、L193-L194 ABORT）
  - `run/runs/control-elem3.bin-nemu/emu.log`（L1 UART、L27925-L27926 HIT GOOD TRAP）
  - `run/runs/control-no-young.bin-nemu/emu.log`（L1 UART、L27925-L27926 HIT GOOD TRAP）
- 结构化结果：`run/result.json`（`verdict=reproduced`、`semantic_verdict=matches_issue`、`issue_validity=valid`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`evidence=diff_mismatch`）；`run/version.json`（EMU 匹配与构建证据）。
- 完整报告：`report/run_report.md`（含语义复核、RTL 根因链与 Chisel 源码位置、证据文件列表）；可复用经验见 `report/repro_lesson.md`。
- 判定要点：主 run 在精确匹配 RTL commit/config/cores 的 trace-enabled EMU 上复现 issue 描述的 livelock 与 difftest 差异；`control-elem3`（el3 在 oldest 窗口内）与 `control-no-young`（无年轻标量 load 占满 load_filter）均正确 trap 并 `HIT GOOD TRAP`，证明缺陷由 el4 超出 `OldestSelectStride` 窗口与 TLB `need_gpa` / Repeater load_filter 交互导致。

## RISC-V 规范分析

已进行规范分析，详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。手册版本经 `/xs-riscv-manual` 核验为 *The RISC-V Instruction Set Manual, Volume II: Privileged Architecture* `v20260120`（最新正式版，补充 Volume I Unprivileged `v20260120`）；`overall_verdict=violation`、`confidence=high`。

- F1 §15.2（印刷页 155 / PDF 162）：mcause=21 Load guest-page fault 编码，warmup/对照正确（compliant）。
- F2 §15.5/§15.5.2（印刷页 176 / PDF 183）：G-stage 权限按原始访问类型报告，guest-page fault 的 `mtval`/`mtval2` 对应关系；主 run 目标 trap 未发生（violation）。
- F3 §15.4.4（印刷页 173 / PDF 180）：`mtval2` 应写 faulting GPA>>2；主 run 目标 trap 未发生，残留 warmup 值（violation）。
- F4 §3.1.16（印刷页 52 / PDF 59）：`mtval` 应写 faulting VA；主 run 未因目标 fault 写入（violation）。
- F5 §3.1.14（印刷页 49 / PDF 56）：`mepc` 应为 faulting 指令 VA `0x800015b8`；主 run 停在 `0x800013cc`（violation）。
- F6 Volume I §31.3.7（印刷页 286 / PDF 305）与 §31.17（印刷页 370 / PDF 389）：向量 trap `vstart` 报告故障元素并保证进展；主 run 永久 livelock 且 `vstart=0`（violation）。

## 波形分析

完整波形在分析期间生成于 `run/wave_full/`，用 wavekit 分析并写完报告后已由收尾流程清理，原始路径、字节数和 SHA256 保留在清理元数据中；交付关键窗口见 `run/wave/`（`*_window.vcd`、`text/`、`run/wave/wave_manifest.json`），分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`。

- 波形一致性判定：`bug_consistency.verdict=consistent`、`confidence=high`、`status=pass`；23 项检查 22 pass / 1 unknown（`R1.C5`：目标指令永不 trap，无 target xepc 可比对，属于 livelock 缺陷本身），`contradictions=[]`。
- 主 run 关键证据：`exception_valid` 仅 warmup GPF（cycles 0/53975）；目标 PC `0x800015b8` 仅在 `debug_pc`（cycles 54939..54954）出现、无 `commitValid`；最后 `commitValid` 为 cycle 54955 lane0 `pc=0x800015b0`，此后至 69961 共 15,006 周期无提交；UART valid 全程 0；CSR 冻结为 `mstatus=0x8000004a00000680`、`mepc=0x800013cc`、`privilegeMode=1`、`virtMode=1`、`mcause=0x15`、`mtval=0xc0004000`、`mtval2=0x30001000`，与 difftest wrong 侧一致。
- 对照 run：trap 周期分别 55262 / 55092，`mcause=0x15`、`mepc=0x800015b8`；全量波形 UART 76 字符与 `emu.log` L1 完全一致。

## 已知限制与未验证项

- 原始附件仅提供 raw BIN + `.S` + `link.ld`；包内 `.elf`/`.disasm` 由验证过的 `.s` 重建（`elf_kind=reconstructed`），重建 BIN 与原始附件 BIN 逐字节一致（`bin_byte_identical=true`），不代表存在可对照的原始 ELF。
- 所用共享 EMU 与 issue 构建命令存在选项差异：`EMU_THREADS=0`（issue 为 8）、VCD trace（issue 为 fst）、`WITH_CONSTANTIN=0`（issue 为 1）；RTL commit、CONFIG、NUM_CORES 均匹配。
- NEMU 参考库二进制无独立可读 commit 字符串，`commit_verified=false`；ready-to-run blob SHA256 与提交关联已核验（`provenance_verified=true`）。
- 仅运行带 NEMU difftest 的三次 trace-enabled 运行；issue README 的 `--no-diff` 主程序未单独重跑（带 difftest 已复现同一 livelock）。
- 波形未导出 `v4_low`、`vstart`、指令码及 LoadQueueReplay/VLSplitBuffer/VirtualLoadQueue/VMergeBuffer/Repeater/TLB 内部状态信号，相关核对依赖 difftest 日志与 Chisel 源码推断，已列入 `report/wave_analysis.json` 的 `unverified`/`not_covered`。
- 对照 run 的派生窗口 `run/wave/*_window.vcd` 仅包含 UART 前 4 个字符（`C=00`）；完整 UART 行已在全量波形中核对并与 `emu.log` L1 一致。
- 独立环境复跑由收尾流程在 `/dev/shm` 包副本中执行，结果见 `validation/reproduce.json`。

## 文件来源

- 原始 issue 材料：`case/issue.json`、`case/attachments/issue-7306/`（`link.ld`、`build.sh`、`README.md`、`SHA256SUMS`、`source/program-13.txt`）以及三个原始 BIN（`case/programs/bin/*.bin`）。
- 恢复/重建源码：`case/programs/src/*.s`（由原始附件 `source/program-13.txt` 恢复，可回编译）、`case/programs/elf/*.elf`、`case/programs/disasm/*.disasm`（由 `.s` 重建并标注 `reconstructed`）。
- 运行制品：`artifacts/emulator/`（共享精确匹配 EMU 副本及构建/commit/config 证据）、`artifacts/references/ready-nemu.so`（来自 ready-to-run 子模块的参考库）。
- 生成元数据与报告：`run/version.json`、`run/result.json`、`run/runs/**`、`run/wave/**`、`report/**`、`manifest.json`、`SHA256SUMS`、`environment/**`、`validation/**`。
