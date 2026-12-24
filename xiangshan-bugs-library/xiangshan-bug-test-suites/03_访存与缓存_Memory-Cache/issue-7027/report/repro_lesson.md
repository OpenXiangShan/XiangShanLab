# #7027 复现经验

## 关键点

- 该 bug 的触发需要同时具备两个条件：L1D 中同一物理行 `Y` 的可缓存副本带 delayed TL corrupt 标记，以及随后一条 PBMT=NC/IO 的 alias load 首次访问 `Y`。单独 corrupt 只会让 cacheable 重载触发 cause 19 并正常继续；单独 PBMT=NC/IO alias load 在无 corrupt 时正常完成。
- 构造程序使用 `#define NOINJ 1` 生成同源对照（`nc-control`、`io-control`），否则 `nc-err`/`io-err` 在 alias load 后不再产生 UART `v` 行；对照是排除启动、页表、Svpbmt/Sv39、UART 自检问题的最直接证据。
- 精确 EMU 以 `-DCONFIG_NO_DIFFTEST` 构建，无 `HIT GOOD TRAP`/`EXCEEDING` 输出；采用 UART `--expect-regex`/`--forbid-regex` 自检、commit marker 与 `-C 15000` 上限即可区分 err 挂起与 control 完成，并控制完整 VCD 体积。
- 波形一致性分析选择每个 run 可在反汇编与波形 trap CSR 中共同验证的目标 PC：err 为 cacheable 重载 `0x80000180`（cause 19、`mepc` 匹配、`mtval=0x80500000`），control 为 `ecall` `0x800001fc`（cause 9、`mepc` 匹配）；目标 PC 在 ROB commit PC 信号中也被观察到，C1-C5 全部通过。
- Sv39 超级页在 S 模式运行前需设置 `mstatus.MPP=S`（而非清零 mstatus，否则从 M 模式返回后进入 U 模式并因叶子 PTE `U=0` 触发 instruction page fault）。
- 原始附件 `nc-first-pass-err.zip` 不可得（HTTP 404）；从 issue 描述、Environment 与 `source/program-*.scala` 重建最小程序时，需保留 CtrlUnit 注入、Svpbmt/PBMT 页表项、S 模式切换和同物理行 alias 访问这些关键要素。

## 复现步骤摘要

1. 用 `case/programs/src/build.sh <output-dir>` 重建四个程序并验证 BIN/ELF 逐字节一致。
2. 使用包内精确匹配 EMU：`-i case/programs/bin/<stem>.bin --no-diff -C 15000 --dump-wave-full --wave-path=run/wave_full/<run>.vcd`。
3. 检查 UART 输出：err 为 `S/r 01/n` 且无 `v`；control 为 `S/r 00/n/v 0000000000000000 00 00`；确认日志中 `Core  0's Commit SHA is: 9c53db086a, dirty: 0`。
4. 运行 `wave_analyze.py` 分析全部 run，确认 `bug_consistency.verdict=consistent`，生成 `run/wave/` 与 `report/wave_analysis_report.md`。
5. 运行 `finalize_repro.py` 完成清理、打包、隔离复跑与严格校验。
