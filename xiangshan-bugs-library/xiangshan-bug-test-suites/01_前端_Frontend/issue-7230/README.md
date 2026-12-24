# #7230 [Bug] Cross-page 32-bit instruction starting in a Svpbmt PBMT=NC page reports mtval=pc instead of pc+2 on Instruction Page Fault — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`；`semantic_verdict=matches_issue`；`issue_validity=valid`
- RTL commit：`1fd6f257469ba99a00004595c92a3e5d482e9619`（`kunminghu-v2`，2026-08-31，`fix(Debug): add LT and GE trigger matching for CBO instructions (#6447)`）；CONFIG：`KunminghuV2Config`（inferred）；NUM_CORES：`1`（inferred）
- EMU：`artifacts/emulator/emu-1fd6f257469ba99a00004595c92a3e5d482e9619-KunminghuV2Config`（SHA256 `8a1e9e10d79aa45270c852d5d6f9777ac1b9f83169599edd07fda40d634b19e0`，trace-enabled，commit/config/cores 均匹配）
- 参考模型：NEMU（`artifacts/references/ready-nemu.so`，SHA256 `022df8262f6e85182e30e275a06f03bbc059287344f54f03e64031590c2b4126`，来自 ready-to-run `6da9e3595b83c9d51c1e8a16275a7766120348b5` 内 `riscv64-nemu-interpreter-so`；NEMU 源码 commit 记录为 `0544597c107064dbcf43997c0209bebd53627483`，`commit_verified=false`，来源标记 `user_supplied_unverified`）
- 结论摘要：在精确匹配 commit `1fd6f257469ba99a00004595c92a3e5d482e9619`、`KunminghuV2Config`、1 core 的 trace-enabled RTL EMU 上运行 issue 原始三个程序：`IFUNCTV01.elf`（Sv39，Page0 `PBMT=NC`，Page1 `V=0`）在 VA `0x40000ffe` 取 32 位跨页指令 `addi s5,s5,1` 时触发 Instruction Page Fault，trap handler 读回 `mcause=12`、`mepc=0x40000ffe`、`mtval=0x40000ffe`（错误，期望 `0x40001000`），程序进入失败循环 `0x800001a0`；`IFUNCTV03.elf`（Page0 `PBMT=NC`，Page1 `X=0`）同样得到 `mtval=0x40000ffe` 并进入失败循环；`IFUNCTV02.elf`（Page0 `PBMT=PMA` 对照）正确得到 `mtval=0x40001000` 并进入成功循环 `0x80000188/0x8000018c`。`emu --diff` 的 difftest 差异为空，因为 Difftest 在 trap 时同步/复制 `mtval`，错误由 `csrr t6,mtval` 的 commit trace 与波形 CSR 快照直接暴露。根因位于 `src/main/scala/xiangshan/frontend/IFU.scala:752-771,1072-1075`：`crossPageException` 并入 `exception` 后抑制 `needResend`，使 `mmio_has_resend`/`crossPageIPFFix(0)` 为 false，后端异常处理把 `mtval` 写成指令起始 PC 而非第二半字地址。RISC-V Privileged `v20260120` §3.1.16 判定为 `violation`；波形一致性判定 `consistent`。

## 目录结构
- `case/`：原始 issue 材料（`case/issue.json`、`case/attachments/original_input/`）及三个程序的 `bin/`、`elf/`、`disasm/`、`src/` 四件套与 `case/programs/programs.json`
- `artifacts/emulator/`：精确匹配 trace-enabled RTL EMU 与构建日志 `build.log`；`artifacts/references/ready-nemu.so`：配套 NEMU 参考库
- `run/`：`result.json`、`version.json`、逐次运行记录 `run/runs/IFUNCTV0{1,2,3}-kv2/`（`command.json`、`environment.json`、`emu.log`、`result.json`）、派生关键窗口 `run/wave/` 与 `run/wave/wave_manifest.json`
- `report/`：复现报告 `run_report.md`、RISC-V 规范分析 `spec_analysis_report.md`/`spec_analysis.json`、波形分析 `wave_analysis_report.md`/`wave_analysis.json`
- `environment/`、`validation/`：由 `finalize_repro.py` 生成的运行时依赖、完整性、可移植性与隔离复跑记录

## 快速校验
```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

## 快速复跑
```bash
# IFUNCTV01：PBMT=NC / Page1 V=0 故障案例，预期 mtval=0x40000ffe（错误）并进入失败循环 0x800001a0
artifacts/emulator/emu-1fd6f257469ba99a00004595c92a3e5d482e9619-KunminghuV2Config \
  -i case/programs/elf/IFUNCTV01.elf \
  --diff artifacts/references/ready-nemu.so \
  -C 6000 --dump-wave-full --wave-path=run/wave_full/IFUNCTV01-kv2.vcd \
  --dump-commit-trace -b 0 -e 6000

# IFUNCTV02：PBMT=PMA 对照，预期 mtval=0x40001000（正确）并进入成功循环 0x80000188/0x8000018c
artifacts/emulator/emu-1fd6f257469ba99a00004595c92a3e5d482e9619-KunminghuV2Config \
  -i case/programs/elf/IFUNCTV02.elf \
  --diff artifacts/references/ready-nemu.so \
  -C 6000 --dump-wave-full --wave-path=run/wave_full/IFUNCTV02-kv2.vcd \
  --dump-commit-trace -b 0 -e 6000

# IFUNCTV03：PBMT=NC / Page1 X=0 故障案例，预期 mtval=0x40000ffe（错误）并进入失败循环 0x800001a0
artifacts/emulator/emu-1fd6f257469ba99a00004595c92a3e5d482e9619-KunminghuV2Config \
  -i case/programs/elf/IFUNCTV03.elf \
  --diff artifacts/references/ready-nemu.so \
  -C 6000 --dump-wave-full --wave-path=run/wave_full/IFUNCTV03-kv2.vcd \
  --dump-commit-trace -b 0 -e 6000
```
- 主复跑预期结果：三个程序均退出码 `0`，结束原因为 `EXCEEDING CYCLE/INSTR LIMIT`（程序自检成功后停在成功/失败循环，`-C 6000` 达到周期上限），difftest 差异为空；commit trace 中 trap handler `0x80000140..0x8000014c` 依次读回 `mcause=0xc`、`mepc=0x40000ffe`、`mtval`：`IFUNCTV01`/`IFUNCTV03` 为 `0x40000ffe`，`IFUNCTV02` 为 `0x40001000`；对应 `instrCnt`/`cycleCnt` 为 `1,115/6,000`、`2,118/6,000`、`1,115/6,000`。
- 运行边界：`-C 6000`；必须使用 trace-enabled EMU 并生成完整波形。复跑会重新生成 `run/wave_full/` 下约 1.2 GB/文件的完整波形；分析完成后可按策略清理。
- 参考库使用说明：配套 `ready-nemu.so` 已随包提供；若使用自定义 NEMU，需保证与 RTL 提交匹配，且 difftest 会掩盖 `mtval` 错误，判定应看 commit trace 中的 `csrr mtval` 读回。

## 证据与判定
- 复现报告：`report/run_report.md`；结构化结果：`run/result.json`、`run/version.json`、`case/programs/programs.json`
- 逐次运行日志：
  - `run/runs/IFUNCTV01-kv2/emu.log:5` commit marker `1fd6f25746, dirty: 0`；`:67-69` `mcause=0xc`/`mepc=0x40000ffe`/`mtval=0x40000ffe`；`:78-79` 进入失败循环 `0x800001a0`
  - `run/runs/IFUNCTV02-kv2/emu.log:69` `mtval=0x40001000`（正确）；`:78-79` 进入成功循环 `0x80000188/0x8000018c`
  - `run/runs/IFUNCTV03-kv2/emu.log:68-69` `mtval=0x40000ffe`；`:78-79` 进入失败循环 `0x800001a0`
- 反汇编：`case/programs/disasm/IFUNCTV01.disasm`、`IFUNCTV02.disasm`、`IFUNCTV03.disasm`；关键指令为 `0x80300ffe: 001a8a93 addi s5,s5,1`，VA 映射为 `0x40000ffe`，第二半字地址 `0x40001000`；trap handler 在 `0x8000014c: 34302ff3 csrr t6,mtval`，`0x80000178..0x80000180` 比较 `mtval` 与 `0x40001000` 并分支到成功/失败循环。
- RTL 归因：`src/main/scala/xiangshan/frontend/IFU.scala:752-771`（`crossPageException` 并入 `exception`，`needResend` 被 `!ExceptionType.hasException(exception)` 抑制，`mmio_has_resend` 为 false）、`IFU.scala:1072-1075`（`crossPageIPFFix(0)` 依赖 `mmio_has_resend` 为 false）；上游修复分支 `origin/fix-7230` commit `5b8400fc44e85831f467b88479ed0efaf4109178` 改为 `mmio_faultInSecondHalf` 并捕获 `crossPageException`。
- 判定：issue 为 open 且 `type: bug/confirmed`；三个原始程序在精确匹配 RTL 上实际运行，架构 CSR `mtval` 与 issue 表格完全一致；PBMT=PMA 对照证明不是程序或环境问题；符合 `reproduced=true`、`program_reproduced=true`、`is_rtl_bug=true`、`deliver=true`。
- 程序回编译：`case/programs/elf/IFUNCTV0{1,2,3}.elf` 为 issue 附件原始 ELF；`bin/` 由 `riscv64-unknown-elf-objcopy -O binary` 提取；`src/IFUNCTV0{1,2,3}.s` 为重建汇编，`src/build.sh` + `src/build_elf.py` 隔离重建的三个 ELF 与 BIN 均与包内文件逐字节一致（`cmp -s` 与 SHA256 均一致），详见 `case/programs/programs.json`。

## RISC-V 规范分析
见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。依据 RISC-V Instruction Set Manual, Volume II: Privileged Architecture `v20260120 Official Release`：§3.1.16 Machine Trap Value (`mtval`) Register（印刷页 52 / PDF 页 59）规定：“If mtval is written with a nonzero value when an instruction access-fault, page-fault, or hardware-error exception occurs on a hart with variable-length instructions, then mtval will contain the virtual address of the portion of the instruction that caused the fault, while mepc will point to the beginning of the instruction.” 本案例中 32 位指令起始于 `0x40000ffe`，第二半字位于 `0x40001000` 且在该页触发取指页故障，故 `mepc` 应为 `0x40000ffe`、`mtval` 应为 `0x40001000`；`IFUNCTV01`/`IFUNCTV03` 的 `mtval=0x40000ffe` 违反该规范要求。规范判定为 `violation`（置信度 `high`）。

## 波形分析
- 完整波形在分析期间生成于 `run/wave_full/IFUNCTV01-kv2.vcd`（1,199,891,012 bytes，SHA256 `1b65e92976fe352ca7e1867201a97dc1fdbc3d3adff254f03471bb983d56302b`，`complete=true`）、`run/wave_full/IFUNCTV02-kv2.vcd`（1,209,234,165 bytes，SHA256 `b2d41a03ab2fce9d1bb62241f962d3a069a979053179ecc20d09ee290e5b47cc`，`complete=true`）、`run/wave_full/IFUNCTV03-kv2.vcd`（1,199,892,934 bytes，SHA256 `76ee10ad3e33b276f03a4246ae687e6a292575cbb961132ee2ce22bb0e729ca4`，`complete=true`），由 `purge_full_waves.py` 校验并清理后保留路径、字节数、SHA256 与清理元数据。
- 关键窗口：`run/wave/IFUNCTV01-kv2_window.vcd`、`run/wave/IFUNCTV02-kv2_window.vcd`、`run/wave/IFUNCTV03-kv2_window.vcd`；清单 `run/wave/wave_manifest.json`；报告 `report/wave_analysis_report.md`、`report/wave_analysis.json`。
- 一致性判定：`consistent`（置信度 `high`，`status=pass`）。窗口覆盖目标 PC `0x40000ffe` 的 `rob_commit` 观测（IFUNCTV01/03 约周期 4895..4902，IFUNCTV02 约周期 4905..4912）及 CSR `mcause/mepc/mtval` 快照（周期 4900/4910）；`IFUNCTV01` 与 `IFUNCTV03` 观察到 `mtval=0x40000ffe`，`IFUNCTV02` 观察到 `mtval=0x40001000`，与 issue 描述表格及 emu commit trace 一致。自动分析曾将 `IFUNCTV02` 对照运行的 `mtval` 误判为失败，已按 issue 表格与波形证据人工纠正为对照通过，并在报告中记录依据；未改动 `reproduced`/`is_rtl_bug`。

## 已知限制与未验证项
- 独立环境复现：由 `finalize_repro.py` 在隔离包副本中执行并写入 `validation/reproduce.json`。
- issue 未显式指定 `CONFIG`/`NUM_CORES`；本包依据 issue 版本/分支 `kunminghu-v2`、`-C 6000` 运行窗口与 `KunminghuV2Config` 的唯一 verified trace-enabled EMU 推断为 `KunminghuV2Config`、1 core，已标记 inferred。`DefaultConfig` 在 `-C 6000` 内因 HuanCun L3 selfDir 复位（约 16k 周期）尚未发出访存请求而停住，不能用于该用例。
- issue 运行命令引用 `boot.bin`/`payload.bin`，但附件仅提供 `IFUNCTV_01_02_03_ELF.zip`（三个 ELF），未提供 `boot.bin`/`payload.bin`；本包直接以 `-i case/programs/elf/IFUNCTV0N.elf` 运行，默认 flash 桩位于 `0x10000000`，执行 6 条指令后跳转 `0x80000000` 进入程序。
- NEMU 参考库为 ready-to-run 子模块 `6da9e3595b83c9d51c1e8a16275a7766120348b5` 中的预编译 `riscv64-nemu-interpreter-so`，NEMU 源码 commit 仅依据子模块提交说明记录，无法在共享对象中独立核验，故 `commit_verified=false`、来源标记 `user_supplied_unverified`。
- Difftest 在 trap 时同步/复制 `mtval`，因此 `emu --diff` 不报告差异；本包通过 commit trace 的 `csrr mtval` 与波形 CSR 快照判定，未依赖 difftest mismatch。
- 未在修复 commit `5b8400fc44e85831f467b88479ed0efaf4109178` 上回归；未运行完整架构合规测试。
- 静态备注（issue 提及、未动态覆盖）：`IFU.scala:1020` 的 `gpaddrMem_wdata.gpaddr` 选择可能在 `crossPageException === ExceptionType.gpf` 时转发 `mmio_resend_gpaddr=0` 而非 `f3_gpaddr`；`IFUNCTV01..03` 未覆盖该路径。
- 输入 `metadata.json` 标明 `has_comments=false`；未抓取或伪造 GitHub 评论。

## 文件来源
- 原始材料：`case/issue.json`、`case/attachments/original_input/description.md`、`case/attachments/original_input/metadata.json`、`case/attachments/original_input/source/IFUNCTV_01_02_03_ELF.zip`、`case/attachments/original_input/source/program-01.scala`、`case/attachments/original_input/source/program-02.scala`
- 程序四件套：`case/programs/elf/IFUNCTV0{1,2,3}.elf` 来自 issue 附件解包（`elf_kind=original`）；`case/programs/bin/IFUNCTV0{1,2,3}.bin` 由 `riscv64-unknown-elf-objcopy -O binary` 从原始 ELF 提取；`case/programs/disasm/IFUNCTV0{1,2,3}.disasm` 由 `riscv64-unknown-elf-objdump -d` 生成；`case/programs/src/IFUNCTV0{1,2,3}.s` 由 ELF/反汇编重建，`case/programs/src/build.sh`、`case/programs/src/build_elf.py` 为回编译脚本，重建 ELF/BIN 与包内文件逐字节一致
- 运行产物：`run/runs/IFUNCTV0{1,2,3}-kv2/emu.log`、`result.json`、`command.json`、`environment.json` 由包内匹配 trace-enabled EMU 与 NEMU 运行生成；完整波形已清理并保留 SHA256 元数据；关键窗口与 `run/wave/wave_manifest.json` 由 `wave_analyze.py` 生成
- 生成元数据：`manifest.json`、`SHA256SUMS`、`environment/`、`validation/` 由 `xs-repro` 收尾脚本生成
