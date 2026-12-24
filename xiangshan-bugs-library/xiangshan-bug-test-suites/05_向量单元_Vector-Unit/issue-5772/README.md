# #5772 vmv4r.v with misaligned registers dosen't raise illegal instruction exception — 交付说明

## 结论

- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`fb0b7e3ea72c1882af20956686346f33374d81cd`；CONFIG：`MinimalConfig`；NUM_CORES：`1`
- 参考模型：nemu `d046c0e9d6560f9c2f068e3973c9a7f904d6881c`；EMU：`artifacts/emulator/emu-fb0b7e3ea72c1882af20956686346f33374d81cd-MinimalConfig`（SHA256 `e3bdcb90f810511abfc53dd1d926fac1bad8c08a54f986f83b2b9a56b549bf33`，status `matched`）
- 核心问题：`VecExceptionGen` 的寄存器组对齐检查 `regNumIllegal` 仅对 `FuType.isVArithMem` 生效，而 `vmv4r.v` 译码为不属于 `vecArithOrMem` 的 `FuType.vmove`，导致保留的错位寄存器编码未触发非法指令异常而被提交为搬移并污染 v12–v15。

## 目录结构

- `case/`：原始 issue、评论、附件、程序四件套与可回编译源码（`case/programs/{bin,elf,disasm,src}/vmv4r_illInstr.*`）
- `artifacts/`：包内匹配 EMU、构建日志与参考模型（`artifacts/emulator/`、`artifacts/references/`）
- `run/`：运行记录、工具版本、结果与派生波形窗口（`run/runs/`、`run/wave/`、`run/result.json`、`run/version.json`）
- `report/`：复现报告、RISC-V 规范分析与波形分析
- `environment/`：版本与依赖
- `validation/`：完整性、可移植性与隔离复跑记录

## 快速校验

```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

`manifest.json` 与 `SHA256SUMS` 不包含 `run/wave_full/**` 完整波形。

## 快速复跑

```bash
timeout 60 artifacts/emulator/emu-fb0b7e3ea72c1882af20956686346f33374d81cd-MinimalConfig \
  -i case/programs/bin/vmv4r_illInstr.bin \
  --diff artifacts/references/ready-nemu.so \
  -I 100000 -C 200000 \
  --dump-wave-full --wave-path=run/wave_full/vmv4r_illInstr-nemu.vcd
```

期望输出：退出码 1，difftest 在 `pc = 0x0080001064` 报出 12 项不同（含 `a2`、`mode`、`mstatus`、`mtval`、`v12–v15`，`mtval right=0x000000009f61b657`，`wrong=0x00000000a6a12b77`），随后 `Core 0: ABORT at pc = 0x8000022c`，`instrCnt = 208`，`cycleCnt = 1,988`。超时/周期上限：命令使用 `-I 100000 -C 200000`，本地实测约 6.7 秒，外层 60 秒超时。复跑会生成完整波形，验证后可按策略清理。

## 证据与判定

- 运行：`run/runs/vmv4r_illInstr-nemu/emu.log`（命令、环境与结果见同目录 `command.json`、`environment.json`、`result.json`）
- 报告：`report/run_report.md`
- RTL 根因：`src/main/scala/xiangshan/backend/decode/VecExceptionGen.scala:53,240-262,299`、`VecDecoder.scala:359-362`、`src/main/scala/xiangshan/backend/fu/FuType.scala:47,117-121,201`
- 语义复核：`run/result.json:ai_triage.verdict=matches_issue`（confidence 0.99），`is_rtl_bug=true`。

## RISC-V 规范分析

见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`：使用 `/xs-riscv-manual` 校验最新正式版 Volume I `v20260120`。`v20260120` §31.16.6 Whole Vector Register Move（printed p.369 / PDF p.388）规定 NREG 只能为 1/2/4/8，源和目的向量寄存器编号必须按寄存器组大小对齐，否则编码为 reserved；§31.3.4.2（printed p.284 / PDF p.303）重复该分组对齐约束；但 §2.2 Base Instruction Formats（printed p.25 / PDF p.44）规定解码 reserved 指令的行为 UNSPECIFIED、可由平台决定。因此规范判定为 `ambiguous`（high confidence）：不能仅凭 reserved 条款断言强制规范违背，但结合 NEMU 参考模型 trap、XiangShan 自身 `regNumIllegal` 检查失效与 issue 的 confirmed 状态，仍确认其为真实 RTL 缺陷。

## 波形分析

完整波形在分析期间生成于 `run/wave_full/`（`run/wave_full/vmv4r_illInstr-nemu.vcd`，373197908 bytes，SHA256 `1e67bef49fffde7c3537470164910b37c043d1277d88989580c10fa09ef52089`，`complete=true`），使用 wavekit 0.8.3 分析后已清理，原始路径、字节数与 SHA256 保留在清理元数据中（`purged=true`）。交付关键窗口为 `run/wave/vmv4r_illInstr-nemu_window.vcd` 与事件文本 `run/wave/text/vmv4r_illInstr-nemu_events.txt`，波形清单见 `run/wave/wave_manifest.json`，分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`。波形与 log/issue 的一致性判定：`bug_consistency.verdict=consistent`（confidence `high`）；波形确认 DUT 在 `0x80001064` 提交 `0x9f61b657` 且未产生该指令的新 trap，CSR 状态与 difftest DUT 实际值一致。

## 已知限制与未验证项

- 独立环境复现：由 `finalize_repro.py` 调用 `isolated_rerun.py` 在包副本上执行并写入 `validation/reproduce.json`（写入前状态为 `not_run`；交付时最终状态以该文件为准）。
- 原始附件仅提供 raw 镜像与 `.s`，未提供原始 ELF；`case/programs/elf/vmv4r_illInstr.elf` 为 `reconstructed`，重建 BIN 与原始 BIN 逐字节一致（SHA256 `2acb8356635666307bbf68f9000c8c95557ede39c1d4a3138a60b066ec81a58d`）。
- issue 原报告日志显示 EMU 为 `dirty: 1`，本包静态 EMU 内嵌标记为 `fb0b7e3ea7, dirty: 0`；RTL commit 前缀一致，差异来自原报告者工作树状态。
- issue 未指定 `EMU_THREADS`；本包 EMU 构建日志记录 `threads=16`。
- 运行时提示 `constantin.txt` 不存在并使用默认初始化值；不影响本次 difftest 差异。
- 参考 NEMU 按 issue 指定 commit 与 `riscv64-xs-ref_defconfig` 隔离构建，`run_emu` 仅校验了 `.so` 的 SHA256，无法从 `.so` 本身验证 commit。
- RISC-V 规范 §2.2 允许平台决定 reserved 指令解码行为；未查到 XiangShan 平台规范文件明确声明 must-trap，平台期望依据来自 NEMU difftest 参考模型与 RTL 自身译码检查意图，故规范判定保留为 `ambiguous`。
- 波形未直接转储 `a2` 与 `v12–v15` 架构向量寄存器值，以 difftest 日志及 ROB 提交 `ldest=12/realDestSize=4` 佐证；无 UART 自检行，C7 为 `unknown`。
- 未逐一验证其他向量指令（`vmv1r/2r/8r`、`vsm4r.vs` 等）的 reserved 对齐路径。

## 文件来源

- 原始材料：`case/issue.json`、`case/comments.*`、`case/attachments/`（`vmv4r_illInstr_mismatch.zip`、`program-01.S`、`program-02.txt`、`program-03.sh`）
- 恢复源码/重建程序：`case/programs/src/vmv4r_illInstr.s`（取自 zip 内 `vmv4r_illInstr.S`）、`vmv4r_illInstr.ld`、`build.sh`；`case/programs/elf/vmv4r_illInstr.elf` 为从该 `.s` 重建的 ELF；`case/programs/bin/vmv4r_illInstr.bin` 为原始 raw 镜像
- 生成元数据：`manifest.json`、`SHA256SUMS`、`environment/`、`validation/`、`run/version.json`、`run/result.json`、`run/runs/`、`run/wave/` 与 `report/`
