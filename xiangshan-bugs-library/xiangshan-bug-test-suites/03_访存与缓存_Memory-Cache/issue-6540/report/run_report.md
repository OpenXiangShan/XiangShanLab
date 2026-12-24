# #6540 stval mismatch on a scalar store page fault after a vector store page fault (S-mode) — kunminghu-v2 · reproduced

## 触发条件合取式

(DefaultConfig)
∧ (NUM_CORES=1)
∧ (RTL commit=5d393413277b3fab3043be145a1d48710586babf)
∧ (difftest 参考模型为 NEMU)
∧ (privilege mode=S)
∧ (satp=0x8000000000080006)
∧ (执行 0x800026d8 的 vse32.v v26,(t1))
∧ (t1=0x10020)
∧ (首次 vse32.v store 触发 Store page fault)
∧ (首次 fault 的 scause=0xf)
∧ (首次 fault 的 sepc=0x26d8)
∧ (首次 fault 的 stval=0x10020)
∧ (首次 fault 记录 robIdx=34 进入 StoreExceptionBuffer)
∧ (首次 fault 记录的 fullva=0x10020 停留在 StoreExceptionBuffer)
∧ (VLS exception redirect 的 level 被 MemBlock 改写为 flushAfter)
∧ (flushAfter 下 needFlush 不清理同一 robIdx 的旧记录)
∧ (执行 0x800026f6 的 fsd fs10,-24(t3))
∧ (t3=0x60112)
∧ (fsd 有效地址 t3-24=0x600fa)
∧ (第二次 fsd store 触发 Store page fault)
∧ (第二次 fault 记录 robIdx=157 进入 StoreExceptionBuffer)
∧ (第二次 fault 记录的 fullva=0x600fa)
∧ (selectOldest 仍选中更旧的 robIdx=34)

完整规则：
(DefaultConfig) ∧ (NUM_CORES=1) ∧ (RTL commit=5d393413277b3fab3043be145a1d48710586babf) ∧ (difftest 参考模型为 NEMU) ∧ (privilege mode=S) ∧ (satp=0x8000000000080006) ∧ (执行 0x800026d8 的 vse32.v v26,(t1)) ∧ (t1=0x10020) ∧ (首次 vse32.v store 触发 Store page fault) ∧ (首次 fault 的 scause=0xf) ∧ (首次 fault 的 sepc=0x26d8) ∧ (首次 fault 的 stval=0x10020) ∧ (首次 fault 记录 robIdx=34 进入 StoreExceptionBuffer) ∧ (首次 fault 记录的 fullva=0x10020 停留在 StoreExceptionBuffer) ∧ (VLS exception redirect 的 level 被 MemBlock 改写为 flushAfter) ∧ (flushAfter 下 needFlush 不清理同一 robIdx 的旧记录) ∧ (执行 0x800026f6 的 fsd fs10,-24(t3)) ∧ (t3=0x60112) ∧ (fsd 有效地址 t3-24=0x600fa) ∧ (第二次 fsd store 触发 Store page fault) ∧ (第二次 fault 记录 robIdx=157 进入 StoreExceptionBuffer) ∧ (第二次 fault 记录的 fullva=0x600fa) ∧ (selectOldest 仍选中更旧的 robIdx=34) ⇒ 第二次 trap 更新 scause=0xf、sepc=0x26f6、stval=0x600fa（当前 faulting VA）

## 结论摘要

- 判定：`reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`5d393413277b3fab3043be145a1d48710586babf`（`origin/kunminghu-v2`）；CONFIG：`DefaultConfig`；NUM_CORES：`1`（推断，见下）
- 参考模型：`nemu`（ready-to-run 子模块 `5a63554d67d7a73b404938f80c1b8e92476f7638`，NEMU commit `b9801f058e14d28a860ef32d0d692fedce46ed67`；`commit_verified=false`，`provenance_verified=true`）；EMU：`artifacts/emulator/emu-5d393413277b3fab3043be145a1d48710586babf`（SHA256 `489e237dc79e7e5db286f5859953ccc479c39cdffd9540f083859a3fb2499883`）
- 结论摘要：在 RTL `5d39341327` 的 DefaultConfig 1-core EMU 与 NEMU 参考模型下，程序先于 `0x800026d8` 的 `vse32.v v26,(t1)`（运行时 VA `0x26d8`，`t1=0x10020`）触发 Store page fault（`scause=0xf`），随后于 `0x800026f6` 的 `fsd fs10,-24(t3)`（运行时 VA `0x26f6`，`t3-24=0x600fa`）再次触发 Store page fault；第二次 fault 的 DUT `sepc=0x26f6`、`scause=0xf` 正确，但 `stval=0x10020` 仍为首次 fault 的旧地址，而 NEMU 期望 `0x600fa`。difftest 报 `stval different at pc = 0xffffffffffe001d8, right = 0x00000000000600fa, wrong = 0x0000000000010020` 后 Core 0 ABORT，`instrCnt=3,021, cycleCnt=14,404, IPC=0.209733`，与原始 `case/original_logs/stock_repro_5d393413.log` 一致。根因是 `isVlsException` redirect 被强制改为 `flushAfter`，导致 `StoreExceptionBuffer` 旧记录残留并污染后续 scalar store fault 的 `stval`。

## 运行环境与配置

- RTL：`5d393413277b3fab3043be145a1d48710586babf`。`case/attachments/issue-6540/metadata.json:rtl_commit` 与 `case/attachments/issue-6540/description.md` Environment 均给出 `5d39341327`；原始日志 L4 为 `Core  0's Commit SHA is: 5d39341327, dirty: 1`，本次运行 `run/runs/id_0_1043.elf-nemu/emu.log` L5 为 `Core  0's Commit SHA is: 5d39341327, dirty: 0`，RTL commit 一致。
- CONFIG / NUM_CORES：`description.md` 仅说明使用 stock `make emu`，未显式写出 CONFIG/NUM_CORES；按 XiangShan 默认 `CONFIG=DefaultConfig`、Makefile 默认 `NUM_CORES=1`、EMU 索引的 verified DefaultConfig/1-core 记录、`artifacts/emulator/build.log` 中的 `--config DefaultConfig` / `--num-cores 1` 以及单 Core 0 运行日志采用 `DefaultConfig` / `1 core`，并显式标注为推断。
- 目标平台/参考模型：issue Environment 写明参考模型为 bundled `ready-to-run/riscv64-nemu-interpreter-so`；包内 `artifacts/references/ready-nemu.so` 的 SHA256 与 ready-to-run 子模块 `5a63554d67d7a73b404938f80c1b8e92476f7638` 对应 blob 一致，该子模块提交说明记录 NEMU commit `b9801f058e14d28a860ef32d0d692fedce46ed67`；二进制内无独立可读 commit 标记，故 `commit_verified=false`。
- 模拟内存：原始与本次日志均显示 `Using simulated 8386560MB RAM`。

## 复现运行结果

- 运行命令：`artifacts/emulator/emu-5d393413277b3fab3043be145a1d48710586babf -i case/programs/elf/id_0_1043.elf --diff artifacts/references/ready-nemu.so -I 100000 -C 60000 --dump-wave-full --wave-path=run/wave_full/id_0_1043.elf-nemu.vcd`
- 运行记录：`run/runs/id_0_1043.elf-nemu/`（`command.json`、`environment.json`、`emu.log`、`result.json`）。
- 结果：`outcome=diff_mismatch`，`exit_code=1`，`instrCnt=3021`，`cycleCnt=14404`，`IPC=0.209733`，耗时 `234.015s`。
- 失败签名：
  - `emu.log` L70：`[31] exception pc 00000000000026f6 inst ffae3427 cause 000000000000000f <--`
  - `emu.log` L97：`scause: 0x000000000000000f      sepc: 0x00000000000026f6     stval: 0x00000000000600fa`（REF 侧状态）
  - `emu.log` L194：`stval different at pc = 0xffffffffffe001d8, right = 0x00000000000600fa, wrong = 0x0000000000010020`
  - `emu.log` L195-L196：`Core 0: ABORT at pc = 0xffffffffffe001d8`，`Core-0 instrCnt = 3,021, cycleCnt = 14,404, IPC = 0.209733`。
  - `run/runs/id_0_1043.elf-nemu/result.json`：`outcome=diff_mismatch`，`diffs[0] = {register: stval, pc: 0xffffffffffe001d8, right: 0x600fa, wrong: 0x10020}`。

## 与原始日志的失败签名对比

- 原始 `case/original_logs/stock_repro_5d393413.log`：L4 marker `5d39341327, dirty: 1`；L69 `[31] exception pc 00000000000026f6 inst ffae3427 cause 000000000000000f <--`；L96 REF 状态 `scause=0xf, sepc=0x26f6, stval=0x600fa`；L193 `stval different at pc = 0xffffffffffe001d8, right = 0x00000000000600fa, wrong = 0x0000000000010020`；L195 `instrCnt = 3,021, cycleCnt = 14,404, IPC = 0.209733`。
- 本次 `run/runs/id_0_1043.elf-nemu/emu.log` 的对应行（因 wave dump 多一行，行号整体 +1）为 L5/L70/L97/L194/L196，除原始日志 `dirty: 1` 与本次 verified EMU `dirty: 0` 的构建 provenance 差异外，两次 trap 的 PC、指令编码、cause、REF CSR、difftest mismatch 值、ABORT PC 及 `instrCnt`/`cycleCnt` 逐项一致。
- 唯一 provenance 差异：原始日志为 `dirty: 1` 构建，本次为同一 RTL commit 的 verified `dirty: 0` 构建；已记录为 warning，不影响复现判定。

## 程序重建验证

- 原始附件 `case/attachments/issue-6540/source/xs_v2_stale_stval_attachments.tar.gz` 仅提供预编译 `id_0_1043.elf`、反汇编和日志，无原始源码；已保留原始 ELF `case/programs/elf/id_0_1043.elf`（SHA256 `f0591780a9f85d4656e91efec4caaddbed0d09947fd8c92dece6efe2686b7d7a`），并导出 raw BIN `case/programs/bin/id_0_1043.bin`（SHA256 `c3ea05bf3d7d20b6d075c7a17944993754d939ad5d56e28b903e6edcc18922eb`）。
- 可回编译源：`case/programs/src/id_0_1043.s`（SHA256 `3ad6965ed89066d0ac4be31c85302235d80868faee06d549c2f0bd52e56b92ac`）、`link.ld`、`build.sh`；汇编源以 `.half`/`.word`/`.byte` 无损保留原内容，并在 `0x800026d8` / `0x800026f6` 保留 `vse32.v v26,(t1)` 与 `fsd fs10,-24(t3)` 两次 fault 触发点。
- 构建命令：`case/programs/src/build.sh <temp-dir>`；使用 `xPack GNU RISC-V Embedded GCC 15.2.0 (riscv-none-elf-gcc 15.2.0-1)`，`-march=rv64imafdcv_zicsr_zifencei_zmmul_zaamo_zalrsc -mabi=lp64 -nostdlib -nostartfiles -static -Wl,--build-id=none -T link.ld`。
- 重建一致性：回编译 BIN 与原 BIN 逐字节一致（`cmp -s` 通过，SHA256 均为 `c3ea05bf3d7d20b6d075c7a17944993754d939ad5d56e28b903e6edcc18922eb`）；重建 ELF 与原 ELF 因 `.comment`、`.riscv.attributes`、`.symtab`、`.strtab`、`.shstrtab` 元数据差异而不逐字节一致（重建 ELF SHA256 `e719d1745f402aa588df7786ee26555cf7963e516792d3b9869b0b59254355d5`，大小 53,128 bytes；原 ELF 65,032 bytes），所有 loadable section 的 VMA、大小、对齐与内容一致，已记录为 warning。

## RTL 分析

- 触发版本 `5d393413277b3fab3043be145a1d48710586babf` 中，`src/main/scala/xiangshan/mem/MemBlock.scala:401-403` 将 `io.redirect` 的 level 改为：
  - `redirectModifyLevel.bits.level := Mux(io.redirect.bits.isVlsException, RedirectLevel.flushAfter, io.redirect.bits.level)`
  - `val redirect = RegNextWithEnable(redirectModifyLevel)`
- `MemBlock.scala:1427` 将 `redirect` 接到 `lsq.io.brqRedirect`；`LSQWrapper.scala:187` 将其接到 `storeQueue.io.brqRedirect`，`StoreQueue.scala:229` 再接到 `StoreExceptionBuffer.io.redirect`。
- `StoreQueue.scala:73-144` 的 `StoreExceptionBuffer` 使用 `needFlush(io.redirect)` 过滤旧记录，并由 `selectOldest` 选择最老异常地址；`RobBundles.scala:210-213` 的 `needFlush` 在 `flushAfter`（`flushItself()==false`）时不会 self-flush 同一 `robIdx` 的旧记录。
- 因此首次 vector store fault 的 `robIdx=34/fullva=0x10020` 记录在收到 `level=0(flushAfter)` redirect 后未被清除；第二次 scalar store fault 的 `robIdx=157/fullva=0x600fa` 记录到达后仍被更老的 `robIdx=34` 压制，最终 `StoreQueue.io.exceptionAddr` 保持 `0x10020` 并写入 `stval`。
- 上游修复提交 `195b433c321c50f4db1417050adb619e29897816`（`fix(MemBlock): split VLS exception redirect by flush level (#6548)`，提交说明明确 `Fixes #6399, #6482, #6540`）将 redirect 拆分为 `rawRedirect` 与 `flushAfterRedirect`：`ExceptionBuffers` 和 `lsq.io.brqRedirect` 使用原始 flush level，仅 SQ recovery / `StoreMisalignBuffer` 使用 `flushAfter`，直接消除旧异常地址记录残留。
- 最小复现结论：`id_0_1043.elf` 通过 S-mode 下先触发 `0x10020` 的 vector store page fault、再触发 `0x600fa` 的 scalar store page fault，精确暴露 `StoreExceptionBuffer` redirect 级别缺陷；无需额外构造程序。

## AI 语义复核

- issue 有效性：`valid`。issue 标题、描述与原始日志一致，标签为 `module: memory`、`type: bug/fixed`、`version: kunminghu-v2`，状态 `closed`；`metadata.json` 标明 `has_comments=false`，未抓取或伪造评论。
- 确定性复现：`verdict=reproduced`、`deterministic_verdict=reproduced`、`deterministic_evidence=diff_mismatch`；diff 仅在 `stval`，right=`0x600fa`、wrong=`0x10020`，`instrCnt/cycleCnt` 与原始日志完全一致。
- 是否 RTL bug：`is_rtl_bug=true`、`semantic_verdict=valid_issue_confirmed`。同一 ELF 在 NEMU 参考模型下给出正确 `stval=0x600fa`；该差异与 RTL `MemBlock/StoreQueue/StoreExceptionBuffer` 的 redirect 级别缺陷及上游 `Fixes #6540` 修复严格对应，排除了程序或测试自身错误。
- 规范复核：`report/spec_analysis_report.md` 判定总体为 `implementation_defined`（置信度 `high`）。`scause=0xf` 符合 §12.1.8，`sepc=0x26f6` 符合 §12.1.7；§12.1.9 允许平台在 page fault 时选择写零或写 faulting VA，本平台 NEMU 明确选择写 `0x600fa`，且非零 `stval` 必须为当前 faulting VA；DUT 返回旧值 `0x10020` 并非合法平台策略，而是内部旧记录污染，因此属于平台约定下的真实 RTL 缺陷。
- AI 复核结论：`reproduced=true`、`is_rtl_bug=true`、`deliver=true`，建议交付。

## RISC-V 规范依据

- 已进行规范分析，总体判定 `implementation_defined`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- Volume II v20260120 §12.1.8（手册第 121 页 / PDF 第 128 页，Table 37）：`scause` exception code 15 = Store/AMO page fault；本次两次 trap 均正确报告 `scause=0xf`。
- Volume II §12.1.7（手册第 119 页 / PDF 第 126 页）：trap 进入 S-mode 时 `sepc` 写入异常指令虚拟地址；本次第二次 trap 的 `sepc=0x26f6` 正确（对应 ELF 物理地址 `0x800026f6`）。
- Volume II §12.1.9（手册第 121 页 / PDF 第 128 页）：平台规定哪些异常写非零 `stval`，若写非零则必须为 faulting VA；本平台 NEMU 期望 `0x600fa`，DUT 因旧异常记录残留输出 `0x10020`。

## 波形分析

- 使用 wavekit 0.8.3 对 difftest run 的完整波形 `run/wave_full/id_0_1043.elf-nemu.vcd`（3,198,519,227 bytes，SHA256 `f956826d250eb785e31cf2492523abb8a5254314c4637d34eac7cfadb1a17872`）进行分析，生成 `run/wave/id_0_1043_window.vcd`（cycles `13950..14458`，time `27900..28916`，派生 40 个选定信号）、`run/wave/text/id_0_1043_events.txt`、`run/wave/wave_manifest.json`、`report/wave_analysis.json` 与 `report/wave_analysis_report.md`。
- 波形一致性判定：`consistent`（置信度 `high`）。C1-C6 全部 `pass`，C7 `uart_matches_run_result` 为 `unknown`（difftest run 无 `RESULT:` 自检行），不构成矛盾：C6 已把波形 CSR `stval=0x10020` 与日志 wrong=`0x10020`、NEMU right=`0x600fa` 对齐。
- 地址映射说明：反汇编/ELF 使用物理地址 `0x800026f6`（`fsd fs10,-24(t3)`）；S-mode `satp=0x8000000000080006` 下运行时取指与 CSR 记录虚拟地址 `0x26f6`，因此波形 ROB `debug_pc=0x26f6`、`sepc=0x26f6` 与反汇编 `0x800026f6` 是同一指令。
- 自动分析与人工复核关键证据：
  - `W1/C4`：目标 PC `0x26f6` 在 ROB commit 波形中被观察到（cycles `14440..14448`，共 9 个事件）。
  - `W2/C5`：cycle `14052` 第一次 trap 写入 `scause=0xf, sepc=0x26d8, stval=0x10020`；cycle `14454` 第二次 trap 写入 `scause=0xf, sepc=0x26f6, stval=0x10020`。
  - `W5`：cycle `14039` 首次 fault 的 `robIdx=34, fullva=0x10020` 进入 `StoreExceptionBuffer`；cycle `14048` VLS exception redirect 输入 `isVlsException=1, level=1(flush), robIdx=34`；cycle `14049` 被 MemBlock 改为 `level=0(flushAfter), robIdx=34`，旧记录未被 `needFlush` self-flush。
  - `W6`：cycle `14388` 第二次 fault 新记录 `robIdx=157, fullva=0x600fa` 到达；cycle `14450` scalar fault redirect 为 `isVlsException=0, level=1(flush), robIdx=157`；cycle `14451` 已选 `req_uop_robIdx_value=34`、`req_fullva=0x10020`，新记录未胜出；cycle `14454` CSR 锁存 `stval=0x10020`。
- 完整波形仅保留在 workplace 的 `run/wave_full/`，不进入交付包；deliver 仅包含派生关键窗口 `run/wave/id_0_1043_window.vcd`、事件摘录与 `run/wave/wave_manifest.json`。

## 已知限制与未验证项

- 独立环境复现：`validation/reproduce.json` 初始状态为 `not_run`，尚未执行脱离原仓库的独立环境验收。
- issue 未显式指定 NUM_CORES；本次按 Makefile 默认 `NUM_CORES=1`、verified DefaultConfig/1-core EMU 与单 Core 0 运行日志采用 1 core，并标注为推断。
- 原始附件仅提供预编译 ELF，无原始源码；`case/programs/src/id_0_1043.s` 由 ELF 反汇编编码无损重建，回编译 BIN 逐字节一致，重建 ELF 仅元数据不同。
- 原始日志为 `dirty: 1` 构建，本次 verified EMU 为同一 RTL commit 的 `dirty: 0` 构建；已记录为 provenance warning。
- NEMU 参考库来自 RTL `5d39341327` 的 ready-to-run 子模块 `5a63554d67d7a73b404938f80c1b8e92476f7638`；包内 `ready-nemu.so` 与对应 blob SHA256 完全一致，但 NEMU 二进制无法独立验证 commit，故 `commit_verified=false`。
- `metadata.json` 标明 `has_comments=false`；未抓取 GitHub 评论。
- 规范层面 `stval` 是否要求非零属平台定义；本报告按本平台 NEMU 期望记录为 `0x600fa`，未在独立平台配置下另行验证；未覆盖其他虚拟内存映射或非 Sv39 配置下的同类污染。
- 完整波形约 3.2 GB，只保留在 workplace 的 `run/wave_full/`；交付包仅包含派生关键窗口与文本摘录。

## 结论

在 RTL commit `5d393413277b3fab3043be145a1d48710586babf`、DefaultConfig 1-core EMU 与 ready-to-run NEMU 下，本 issue 精确复现：在 S-mode 下先触发 `0x10020` 的 vector store page fault，再触发 `0x600fa` 的 scalar store page fault，第二次 fault 的 DUT `stval=0x10020` 与 NEMU 期望 `0x600fa` 不一致，`instrCnt=3,021, cycleCnt=14,404` 与原始日志一致；波形分析 `bug_consistency=consistent`（high）并定位到 `StoreExceptionBuffer` 旧记录残留；上游修复 `195b433c32` 明确 `Fixes #6540`。因此判定 `verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`。

产物目录 `.` · [result.json](../run/result.json) · [wave_analysis.json](wave_analysis.json) · [spec_analysis.json](spec_analysis.json)
