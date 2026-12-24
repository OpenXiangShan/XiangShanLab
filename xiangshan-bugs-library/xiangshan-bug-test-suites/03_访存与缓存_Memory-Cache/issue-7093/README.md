# #7093 MainPipe: AMO executes twice on BtoT grow-permission failure — 交付说明

## 结论

`reproduced=true`，`is_rtl_bug=true`，`deliver=true`。在精确匹配 issue RTL commit `3624cdcaa6e8db6f969120fb983d800a2d9005d7`、配置 `KunminghuV2Config`/`KunminghuV2Config`、1 核的 trace-enabled EMU 上实际运行两个 `--no-diff` 自检程序：`amo-refill-replay.bin` 退出码 1、`HIT BAD TRAP at pc = 0x800001b0`（64 个动态 AMO 中 28 个返回 t0=1），`amo-control.bin` 退出码 0、`HIT GOOD TRAP at pc = 0x800001b0`（64/64 返回 t0=0）。波形与 RTL 分析确认 `MainPipe.scala:897` 在 BtoT grow-permission 失败时用 `s2_req.isAMO` 触发 replay 且请求继续进入 s3，造成同一 AMO 执行两次；参考模型为 selfcheck（无外部 Spike/NEMU）。详细判定见 `report/run_report.md` 与 `run/result.json`。

## 目录结构

- `case/`：issue 元数据、附件（`case/attachments/issue-7093/`）、程序四件套 `case/programs/{bin,elf,disasm,src}/` 与 `programs.json`。
- `artifacts/emulator/`：精确匹配 EMU 元数据与构建日志证据（`metadata.json`、`local_index.json`、`build.log`），共享构建目录只读使用。
- `run/`：`result.json`、`version.json`、两次运行记录 `run/runs/<run>/`，以及派生的关键窗口与事件文本 `run/wave/`（含 `wave_manifest.json`）。
- `report/`：`run_report.md`、`spec_analysis_report.md`、`spec_analysis.json`、`wave_analysis_report.md`、`wave_analysis.json`、`repro_lesson.md`。
- `environment/`、`validation/`、`manifest.json`、`SHA256SUMS`：收尾生成的元数据、依赖、可移植性与校验文件。

## 快速校验

在包根目录执行：

```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

交付严格校验（收尾后对交付副本执行）：

```bash
python3 <xs-repro-skill-dir>/scripts/finalize_repro.py --check .
```

## 快速复跑

在包根目录执行（每次约 11–20 分钟，须用 trace-enabled EMU 生成完整波形，`--no-diff` 自检）：

```bash
artifacts/emulator/emu-3624cdcaa6e8db6f969120fb983d800a2d9005d7 \
  -i case/programs/bin/amo-refill-replay.bin \
  --no-diff -C 600000 --dump-wave-full \
  --wave-path=run/wave_full/amo-refill-replay-selfcheck.vcd
```

期望结果：退出码 1，日志 `Core 0: HIT BAD TRAP at pc = 0x800001b0`，`Core-0 instrCnt = 12,951, cycleCnt = 29,823`，64 个动态 AMO 中 28 个返回 t0=1。

```bash
artifacts/emulator/emu-3624cdcaa6e8db6f969120fb983d800a2d9005d7 \
  -i case/programs/bin/amo-control.bin \
  --no-diff -C 600000 --dump-wave-full \
  --wave-path=run/wave_full/amo-control-selfcheck.vcd
```

期望结果：退出码 0，日志 `Core 0: HIT GOOD TRAP at pc = 0x800001b0`，`Core-0 instrCnt = 12,895, cycleCnt = 27,858`，64/64 动态 AMO 返回 t0=0。

两次运行命令行与运行环境记录见 `run/runs/<run>/result.json`；波形采集成功且完整，完整波形分析后已清理（元数据保留）。

## 证据与判定

- 运行记录：`run/runs/amo-refill-replay-selfcheck/emu.log` 与 `run/runs/amo-control-selfcheck/emu.log`；repro 日志 L27923/L27924 为 BAD TRAP 与计数，control 日志对应 GOOD TRAP 与计数；两次日志均含提交标记 `3624cdcaa6, dirty: 0`。
- 反汇编：`case/programs/disasm/amo-refill-replay.disasm` 与 `amo-control.disasm`，触发 AMO 均为 `0x80000174: 006732af amoadd.d t0,t1,(a4)`，自检 trap 均为 `0x800001b0: .word 0x0005006b`。
- 波形关键证据：repro 首个异常组 AU 输入 cycle 15308，15325-15326 `s2_grow_perm_fail=1` 且 `atomic_replay_resp_valid=1` 同时 `s2_fire_to_s3=1`，15326 AU 在 state5 消费 replay，15328 s3 执行 AMO 写出 data=0，15329 state4 忽略 hit；重试 15381/15383/15397/15400/15402 第二次执行，15403 AU_DRESP data=1，15405 AU_OUT `data=0x1`，15407 ROB lane0 提交 PC `0x80000174`；全 run 28/64 组返回 1。control 同组单次执行返回 0，全 run 无 `s2_grow_perm_fail`。
- RTL 根因：`MainPipe.scala:897` 使用 `s2_req.isAMO`（应为 `s2_isAMO`，`:406,412-413`），`:466-467` grow-perm fail，`:478-485` 允许 refill 进 s3，`:857-864`；`AtomicsUnit.scala:337-369` replay 回 state4 并忽略 hit。上游修复 `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` 仅改 `s2_req.isAMO -> s2_isAMO`。
- 判定与语义复核详见 `report/run_report.md`、`report/wave_analysis_report.md` 与 `run/result.json`；完整校验记录见 `validation/reproduce.json`。

## RISC-V 规范分析

规范判定 `overall_verdict=violation`（高置信度）：RISC-V Unprivileged ISA Manual v20260120 §13.4 Zaamo，`amoadd.d` 对相同地址执行一次原子读改写并返回原值，重复执行两次违反原子操作语义。详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析

每次运行均在 `run/wave_full/` 采集完整波形（repro 6,668,493,949 字节 SHA256 `a0344731433e3db7edcacdd94c8f2167c769ce5a28f36d8015ebe308ba25c135`；control 6,266,288,727 字节 SHA256 `886ff2aec59a7d19fe6cda681b5196e249341c0d177f95722082897b2b475b2b`），使用 wavekit 分析并生成派生窗口后已清理完整波形，仅在元数据中保留路径、字节数、SHA256、`complete` 与 `purged`/`purged_at`/`purge_reason`。交付包仅包含派生关键窗口 `run/wave/`（`wave_manifest.json`、窗口 VCD 与事件文本），详见 `report/wave_analysis_report.md`；`bug_consistency.verdict=consistent`（high）。

## 已知限制与未验证项

- 原始 issue 仅提供 BIN 附件，包内 ELF 由验证过的 `.s`/linker script 重建，标为 `elf_kind=reconstructed`；重建 BIN 与原始附件逐字节一致（见 `case/programs/programs.json`）。
- 两次运行均使用 `--no-diff` 自检（issue 程序自带判定），不使用 Spike/NEMU；issue 原始 difftest mismatch 通过波形 AU_OUT 值 `t0=1 @0x808000c8` 与报告值核对。
- 修复提交 `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` 未在本包运行，修复差异来自本地 git diff 核对。
- `s2_grow_perm_fail` 在 RTL 中无 `s2_valid` 门控，本包仅证明其在有效 s2 请求与 replay/s3 同周期的因果影响，未单独定量为额外架构错误。
- CSR/UART 架构检查（C5/C7）因程序未使用相关 CSR/UART 输出标为 unknown；已验证两个 run 无 trap CSR 更新（mcause/mepc/mtval/scause/sepc/stval 恒 0）。
- 独立环境复跑状态：`validation/reproduce.json`（收尾生成）。

## 文件来源

- issue 元数据与附件：`case/attachments/issue-7093/`（含 `description.md`、`metadata.json` 及原始程序附件）；原始 BIN 与包内 `case/programs/bin/*.bin` 逐字节一致。
- 程序源码：`case/programs/src/*.s` 与 `build.sh`/linker script 由 issue 附件恢复/整理，重建 ELF 标为 reconstructed，SHA256 记录在 `case/programs/programs.json` 与 `run/result.json:programs`。
- EMU：来自项目共享只读 `artifacts/legacy-build/` 的精确匹配 trace-enabled EMU，复制/记录元数据于 `artifacts/emulator/`；未修改共享索引与构建目录。
- RTL 源码引用来自 commit `3624cdcaa6e8db6f969120fb983d800a2d9005d7` 的 MainPipe/AtomicsUnit/DCacheWrapper；规范引用来自官方 RISC-V ISA Manual v20260120。
