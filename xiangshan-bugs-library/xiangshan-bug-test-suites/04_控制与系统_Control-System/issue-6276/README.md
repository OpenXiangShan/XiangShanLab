# #6276 IMSIC: VS-mode claim (`vstopei` EOI) is broadcast to all guest interrupt files instead of the `vgein`-selected one, causing silent MSI loss — 交付说明

## 结论
- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`program_reproduced=true`；`deliver=true`
- RTL commit：`03a882923215fff16c35e1b2faaf67af9561ee3b`（inferred，由 issue 创建日期及 EMU 内嵌 marker `03a8829232, dirty: 0` 核验）；CONFIG：`DefaultConfig`（inferred）；NUM_CORES：`1`（inferred）
- 参考模型：`selfcheck`（无外部 Spike/NEMU 参考库，`--no-diff` + UART 自检 + 平台 good trap）；EMU：`artifacts/emulator/emu-03a882923215fff16c35e1b2faaf67af9561ee3b`（SHA256 `94680c3717ca1bce61711e0f68aba1101c7a40129e9944dea60f88a6bcff16de`，配置/构建证据见 `artifacts/emulator/build.log`、`artifacts/emulator/commit.txt`、`artifacts/emulator/difftest_profile.json`）
- 结论摘要：构造的最小自检程序在精确匹配 EMU 上观察到 VGEIN=1 执行 `csrrw x0,vstopei,x0` 后，G2 的 pending MSI 被同时清除（`HGEIP_BEFORE=0x6`、VGEIN=1/2 的 `vstopei` 分别为 `0x00050005`/`0x00060006`，claim 后 `HGEIP_AFTER=0`、`VSTOPEI_G2_AFTER=0`、`TRAPS=0`、`STATUS=BROADCAST_REPRODUCED`）；正确行为应为 `hgeip=0x4` 且 VGEIN=2 的 `vstopei=0x00060006`。RTL 根因是 `toAIA.vsClaim := vstopei.w.wen` 未按 `vgein` 选通，ChiselAIA 将全部 guest file 的 `pi` 设为 2 并共享 `fromCSR.claims(2)`，导致一次 claim 清除所有 guest interrupt file 自身 `eips` 中的 pending bit。

## 目录结构
- `case/`：原始 issue 元数据/描述、程序四件套与可回编译源码
  - `case/issue.json`：issue 信息、RTL 证据引用与 19 条 `trigger_conditions`
  - `case/programs/`：`bin/`、`elf/`、`disasm/`、`src/`（同 stem `repro_imsic_vstopei_claim_broadcast`）与 `programs.json`
- `artifacts/emulator/`：包内精确匹配 trace-enabled EMU 及构建/子模块/commit/config 证据
- `run/`：`result.json`、`version.json`、逐次运行记录 `run/runs/repro_imsic_vstopei_claim_broadcast.bin-selfcheck-v2/`、清理后的完整波形元数据、交付关键窗口 `run/wave/` 与事件文本 `run/wave/text/`
- `report/`：`run_report.md`、`repro_lesson.md`、`spec_analysis_report.md`/`spec_analysis.json`、`wave_analysis_report.md`/`wave_analysis.json`
- `environment/`：`versions.json`、`dependencies.json`
- `validation/`：`integrity.json`、`portability.json`、`reproduce.json`
- `manifest.json`、`SHA256SUMS`：生成的文件清单与校验和（覆盖除自身/`validation/integrity.json`/`run/wave_full/**` 外的包内文件）

## 快速校验
```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

## 快速复跑
```bash
# 包内相对路径执行；不生成完整波形（完整波形命令与清理元数据见下文“波形分析”）
artifacts/emulator/emu-03a882923215fff16c35e1b2faaf67af9561ee3b \
  -i case/programs/bin/repro_imsic_vstopei_claim_broadcast.bin \
  --no-diff --ram-size=256MB -I 100000 -C 60000
```
- 期望输出签名（UART 首行）：
  `RESULT: HGEIP_BEFORE=0000000000000006 VSTOPEI_G1_BEFORE=0000000000050005 VSTOPEI_G2_BEFORE=0000000000060006 HGEIP_AFTER=0000000000000000 VSTOPEI_G2_AFTER=0000000000000000 TRAPS=0000000000000000 STATUS=BROADCAST_REPRODUCED`
- 终止签名：`Core 0: HIT GOOD TRAP at pc = 0x8000025c`，退出码 0
- 超时/周期上限：`-I 100000`（最大指令数）、`-C 60000`（最大周期数）；历史运行 `instrCnt=2533`、`cycleCnt=18894`，耗时约 43 s
- 运行记录中的完整波形命令额外使用 `--dump-wave-full --wave-path=run/wave_full/repro_imsic_vstopei_claim_broadcast.bin-selfcheck-v2.vcd`，完整波形不随交付包提供

## 证据与判定
- 结构化结果：`run/result.json`（`verdict=reproduced`、`evidence=good_trap`、`deterministic_verdict=reproduced`、`is_rtl_bug=true`、`deliver=true`、`wave_analysis_required=true`）、`run/version.json`
- 运行日志：`run/runs/repro_imsic_vstopei_claim_broadcast.bin-selfcheck-v2/emu.log`
  - L1：`RESULT: HGEIP_BEFORE=0000000000000006 VSTOPEI_G1_BEFORE=0000000000050005 VSTOPEI_G2_BEFORE=0000000000060006 HGEIP_AFTER=0000000000000000 VSTOPEI_G2_AFTER=0000000000000000 TRAPS=0000000000000000 STATUS=BROADCAST_REPRODUCED`
  - L29892：`Core  0's Commit SHA is: 03a8829232, dirty: 0`
  - L29895：`Core 0: HIT GOOD TRAP at pc = 0x8000025c`
  - L29896：`Core-0 instrCnt = 2,533, cycleCnt = 18,894, IPC = 0.134064`
- 自检断言：正则匹配上述 RESULT 整行，禁用正则 `CHECK_FAILED|TIMEOUT|NO_BROADCAST` 无命中，`outcome=good_trap`，`matches_expected=true`；参考模型为 `selfcheck`（无 difftest 差异/断言）。
- 复现报告：`report/run_report.md`（含首个二级章节 `## 触发条件合取式`，与 `case/issue.json:trigger_conditions` 一致）
- RTL 出处：`NewCSR.scala:1431-1434`、`wrapper/CSR.scala:221,227-229`、ChiselAIA `IMSIC.scala:299-334,341-380,389-457`（精确 commit/子模块限定见报告）；AI 语义复核结论 `matches_issue`（置信度 0.99）。

## RISC-V 规范分析
已进行规范分析，结论 `violation`（置信度 `high`），依据官方 *The RISC-V Advanced Interrupt Architecture*（AIA）Version 1.0, Revised 20250312（经 `/xs-riscv-manual` 核验为最新正式版）：
- §3.9 Top external interrupt CSRs (mtopei, stopei, vstopei)，印刷页 28–29 / PDF 页 29–30：`vstopei` 与 `hstatus.VGEIN` 选中的单个 guest interrupt file 交互，写 `*topei` 只清除该 interrupt file 当前读出最高优先级 pending-and-enabled 中断对应的 pending bit。
- §3.10 Interrupt delivery and handling，印刷页 30 / PDF 页 31：guest interrupt files 的 pending-and-enabled 中断应通过 `hgeip` 可见；G2 被未选中文件的 claim 清 pending 造成静默 MSI 丢失。
- §6.1.2 Migrating a virtual hart to a different guest interrupt file step 5，印刷页 69 / PDF 页 70（并见 §8.3.3 step 3，印刷页 84 / PDF 页 85）：允许软件经 CSRS 写 `eip array`，本程序构建触发状态的做法合规。

详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析
完整波形在分析期间生成于 `run/wave_full/`（`repro_imsic_vstopei_claim_broadcast.bin-selfcheck-v2.vcd`，3,782,507,736 字节，SHA256 `4b5105a7663b4646de895b3561fdaee5b461730d4d03c6cdd2e3b96a332bf5ce`，`complete=true`，`truncated=false`），使用 wavekit 0.8.3（`VcdReader`，`TOP.clock` 上升沿，116 个层次化信号）分析后，报告写完已清理完整波形，原始路径、字节数、SHA256、`complete` 及 `purged`/`purged_at`/`purge_reason` 保留在清理元数据中（`run/result.json`、`run/runs/.../result.json`、`run/wave/wave_manifest.json`、`report/wave_analysis.json`）；完整波形未进入交付包、`manifest.json` 或 `SHA256SUMS`。交付关键窗口见 `run/wave/repro_imsic_vstopei_claim_broadcast.bin-selfcheck-v2_window.vcd`（cycle 8661..9127，38,116 字节，SHA256 `40c544a66174b5101b27fbdfdf8090bf8b8b96f0872152a14cd8d4f1aff31011`），事件文本见 `run/wave/text/repro_imsic_vstopei_claim_broadcast.bin-selfcheck-v2_events.txt`（6,859 字节，SHA256 `66c81751e7c26adb278110515f31699478a9ab0bd1440b2ce30347caa093c331`），波形清单见 `run/wave/wave_manifest.json`，分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`；波形一致性判定 `consistent`（置信度 `high`）。核心波形证据：门控提交确认目标 `csrrw x0,vstopei,x0` 仅于 cycle 8815 提交一次；cycle 8813 `toAIA_vgein=1`、`toAIA_vsClaim=1`、`fromCSR_claims_2=1` 且 `intFile_2..intFile_8` 的 `fromCSR_claim` 全为 1，下一 cycle 8814 G1/G2 的 `eips_0` 从 `0x20`/`0x40` 同时清为 0，而 `eies_0` 与 `eidelivery=1` 不变。

## 已知限制与未验证项
- 独立环境复现：`validation/reproduce.json` 状态 `pass`（收尾阶段在 `/dev/shm` 包副本中校验 `SHA256SUMS`、清除项目环境变量并强制完整波形复跑，退出码、事件签名、自检结果与计数一致）。
- 推断项：issue `metadata.json` 的 `rtl_commit` 为空且未给出 `CONFIG`/`NUM_CORES`；`03a882923215fff16c35e1b2faaf67af9561ee3b` 系按 issue 创建日期 2026-07-23 与共享 verified EMU 内嵌 marker `03a8829232, dirty: 0` 推断，并核对其提交日期（2026-07-23 01:02:55 +0800）、`origin/kunminghu-v2` 分支及 RTL 引用路径；`DefaultConfig`/`NUM_CORES=1` 来自 `artifacts/emulator/build.log` 记录（`config DefaultConfig`、`cores 1`、`trace=vcd`、ChiselAIA `6c758a7db9665964407e731fc0283a184619f00e`、`build_exit=0`）与运行时单 Core 0。
- 构造程序：issue 为 static analysis 自动检测，无原始程序/日志附件；`case/programs/` 四件套均为按 issue 描述构造的最小自检程序。其中 `elf_kind=reconstructed`，由同一 `.s` 与 `case/programs/src/link.ld` 用 xPack GNU RISC-V Embedded GCC 15.2.0 重建，不声称与不存在的原始 ELF 一致；重建 BIN 与原 BIN 逐字节一致（SHA256 `5fa79dd9a72f23f1f32b0f507ee2c07a69d0cab049c7c8baf7fdf7c9dfb476db`）。
- 运行模式：采用 `selfcheck`（`--no-diff`），无外部 Spike/NEMU 参考模型库；判定依赖 UART RESULT 自检与平台 good trap。
- 触发路径：程序通过 `vsiselect/vsireg` 间接 CSR 写 `eip0` 置 pending，未使用平台 MMIO MSI 注入路径；AIA §3.8.3/§6.1.2 明确允许间接 CSR 写 `eip` 数组，因此复现聚焦 `vstopei` claim 广播缺陷，不覆盖 MMIO IMSIC 写路径。
- 波形分析未确认项：C5/C6（issue 为静态分析无原始运行时值，且程序 `TRAPS=0`）保持 unknown，不构成矛盾；未逐字段核对 Privileged ISA 手册 `hgeip` bit 编号定义，未覆盖 PLIC/APLIC/MRIF 或其它 CONFIG/核数/vgein 组合。
- 评论：`metadata.json` 标明 `has_comments=false`，未抓取或伪造 GitHub 评论。
- 哈希漂移：无；包内 EMU 与本次运行 EMU 为同一文件（SHA256 `94680c3717ca1bce61711e0f68aba1101c7a40129e9944dea60f88a6bcff16de`）。

## 文件来源
- 原始材料：`case/issue.json`（由输入 issue 的 `metadata.json`、`description.md` 整理，保留静态分析引用与 `source/program-01.scala..05.scala` 证据说明）；`has_comments=false`，无评论文件。
- 构造程序与恢复源码：`case/programs/src/repro_imsic_vstopei_claim_broadcast.s`、`case/programs/src/link.ld`、`case/programs/src/build.sh`；产物 `case/programs/bin/repro_imsic_vstopei_claim_broadcast.bin`、`elf/repro_imsic_vstopei_claim_broadcast.elf`（reconstructed）、`disasm/repro_imsic_vstopei_claim_broadcast.disasm`；元数据见 `case/programs/programs.json`。
- EMU 与构建证据：来自共享 verified EMU 目录的只读复制，位于 `artifacts/emulator/`（`emu-03a882923215fff16c35e1b2faaf67af9561ee3b`、`build.log`、`submodules.txt`、`commit.txt`、`local_index.json`、`difftest_profile.json`、`emu.sha256`）。
- 运行产物、波形与报告：`run/`、`report/` 由本次 xs-repro 流程生成；`report/wave_analysis_*`、`report/spec_analysis_*` 分别由 wavekit 分析与 AIA v1.0 官方规范核验产生。
- 生成元数据：`manifest.json`、`SHA256SUMS`、`environment/`、`validation/` 由 xs-repro 的 `scripts/build_delivery_package.py`、`scripts/isolated_rerun.py` 与 `scripts/finalize_repro.py` 生成。
