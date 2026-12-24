# #7123 [Bug] PLIC can assert mip.MEIP when machine-level eidelivery = 0 — 交付说明

## 结论

- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`；`issue_validity=valid`；`semantic_verdict=matches_issue`
- RTL commit：`3624cdcaa6e8db6f969120fb983d800a2d9005d7`；CONFIG：`XSNoCTopConfig`；NUM_CORES：`1`；EMU：`matched`（包内隔离精确构建 `artifacts/emulator/emu-3624cdcaa6e8db6f969120fb983d800a2d9005d7`，SHA256 `2254b84322484c8f041d4f3289749c46a20583af353696ad9accd84192a96be7`）
- 参考模型：`selfcheck`（`--no-diff`，UART `RESULT` 自检；未使用外部 Spike/NEMU 参考库）
- 核心 bug：`src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:302` 的 `regOut.MEIP := platformIRP.MEIP || aiaToCSR.meip` 将 PLIC 的 `platformIRP.MEIP` 与 IMSIC 的 `aiaToCSR.meip` 直接相或，未对 PLIC 路径做 machine-level `eidelivery` 门控；ChiselAIA `IMSIC.scala:258` 的 `fixEIDelivery(x)=x & 1.U` 仅支持 0/1，因此写入并读回 `eidelivery=0` 后，PLIC source 1 pending 仍把 `mip.MEIP` 置 1，违反 AIA §3.8.1/§3.10 的禁用投递语义。
- 规范分析：`violation`（AIA v1.0，置信度 `high`）；波形一致性：`consistent`（置信度 `high`）

## 目录结构

- `case/`：原始 issue 描述/元数据/附件（`case/attachments/issue-7123/`）、`case/issue.json`、构造程序四件套（`case/programs/bin|elf|disasm|src/`）与 `case/programs/programs.json`
- `artifacts/`：包内精确匹配 EMU 二进制、构建日志与 commit/config 证据（`artifacts/emulator/`）；无需外部参考库
- `run/`：运行版本与结果（`run/version.json`、`run/result.json`）、每次运行记录（`run/runs/`）、完整波形清理元数据与派生关键窗口（`run/wave/`）
- `report/`：复现报告 `report/run_report.md`、RISC-V 规范分析 `report/spec_analysis_report.md`/`spec_analysis.json`、波形分析 `report/wave_analysis_report.md`/`wave_analysis.json`、`report/repro_lesson.md`
- `environment/`：记录运行环境与依赖的主机/包信息（`environment/versions.json`、`dependencies.json`）
- `validation/`：完整性、可移植性与独立环境复跑记录（`validation/integrity.json`、`portability.json`、`reproduce.json`）

## 快速校验

```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

`manifest.json` 与 `SHA256SUMS` 由打包工具生成，不包含 `run/wave_full/**`；完整波形仅用于本地分析，不进入交付。

## 快速复跑

在包根目录执行（使用相对路径；完整波形约 2.69 GB，分析后请清理）：

```bash
mkdir -p run/wave_full
artifacts/emulator/emu-3624cdcaa6e8db6f969120fb983d800a2d9005d7 \
  -i case/programs/bin/repro_plic_eidelivery.bin \
  --no-diff -C 30000 \
  --dump-wave-full \
  --wave-path=run/wave_full/repro_plic_eidelivery.bin-selfcheck.vcd
```

期望输出签名：

```text
RESULT:  eidelivery=0000000000000000 pending=0000000000000002 mip=0000000000000800 mie=0000000000000000 BUG_REPRODUCED
```

终态应为 `HIT GOOD TRAP at pc = 0x800001a0`；程序自检匹配 `^RESULT: .* BUG_REPRODUCED$` 且 outcome 为 `good_trap`。周期上限 `-C 30000`，运行超时记录为 2400 s（本次实际 77.502 s，exit_code=0）。本次运行的完整环境与独立复跑记录见 `validation/reproduce.json`。

## 证据与判定

- 运行 ID：`repro_plic_eidelivery.bin-selfcheck`；日志 `run/runs/repro_plic_eidelivery.bin-selfcheck/emu.log`（L1 为 UART `RESULT` 行，L27920 为 `Core  0's Commit SHA is: 3624cdcaa6, dirty: 0`，L27923 为 `HIT GOOD TRAP at pc = 0x800001a0`，L27924 为 `instrCnt = 1,753, cycleCnt = 13,915, IPC = 0.125979`）
- 判定依据：写入并读回 `eidelivery=0000000000000000` 后，PLIC source 1 `pending=0000000000000002`、`mie=0`、`mip=0000000000000800`（MEIP=1），与 issue 描述一致；RTL 源码 `MachineLevel.scala:302` 对 PLIC 与 IMSIC MEIP 无条件相或，`eidelivery=0` 只门控 IMSIC 侧；规范要求 `eidelivery=0` 时外部中断投递禁用，`mip.MEIP` 应为 0
- 详细报告：`report/run_report.md`；结构化记录：`run/result.json`、`run/version.json`；反汇编：`case/programs/disasm/repro_plic_eidelivery.disasm`（`0x800000c8: csrrs x20,mip,x0`）

## RISC-V 规范分析

先通过 `/xs-riscv-manual` 在线核验最新正式版 RISC-V Privileged ISA Manual `v20260120`（核验时间 `2026-12-23T14:58:38+08:00`），该卷仅 CSR listing 提及 `eidelivery`，不含 AIA §3.8.1 规范正文；随后直接核验官方 `The RISC-V Advanced Interrupt Architecture`（AIA）`v1.0` 文档与官方 PDF（`https://docs.riscv.org/reference/aia/v1.0/index.html`、`https://docs.riscv.org/reference/aia/v1.0/_attachments/riscv-interrupts.pdf`）。总体判定 `violation`（置信度 `high`），涉及 §3.8.1 External interrupt delivery enable register (eidelivery)（印刷页 27 / PDF 页 28）与 §3.10 Interrupt delivery and handling（印刷页 30 / PDF 页 31）。详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析

完整波形在分析期间生成于 `run/wave_full/repro_plic_eidelivery.bin-selfcheck.vcd`（2,685,129,371 bytes，SHA256 `889d917ae9ad539ba67d00e70ea1d3c39e3973a84cf16e8ebfda2fed87c09415`，complete=true），已用 wavekit 0.8.3 按 `TOP.clock` 上升沿分析，随后清理完整波形并在 `run/result.json`、`run/runs/.../result.json`、`run/wave/wave_manifest.json`、`report/wave_analysis.json` 保留路径、字节数、SHA256、`complete` 与 `purged`/`purged_at`/`purge_reason` 元数据；完整波形不进入交付。交付的关键窗口与文本摘录在 `run/wave/`（`run/wave/repro_plic_eidelivery_window.vcd`，48,186 bytes，58 个信号含 PLIC/IMSIC/NewCSR 内部信号，绝对 cycles 5650..6304；`run/wave/text/repro_plic_eidelivery_events.txt`），清单见 `run/wave/wave_manifest.json`。分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`；`bug_consistency.verdict=consistent`（置信度 `high`）。人工复核将自动 C5 记 `unknown`（目标 PC 为非 trap CSR 读，窗口内无 trap，C5 trap PC 相等语义不适用），并将 C6 改为 `pass`，以 PLIC pending→context0 输出→backend→`platformIRP_MEIP`→`mip.regOut_MEIP`→CSR 读回 `0x800` 与 IMSIC 路径全 0 的证据完成因果闭环。

## 已知限制与未验证项

- 输入 issue 只提供 `description.md` 与 `source/program-01.scala`（一行缺陷代码片段），没有原始 BIN/ELF 或可运行复现程序；`case/programs/elf/repro_plic_eidelivery.elf` 是由构造源码重建的 `reconstructed` ELF，不声称与不存在的原始 ELF 一致。
- issue 指定环境为 `XSNoCTop with both PLIC and IMSIC connected`，未明确 CONFIG 类名/NUM_CORES 与参考模型日志；共享 EMU 索引在 3624cdcaa6 缺少 `XSNoCTopConfig` 精确匹配，先做只读 `/xs-static-emu --dry-run` 规划后，在共享目录之外隔离 worktree 按精确 commit 构建 `CONFIG=XSNoCTopConfig`、`NUM_CORES=1`、`EMU_TRACE=1`、`EMU_THREADS=16` trace-enabled EMU，并采用 `--no-diff` UART 自检（未运行外部 Spike/NEMU 参考库）。共享 `artifacts/emu/`、`artifacts/legacy-build/` 与 issue 输入目录未修改。
- `src/test/scala/top/SimTop.scala` 的 `XiangShanSim` harness 始终构造 `XSTop`；本次 elaboration config 为 `UseXSNoCTop=true` 的 `XSNoCTopConfig`，`artifacts/emulator/build.log` 确认 PLIC interrupt map `[1,64]=>plicSource`、`[65,65]=>beu` 与 IMSIC/APLIC 配置均存在并连接。
- 规范分析基于官方 AIA v1.0；未核对 PLIC 独立规范、S/U/VS 级 eidelivery 与可选 `0x40000000` PLIC/APLIC 直连模式。
- 只运行一个程序、一次运行、单核配置；完整波形约 2.69 GB，分析完成后已按策略清理并保留元数据，交付包只包含 `run/wave/` 下的关键窗口与文本摘录。
- 独立环境复跑由 `finalize_repro.py` 的 isolated rerun 在 `/dev/shm` 包副本执行，结果以 `validation/reproduce.json` 为准。

## 文件来源

- 原始 issue 材料：`case/attachments/issue-7123/`（`description.md`、`metadata.json`、`issue.json`、`source/program-01.scala` 等）与 `case/issue.json`
- 构造/生成程序：`case/programs/src/repro_plic_eidelivery.s`、`link.ld`、`build.sh` 为基于 issue 描述构造的可回编译源码；`case/programs/{bin,elf,disasm}/repro_plic_eidelivery.*` 由该源码重建并逐字节自检（见 `case/programs/programs.json`）
- 包内 EMU：`artifacts/emulator/emu-3624cdcaa6e8db6f969120fb983d800a2d9005d7`、`build.log`、`local_index.json`，来自共享目录之外的隔离精确 commit/config 构建，未修改共享输入或构建目录
- 运行与分析产物：`run/`、`report/`；打包生成的元数据：`manifest.json`、`SHA256SUMS`、`environment/`、`validation/`
