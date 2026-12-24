# #7266 带程序复现 · reproduced

核心bug:IPrefetch s1 在 BPU stage-3 flush 时拉高的 `itlbFlushPipe` 被接到 IFU 阻塞式 iTLB 端口，使 TLB 在阻塞重译请求未返回时伪造 `pf.instr`/`pbmt=0` 响应；IFU 将其与 PBMT 不匹配异常合并并以 page fault 优先提交，导致合法 PBMT=NC 页上的 32 位非 RVC 取指提交虚假的 `mcause=12`、`mepc=0x10000041e`、`mtval=0x100000420`。

## 基本信息

- Issue：#7266（XiangShan kmhv2，`IPrefetch s1 itlbFlushPipe is wired to the IFU blocking iTLB port; a legal PBMT=NC jalr commits mcause=12`）
- 判定：`verdict=reproduced`，`reproduced=true`，`program_reproduced=true`，`is_rtl_bug=true`，`deliver=true`
- 原始判定：`deterministic_verdict=reproduced`，`semantic_verdict=matches_issue`，`issue_validity=valid`
- RTL commit：`f2145ad6dd8cd2568711123c28ea5859ef1a60f6`（`2026-12-10 17:06:02 +0800`，`fix(MainPipe): do not replay an AMO refill on BtoT grow-permission failure (#7169)`）
- 配置 / 核数：`KunminghuV2Config` / `NUM_CORES=1`（issue Environment 未写 `NUM_CORES`；精确匹配该 commit/config 的共享 verified trace-enabled 索引行只有 c1，`artifacts/emulator/build.log` 记录 `NUM_CORES=1` 确认）
- EMU：`artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0`（trace=vcd，difftest=1，EMU_THREADS=0；SHA256 `a753b1818a720461098ccc2916c4f8204311b8d06a2ab801c67f4f870ac63346`）
- 参考模型：NEMU `artifacts/references/ready-nemu.so`，commit `75ef4aed42da43fe6da78e020398c072d3e4a3c5`，`riscv64-xs-kmhv2-ref_defconfig`；`commit_verified=false`、`provenance_verified=true`（来自 RTL `f2145ad6dd` 的 ready-to-run 子模块 `05f8ea688bfae924d1189edd8aaec05b5e2f5ab8`，该提交的 `riscv64-nemu-interpreter-so` blob SHA256 与包内库一致）。同目录另提供 `ready-spike.so` 作兼容性诊断（见已知限制）。
- 程序：1 个候选（`repro.bin`，由原始附件 raw BIN、`repro.S`、`link.ld` 重建四件套，`elf_kind=reconstructed`，重建 BIN 与原始附件逐字节一致），3 次运行（`--no-diff`、NEMU difftest、Spike 诊断 difftest）
- 版本与环境证据：`run/version.json`、`run/result.json`、`case/programs/programs.json`

## 运行结果

| 运行 | 模型 | 结果 | 终止位置 / 关键日志 | instrCnt / cycleCnt |
|---|---|---|---|---|
| `repro.bin-nodiff` | selfcheck（`--no-diff`） | `good_trap`，exit 0 | L1-L2 打印 `SPURIOUS_TRAP=000000000000000c 000000010000041e 0000000100000420`、`BUG_HITS=0000000000000001`；L27924 `HIT GOOD TRAP at pc = 0x800002b8`；L16 `prefetcher: bpu_s1_flush, 521` | 5,491 / 108,303 |
| `repro.bin-nemu` | nemu（`--diff`） | `diff_mismatch`，exit 1 | L184-L188 在 `pc = 0x010000040e` 报 mode/mstatus/mepc/mtval/mcause 差异（`mcause right=0x0/wrong=0xc`、`mepc right=0x80000144/wrong=0x10000041e`、`mtval right=0x0/wrong=0x100000420`）；L189 `Core 0: ABORT at pc = 0x10000040e` | 4,261 / 102,154 |
| `repro.bin-spike` | spike（`--diff`，诊断） | `diff_mismatch`，exit 1 | L49 `tinfo different at pc = 0xfffeb5ea4c67e9b6, right = 0x40, wrong = 0x1000040`；L50 `ABORT at pc = 0xfffeb5ea4c67e9b6`；首条提交后即失败，未进入程序主体 | 1 / 1,089 |

- `--no-diff` 与 issue 报告的失败签名逐项一致：`SPURIOUS_TRAP=000000000000000c 000000010000041e 0000000100000420`、`BUG_HITS=0000000000000001`、`HIT GOOD TRAP at pc = 0x800002b8`、instrCnt=5,491、cycleCnt=108,303、`bpu_s1_flush=521`。
- NEMU difftest 与 issue 报告的核心 diff 签名一致：在 `pc = 0x010000040e` 报 `mode right=0x1/wrong=0x3`、`mepc right=0x80000144/wrong=0x10000041e`、`mtval right=0x0/wrong=0x100000420`、`mcause right=0x0/wrong=0xc`，随后 `ABORT at pc = 0x10000040e`，instrCnt=4,261、cycleCnt=102,154、exit=1；本包 NEMU 参考库额外报告一行 `mstatus different`（`right=0x0000000a00000080, wrong=0x0000040a00000800`），属参考库版本差异，不改变 trap 签名。
- Spike 诊断运行使用的共享 `ready-spike.so` 在程序第一条提交后即因 `tinfo` trigger-CSR 状态差异 ABORT，发生在 issue 描述的错误之前，不能作为复现证据；包内保留该运行与完整日志/波形记录，并明确标记为诊断。
- 关键日志行：`run/runs/repro.bin-nodiff/emu.log` L1-L2、L16、L27921、L27924-L27925；`run/runs/repro.bin-nemu/emu.log` L4、L184-L190；`run/runs/repro.bin-spike/emu.log` L4、L49-L51。

## RTL 分析

### 缺陷机制

1. `src/main/scala/xiangshan/frontend/icache/IPrefetch.scala:470-474`（exact commit `f2145ad6dd`）：
   - `from_bpu_s1_flush := s1_valid && !s1_isSoftPrefetch && io.flushFromBpu.shouldFlushByStage3(s1_req_ftqIdx)`
   - `s1_flush := io.flush || from_bpu_s1_flush`
   - `io.itlbFlushPipe := s1_flush`
   即 BPU stage-3 的 s1 flush 会作为 `itlbFlushPipe` 输出。
2. `src/main/scala/xiangshan/frontend/Frontend.scala:177-184`：
   - `val itlb = Module(new TLB(coreParams.itlbPortNum, nRespDups = 1, Seq.fill(PortNumber)(false) ++ Seq(true), itlbParams))`
   - `itlb.io.requestor.take(PortNumber) zip icache.io.itlb foreach { case (a, b) => a <> b }`
   - `itlb.io.requestor.last <> ifu.io.iTLBInter // mmio may need re-tlb, blocked`
   - `itlb.io.flushPipe.foreach(_ := icache.io.itlbFlushPipe)`
   `Block` 序列把最后一个端口（IFU 的 `iTLBInter`）设为阻塞端口，而 `flushPipe` 却广播给所有端口，包括该阻塞端口。
3. `src/main/scala/xiangshan/frontend/IFU.scala:764-765,782-791,851-860`：
   - 在 uncacheable 取指响应中，`needResend = !isRVC && f3_paddrs(0)(2, 1) === 3.U && !ExceptionType.hasException(exception)`，对 `PC[2:0]==6` 的 32 位非 RVC 指令置位并进入 `m_sendTLB`。
   - `m_tlbResp` 状态把 `tlb_exception` 与 `pbmt_mismatch_exception` 合并：`pbmt_mismatch_exception = Mux(io.iTLBInter.resp.bits.pbmt(0) =/= f3_itlb_pbmt, ExceptionType.af, ExceptionType.none)`，然后 `mmio_state := Mux(ExceptionType.hasException(exception), m_waitCommit, m_sendPMP)`。
   - 只有在 `f3_ftq_flush_self || f3_ftq_flush_by_older || mmioF3Flush && !f3_need_not_flush` 时清 `mmio_state`/`mmio_exception`；阻塞 iTLB 请求被 flush 后返回的异常未被丢弃。
4. `src/main/scala/xiangshan/cache/mmu/TLB.scala:701-714`（`handle_block`）：
   - 在 `!q.outsideRecvFlush` 下，当 `req_out_v(idx) && flush_pipe(idx) && portTranslateEnable(idx)` 时强制 `resp(idx).valid := true.B`，并将 `resp(idx).bits.pbmt(d) := 0.U`、`resp(idx).bits.excp(d).pf.ld/st/instr := true.B`。
   这本来是为“外部模块不关心 flushPipe、仍等待响应”准备的伪响应路径，但被广播到阻塞式 IFU iTLB 端口，导致 flush 期间的合法重译请求被伪造为 `pf.instr=1` 且 `pbmt=0`。
5. 程序在 S-mode、Sv39、`menvcfg.PBMTE=1` 下将 VA `0x1_0000_0000` 起 8 个 4KiB 页映射到 PA `0x80020000`..`0x80027000`，叶 PTE 为 `0xcf | (1 << 61)`：V/R/W/X/A/D=1、PBMT=NC（bits 62-61=01）、bits 60-54=0，合法可执行。程序在 `PC[2:0]==6` 的 32 位非 RVC 指令（`ret` at VA `0x10000041e` / PA `0x8002041e`）处进入 `needResend` 阻塞 iTLB 路径；该请求在途时 BPU s1 flush 拉高 `itlbFlushPipe`，TLB 返回伪 `pf.instr` + `pbmt=0`。IFU 的 `tlb_exception` 与 PBMT 不匹配异常合并，`pf` 优先于 `af`，最终以 `mcause=12`（Instruction page fault）、`mepc=0x10000041e`、`mtval=0x100000420` 提交，违反 RISC-V Privileged 规范对合法 PBMT=NC 叶 PTE 取指不得产生 page fault 的规定。

### 程序与地址对应

- `case/programs/src/repro.s`：`_start` 在 M-mode 设置 PMP 全允许（`pmpaddr0=-1`、`pmpcfg0=0x1f`）、`menvcfg` bit 62（PBMTE）、`medeleg/mideleg=0`、`mtvec=mtrap_handler`，构造 Sv39 三级页表（VA `0x40000000`、`0x80000000` 与 VA `0x1_0000_0000` 起的 8 个 4KiB 页，最后者 PTE 为 `0xcf | (1<<61)`），设置 `satp` 并 `sfence.vma` 后 `mret` 到 S-mode `s_entry`。
- `hit_block_loop`/`hit_iter_loop` 执行 16 blocks × 64 iterations，`jalr ra, t2` 跳转到 VA `0x100000106`..`0x100000f06`（`PC[2:0]==6`）；`miss_iter_loop` 先对 `s1+0x3000` 做 `sfence.vma`，再 `jalr ra, s1+0x2ffe`（VA `0x100002ffe`，`PC[2:0]==6`）。
- `mtrap_handler` 仅在 `mcause==9`（S-mode ecall）时跳到 `finish_test`；其他 trap 递增 `s8` 并打印 `SPURIOUS_TRAP=<mcause> <mepc> <mtval>`，最后打印 `BUG_HITS=<s8>` 并执行 `mv a0, zero; .word 0x0000006b` 作为 good-trap 标记。实际 trap 指令为 VA `0x10000041e` 的 `ret`（`case/programs/disasm/repro.disasm` 显示 PA `0x8002041e: 00008067 ret`）；difftest 报告的提交 PC `0x010000040e` 对应 PA `0x8002040e` 的 `nop`。

## RISC-V 规范分析

- 使用 `/xs-riscv-manual` 核验最新正式版：`The RISC-V Instruction Set Manual`，Volume II: Privileged Architecture，edition `v20260120`（`latest_verified`，来源 <https://docs.riscv.org/reference/isa/>）；总体判定 `violation`（置信度 `high`）。
- F1（Volume II §12.4 / §12.8，印刷页 136 / PDF 页 143、印刷页 141 / PDF 页 148，`violation`）：Sv39 叶 PTE 的 bits 62-61 在 `menvcfg.PBMTE=1` 下编码 PBMT，Table 43 定义值 1=NC（Non-cacheable, idempotent, weakly-ordered）；bits 60-54 为保留位，bits 62-61=3 才是保留值。程序的 `0xcf | (1<<61)` 是合法可执行叶 PTE，PBMT=NC 不是 page-fault 条件，但 DUT 在 `0x10000041e` 报 `mcause=12`。
- F2（Volume II §3.1.15 / §12.1.8，印刷页 50 / PDF 页 57、印刷页 120–121 / PDF 页 127–128，`violation`）：mcause/scause 表定义 code 12=`Instruction page fault`、code 1=`Instruction access fault`、code 9=`Environment call from S-mode`。合法取指却提交 `mcause=0xc`，异常原因码与实际条件不符；软件打印 `SPURIOUS_TRAP=...000c 000000010000041e 0000000100000420` 并计入 `BUG_HITS=1`。
- F3（Volume II §3.6 / §3.7，印刷页 64 / PDF 页 71、印刷页 72 / PDF 页 79，`violation`）：PMA 违例应为 access-fault（cause 1），PMP 无执行权限也应为 instruction access-fault；程序 `pmpcfg0=0x1f` 全允许、目标 PA `0x8002041e` 是普通主存，DUT 却报 cause 12，说明该异常既不是合法翻译失败也不是 PMA/PMP 拒绝，而是 iTLB flush 路径伪造的 page fault。
- 未确认项：`mtval=0x100000420` 落在 32 位 `ret`（`0x10000041e`–`0x100000421`）内部，§12.1.9 允许取指 page fault 的 stval/mtval 指向导致异常的指令片段，因此不单独判为违规；规范未定义微架构 `flushPipe`/`itlbFlushPipe`/`needResend` 内部握手，其机制依据 exact-commit RTL 与波形确认。
- 详细引文、页号与证据见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## AI 语义复核

- 语义判定：`matches_issue`，`issue_validity=valid`，置信度 0.99。
- Issue 预期：合法 S-mode Sv39 PBMT=NC 页上的 32 位非 RVC 取指（含 `PC[2:0]==6`）不应 trap；程序应仅执行最终 S-mode `ecall`（`mcause=9`）并以 `BUG_HITS=0` 结束，不应出现 `mcause=12`/`mepc=0x10000041e`/`mtval=0x100000420` 的虚假 page fault。
- 实际观察：`--no-diff` 打印 `SPURIOUS_TRAP=000000000000000c 000000010000041e 0000000100000420`、`BUG_HITS=0000000000000001`，随后 `HIT GOOD TRAP at pc = 0x800002b8`（instrCnt=5,491，cycleCnt=108,303，`bpu_s1_flush=521`）；NEMU difftest 在 `pc = 0x010000040e` 报 `mode/mepc/mtval/mcause` 差异（`mcause right=0x0/wrong=0xc`、`mepc right=0x80000144/wrong=0x10000041e`、`mtval right=0x0/wrong=0x100000420`）并 `ABORT at pc = 0x10000040e`（instrCnt=4,261，cycleCnt=102,154，exit=1），与 issue 签名一致；NEMU 额外一行 `mstatus` 差异属参考库版本差异。
- 已排除替代解释：程序页表项与 PMP 设置合法；重建 BIN 与原始附件逐字节一致；RTL `f2145ad6dd` 的 `IPrefetch`/`Frontend`/`IFU`/`TLB` 路径直接解释 `itlbFlushPipe` 在阻塞端口触发伪 `pf.instr` 响应并以 page fault 优先提交；完整波形在唯一重合周期确认了 flush、阻塞 iTLB 请求、伪响应、IFU 异常与 trap CSR 更新的因果链。
- 参考库限制：共享 `ready-spike.so` 的 Spike 诊断运行在第一条提交后因 `tinfo` 差异 ABORT，未进入程序主体，不作为复现成功证据；NEMU 路已复现 issue 的核心 diff 签名。

## 波形与规范产物

- 波形分析由 `scripts/wave_analyze.py` 调用 wavekit 0.8.3 完成，时钟 `TOP.clock`、上升沿采样；结果：`status=pass`，`bug_consistency=consistent`（置信度 `high`），`contradictions=[]`。覆盖全部 3 个 run（`repro.bin-nodiff`、`repro.bin-nemu`、`repro.bin-spike`）。
- 自动关键窗口：
  - `run/wave/repro.bin-nodiff_window.vcd`（cycles `88545..91545`，102,523 B，SHA256 `e57c44b7db3b3033ada1e5e5c325015f1fdc351459897e01f47002ce5ac462a6`）；
  - `run/wave/repro.bin-nemu_window.vcd`（cycles `88545..91545`，102,521 B，SHA256 `3a034da4dcf1f46475f09366f28c586912e05bb3f677a490331022006e43c772`）；
  - `run/wave/repro.bin-spike_window.vcd`（cycles `643..1143`，15,459 B，SHA256 `7091c699eae7ca1e3591c8aa9d3404192c4c4798384d57a3ff5d5357240b7e14`）。
- 人工补充因果窗口（由完整波形经 wavekit 派生，含 `IPrefetch`/`iTLB`/`IFU`/`backend redirect` 额外信号）：
  - `run/wave/repro.bin-nodiff_causal_window.vcd`（cycles `102180..102215`，9,978 B，SHA256 `fc5ab73a550249941d9da476f1120b02e65c2db4f8ea0f486b5ab2362b923839`；文本摘录 `run/wave/text/repro.bin-nodiff_causal_events.txt`）；
  - `run/wave/repro.bin-nemu_causal_window.vcd`（cycles `102180..102208`，9,658 B，SHA256 `544198b1fed0056822aa08b029c63074d45089912d24be7c40e740fefcaf9e72`；文本摘录 `run/wave/text/repro.bin-nemu_causal_events.txt`）。
- 自动一致性检查：`repro.bin-nodiff` 与 `repro.bin-nemu` 的 C1（reproduced && is_rtl_bug）、C2（目标 PC 解析）、C4（波形观察到目标 PC，60 个事件）、C5（cycle 102204 `mcause=0xc`、`mepc=0x10000041e`）、C6（波形 CSR 与日志实际行为一致）均为 `pass`；C3 `target_pc_in_disasm` 为 `unknown`（反汇编按物理地址布局，目标 PC 为虚拟地址，对应 PA `0x8002041e` 的 `ret`，非矛盾）；C7 `uart_matches_run_result` 为 `unknown`（程序无 RESULT 自检行，波形 UART 未匹配到可比较文本，输出由 `emu.log` L1-L2 提供）。`repro.bin-spike` 为诊断运行，C4-C7 为 `unknown`（第一条提交后即因 `tinfo` 差异 ABORT）。
- 人工因果追踪（nodiff 与 NEMU 完整波形结果一致）：
  - `cycle=102192` 是唯一一次 `prefetcher.io_itlbFlushPipe=1`（`s1_valid=1`、`s1_flush=1`、`from_bpu_s1_flush_probe=1`、`io_flushFromBpu_s3_valid=1`）与 `itlb.req_out_v_2=1`（`req_out_2_vaddr=0x100000420`）及 `ifu.needResend=1` 重合的周期；`itlb.io_flushPipe_0/1/2=1`；同周期 TLB 返回 `resp_valid=1`、`resp_bits_excp_0_pf_instr=1`、`resp_bits_pbmt_0=0`、`resp_bits_paddr_0=0x80020420`，IFU 收到 `tlb_exception=1`。
  - `cycle=102193` IFU `mmio_exception=1`、`mmio_state=0xa`；`cycle=102204` trap CSR 更新为 `mcause=0xc`、`mepc=0x10000041e`、`mtval=0x100000420`、`mstatus=0x40a00000800`、`privilegeMode=0x3`；`cycle=102205` backend redirect 有效且 `target=0x80000244`（`mtvec`）；`cycle=102207` CSR 写入有效。
  - 该因果链与 `--no-diff` 日志 L1-L2 的 `SPURIOUS_TRAP=000000000000000c 000000010000041e 0000000100000420`、`BUG_HITS=0000000000000001` 及 NEMU difftest L184-L190 的 diff/ABORT 一致。
- 完整波形（分析后清理，不进入交付包）：
  - `run/wave_full/repro.bin-nodiff.vcd`：20,517,271,033 B，SHA256 `ad800a8ec2c15242d10d6b4b0b598d7a4275e44cde6189da51df9ab1965fd8f0`，`complete=true`；
  - `run/wave_full/repro.bin-nemu.vcd`：19,355,332,923 B，SHA256 `f9a7eb9962ad979bb3c072d2e6a9ba74ac759b38d460889b331c135dc2cc6dc8`，`complete=true`；
  - `run/wave_full/repro.bin-spike.vcd`：291,458,634 B，SHA256 `d5a0918211edc12a020fca7f970475104e17f4de06c3e021c8b214fca2c7e67a`，`complete=true`。
  清理后仅在 `report/wave_analysis.json`、`report/wave_analysis_report.md`、`run/wave/wave_manifest.json`、`run/result.json` 及各 run 结果中保留路径、字节数、SHA256、`complete`、`purged`/`purged_at`/`purge_reason` 元数据。
- 详细报告与机器可读结果：`report/wave_analysis_report.md`、`report/wave_analysis.json`、`run/wave/wave_manifest.json`、`run/wave/` 窗口与文本事件。


## 结论

- `reproduced=true`：在精确匹配 RTL commit、配置与核数的 trace-enabled EMU 上，`--no-diff` 与 NEMU difftest 复现 issue 的 trap/diff 签名，程序四件套与重建 BIN 逐字节一致。
- `is_rtl_bug=true`：缺陷位于前端 `IPrefetch`/`Frontend`/`IFU`/`TLB` 的 `itlbFlushPipe` 与阻塞式 iTLB 端口交互，属于运行时 RTL 缺陷，非构建期、配置、程序或参考模型问题。
- `deliver=true`：程序四件套、精确匹配 EMU、参考模型 provenance、规范分析与一致性波形分析齐备；完整波形分析后清理且不进入交付包。

产物目录 `workplace/issue-7266` · [result.json](../run/result.json) · [version.json](../run/version.json) · [wave_analysis.json](wave_analysis.json)
