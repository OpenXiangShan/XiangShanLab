# #6399 `mtval` mismatch on scalar store access fault after a vector store access fault · reproduced

## 触发条件合取式

(DefaultConfig)
∧ (NUM_CORES=1)
∧ (RTL commit=e12436c7cba86b195deec24981976d78bc263661)
∧ (执行 0x8000102c 的 vsse32.v v11,(t4),s1)
∧ (t4=0x0)
∧ (首次向量 store 访问触发 mcause=7 的 Store/AMO access fault)
∧ (VLS exception redirect 的 flush level 被 MemBlock 降级为 flushAfter)
∧ (StoreExceptionBuffer 中 robIdx=144、fullva=0x0 的旧记录未被 needFlush 清除)
∧ (后续执行 0x8000105c 的 sb sp,-1918(t6))
∧ (t6=0x917af882bf50788e)
∧ (标量 store 有效地址=0x917af882bf507110)
∧ (标量 store 触发 Store/AMO access fault)
∧ (标量 store fault 新记录 robIdx=155 未被 selectOldest 选中)

完整规则：
(DefaultConfig) ∧ (NUM_CORES=1) ∧ (RTL commit=e12436c7cba86b195deec24981976d78bc263661) ∧ (执行 0x8000102c 的 vsse32.v v11,(t4),s1) ∧ (t4=0x0) ∧ (首次向量 store 访问触发 mcause=7 的 Store/AMO access fault) ∧ (VLS exception redirect 的 flush level 被 MemBlock 降级为 flushAfter) ∧ (StoreExceptionBuffer 中 robIdx=144、fullva=0x0 的旧记录未被 needFlush 清除) ∧ (后续执行 0x8000105c 的 sb sp,-1918(t6)) ∧ (t6=0x917af882bf50788e) ∧ (标量 store 有效地址=0x917af882bf507110) ∧ (标量 store 触发 Store/AMO access fault) ∧ (标量 store fault 新记录 robIdx=155 未被 selectOldest 选中) ⇒ 第二次 fault 时 mcause=0x0000000000000007、mtval=0x917af882bf507110，与 NEMU 参考模型一致

## 结论摘要

- 判定：`reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`e12436c7cba86b195deec24981976d78bc263661`（`origin/kunminghu-v2`）；CONFIG：`DefaultConfig`；NUM_CORES：`1`（推断，见下）
- 参考模型：`nemu`（ready-to-run 子模块 `99e62ba9611235caa1faa56e7ad61cbdf21f56a2`，NEMU commit `79b303160c8b64f940ce8a709edc1f456d713f2e`）；EMU：`artifacts/emulator/emu-e12436c7cba86b195deec24981976d78bc263661`（SHA256 `94bbacdba9cd5d11b3eae3570a4d10a5a6e9845ed587757946a8d1991546da65`）
- 结论摘要：在 RTL `e12436c7c` 的 DefaultConfig 1-core EMU 与 NEMU 参考模型下，`0x8000102c` 的 `vsse32.v v11,(t4),s1` 与随后 `0x8000105c` 的 `sb sp,-1918(t6)` 均触发 `mcause=7` Store/AMO access fault；第二次 fault 的 DUT `mtval=0x0`，而 NEMU 期望 `0x917af882bf507110`，difftest 报 `mtval different at pc = 0x0010000008, right = 0x917af882bf507110, wrong = 0x0000000000000000` 后 ABORT，`instrCnt=299, cycleCnt=8791`，与原始 `case/original_logs/t_min.log` 完全一致。根因是 VLS exception redirect 被错误降级为 `flushAfter` 导致 `StoreExceptionBuffer` 旧记录残留，污染后续标量 store fault 的 `mtval`。

## 运行环境与配置

- RTL：`e12436c7cba86b195deec24981976d78bc263661`（`fix(Store): prevent rdataptr from advancing out of order (#6353)`）；元数据 `metadata.json:rtl_commit`、`description.md` Environment 与 `case/original_logs/t_min.log` L4 的 `Core  0's Commit SHA is: e12436c7cb, dirty: 0` 均一致；本次运行 `run/runs/t_min.elf-nemu/emu.log` L5 再次确认同一 marker。
- CONFIG / NUM_CORES：issue 明确 `Config: DefaultConfig`；NUM_CORES 未显式给出，按 XiangShan Makefile 默认 `NUM_CORES=1`、EMU index 的 DefaultConfig/1-core verified 记录、`artifacts/emulator/build.log` L9942/L9946/L9947 与单 `Core 0` 运行日志采用 `1 core`，已在 `run/version.json` 标注为推断。
- 参考模型：`artifacts/references/ready-nemu.so`（SHA256 `8bcd3ebd3d21bb26f386b4734ff0be28898873f2b35d901c9c6f4718279f46cb`，567480 字节，来自 RTL commit 的 ready-to-run 子模块 `99e62ba96112`，其提交说明记录 NEMU commit `79b303160c8b64f940ce8a709edc1f456d713f2e`；库哈希已校验，NEMU 内嵌 commit 无法从独立 NEMU 仓库对象独立验证）。
- 程序：`case/programs/elf/t_min.elf`（SHA256 `301cb0f6b735c535965c662a6574376aa37524f3d34a81eb5d9fa76a57c0446b`）及对应 `case/programs/bin/t_min.bin`（SHA256 `dabcb16f6d6de14ab01ea158237059d46b1814b5341b1bc9b37d8d60a0e4607e`）。原始附件仅含预编译 `t_min.elf`，无原始源码；`case/programs/src/` 保留无损可回编译 `t_min.s`、`link.ld`、`build.sh`，回编译 BIN 与原 BIN 逐字节一致。
- 运行命令（可移植形式见 `README.md`）：EMU 启用 difftest 与完整波形，`artifacts/emulator/emu-e12436c7cba86b195deec24981976d78bc263661 -i case/programs/elf/t_min.elf --diff artifacts/references/ready-nemu.so --dump-wave-full --wave-path=run/wave_full/t_min.elf-nemu.vcd`；实际耗时 115.032 秒。

## 候选程序与运行记录

- 候选程序：1 个（`t_min.elf`，来自 issue 附件 `source/t_min.zip`）。
- 实际运行次数：1 次（NEMU difftest）。通过 `tools/run_emu.py` 执行并采集完整波形。
- 运行 1：`run/runs/t_min.elf-nemu/`，`outcome=diff_mismatch`，`exit_code=1`，`instrCnt=299`，`cycleCnt=8791`，`duration_seconds=115.032`。
  - `run/runs/t_min.elf-nemu/emu.log` L53：`[19] exception pc 000000008000102c inst 0a9ee5a7 cause 0000000000000007`
  - `emu.log` L65：`[31] exception pc 000000008000105c inst 882f8123 cause 0000000000000007 <--`
  - `emu.log` L91：`mcause: 0x0000000000000007      mepc: 0x000000008000105c     mtval: 0x917af882bf507110`（REF 侧状态）
  - `emu.log` L189：`mtval different at pc = 0x0010000008, right = 0x917af882bf507110, wrong = 0x0000000000000000`
  - `emu.log` L190-L191：`Core 0: ABORT at pc = 0x10000008`，`Core-0 instrCnt = 299, cycleCnt = 8,791`。
  - `run/runs/t_min.elf-nemu/result.json`：`outcome=diff_mismatch`，`diffs[0] = {register: mtval, pc: 0x0010000008, right: 0x917af882bf507110, wrong: 0x0}`。

## 与原始日志的失败签名对比

- 原始 `case/original_logs/t_min.log` L4 marker 为 `e12436c7cb, dirty: 0`；L52 `[19] exception pc 0x8000102c cause 7`；L64 `[31] exception pc 0x8000105c cause 7`；L90 REF 状态 `mcause=7, mepc=0x8000105c, mtval=0x917af882bf507110`；L188 `mtval different at pc = 0x0010000008, right = 0x917af882bf507110, wrong = 0x0000000000000000`；L190 `instrCnt = 299, cycleCnt = 8,791`。
- 本次 `run/runs/t_min.elf-nemu/emu.log` L5/L53/L65/L91/L189/L191 与原始日志逐项一致：两次 trap 的 PC、指令编码、cause、REF `mtval`、difftest mismatch 值、ABORT PC 以及 `instrCnt=299`、`cycleCnt=8791` 完全相同。
- 失败签名结论：复现结果与 issue 描述和原始日志一致，属于确定性的 `diff_mismatch`，不是由程序加载、配置不匹配或超时导致的偶发差异。

## RTL 分析

- 触发指令与地址：
  - `case/programs/disasm/t_min.disasm` L1104：`8000102c: 0a9ee5a7 vsse32.v v11,(t4),s1`，`t4=0x0`，触发 Store/AMO access fault（`mcause=7`）。
  - 同文件 L1116：`8000105c: 882f8123 sb sp,-1918(t6)`；`t6=0x917af882bf50788e`，有效地址 `0x917af882bf50788e - 0x77e = 0x917af882bf507110`，再次触发 Store/AMO access fault。
- RTL `e12436c7c` 根因链路：
  - `src/main/scala/xiangshan/mem/MemBlock.scala:401-403`：`redirectModifyLevel.bits.level := Mux(io.redirect.bits.isVlsException, RedirectLevel.flushAfter, io.redirect.bits.level)`，把 VLS exception redirect 对所有消费者统一降级为 `flushAfter`。
  - `MemBlock.scala:1422`：`lsq.io.brqRedirect <> redirect`，把该降级后的 redirect 送到 `StoreQueue`。
  - `src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:73-144`：`StoreExceptionBuffer` 的 `s1_valid`/`s2_valid`/`reqValid` 都使用 `uop.robIdx.needFlush(io.redirect)`；对于与 redirect 相同 `robIdx` 的旧记录，`needFlush` 不会清除，因此触发 vector store fault 的 `robIdx=144, fullva=0x0` 记录残留在 `req` 中。
  - `StoreQueue.scala:228-230`：`exceptionBuffer.io.redirect := io.brqRedirect`，使 `StoreExceptionBuffer` 直接受上述降级影响。
  - 标量 store fault 产生 `robIdx=155, fullva=0x917af882bf507110` 的新记录；`selectOldest` 认为更老的 `robIdx=144` 优先，于是新记录未被选中，旧 `fullva=0` 继续作为 `exceptionAddr` 输出。
  - `src/main/scala/xiangshan/mem/lsqueue/LSQWrapper.scala:251-257`：`io.exceptionAddr.vaddr` 复用 `storeQueue.io.exceptionAddr.vaddr`，最终 CSR trap 写入 `mtval=0x0`。
- 上游修复：`195b433c321c50f4db1417050adb619e29897816`（`fix(MemBlock): split VLS exception redirect by flush level (#6548)`，提交说明明确 `Fixes #6399, #6482, #6540`）。修复将 redirect 拆分为 `rawRedirect` 与 `flushAfterRedirect`：`ExceptionBuffers` 与 `lsq.io.brqRedirect` 使用原始 flush level，仅 SQ recovery / `StoreMisalignBuffer` 使用 `flushAfter`，直接消除旧异常地址记录残留。
- 最小复现结论：`t_min.elf` 通过先触发 vector store access fault、再触发独立标量 store access fault，精确暴露 `StoreExceptionBuffer` redirect 级别缺陷；无需额外构造程序。

## AI 语义复核

- issue 有效性：`valid`。issue 标题、描述与原始日志一致，标签为 `type: bug/confirmed`、`module: backend`、`module: memory`、`version: kunminghu-v2`；`metadata.json` 标明 `has_comments=false`，未抓取或伪造评论。
- 确定性复现：`verdict=reproduced`、`deterministic_verdict=reproduced`、`deterministic_evidence=diff_mismatch`；diff 仅在 `mtval`，right=`0x917af882bf507110`、wrong=`0x0`，`instrCnt/cycleCnt` 与原始日志完全一致。
- 是否 RTL bug：`is_rtl_bug=true`、`semantic_verdict=valid_issue_confirmed`。同一 ELF 在 NEMU 参考模型下给出正确 `mtval`；该差异与 RTL `MemBlock/StoreQueue` 的 redirect 级别缺陷及上游 `Fixes #6399` 修复严格对应，排除了程序或测试自身错误。
- 规范复核：`report/spec_analysis_report.md` 判定总体为 `implementation_defined`（置信度 `high`）。`mcause=7` 符合 §3.1.15，`mepc=0x8000105c` 符合 §3.1.14；§3.1.16 允许平台在 access fault 时选择写零或写 faulting VA，本平台 NEMU 明确选择写 `0x917af882bf507110`，DUT 返回零是内部旧记录污染而非平台策略，因此属于平台约定下的真实 RTL 缺陷。
- AI 复核结论：`reproduced=true`、`is_rtl_bug=true`、`deliver=true`，建议交付。

## RISC-V 规范依据

- 已进行规范分析，总体判定 `implementation_defined`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- Volume II v20260120 §3.1.15（手册第 50 页 / PDF 第 57 页）：`mcause` exception code 7 = Store/AMO access fault；本次两次 trap 均正确报告 `mcause=7`。
- Volume II §3.1.14（手册第 49 页 / PDF 第 56 页）：trap 进入 M-mode 时 `mepc` 写入异常指令虚拟地址；本次 `mepc=0x8000105c` 正确。
- Volume II §3.1.16（手册第 52 页 / PDF 第 59 页）：平台规定哪些异常写非零 `mtval`，若写非零则必须为 faulting VA；本平台 NEMU 期望 `0x917af882bf507110`，DUT 因旧异常记录残留输出 `0x0`。

## 波形分析

- 使用 wavekit 0.8.3 对 difftest run 的完整波形 `run/wave_full/t_min.elf-nemu.vcd`（1,740,713,174 bytes，SHA256 `99a1356cf2d489c0297801b6a17981a9bede392c720ed920d07657f4cd60c35d`）进行分析，生成 `run/wave/t_min.elf-nemu_window.vcd`（cycles `8584..8845`，time `17168..17690`，派生 40 个选定信号）、`run/wave/text/t_min.elf-nemu_events.txt`、`run/wave/wave_manifest.json`、`report/wave_analysis.json` 与 `report/wave_analysis_report.md`。
- 波形一致性判定：`consistent`（置信度 `high`）。C1-C6 全部 `pass`，C7 `uart_matches_run_result` 为 `unknown`（difftest run 无 `RESULT:` 自检行），不构成矛盾：C6 已把波形 CSR `mtval=0x0` 与日志 wrong=`0x0`、NEMU right=`0x917af882bf507110` 对齐。
- 自动分析与人工复核关键证据：
  - `W1/C3/C4`：目标 PC `0x8000105c` 对应反汇编 `sb sp,-1918(t6)`，并在 ROB commit 波形中被观察到。
  - `W2/C5`：cycle `8763` 第一次 trap 写入 `mcause=0x7, mepc=0x8000102c`；cycle `8841` 第二次 trap 写入 `mcause=0x7, mepc=0x8000105c, mtval=0x0`。
  - `W5`：cycle `8759` VLS exception redirect 输入 `level=1(flush), robIdx=144`；cycle `8760` 被 MemBlock 改为 `level=0(flushAfter)`，`StoreExceptionBuffer` 的旧记录 `robIdx=144, fullva=0x0` 未被 `needFlush` 清除并保持到 cycle `8844`。
  - `W6`：cycle `8830-8831` 标量 store fault 新记录 `robIdx=155, fullva=0x917af882bf507110` 到达；cycle `8838` 的 redirect 为 `level=1(flush), robIdx=155`，旧 `robIdx=144` 更老，`selectOldest` 未选中新记录；cycle `8841` `exceptionBuffer.io_exceptionAddr_vaddr=0x0` 且 CSR 锁存 `mtval=0x0`。
- 完整波形在分析/报告完成后已清理并保留元数据，不进入交付包；deliver 仅包含派生关键窗口 `run/wave/t_min.elf-nemu_window.vcd`、事件摘录与 `run/wave/wave_manifest.json`。

## 结论

在 RTL commit `e12436c7cba86b195deec24981976d78bc263661`、DefaultConfig 1-core EMU 与 ready-to-run NEMU 下，本 issue 精确复现：向量 store access fault 后，独立标量 store access fault 的 DUT `mtval=0x0` 与 NEMU 期望 `0x917af882bf507110` 不一致，`instrCnt=299, cycleCnt=8791` 与原始日志完全一致；波形分析 `bug_consistency=consistent`（high）并定位到 `StoreExceptionBuffer` 旧记录残留；上游修复 `195b433c32` 明确 `Fixes #6399`。因此判定 `verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`。

产物目录 `.` · [result.json](../run/result.json) · [wave_analysis.json](wave_analysis.json) · [spec_analysis.json](spec_analysis.json)
