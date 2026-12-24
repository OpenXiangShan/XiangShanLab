# #7222 [Bug] LoadMisalignBuffer and StoreMisalignBuffer drop uop.trigger on kunminghu-v2, writing trapPC into mtval/stval (and dropping DebugMode triggers) — 交付说明

## 结论

`reproduced`，`is_rtl_bug=true`，`deliver=true`。两个 issue 提供的最小自检程序在精确匹配的 v2 RTL EMU（`7a1bbc60873e61307c0c8cbe7c7242392f9c07bb`，`DefaultConfig`/`DefaultConfig`，1 核，trace+wave 开启）上运行时触发 `mcause=3` 断点异常，但 mtval 被写入 trapPC 而非故障内存虚拟地址 0x80001010，与 issue 报告及 RTL 源码缺陷机制一致。

## 目录结构

- `case/`：issue 元数据、附件与程序四件套（`bin/`、`elf/`、`disasm/`、`src/`）及 `programs.json`
- `artifacts/emulator/`：精确匹配 EMU 与构建证据元数据（`metadata.json`、`local_index.json`）
- `run/`：`version.json`、`result.json`、每次运行的日志与命令记录（`runs/`）、派生关键窗口 `wave/`
- `report/`：`run_report.md`、`spec_analysis_report.md`、`spec_analysis.json`、`wave_analysis_report.md`、`wave_analysis.json`、`repro_lesson.md`
- `environment/`、`validation/`、`manifest.json`、`SHA256SUMS`：收尾生成的记录与校验文件

## 快速校验

```bash
sha256sum -c SHA256SUMS
python3 "$HOME/.claude/skills/xs-repro/scripts/build_delivery_package.py" --check .
```

## 快速复跑

在包根目录执行（每次运行约 50–65 秒，需完整波形；自检程序终端 `HIT GOOD TRAP` 不区分对错，必须核对终端 PC）：

```bash
artifacts/emulator/emu-7a1bbc60873e61307c0c8cbe7c7242392f9c07bb \
  -i case/programs/bin/repro_ld_cross16b_eq.bin \
  --no-diff --ram-size=256MB -I 100000 -C 30000 \
  --dump-wave-full --wave-path=run/wave_full/repro_ld_cross16b_eq-selfcheck.vcd
```

期望复现签名：`mcause=3`，`mepc=0x80000070`，`mtval` 等于 trapPC（走 `bug_mtval_is_pc` 分支），日志出现 `Core 0: HIT GOOD TRAP at pc = 0x800000c0`，`Core-0 instrCnt = 49, cycleCnt = 8,551`。修复后应终端 `HIT GOOD TRAP at pc = 0x800000d0`（`pass_trap` 分支，mtval=0x80001010）。

```bash
artifacts/emulator/emu-7a1bbc60873e61307c0c8cbe7c7242392f9c07bb \
  -i case/programs/bin/repro_vst_cross16b_eq.bin \
  --no-diff --ram-size=256MB -I 100000 -C 30000 \
  --dump-wave-full --wave-path=run/wave_full/repro_vst_cross16b_eq-selfcheck.vcd
```

期望复现签名：`mcause=3`，`mepc=0x80000084`，`mtval` 等于 trapPC（走 `bug_mtval_is_pc` 分支），日志出现 `Core 0: HIT GOOD TRAP at pc = 0x800000d4`，`Core-0 instrCnt = 54, cycleCnt = 8,554`。修复后应终端 `HIT GOOD TRAP at pc = 0x800000e4`（`pass_trap` 分支，mtval=0x80001010）。

## 证据与判定

- 运行记录：`run/runs/repro_ld_cross16b_eq-selfcheck/emu.log` 与 `run/runs/repro_vst_cross16b_eq-selfcheck/emu.log`（L29841 提交校验 `7a1bbc6087, dirty: 0`，L29844 终端 PC，L29845 指令/周期计数）。
- 反汇编：`case/programs/disasm/repro_ld_cross16b_eq.disasm`（触发 `ld t0,0(a5)` @ `0x80000070`）与 `case/programs/disasm/repro_vst_cross16b_eq.disasm`（触发 `vsse64.v v24,(a5),x0` @ `0x80000084`）。
- RTL 根因：`LoadMisalignBuffer.scala`/`StoreMisalignBuffer.scala` 未保存 `resp.uop.trigger`，标量写回沿用 `req.uop`，向量写回硬编码 `TriggerAction.None`；`Rob.scala:660-666` 将 `EX_BP && trigger===None` 判为 `isPcBkpt`，`TrapEntryMEvent.scala:73-100` 选择 `tvalFillPc` 写入 trapPC。
- 判定与语义复核详见 `report/run_report.md` 与 `run/result.json`。

## RISC-V 规范分析

规范判定 `violation`（Privileged Architecture v20260120，§3.1.16 mtval 印刷页 52 / PDF 页 59，§12.1.9 stval，§15.2.17 vstval；mcause=3 报告本身符合 §3.1.15 Table 16）。详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析

每次运行均在 `run/wave_full/` 采集完整波形（标量 1,677,660,852 字节 SHA256 `8965be148b50b7c52e927b6805fc0ad6c4ce1db3452233469cfb8a76247c3948`；向量 1,680,284,940 字节 SHA256 `c620fc3aab5fbeafa8d5bdb413c34259aee272ada6b8a14942694751d3642c57`），使用 wavekit 分析后已清理完整波形，仅在 `run/result.json`、`report/wave_analysis.json`、`report/wave_analysis_report.md` 中保留路径、字节数、SHA256、`complete` 与 `purged`/`purged_at`/`purge_reason` 元数据。交付包仅包含派生关键窗口 `run/wave/`（含 `wave_manifest.json` 及两个运行的关键窗口/事件文本），详细信息见 `report/wave_analysis_report.md`；`run/result.json` 中 `wave.bug_consistency.verdict=consistent`。

## 已知限制与未验证项

- 原始 issue 只提供 `.S` 与 linker script，没有原始 ELF/BIN；包内 ELF 为按 `case/programs/src/build.sh` 重建并标为 `reconstructed`。重建 BIN 与包内 BIN 逐字节一致；重建 ELF 仅 STT_FILE 临时对象名不同，disasm 仅头路径不同。
- 两个程序使用 `--no-diff` 自检（与 issue 报告一致），无外部 Spike/NEMU 参考库；判定依赖终端 PC 分支与波形 CSR 快照。
- 程序用 `.word 0x0000006b` 自检退出，emu 统一打印 `HIT GOOD TRAP`，不能仅凭该字样判定通过。
- `action=1` DebugMode trigger 丢弃是 issue 与 RTL 分析结论，本包未运行时触发 DebugMode；S-mode/VS-mode 的 stval/vstval 影响为源码级推导，未单独运行。
- 对比分支 `04d38fe2acf604921bc3fe74b34e39a93a0115bc` 未在本包运行。
- 独立环境复跑状态：`validation/reproduce.json`（收尾生成，见该文件）。

## 文件来源

- issue 元数据与附件：`case/attachments/issue-7222/`（`description.md`、`metadata.json`、`source/program-01.txt`–`program-08.scala`）。
- 程序源码：`case/programs/src/repro_ld_cross16b_eq.s` 与 `repro_vst_cross16b_eq.s` 分别与附件 `program-02.S`、`program-03.S` 逐字节相同；`link.ld` 与 `program-01.txt` 相同。
- EMU：来自项目共享只读 `artifacts/legacy-build/` 中与 issue commit/config/cores 精确匹配的预构建 trace-enabled EMU，复制元数据记录于 `artifacts/emulator/`。
- RTL 源码引用来自克隆仓库 `7a1bbc60873e61307c0c8cbe7c7242392f9c07bb`；规范引用来自官方 RISC-V ISA Manual v20260120。
