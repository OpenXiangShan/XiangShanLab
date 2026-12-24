# #7233 带程序复现 · reproduced

核心bug:AtomicsUnit 在 s_cache_resp_latch 处理 DCache tl_denied/tl_corrupt 缓存错误时置位 loadAccessFault/storeAccessFault/hardwareError，却漏置 atom_override_xtval := true.B，使 MemBlock 忽略 AtomicsUnit 的 io.exceptionInfo.bits.vaddr（AMO 的 rs1），hardwareError（cause 19）陷入时 mtval 取到 LSQ 上一次 load 异常遗留的陈旧地址 0x20000000，而不是故障 AMO 地址 0x80010000。

原始 issue 判定：`reproduced`（issue 附件为 Scala/Verilator 单元测试，报告 `V2_BUG_CONFIRMED=1`、`V3_BUG_CONFIRMED=1`；本包在精确匹配的 v2 整机 RTL EMU 上构造最小裸机程序复现，运行结果 `bad_trap` 自检命中）。

RTL 提交 `7a1bbc60873e61307c0c8cbe7c7242392f9c07bb`（kunminghu-v2；issue 同时报告 kunminghu-v3 `04d38fe2acf604921bc3fe74b34e39a93a0115bc`）· Config `DefaultConfig` · EMU `matched` · `artifacts/emulator/emu-7a1bbc60873e61307c0c8cbe7c7242392f9c07bb`
参考模型：selfcheck（`--no-diff`；NEMU/Spike 不建模 L1D 数据伪错误注入与 L2 corrupt 传播，issue 自身也使用单元测试，未使用外部参考库）

候选程序 1 个 · 实际运行 1 次
- `atom-cache-error-mtval.bin` 反汇编：`case/programs/disasm/atom-cache-error-mtval.disasm`（触发指令 `amoadd.d t1,t2,(s1)` @ `0x80000170`，s1=0x80010000；Stage 0 的 `ld t1,0(t0)` @ `0x80000044` 在 0x20000000 触发 PMP load access fault 作为陈旧地址来源）

## 运行结果

- `atom-cache-error-mtval.bin`（constructed，`case/programs/src/atom-cache-error-mtval.s`）× selfcheck（`--no-diff`）→ `bad_trap`（退出码 1，156.326s；`selfcheck.matches_expected=true`）
  - 提交校验：`run/runs/atom-cache-error-mtval.bin-selfcheck/emu.log` L29843 `Core  0's Commit SHA is: 7a1bbc6087, dirty: 0`
  - UART 输出（陷阱处理程序在 `stale_mtval` 分支打印）：L3 `0000000000000013`（mcause=0x13 hardwareError）；L4 `0000000020000000`（mtval=0x20000000，陈旧地址）
  - 结束：L29846 `Core 0: HIT BAD TRAP at pc = 0x8000021c`（`stale_mtval` 分支的 XSTrap，a0=0xBAD）；L29847 `Core-0 instrCnt = 577, cycleCnt = 10,826, IPC = 0.053298`
  - 波形 CSR 快照：cycle 8413 Stage 0 `mcause=0x5, mepc=0x80000044, mtval=0x20000000`；cycle 9267 Stage 1 `mcause=0x13, mepc=0x80000170, mtval=0x20000000`
  - 期望对照（修复后行为）：Stage 1 `mtval=0x80010000`，陷阱处理程序走 good 分支 `HIT GOOD TRAP at pc = 0x800001d0` 且无 UART 输出。

运行使用 trace-enabled EMU 并采集完整 VCD 波形到 `run/wave_full/`（`complete=true`、`truncated=false`，分析/报告完成后清理并保留路径、字节数、SHA256 与清理元数据；详见 `run/wave/wave_manifest.json`、`report/wave_analysis.json`）。

## RTL 分析

- 复现程序设计（`case/programs/src/atom-cache-error-mtval.s`）：
  - Stage 0：用锁定 TOR PMP（`pmpaddr0=0x08000000`、`pmpaddr1=0x08000400`、`pmpcfg0=0x8800`，entry1 L=1/A=TOR/R=W=X=0）拒绝 M-mode 访问 `[0x20000000,0x20001000)`，`ld t1,0(0x20000000)` 在 `0x80000044` 触发 load access fault（cause 5），v2 MemBlock 因此把 `0x20000000` 留在 `lsq.io.exceptionAddr.vaddr`（`LoadExceptionBuffer`）。陷阱处理程序记录 `s10=1` 并 `mepc+=4; mret`。
  - Stage 1：DefaultConfig L1D 为 `WithNKBL1D(64, ways=4)`（256 sets × 4 ways，64B block）；向同一 set 的 4 个地址 `A0=0x80010000`、`A1=0x80054000`、`A2=0x80098000`、`A3=0x800dc000` 写入脏行，`fence rw,rw`；配置 L1D CtrlUnit（`0x38022000`）：`ctrl=0xff9`（bank=0xff、comp=1 data、ede=0、persist=0、ese=1），`0x38022010` 起 8 个 64-bit mask 全 1；随后 `ld` 同 set 地址 `B=0x80510000` 驱逐一个脏 way（v2 为 way0 的 A0），被伪错误翻转的 victim 数据以 `corrupt=1, hasData=1` 的 ReleaseData 写回 L2，coupledL2 在该行记录 `dataErr`。
  - Stage 2：对 `A0` 执行 `amoadd.d t1,t2,(s1)`（`0x80000170`，s1=0x80010000）。该行已在 L2 标记 dataErr 且 L1 未命中，L2 返回 corrupt GrantData；v2 `MainPipe` 中 `atomic_hit_resp.tl_error := (s3_l2_error_wb.asUInt | s3_flag_error_beu.asUInt)` 不包含 `s3_data_error_wb`，因此 AMO 必须 miss 才能看到 `tl_corrupt`。AtomicsUnit 在 `s_cache_resp_latch` 置 `exceptionVec(hardwareError)=1`（cause 19）。
- 缺陷位置（`src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala:390-394,421,436-437` @ `7a1bbc6087`）：
  - `val canTriggerCacheError = dcache_resp_tl_error.asUInt.orR && io.csrCtrl.cache_error_enable`
  - `exceptionVec(loadAccessFault) := canTriggerCacheError && isLr && dcache_resp_tl_error.tl_denied`
  - `exceptionVec(storeAccessFault) := canTriggerCacheError && !isLr && dcache_resp_tl_error.tl_denied`
  - `exceptionVec(hardwareError) := canTriggerCacheError && dcache_resp_tl_error.tl_corrupt && !dcache_resp_tl_error.tl_denied`
  - 但 `atom_override_xtval := true.B` 只在 s_pm 路径（第 275/297 行）设置；缓存错误分支没有设置，且 `io.exceptionInfo.valid := atom_override_xtval`（第 436 行），所以 `exceptionInfo.valid` 保持 0。
- 架构后果（`src/main/scala/xiangshan/mem/MemBlock.scala:1886-1933` @ `7a1bbc6087`）：`atomicsException` 仅在 `atomicsUnit.io.exceptionInfo.valid` 为 1 时置位，`atomicsExceptionAddress` 也仅在 valid 时采样 `atomicsUnit.io.exceptionInfo.bits.vaddr`；因此 `exceptionVaddr` 的 Mux 选择 `lsq.io.exceptionAddr.vaddr`（Stage 0 遗留的 `0x20000000`），而不是 AtomicsUnit 的 `io.exceptionInfo.bits.vaddr = vaddr`（rs1=0x80010000）。该 `exceptionVaddr` 经 `GenExceptionVa` 写入异常 CSR，最终 `mtval=0x20000000`，违反规范对 mtval 保存故障虚拟地址的要求。
- 波形与源码对应：波形 cycle 9234-9241 ROB 提交目标 PC `0x80000170`（`amoadd.d`）；cycle 9267 记录 `mcause=0x13, mepc=0x80000170, mtval=0x20000000`；波形同时记录 cycle 8413 Stage 0 `mcause=0x5, mepc=0x80000044, mtval=0x20000000`，证明陈旧地址来源。
- kunminghu-v3 对照：v3 提交 `04d38fe2ac` 的 `src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala` 同样在缓存错误分支（约第 404-408 行）未置 `atom_override_xtval`，而仅在 s_pm 路径第 303 行设置，`io.exceptionInfo.valid := atom_override_xtval`（第 467 行）仍为 0。但 v3 `src/main/scala/xiangshan/mem/lsqueue/ExceptionInfoGen.scala` 在 `currentValid=0` 时每周期执行 `currentExcp := oldestBits`，而 `SelectOldest` 对全无效输入选择最后一组最后端口（port 7 = AtomicsUnit）的 bits，其 `vaddr` 恰为 AMO 地址；因此 v3 整机运行时 mtval 偶然正确，缺陷被掩盖。issue 的 `V3_BUG_CONFIRMED=1` 来自单元测试直接检查 `io.exceptionInfo.valid==0`。另 v3 AMO/LR/SC opcode 带 `BlockBack`，Dispatch/Rob 会阻止更年轻指令在 AMO 陷入前入队，故无法通过年轻异常访问暴露该端口选择行为。
- 重建与回编译：`case/programs/src/atom-cache-error-mtval.s` 经 `case/programs/src/build.sh <output-dir>`（`clang --target=riscv64-unknown-elf -march=rv64gcv_zicboz -mabi=lp64d -mno-relax`、`link.ld`、objcopy `.text.init`）重建的 BIN 与包内 `case/programs/bin/atom-cache-error-mtval.bin` 逐字节一致（SHA256 `454368edb24895f2fb9b3b03c0a8ba39457e877df4c599e904b90ead979e9455`）；原始 issue 附件只有 Scala/Verilator 单元测试，无原始裸机 BIN/ELF，故包内 ELF 标为 `reconstructed`。

## RISC-V 规范分析

判定 `violation`（置信度 high），详见 `report/spec_analysis_report.md` / `report/spec_analysis.json`（手册 The RISC-V Instruction Set Manual, Volume II: Privileged Architecture v20260120，最新核验正式版）：
- F1 §3.1.16 Machine Trap Value (mtval) Register（手册第 52 页 / PDF 第 59 页）：若在取指、load 或 store 上发生 breakpoint、地址未对齐、访问错误、页错误或硬件错误异常且 mtval 写入非零值，则 mtval 保存故障虚拟地址。本 case 为 AMO 上的 hardwareError（cause 19），mtval 应为故障 AMO 虚拟地址 0x80010000；DUT 给出陈旧地址 0x20000000，`violation`。
- F2 异常 cause 编码表（手册第 50 页 / PDF 第 57 页）：cause 19 为 Hardware error，属于 §3.1.16 的硬件错误异常，`violation` 依据同上。
- F3 §12.1.9 Supervisor Trap Value (stval) Register（手册第 121 页 / PDF 第 128 页）：S 态 stval 对硬件错误异常同样保存故障虚拟地址，因此 S 态下同一缺陷会把 0x20000000 写入 stval，`violation`（源码级结论；本包运行时程序运行于 M 态，未单独执行 S 态复现）。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.97）
- 是否为真实 RTL bug：`true`（依据：匹配 commit/config/cores 的 RTL EMU 上程序实际触发 cause 19 且 mtval=0x20000000，UART 输出与波形 CSR 一致；RTL 源码确认 AtomicsUnit 缓存错误分支漏置 atom_override_xtval，v2 MemBlock 仅在该 valid 为 1 时采用 AtomicsUnit vaddr；issue 的单元测试结论与源码一致）
- Issue 期望：AtomicsUnit 在 DCache tl_denied/tl_corrupt 缓存错误导致 loadAccessFault/storeAccessFault/hardwareError 时置 `atom_override_xtval := true.B`，使 MemBlock 采用 AtomicsUnit 的 vaddr（rs1）写入 mtval/stval；v2/v3 单元测试 `V2_BUG_CONFIRMED=1`、`V3_BUG_CONFIRMED=1` 应变为通过。
- 实际观察：v2 整机运行 `amoadd.d`（0x80000170，s1=0x80010000）因 corrupt GrantData 触发 `mcause=0x13`，`mtval=0x20000000`（Stage 0 load access fault 遗留地址）；程序打印 `0000000000000013`、`0000000020000000` 并以 `HIT BAD TRAP at pc = 0x8000021c` 退出；波形 cycle 9267 确认 `mcause=0x13, mepc=0x80000170, mtval=0x20000000`。与 issue 描述的“漏置 atom_override_xtval 导致 AtomicsUnit vaddr 被忽略”一致。
- 理由：issue 附件源码/测试直接指向 AtomicsUnit 缓存错误分支缺失 `atom_override_xtval := true.B`；v2 RTL 源码逐行核对一致（`AtomicsUnit.scala:390-394,436-437` 与 `MemBlock.scala:1886-1933`）；运行程序的触发链（PMP load fault → L1D 伪错误注入 → corrupt 写回 L2 → AMO miss 收到 corrupt GrantData → cause 19）在波形中逐项对应；v3 源码存在同一缺陷，只是整机被 ExceptionInfoGen 全无效端口选择掩盖。
- 替代解释：程序自身问题、参考模型或配置差异、环境问题均不成立。程序为自检式裸机代码，Stage 0 的 cause 5/mtval=0x20000000 与 Stage 1 的 cause 19 均与预期一致；使用精确匹配 v2 EMU（commit/config/cores 验证、EMU marker 7a1bbc6087 dirty=0）；NEMU 无法建模伪错误注入，故使用 `--no-diff`，判据基于 RISC-V 规范与程序 UART/CSR 输出。v3 整机 mtval 正确属于端口选择巧合而非修复，issue 的 v3 证据为单元级 valid 检查。
  - 证据：`run/runs/atom-cache-error-mtval.bin-selfcheck/emu.log`、`case/programs/disasm/atom-cache-error-mtval.disasm`、`report/wave_analysis.json`、`report/spec_analysis.json`

## 波形与规范产物

- 完整波形（分析期间位于 `run/wave_full/`，分析/报告后清理并保留元数据）、关键窗口与清单：`run/wave/wave_manifest.json`、`run/wave/atom-cache-error-mtval.bin-selfcheck_window.vcd`、`run/wave/text/atom-cache-error-mtval.bin-selfcheck_events.txt`、`report/wave_analysis_report.md`、`report/wave_analysis.json`
- 规范分析：`report/spec_analysis_report.md`、`report/spec_analysis.json`

## 结论

`reproduced`：issue #7233 在精确匹配 RTL `7a1bbc6087`、`DefaultConfig`、1 core 的 trace-enabled EMU 上复现，属于真实运行时 RTL bug（v3 同源缺陷在整机被 ExceptionInfoGen 端口选择掩盖，issue 的 v3 证据为单元级），满足交付门禁（`deliver=true`）。

产物目录 `2026_issue_kmhv2/deliver/issue-7233` · [result.json](../run/result.json) · [version.json](../run/version.json)
