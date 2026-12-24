# #6971 [Bug] Kunminghu-v2: Clearing dcsr.CETRIG in critical-error Debug Mode blocks retirement before DRET — 交付说明

## 结论

- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`1fd6f257469ba99a00004595c92a3e5d482e9619`；CONFIG：`KunminghuV2Config`；NUM_CORES：`1`
- 参考模型：`selfcheck`（程序内 UART 自检，`--no-diff`，无外部参考模型差异比较）
- EMU：`artifacts/emulator/emu-1fd6f257469ba99a00004595c92a3e5d482e9619-KunminghuV2Config`（SHA256 `8a1e9e10d79aa45270c852d5d6f9777ac1b9f83169599edd07fda40d634b19e0`，trace-enabled VCD）
- 交付状态：通过全部门禁并交付到包目录
- 核心 bug：`NewCSR.scala:1516-1521` 将 `io.status.criticalErrorState` 组合为粘滞 `criticalErrorState && !dcsr.regOut.CETRIG` 且未排除 Debug Mode；在 critical-error Debug Mode 中执行 `0x80002204` 的 `csrrc zero,dcsr,t0` 清除 `dcsr.CETRIG` 后，同一周期重新拉高该信号，经 CSR wrapper/Backend/CtrlBlock 进入 ROB `blockCommit`，使 ROB 队头永久无法退休，后续 dcsr 回读、dpc 设置和 `dret` 均不执行。

## 目录结构

- `case/`：`issue.json`（原始 issue 元数据与 commit 候选）；`programs/`（四件套 `bin/elf/disasm/src`、`programs.json`、`src/build.sh`、`src/link.ld`、`src/jtag_driver.py`）；`attachments/`（issue 原始附件/来源，若有）。
- `artifacts/`：`emulator/` 包含精确匹配的 trace-enabled EMU 二进制、`build.log`、`commit.txt`、`emu.sha256`、`local_index.json`；由于采用 `selfcheck`，无外部参考库。
- `run/`：`version.json`、`result.json`；`runs/cetrig_critical.bin-selfcheck/` 保存 `command.json`、`environment.json`、`emu.log`、`result.json`；`wave/` 保存交付关键窗口 `cetrig_critical_window.vcd`、`text/cetrig_critical_events.txt` 与 `wave_manifest.json`。完整波形 `run/wave_full/` 仅在 workplace 分析期间存在，分析完成后清理并保留元数据，不随交付包分发。
- `report/`：`run_report.md`、`spec_analysis_report.md`、`spec_analysis.json`、`wave_analysis_report.md`、`wave_analysis.json`。
- `environment/`：`versions.json`（运行记录与当前主机版本）、`dependencies.json`（包内二进制、ldd、工具链与外部路径记录）。
- `validation/`：`integrity.json`（manifest/SHA256SUMS 校验）、`portability.json`（包内路径与绝对路径扫描）、`reproduce.json`（隔离 `/dev/shm` 包副本复跑记录）。

## 快速校验

```bash
# 在包根目录执行
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

说明：`SHA256SUMS`、`manifest.json` 由打包脚本生成；`run/wave_full/**` 不进入清单或校验和。

## 快速复跑

在当前包根目录中，先启动 trace-enabled EMU 并将输出写入日志，再运行 JTAG remote-bitbang 驱动（需等待 EMU 的 JTAG 端口就绪；驱动会等待 `BOOT`/`READY`/`D1`/`TRIGGER` 并驱动两次调试会话）：

```bash
artifacts/emulator/emu-1fd6f257469ba99a00004595c92a3e5d482e9619-KunminghuV2Config \
  -i case/programs/bin/cetrig_critical.bin \
  --no-diff --ram-size=256MB -C 50000 \
  --dump-wave-full --wave-path=run/wave_full/cetrig_critical.bin-selfcheck.vcd \
  --enable-jtag --remote-jtag-port 23334 \
  > run/runs/cetrig_critical.bin-selfcheck/emu.log 2>&1 &
# 另一个终端/进程：
python3 case/programs/src/jtag_driver.py --port 23334 \
  --emu-log run/runs/cetrig_critical.bin-selfcheck/emu.log
```

- 期望输出签名：
  - 日志中出现 `RESULT: dcsr=00000000400801C3 dpc=0000000080000060 mstatus=0000040A00000000 mnstatus=0000000000001800 mepc=0000000080007A00 mcause=0000000000000005 mtval=0000000000000055 state=OK`
  - 随后出现 `CRIT_ENTRY`、`BEFORE_CLEAR`
  - 不出现 `AFTER_CLEAR`、`DRET_ATTEMPT`、`DRET_OK`、`MTRAP`
  - 最终出现 `EXCEEDING CYCLE/INSTR LIMIT`，`cycleCnt = 50,000`（含 `Core  0's Commit SHA is: 1fd6f25746, dirty: 0`）
  - 终端 PC 位于 UART putc 辅助例程，受 JTAG 墙钟时序影响会在相邻指令间变化：原始运行 `pc = 0x800000b8`、`instrCnt = 14,012`，隔离复跑 `pc = 0x800000b0`、`instrCnt = 14,016`；因此终端 PC 与 `instrCnt` 不作为稳定复跑签名
- 周期/超时边界：EMU 使用 `-C 50000`（50,000 周期上限）；运行记录超时 900 s，原始运行实测约 286 s（本机约 280,640 ms 主机时间），/dev/shm 隔离复跑约 124 s；有效复跑须留足 ≥ 10 分钟并确保完整波形路径可写。
- 判定方式：`selfcheck` 正则 `^RESULT: .* state=OK$` 命中、outcome `limit`、禁止正则无命中。

## 证据与判定

- 运行记录：`run/runs/cetrig_critical.bin-selfcheck/emu.log`（模型 `selfcheck`，`exit_code=0`，`outcome=limit`，`timed_out=false`，时长 286.0 s）。
- 关键日志证据：
  - L7：`RESULT: dcsr=00000000400801C3 dpc=0000000080000060 mstatus=0000040A00000000 mnstatus=0000000000001800 mepc=0000000080007A00 mcause=0000000000000005 mtval=0000000000000055 state=OK`
  - L8：`CRIT_ENTRY`；L9：`BEFORE_CLEAR`；无 `AFTER_CLEAR`/`DRET_ATTEMPT`/`DRET_OK`/`MTRAP`
  - L27921：`Core  0's Commit SHA is: 1fd6f25746, dirty: 0`
  - L27924：`Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x800000b8`
  - L27925：`Core-0 instrCnt = 14,012, cycleCnt = 50,000, IPC = 0.280240`
- 自检断言：期望正则 `^RESULT: .* state=OK$` 命中；禁止正则无命中；期望 outcome `limit` 与实际一致（`selfcheck.matches_expected=true`）。
- RTL 缺陷链：`NewCSR.scala:297/302/1516-1521`（粘滞 `criticalErrorState` 与未排除 Debug Mode 的 `io.status.criticalErrorState` 组合）→ `Debug.scala:75-77` → `wrapper/CSR.scala:185/402` → `Backend.scala:312/582` → `CtrlBlock.scala:801` → `Rob.scala:769-785`（`blockCommit` 阻断 `io.commits.isCommit`）。目标指令 `0x80002204`：`7b02b073 csrrc zero,dcsr,t0`。
- 完整报告：`report/run_report.md`；结构化结果：`run/result.json`、`run/version.json`。

## RISC-V 规范分析

已进行规范分析，详见 `report/spec_analysis_report.md` 与结构化结果 `report/spec_analysis.json`。

- 规范判定：`violation`（confidence `high`）
- 主要依据：
  - RISC-V Debug Specification 1.0（Revised 2025-02-21, Ratified）§4.1 Debug Mode：Debug Mode 中已实现指令按 M-mode 语义执行、不得因 trap 阻塞、`Forward progress is guaranteed`（printed p48/PDF53、p49/PDF54）；§4.9.1 dcsr `cetrig` 字段：调试器可在 Debug Mode 中清除 `cetrig` 并继续/恢复 hart（printed p53/PDF58）。
  - RISC-V Privileged Architecture v20260120 §3.1.6.2 Double Trap Control in mstatus Register（printed p34/PDF41）与 Chapter 10 Smdbltrp Double Trap Extension（printed p97/PDF104）。
- 说明：Privileged v20260120 经 `/xs-riscv-manual` 核验为最新正式版；`/xs-riscv-manual` 不覆盖 Debug 规范，Debug Specification 1.0 从官方 `docs.riscv.org` 参考 PDF 下载逐页核对（官方发布、Ratified），版本与页码记录在 `report/spec_analysis.json` 与报告中。

## 波形分析

- 完整波形在分析期间生成于 `run/wave_full/cetrig_critical.bin-selfcheck.vcd`（9,433,747,539 bytes，SHA256 `1335ce72e42145d15294c6ac78d42ff3ab18a5cd148a4fa3afeef25b2366d8f0`，`complete=true`），使用 **wavekit**（VcdReader）解析并查询完整 VCD，按 `TOP.clock` 上升沿采样，分析完成后已清理原始文件并保留路径、字节数、SHA256 与 `purged` 元数据；原始完整波形不进入交付包。
- 交付关键窗口与事件摘录位于 `run/wave/`：`run/wave/cetrig_critical_window.vcd`（cycles 41500..42100，59 个选定信号，19,693 bytes，SHA256 `ce8807a01184afdb7f68dd4ddd0376c0dfa0a56c6ab863d88f1421b39c2be78b`）、`run/wave/text/cetrig_critical_events.txt`（9,297 bytes，SHA256 `3b6bf1932ce08a3b2838650e31e9b8bf560a49b75b68df378885d3a3040d321e`）；波形清单见 `run/wave/wave_manifest.json`。
- 分析报告：`report/wave_analysis_report.md`；结构化结果：`report/wave_analysis.json`；波形一致性判定：`consistent`（confidence `high`）。关键因果：41699 ROB 队头 PC 命中 `0x80002204`；41700/41701 CSR 写被接受（`dcsr.w_wen=1`、`w_wdata=0x400001c3`）；41702 `CETRIG` 1→0，同周期 `io.status.criticalErrorState` 0→1、`rob.blockCommit` 0→1、`isCommit` 1→0、`rob.state` 保持 0（`s_idle`）；41703 后 `commitValid_0=1` 但 PC/状态冻结至 50055；redirect/flush/dret 补查信号在目标窗口均为 0。

## 已知限制与未验证项

- 独立环境复现：`validation/reproduce.json` 记录收尾流程在隔离 `/dev/shm` 包副本上的 SHA256SUMS 校验、环境清理与完整波形强制复跑结果。
- 配置与周期：仅验证 `KunminghuV2Config`、1 core、`-C 50000` 周期上限的单次运行；更长周期、其他核数/配置未验证。
- 参考模型：采用 `selfcheck`（`--no-diff` 程序内 UART 自检），未使用 NEMU/Spike 或其他参考模型差分；未做 fixed/修补 RTL 对照。C5/C6 一致性子检查为 `unknown`。
- 程序：issue 输入没有预编译 `.bin`/`.elf`，`cetrig_critical.s` 为依据 issue 描述构造的纯汇编最小自检程序；`elf_kind=reconstructed`，由 `.s` 重建，重建 BIN 与保留 BIN 逐字节一致；使用 JTAG remote-bitbang 驱动两次调试会话。
- 未覆盖的波形范围：仅追踪选定 CSR/ROB/redirect/flush/UART 信号，未对所有前端、译码、发射、LSQ、向量状态做完整握手分析；终端日志 `pc=0x800000b8`（隔离复跑 `pc=0x800000b0`，UART putc 辅助例程内，JTAG 墙钟时序决定落点）与波形 ROB 队头 `pc=0x80002204` 属不同观测来源，未推断传播路径。
- 规范分析未验证项：未追踪平台顶层 critical-error 输出端口；Debug Spec 不在 `/xs-riscv-manual` 覆盖范围，使用官方 PDF 核验；运行时缺少外部参考模型实际值逐字段对照。

## 文件来源

- 原始 issue 材料：来自 issue 输入的 `description.md`、`metadata.json` 与两段源码片段（`program-01.txt`、`program-02.scala`），整理为 `case/issue.json` 与 `case/attachments/`（若包含）；无评论文件（`has_comments=false`）。
- 程序与恢复源码：`case/programs/src/cetrig_critical.s` 为按 issue 描述构造的最小复现程序；`case/programs/src/link.ld`、`case/programs/src/build.sh` 为重建脚本；`case/programs/src/jtag_driver.py` 为 JTAG remote-bitbang 驱动。`case/programs/bin/cetrig_critical.bin` 为装配产物，`case/programs/elf/cetrig_critical.elf` 为从 `.s` 重建的 ELF（`reconstructed`），`case/programs/disasm/cetrig_critical.disasm` 为对应反汇编。
- 恢复/重建：`programs.json` 记录了四件套 SHA256、`origin: constructed:case/programs/src/cetrig_critical.s`、`elf_kind: reconstructed` 与重建校验说明。
- 生成元数据：`manifest.json`、`SHA256SUMS`、`run/version.json`、`run/result.json`、`run/runs/` 记录、`run/wave/wave_manifest.json`、`report/*.json`、`environment/*.json`、`validation/*.json` 由 xs-repro 工具链依据实际运行与校验结果生成；EMU 包内副本与 `artifacts/emulator/build.log`、`commit.txt`、`emu.sha256`、`local_index.json` 来自匹配构建证据。
