# #6482 Stale mtval after consecutive same-direction RVV memory access faults · reproduced

## 触发条件合取式

(DefaultConfig)
∧ (NUM_CORES=1)
∧ (RTL commit=5d393413277b3fab3043be145a1d48710586babf)
∧ (difftest 参考模型为 NEMU)
∧ (privilege mode=M)
∧ (satp=0)
∧ (vtype=0x9)
∧ (vl=1)
∧ (vstart=0)
∧ (执行 0x80001038 的 vle8.v v8,(t6))
∧ (t6=0x4)
∧ (首次 vle8.v 触发 Load access fault)
∧ (首次 fault 的 mcause=5)
∧ (首次 fault 的 mepc=0x80001038)
∧ (首次 fault 的 mtval=0x4)
∧ (trap handler 将 mepc 加 4)
∧ (trap handler 执行 mret)
∧ (执行 0x80001040 的 vle8.v v24,(t6))
∧ (t6=0x8)
∧ (第二次 vle8.v 触发 Load access fault)
∧ (两次 fault 均为 RVV vector load)
∧ (两次 fault 方向相同)
∧ (首次 fault 记录 robIdx=56 进入 LoadExceptionBuffer)
∧ (首次 fault 记录的 fullva=0x4 停留在 LoadExceptionBuffer)
∧ (VLS exception redirect 的 level 被 MemBlock 改写为 flushAfter)
∧ (flushAfter 下 needFlush 不清理同一 robIdx 的旧记录)
∧ (第二次 fault 记录 robIdx=61 进入 LoadExceptionBuffer)
∧ (第二次 fault 记录的 fullva=0x8)
∧ (selectOldest 仍选中更旧的 robIdx=56)

完整规则：
(DefaultConfig) ∧ (NUM_CORES=1) ∧ (RTL commit=5d393413277b3fab3043be145a1d48710586babf) ∧ (difftest 参考模型为 NEMU) ∧ (privilege mode=M) ∧ (satp=0) ∧ (vtype=0x9) ∧ (vl=1) ∧ (vstart=0) ∧ (执行 0x80001038 的 vle8.v v8,(t6)) ∧ (t6=0x4) ∧ (首次 vle8.v 触发 Load access fault) ∧ (首次 fault 的 mcause=5) ∧ (首次 fault 的 mepc=0x80001038) ∧ (首次 fault 的 mtval=0x4) ∧ (trap handler 将 mepc 加 4) ∧ (trap handler 执行 mret) ∧ (执行 0x80001040 的 vle8.v v24,(t6)) ∧ (t6=0x8) ∧ (第二次 vle8.v 触发 Load access fault) ∧ (两次 fault 均为 RVV vector load) ∧ (两次 fault 方向相同) ∧ (首次 fault 记录 robIdx=56 进入 LoadExceptionBuffer) ∧ (首次 fault 记录的 fullva=0x4 停留在 LoadExceptionBuffer) ∧ (VLS exception redirect 的 level 被 MemBlock 改写为 flushAfter) ∧ (flushAfter 下 needFlush 不清理同一 robIdx 的旧记录) ∧ (第二次 fault 记录 robIdx=61 进入 LoadExceptionBuffer) ∧ (第二次 fault 记录的 fullva=0x8) ∧ (selectOldest 仍选中更旧的 robIdx=56) ⇒ 第二次 trap 更新 mcause=5、mepc=0x80001040、mtval=0x8（当前 faulting VA）

## 结论摘要

- 判定：`reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`5d393413277b3fab3043be145a1d48710586babf`（`origin/kunminghu-v2`）；CONFIG：`DefaultConfig`；NUM_CORES：`1`（推断，见下）
- 参考模型：`nemu`（ready-to-run 子模块 `5a63554d67d7a73b404938f80c1b8e92476f7638`，NEMU commit `b9801f058e14d28a860ef32d0d692fedce46ed67`）；EMU：`artifacts/emulator/emu-5d393413277b3fab3043be145a1d48710586babf`（SHA256 `489e237dc79e7e5db286f5859953ccc479c39cdffd9540f083859a3fb2499883`）
- 结论摘要：在 RTL `5d39341327` 的 DefaultConfig 1-core EMU 与 NEMU 参考模型下，程序先于 `0x80001038` 的 `vle8.v v8,(t6)`（`t6=0x4`）触发 Load access fault（`mcause=5`），trap handler 将 `mepc` 加 4 返回后，再于 `0x80001040` 的 `vle8.v v24,(t6)`（`t6=0x8`）触发 Load access fault；第二次 fault 的 DUT `mtval=0x4`，而 NEMU 期望 `0x8`，difftest 报 `mtval different at pc = 0x008000016a, right = 0x0000000000000008, wrong = 0x0000000000000004` 后 Core 0 ABORT，`instrCnt=355, cycleCnt=8940`，与原始 `case/original_logs/001_unit__to__unit.log` 完全一致。根因是 VLS exception redirect 被错误降级为 `flushAfter` 导致 `LoadExceptionBuffer` 旧记录残留，污染后续同方向 load fault 的 `mtval`。

## 运行环境与配置

- RTL：`5d393413277b3fab3043be145a1d48710586babf`（`submodule(difftest, ready-to-run): new-store for kmhv2 (#6391)`）；`case/attachments/issue-6482/metadata.json:rtl_commit`、`description.md` Environment 与 `case/original_logs/001_unit__to__unit.log` L4 的 `Core  0's Commit SHA is: 5d39341327, dirty: 0` 均一致；本次运行 `run/runs/001_unit__to__unit.elf-nemu/emu.log` L5 再次确认同一 marker。
- CONFIG / NUM_CORES：issue 明确 `Config: DefaultConfig`；NUM_CORES 未显式给出，按 XiangShan Makefile 默认 `NUM_CORES=1`、EMU index 的 DefaultConfig/1-core verified 记录、`artifacts/emulator/build.log` 中 `--num-cores 1` 与单 `Core 0` 运行日志采用 `1 core`，已在 `run/version.json` 标注为推断。
- 参考模型：`artifacts/references/ready-nemu.so`（SHA256 `7b5a235c9fa3406a82569d844e2d8c82201c1523c308f45956b84d3813d127cd`，567384 字节，来自 RTL commit 的 ready-to-run 子模块 `5a63554d67d7a73b404938f80c1b8e92476f7638`；该子模块提交说明记录 NEMU commit `b9801f058e14d28a860ef32d0d692fedce46ed67`。包内参考库与该提交中 `riscv64-nemu-interpreter-so` 的 git blob SHA256 完全一致，但二进制内无独立可读 commit 标记，故 `commit_verified=false`，`provenance_verified=true`）。
- 程序：`case/programs/elf/001_unit__to__unit.elf`（SHA256 `b1b1f952f72ebdabab80cc43a4ba5349c99e923a99d5d264cbc27aa4ce41aadb`，27000 字节）及对应 `case/programs/bin/001_unit__to__unit.bin`（SHA256 `aafb7ca045af01a90e895e09ad98287cf477a729eeb1a5855d62e9d06efc7d35`）。原始附件 `source/reproduce_elf.zip` 仅含预编译 ELF，无原始源码；`case/programs/src/` 保留无损可回编译 `001_unit__to__unit.s`、`link.ld`、`build.sh`。
- 运行命令（可移植形式见 `README.md`）：EMU 启用 difftest 与完整波形，`artifacts/emulator/emu-5d393413277b3fab3043be145a1d48710586babf -i case/programs/elf/001_unit__to__unit.elf --diff artifacts/references/ready-nemu.so -I 100000 -C 60000 --dump-wave-full --wave-path=run/wave_full/001_unit__to__unit.elf-nemu.vcd`；实际耗时 144.468 秒。

## 候选程序与运行记录

- 候选程序：1 个（`001_unit__to__unit.elf`，来自 issue 附件 `source/reproduce_elf.zip` 成员 `reproduce_elf/load/001_unit__to__unit.elf`）。附件共含 98 个 ELF 组合程序，本次按原始失败日志对应的 load→load 用例保留并运行 1 个。
- 实际运行次数：1 次（NEMU difftest）。通过 `tools/run_emu.py` 执行并采集完整波形。
- 运行 1：`run/runs/001_unit__to__unit.elf-nemu/`，`outcome=diff_mismatch`，`exit_code=1`，`instrCnt=355`，`cycleCnt=8940`，`duration_seconds=144.468`。
  - `run/runs/001_unit__to__unit.elf-nemu/emu.log` L5：`Core  0's Commit SHA is: 5d39341327, dirty: 0`
  - `emu.log` L59：`[25] exception pc 0000000080001038 inst 020f8407 cause 0000000000000005`
  - `emu.log` L65：`[31] exception pc 0000000080001040 inst 020f8c07 cause 0000000000000005 <--`
  - `emu.log` L91：`mcause: 0x0000000000000005      mepc: 0x0000000080001040     mtval: 0x0000000000000008`（REF 侧状态）
  - `emu.log` L189：`mtval different at pc = 0x008000016a, right = 0x0000000000000008, wrong = 0x0000000000000004`
  - `emu.log` L190-L191：`Core 0: ABORT at pc = 0x8000016a`，`Core-0 instrCnt = 355, cycleCnt = 8,940, IPC = 0.039709`。
  - `run/runs/001_unit__to__unit.elf-nemu/result.json`：`outcome=diff_mismatch`，`diffs[0] = {register: mtval, pc: 0x008000016a, right: 0x8, wrong: 0x4}`。

## 与原始日志的失败签名对比

- 原始 `case/original_logs/001_unit__to__unit.log` L4 marker 为 `5d39341327, dirty: 0`；L58 `[25] exception pc 0x80001038 inst 020f8407 cause 5`；L64 `[31] exception pc 0x80001040 inst 020f8c07 cause 5`；L90 REF 状态 `mcause=5, mepc=0x80001040, mtval=0x8`；L188 `mtval different at pc = 0x008000016a, right = 0x0000000000000008, wrong = 0x0000000000000004`；L190 `instrCnt = 355, cycleCnt = 8,940`。
- 本次 `run/runs/001_unit__to__unit.elf-nemu/emu.log` L5/L59/L65/L91/L189/L191 与原始日志逐项一致：两次 trap 的 PC、指令编码、cause、REF `mtval`、difftest mismatch 值、ABORT PC 以及 `instrCnt=355`、`cycleCnt=8940` 完全相同。
- 失败签名：`mtval different at pc = 0x008000016a, right = 0x8, wrong = 0x4`；`Core 0: ABORT at pc = 0x8000016a`；`instrCnt=355, cycleCnt=8940`。

## 程序重建验证

- 原始附件 `source/reproduce_elf.zip` 提供 98 个预编译 ELF，无原始源码；已保留原始 `case/programs/elf/001_unit__to__unit.elf`（SHA256 `b1b1f952f72ebdabab80cc43a4ba5349c99e923a99d5d264cbc27aa4ce41aadb`），并从 ELF 的 LOAD 段导出 `case/programs/bin/001_unit__to__unit.bin`（SHA256 `aafb7ca045af01a90e895e09ad98287cf477a729eeb1a5855d62e9d06efc7d35`）。
- 可回编译源：`case/programs/src/001_unit__to__unit.s`（SHA256 `7d10f989ed01c0bbb396ad287ddd5c688da3c68385b85b4243bc5ab04d168ea3`）、`link.ld`、`build.sh`；汇编源以 `.half`/`.word`/`.byte` 无损保留原 `.text`/`.data`/`.mem_region` 字节，并在 `0x80001038`/`0x80001040` 保留 `vle8.v v8,(t6)` 与 `vle8.v v24,(t6)` 两次 fault 触发点。
- 构建命令（工具链可自动探测，也可通过 `RISCV64_UNKNOWN_ELF_TOOLCHAIN` 指定）：`case/programs/src/build.sh <temp-dir>`；脚本使用 `riscv64-unknown-elf-gcc -march=rv64imafdcv_zicsr_zifencei_zfh_zbb_zbc_zbkb_zbkc_zbkx_zbs_zknd_zkne_zknh -mabi=lp64d -nostdlib -nostartfiles -static -Wl,--build-id=none -T link.ld 001_unit__to__unit.s -o 001_unit__to__unit.elf`，再以 `objcopy -O binary` 导出 BIN。
- 重建一致性：导出的 BIN 与原 BIN 逐字节一致（`cmp -s` 通过；SHA256 均为 `aafb7ca045af01a90e895e09ad98287cf477a729eeb1a5855d62e9d06efc7d35`）；重建 ELF 因 `.riscv.attributes`、`.symtab`、`.strtab` 等链接元数据不同，SHA256 为 `74b8d284c26c6f10d3d4958d1345a4ce8ac1c8bfabd7fe042c14c8adaa9158cf`，原 ELF 为 `b1b1f952f72ebdabab80cc43a4ba5349c99e923a99d5d264cbc27aa4ce41aadb`；所有 loadable section 内容与大小一致，已记录为警告。

## RTL 根因与修复对应

- 触发版本 `5d393413277b3fab3043be145a1d48710586babf` 中，`src/main/scala/xiangshan/mem/MemBlock.scala:401-403` 将 `io.redirect` 的 level 统一改写为：
  - `redirectModifyLevel.bits.level := Mux(io.redirect.bits.isVlsException, RedirectLevel.flushAfter, io.redirect.bits.level)`
  - `val redirect = RegNextWithEnable(redirectModifyLevel)`
- `MemBlock.scala:1427` 将 `redirect` 接到 `lsq.io.brqRedirect`；`LSQWrapper.scala:187`/`214` 分别交给 `storeQueue.io.brqRedirect` 与 `loadQueue.io.redirect`；`LoadQueue.scala:263` 再接到 `LoadExceptionBuffer.io.redirect`。`LoadQueue.scala:269-281` 将 vector feedback 的 `FLUSH` 异常连同 `robidx`/`vaddr` 写入异常缓冲。
- `LoadExceptionBuffer.scala:44-95` 使用 `needFlush(io.redirect)` 过滤旧记录，并由 `selectOldest` 选择最老异常地址；`RobBundles.scala:210-213` 的 `needFlush` 在 `flushAfter`（`flushItself()==false`）时不会 self-flush 同一 `robIdx` 的旧记录。因此首次 fault 的 `robIdx=56/fullva=0x4` 在 `level=0(flushAfter)` redirect 后未被清除，第二次 fault 的 `robIdx=61/fullva=0x8` 到达后仍被更老的 `robIdx=56` 压制，最终 `LoadQueue.io.exceptionAddr` 保持 `0x4` 并写入 `mtval`。`StoreQueue.scala:229` 的同类路径也受该缺陷影响。
- 上游修复提交 `195b433c321c50f4db1417050adb619e29897816`（`fix(MemBlock): split VLS exception redirect by flush level (#6548)`，提交说明明确 `Fixes #6399, #6482, #6540`）将 redirect 拆分为 `rawRedirect` 与 `flushAfterRedirect`：`ExceptionBuffers` 和 `lsq.io.brqRedirect` 使用原始 flush level，仅 SQ recovery / `StoreMisalignBuffer` 使用 `flushAfter`，直接消除旧异常地址记录残留。
- 最小复现结论：`001_unit__to__unit.elf` 通过先触发 `0x4` 的 RVV load access fault、再触发 `0x8` 的 RVV load access fault，精确暴露 `LoadExceptionBuffer` redirect 级别缺陷；无需额外构造程序。

## AI 语义复核

- issue 有效性：`valid`。issue 标题、描述与原始日志一致，标签为 `type: bug/confirmed`、`version: kunminghu-v2`；`metadata.json` 标明 `has_comments=false`，未抓取或伪造评论。
- 确定性复现：`verdict=reproduced`、`deterministic_verdict=reproduced`、`deterministic_evidence=diff_mismatch`；diff 仅在 `mtval`，right=`0x8`、wrong=`0x4`，`instrCnt/cycleCnt` 与原始日志完全一致。
- 是否 RTL bug：`is_rtl_bug=true`、`semantic_verdict=valid_issue_confirmed`。同一 ELF 在 NEMU 参考模型下给出正确 `mtval=0x8`；该差异与 RTL `MemBlock/LoadQueue/LoadExceptionBuffer` 的 redirect 级别缺陷及上游 `Fixes #6482` 修复严格对应，排除了程序或测试自身错误。
- 规范复核：`report/spec_analysis_report.md` 判定总体为 `implementation_defined`（置信度 `high`）。`mcause=5` 符合 §3.1.15，`mepc=0x80001040` 符合 §3.1.14；§3.1.16 允许平台在 access fault 时选择写零或写 faulting VA，本平台 NEMU 明确选择写 `0x8`，且非零 `mtval` 必须为当前 faulting VA；DUT 返回旧值 `0x4` 并非合法平台策略，而是内部旧记录污染，因此属于平台约定下的真实 RTL 缺陷。
- AI 复核结论：`reproduced=true`、`is_rtl_bug=true`、`deliver=true`，建议交付。

## RISC-V 规范依据

- 已进行规范分析，总体判定 `implementation_defined`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- Volume II v20260120 §3.1.15（手册第 50 页 / PDF 第 57 页）：`mcause` exception code 5 = Load access fault；本次两次 trap 均正确报告 `mcause=5`。
- Volume II §3.1.14（手册第 49 页 / PDF 第 56 页）：trap 进入 M-mode 时 `mepc` 写入异常指令虚拟地址；本次第二次 trap 的 `mepc=0x80001040` 正确。
- Volume II §3.1.16（手册第 52 页 / PDF 第 59 页）：平台规定哪些异常写非零 `mtval`，若写非零则必须为 faulting VA；本平台 NEMU 期望 `0x8`，DUT 因旧异常记录残留输出 `0x4`。

## 波形分析

- 使用 wavekit 0.8.3 对 difftest run 的完整波形 `run/wave_full/001_unit__to__unit.elf-nemu.vcd`（1,780,712,090 bytes，SHA256 `c0a20d21b30b0b145d95e8beff0377db3c58d1c304fa1fb0541b478c31afeb34`）进行分析，生成 `run/wave/001_unit__to__unit.elf-nemu_window.vcd`（cycles `8730..8994`，time `17460..17988`，派生 40 个选定信号）、`run/wave/text/001_unit__to__unit.elf-nemu_events.txt`、`run/wave/wave_manifest.json`、`report/wave_analysis.json` 与 `report/wave_analysis_report.md`。
- 波形一致性判定：`consistent`（置信度 `high`）。C1-C6 全部 `pass`，C7 `uart_matches_run_result` 为 `unknown`（difftest run 无 `RESULT:` 自检行），不构成矛盾：C6 已把波形 CSR `mtval=0x4` 与日志 wrong=`0x4`、NEMU right=`0x8` 对齐。
- 自动分析与人工复核关键证据：
  - `W1/C3/C4`：目标 PC `0x80001040` 对应反汇编 `vle8.v v24,(t6)`，并在 ROB commit 波形中被观察到（23 个事件）。
  - `W2/C5`：cycle `8899` 第一次 trap 写入 `mcause=0x5, mepc=0x80001038, mtval=0x4`；cycle `8982` 第二次 trap 写入 `mcause=0x5, mepc=0x80001040, mtval=0x4`。
  - `W5`：cycle `8886` 首次 fault 的 `ldvecFeedback` 以 `robIdx=56, vaddr=0x4` 进入 `LoadExceptionBuffer`；cycle `8888` 选中 `req_fullva=0x4`；cycle `8895` VLS exception redirect 输入 `level=1(flush), robIdx=56`；cycle `8896` 被 MemBlock 改为 `level=0(flushAfter)`，旧记录未被 `needFlush` self-flush。
  - `W6`：cycle `8969` 第二次 fault 新记录 `robIdx=61, fullva=0x8` 到达；cycle `8970` 已选 `req_uop_robIdx_value=56`、`req_fullva=0x4`，未选中新记录；cycle `8978` redirect 为 `level=1(flush), robIdx=61`，cycle `8979` 被改为 `level=0(flushAfter)`，旧 `robIdx=56` 更老，不满足 `isAfter`；cycle `8982` CSR 锁存 `mtval=0x4`。
- 完整波形仅保留在 workplace 的 `run/wave_full/`，不进入交付包；deliver 仅包含派生关键窗口 `run/wave/001_unit__to__unit.elf-nemu_window.vcd`、事件摘录与 `run/wave/wave_manifest.json`。

## 结论

在 RTL commit `5d393413277b3fab3043be145a1d48710586babf`、DefaultConfig 1-core EMU 与 ready-to-run NEMU 下，本 issue 精确复现：连续两次同方向 RVV load access fault 后，第二次 fault 的 DUT `mtval=0x4` 与 NEMU 期望 `0x8` 不一致，`instrCnt=355, cycleCnt=8940` 与原始日志完全一致；波形分析 `bug_consistency=consistent`（high）并定位到 `LoadExceptionBuffer` 旧记录残留；上游修复 `195b433c32` 明确 `Fixes #6482`。因此判定 `verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`。

产物目录 `.` · [result.json](../run/result.json) · [wave_analysis.json](wave_analysis.json) · [spec_analysis.json](spec_analysis.json)
