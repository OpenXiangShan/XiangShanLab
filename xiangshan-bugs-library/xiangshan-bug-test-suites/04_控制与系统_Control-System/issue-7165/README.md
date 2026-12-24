# #7165 复现包

## 结论

- Issue：#7165 `[BUG] CSR: mtval2/htval of an instruction guest-page fault on the first fetch after a guest satp write is formatted like a virtual address via genTrapVA`
- 判定：`verdict=reproduced`，`reproduced=true`，`program_reproduced=true`，`is_rtl_bug=true`，`deliver=true`
- RTL commit：`120f25407b34454154b8ef8a5605784ceac908b0`；配置：`DefaultConfig`，1 core，trace=vcd，difftest=NEMU
- 核心根因：`TrapEntryMEvent`/`TrapEntryHSEvent` 在 `satpFlushFirstFetchFault` 路径无条件用 `genTrapVA` 格式化 `trapPcGPA`，当 `vsatp.MODE` 仍为 Sv39 时把 41 位 Sv39x4 GPA `0x0000008000001000` 按 40 位有符号数符号扩展为 `0xffffff8000001000`，写入 `mtval2`/`htval` 错误值 `0x3fffffe000000400`（应为 `0` 或 `0x0000002000000400`；与 issue 报告错误值 `0x3FFF_FFE0_0000_0400` 一致）。
- 波形分析：`consistent`（`high`）；规范分析：`violation`（`high`，v20260120 latest_verified）。

## 目录结构

- `case/issue.json`：issue 身份、期望/实际行为、配置与参考模型、RTL 证据。
- `case/programs/programs.json`：四个程序变体及四件套路径/SHA256/重建信息；`case/programs/{bin,elf,disasm,src}/`。
- `case/attachments/issue-7165/`：原 issue 描述、metadata、commit log 与 gist 附件（`hgpf.S`、`link.ld`、`fix.diff` 等）。
- `artifacts/emulator/`：打包的精确匹配 EMU 与构建证据；`artifacts/references/ready-nemu.so` 参考库。
- `run/version.json`、`run/result.json`：版本/运行/判定汇总；`run/runs/<run-id>/` 为各次运行命令、环境、日志与结果。
- `run/wave/`：波形分析派生窗口与文本事件摘录；`run/wave_full/` 仅在工作区分析期间存在，清理后保留元数据记录。
- `report/`：`run_report.md`、`wave_analysis.{md,json}`、`spec_analysis_report.md`、`spec_analysis.json`。
- `SHA256SUMS`：除完整波形外所有交付文件的校验清单（由收尾生成）。

## 快速校验

在包根目录运行校验（或通过 xs-repro 的 `finalize_repro.py --check <package>`）：

```bash
sha256sum -c SHA256SUMS
```

完整严格校验（workplace 收尾/交付前）使用 skill 的 `finalize_repro.py --check` 对交付目录执行；`run/wave_full/**` 不进入交付包，不应在交付目录中寻找完整波形。

## 快速复跑

在包根目录按包内相对路径运行任一程序（会产生 full waveform）：

```bash
artifacts/emulator/emu-120f25407b34454154b8ef8a5605784ceac908b0-DefaultConfig-c1-tvcd-th16-db1-ci0-d1   -i case/programs/bin/hgpf_v4_m.bin   --diff artifacts/references/ready-nemu.so   --ram-size=256MB -I 2000 -C 20000   --dump-wave-full --wave-path=run/wave_full/hgpf_v4_m.bin-nemu.vcd
```

VAR=4/5 × M/HS 四个变体的完整命令与结果见 `run/runs/<run-id>/command.json`、`result.json`；重建程序的 `case/programs/src/build.sh` 用法见 `case/programs/programs.json` 的 `rebuild` 字段。

## 证据与判定

- VAR=4 M-mode `hgpf_v4_m`：difftest 于 `0x80031000` 的 instruction guest-page fault 报告 `mtval2` right `0x0000002000000004` / wrong `0x3fffffe000000400`，`mtinst` right `0x0000000000003000` / wrong `0x0000000000000000`，ABORT。
- VAR=4 HS-mode `hgpf_v4_hs`：`htval`/`htinst` 同类差异，ABORT。
- VAR=5 M/HS 对照：无 `csrw satp`，同配置无 difftest 差异；波形显示 `0x80031000` 处 cause 20、正确 `mtval2`/`htval=0x0000002000000400` 后进入 trap handler 循环。
- 参考模型 `ready-nemu.so` 的 SHA256 与 XiangShan `120f25407b` 的 `ready-to-run` 子模块 commit `4cf9983569432035d41956c65e6a58724b5954be` 中 `riscv64-nemu-interpreter-so` 一致；详见 `run/version.json`。
- 详细判定与证据见 `report/run_report.md`、`run/result.json`。

## RISC-V 规范分析

- 授权规范：RISC-V Instruction Set Manual, Volume II: Privileged Architecture, `v20260120`（`latest_verified`），https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf。
- 结论：`violation`（`high`）；`mtval2`/`htval` 必须为 0 或故障 GPA 右移 2 位（§15.4.4 printed 173 / PDF 180；§15.2.8 printed 161 / PDF 168；§15.5.2 printed 176 / PDF 183）。DUT 的 `0x3fffffe000000400` 是合法 41 位 GPA 被符号扩展后的非法格式，无论以 RTL 故障 GPA `0x0000008000001000` 还是 NEMU 故障 GPA `0x0000008000000010` 衡量都违规。
- `csrw satp` 后未执行 `sfence.vma`，按 §12.1.11/§12.2.1 旧 VS 映射与新 `vsatp` 根页表项两个故障点均合法：DUT 实际故障 GPA 为 `0x0000008000001000`（合法值 `0` 或 `0x0000002000000400`，对应 issue 表期望），NEMU 选择隐含根页表项访问 GPA `0x0000008000000010`（合法值 `0` 或 `0x0000002000000004`，即 difftest right 值）。
- `mtinst`/`htinst` 差异同源：NEMU 的隐含 VS-stage PTE 访问路径按 §15.6.3 与 Table 56（printed 185 / PDF 192，续 printed 186 / PDF 193）必须写 `0x3000`；DUT 故障是最终 GPA 的 G-stage 转换失败，条件 (a) 不成立，写 0 合法，不单独构成 DUT 违规。
- 逐项引用、期望/观察与推理见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析

- wavekit 0.8.3，`report/wave_analysis.json` 判定 `consistent`（`high`），`report/wave_analysis_report.md` 记录 C1-C7 检查与关键事件；目标 PC 四个 run 均为 `0x80031000`。
- 关键窗口：`run/wave/*_window.vcd`；文本事件：`run/wave/text/*_events.txt`；manifest：`run/wave/wave_manifest.json`。
- 完整波形曾位于 `run/wave_full/`，仅用于分析；最终按策略清理并在元数据中保留路径、字节数、SHA256、`complete` 与 `purged`/`purged_at`/`purge_reason`，不进入交付包。

## 已知限制与未验证项

- issue 使用自定义 Verilator C++ AXI4 testbench 而非 emu/difftest；本包由 issue 链接的 gist 源码构建四个程序变体，并在精确匹配 RTL commit/config/cores 的标准 RTL EMU 上以 NEMU 参考做 difftest。issue 未附预编译二进制。
- 未重跑 standalone `tb_trap_gpa.sv`；未构建应用 `fix.diff` 的修复版 EMU 做修复后对照。
- VAR=5 对照在 500 指令限制结束（日志 pc 提示 `0x80000004`），但波形确认其已在 `0x80031000` 完成 cause 20 trap 并写入正确 `mtval2`/`htval`。
- difftest 的 NEMU right 值 `0x0000002000000004` 与 issue 表 expected `0x0000002000000400` 不同，源于无 `sfence.vma` 时合法故障点选择不同（§12.1.11/§12.2.1）；DUT wrong 值 `0x3fffffe000000400` 与 issue 报告值完全一致。
- `mtinst`/`htinst` DUT=0 vs NEMU=0x3000 是上述故障点差异的结果，DUT 路径写 0 合法，不作为独立违规。
- 参考模型 `ready-nemu.so` 的 commit 字段 `commit_verified=false`，但其 ready-to-run submodule provenance 已验证（`provenance_verified=true`）。
- 四个程序均由 issue gist 源码重建；重建 BIN 与保留 BIN 逐字节一致，ELF 仅存在 6 字节 GCC 临时 STT_FILE 符号名非确定性；详见 `case/programs/programs.json`。
- 波形自动分析读取有限信号，未逐周期证明完整流水线因果链；关键 CSR/trap 值已由波形、difftest 与参考快照交叉确认。
- 隔离复跑 `validation/reproduce.json` 状态 `pass`（4/4 runs 通过）。

## 文件来源

- Issue 输入：`case/attachments/issue-7165/`（从输入 issue 目录复制，原输入未修改）。
- 程序：由 issue 链接 gist 的 `hgpf.S`/`link.ld` 用 `riscv64-unknown-elf-gcc` 编译出的 `hgpf_v4_m`、`hgpf_v4_hs`、`hgpf_v5_m`、`hgpf_v5_hs`；源与构建脚本在 `case/programs/src/`。
- EMU：共享 artifacts 中 commit/config/cores 精确匹配的 verified 构建复制到 `artifacts/emulator/`；SHA256 与构建日志随包保存。
- 参考模型：XiangShan ready-to-run 子模块提供的 `riscv64-nemu-interpreter-so` 复制为 `artifacts/references/ready-nemu.so`。
- 所有交付文件的完整性清单见 `SHA256SUMS`；完整波形不参与交付清单。
