# #7030 PtwCache: simultaneous L0 and SP hits produce the wrong physical address — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`9c53db086a3b5bfe7a95a57e18de0e9662d64a38`；CONFIG：`KunminghuV2Config`；NUM_CORES：`1`
- 参考模型：`selfcheck`（issue 指定 `--no-diff`，通过断言与 trap PC 自检）
- EMU：`artifacts/emulator/emu-9c53db086a3b5bfe7a95a57e18de0e9662d64a38-KunminghuV2Config-c1-tvcd-th16-db1`（SHA256 `7ac5f2f8e34985e5d88b974c4660002f0750bfcc8add5b0fa1f6d406a7223e92`）
- RISC-V 规范分析：`violation`（`report/spec_analysis_report.md`）；波形一致性：`consistent`（`report/wave_analysis_report.md`）

## 目录结构
- `case/`：原始 issue 元数据/描述、附件副本、三个程序及可回编译源码
  - `case/issue.json`、`case/attachments/issue-7030/`
  - `case/programs/{bin,elf,disasm,src}/` 与 `case/programs/programs.json`
- `artifacts/`：包内精确匹配 EMU、构建日志、commit/config 证据
- `run/`：`run/result.json`、`run/version.json`、三次运行日志与结果、`run/wave/` 关键窗口和 `wave_manifest.json`（完整波形仅分析期间在 `run/wave_full/`，已清理且不交付）
- `report/`：`run_report.md`、`spec_analysis_report.md`/`.json`、`wave_analysis_report.md`/`.json`
- `environment/`：`versions.json`、`dependencies.json`
- `validation/`：`integrity.json`、`portability.json`、`reproduce.json`

## 快速校验
```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

## 快速复跑
在包根目录执行（均使用包内相对路径，`-C 200000` 为指令上限，正常约 65–80 秒）：

```bash
artifacts/emulator/emu-9c53db086a3b5bfe7a95a57e18de0e9662d64a38-KunminghuV2Config-c1-tvcd-th16-db1 -i case/programs/bin/repro_st.bin --no-diff -C 200000
artifacts/emulator/emu-9c53db086a3b5bfe7a95a57e18de0e9662d64a38-KunminghuV2Config-c1-tvcd-th16-db1 -i case/programs/bin/repro_ld.bin --no-diff -C 200000
artifacts/emulator/emu-9c53db086a3b5bfe7a95a57e18de0e9662d64a38-KunminghuV2Config-c1-tvcd-th16-db1 -i case/programs/bin/control.bin --no-diff -C 200000
```

如需重新采集完整波形，在对应命令后追加 `--dump-wave-full --wave-path=run/wave_full/<run>.vcd`（约 1.5 GB/run；交付包不包含 `run/wave_full/`）。

期望输出：
- `repro_st.bin`：`Assertion failed at .../build/rtl/PtwCache.sv:6405.` 与 `[ERROR][time=6520] ...ptw.cache: normal page and super page both hit`，随后 `ABORT at pc = 0x80000030`（退出码 1，cycleCnt=6516）
- `repro_ld.bin`：同一断言/错误签名，`ERROR time=6501`，`ABORT at pc = 0x80000038`（退出码 1，cycleCnt=6497）
- `control.bin`：无断言，`HIT BAD TRAP at pc = 0x80000394`（退出码 1，cycleCnt=6660）

## 证据与判定
- 运行：`run/runs/repro_st.bin-selfcheck/emu.log`、`run/runs/repro_ld.bin-selfcheck/emu.log`、`run/runs/control.bin-selfcheck/emu.log`
- 结构化结果：`run/result.json`、`run/runs/*/result.json`、`case/programs/programs.json`
- 判定：`reproduced`，`is_rtl_bug=true`，`deliver=true`；`--no-diff` 自检断言与 trap PC 与 issue 默认 emu 签名表逐项一致
- 核心机制：`PageTableCache.scala:808-835` 在 l0 与 sp 同时命中时混合 l0 的 ppn/perm 与 sp 的 n；波形在 `repro_st` cycle 6569、`repro_ld` cycle 6550 捕获 `resp_res_l0_hit=1 && resp_res_sp_hit=1`、`resp_res_sp_n=1`、lane0 `n=1` + `ppn=0x10062/ppn_low=5`（PPN=0x80315）；`control` 全窗口无同时命中
- 完整报告：`report/run_report.md`

## RISC-V 规范分析
见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。经 `/xs-riscv-manual` 核验最新正式版 *The RISC-V Instruction Set Manual, Volume II: Privileged Architecture* `v20260120` §12.7 `"Svnapot" Extension for NAPOT Translation Contiguity, Version 1.0`（印刷页 139–140 / PDF 页 146–147）：F1（N=1 PTE 隐式读取/翻译缓存项被混合字段破坏）与 F2（不一致重叠 PTE 下返回 P/Q 之外的地址）均为 `violation`，总体判定 `violation`（置信度 `high`）。

## 波形分析
完整波形在分析期间生成于 `run/wave_full/`（三个 run 均 `complete=true`），使用 wavekit 0.8.3 按 `TOP.clock` 上升沿解析并完成自动与人工 PtwCache 深度分析；报告写完后已清理完整波形，原始路径、字节数、SHA256、`complete` 及清理元数据保留在各 JSON 记录中，完整波形不进入交付包。交付关键窗口见 `run/wave/`，清单见 `run/wave/wave_manifest.json`，分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`；波形一致性判定 `consistent`（置信度 `high`，人工检查 R1.C8/R1.C9、R2.C8/R2.C9、R3.C8）。

## 已知限制与未验证项
- 独立环境复现：由收尾阶段在 `/dev/shm` 包副本执行隔离复跑，状态见 `validation/reproduce.json`。
- 本包使用与 issue 同 RTL commit/config/1 core 的 trace-enabled VCD EMU（EMU_THREADS=16、difftest 构建），运行参数与 issue 一致为 `--no-diff`；构建选项差异不影响 RTL commit/config/core 数量匹配。
- 原始附件只有 raw BIN、共享 `repro.S` 与 `build.sh`，未提供 ELF；包内 ELF/disasm 由已验证 `.s` 重建并标记 `elf_kind=reconstructed`，三个重建 BIN 与原 BIN 逐字节一致。
- `metadata.json` 标明 `has_comments=false`，未抓取或生成评论文件。
- 未重建 issue 中同 emu 加 `STOP_COND=0` 的变体；issue 描述的 STOP_COND=0 物理地址 0x80310000/0x80313000 与 trap PC 仅作为外部证据引用，默认 emu 的断言/ABORT 与波形混合响应已在本包直接重现。
- `repro_st` 目标指令 0x8000029c 在断言 ABORT 前未提交，自动 C4 保持 unknown；经人工 PtwCache 双命中/混合字段检查覆盖，不作为矛盾。

## 文件来源
- 原始材料：`case/issue.json`（来自输入 `metadata.json`）、`case/attachments/issue-7030/description.md`、`case/attachments/issue-7030/attachment/`（`ptwcache-double-hit.zip` 的 `README.md`、`SHA256SUMS`、`build.sh`、`repro.S`、`repro_st.bin`、`repro_ld.bin`、`control.bin`）
- 恢复/重建程序：`case/programs/src/repro_st.s`（原 `repro.S` 原样）、`repro_ld.s`（追加 `#define VAR_LD 1`）、`control.s`（追加 `#define CTL_NOSP 1`）；`case/programs/elf/` 与 `case/programs/disasm/` 为由 `.s` 重建的产物；`case/programs/bin/` 为原始附件 BIN 且与重建结果逐字节一致
- 生成元数据：`case/programs/programs.json`、`run/version.json`、`run/result.json`、`report/*`、`run/wave/*`、`manifest.json`、`SHA256SUMS`、`environment/*`、`validation/*`
