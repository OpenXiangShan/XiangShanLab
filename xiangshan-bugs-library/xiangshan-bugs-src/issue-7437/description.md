### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [x] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v3

### Describe the bug

In `DefaultConfig`, `LoadUnitS0` (`src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala:204, 413-434`) dispatches `Zicbop` `prefetch.w` (`LSUOpType.prefetch_w = 12'h5`) with write translation intent (`io.tlbReq.bits.cmd := TlbCmd.write`) and cache prefetch command `io.dcacheReq.bits.cmd := M_PFW` (`5'h03`).

When `cmd === TlbCmd.write`:
- `TLB.scala:587-651` (`TLB_1`, `dtlb_ld_tlb_ld`) reports translation faults **exclusively** on `excp.head.{pf,af,gpf}.st`, leaving all `.ld` fault outputs `false`.
- `PMP.scala:403-410` and `PMA.scala:212-217` (`PMPChecker_9`, `pmp_checkers_0`) report PMP/PMA write denial **exclusively** on `pmp.st`, leaving `pmp.ld` `false`.

However:
- `LoadUnitS1` (`NewLoadUnit.scala:634-639`) only inspects `tlbResp.bits.excp.head.{pf,af,gpf}.ld`.
- `LoadUnitS2` (`NewLoadUnit.scala:939-956, 1230, 1242`) only inspects `pmp.ld` (and `pmp.instr` for `hlvx`), never `pmp.st`.
- In elaborated RTL (`build/rtl/NewLoadUnit.sv`, `LoadUnitS1.sv`, `LoadUnitS2.sv`), CIRCT completely prunes `excp_0_{pf,af,gpf}_st` and `io_pmp_st` from `NewLoadUnit`'s ports.

Consequently, when U-mode executes `prefetch.w` targeting a **completely inaccessible address** — such as a supervisor-only (`PTE.U = 0`) page or a cacheable DDR block covered by a `R=0, W=0, X=0` PMP entry (or a locked `L=1, R=1, W=0, X=0` PMP + read-only `W=0` page) — both `io_dcache_s1_kill` and `io_dcache_s2_kill` remain `0` (`false`), allowing an uncanceled `M_PFW` (`AcquireBlock`) cache allocation into the cache hierarchy (observable architecturally via `rdcycle` latency drop compared to `prefetch.r`, which is properly killed by `pf.ld`/`pmp.ld`) and even firing `io_prefetchTrain_valid = 1` (`NewLoadUnit.scala:1242`).

#### Observed Full-Core `./build/emu` Bare-Metal `.S` Output (Verbatim from `poc/reproduced.log`)

```text
emu compiled at Dec 25 2026, 00:51:29
[INFO] init for constantin: loaded from init.
=== BUG-04 E2E ===
[Cal] cold=71 warm=24
[CaseA U=0] pfr=71 pfw=44
[CaseB PMP0] pfr=71 pfw=44
[CaseC RO+LPMP] ctrl=93 pfw=47
[Summary]
case_a_umode_prefetchw_u0_page_allocates_l1d      = true
case_b_umode_prefetchw_pmp_rwx0_allocates_l1d     = true
case_c_umode_prefetchw_ro_locked_pmp_allocates_l1d = true
BUG_REPRODUCED=true
Core  0's Commit SHA is: 015c647a02, dirty: 0
Using simulated 8386560MB RAM
The image is ./poc/build/poc.bin
Core 0: HIT GOOD TRAP at pc = 0x80000572
Core-0 instrCnt = 8,000, cycleCnt = 37,871, IPC = 0.211243
[run_poc.sh] PASS: BUG-04 reproduced end-to-end on full-core XiangShan emu.
```

- **Baseline Calibration (`[Cal]`)**: cold DRAM miss = `71` cycles, warm L1D hit = `24` cycles.
- **Case A (`PTE.U=0` supervisor-only page, zero U-mode permission)**: U-mode `prefetch.r` is killed by `pf.ld=1` (line stays cold at `71` cycles), whereas U-mode `prefetch.w` ignores `pf.st=1` and issues an uncanceled `M_PFW` cache allocation (dropping read latency by 27 cycles from `71` to `44`).
- **Case B (`PMP R=0, W=0, X=0` region, zero U-mode permission)**: U-mode `prefetch.r` is killed by `pmp.ld=1` (line stays cold at `71` cycles), whereas U-mode `prefetch.w` ignores `pmp.st=1` and allocates the cache block (dropping read latency from `71` to `44`).
- **Case C (`RO PTE W=0` + Locked `L=1, R=1, W=0, X=0` PMP)**: U-mode `rdcycle` directly observes a 46-cycle drop (`93 -> 47` cycles) after `prefetch.w`.

#### Supporting Module-Level RTL Simulation (`poc/rtl_unit/reproduced.log`)

```text
=== CASE A: U-mode prefetch.w to supervisor-only (U=0) PTE ===
[prefetch.w] S1: tlb_hit=1 pf_st=1 pf_ld=0 -> dcache_s1_kill=0 (BUG: pf_st IGNORED!)
[prefetch.w] S2: dcache_s2_kill=0 prefetchTrain_valid=1 (UNCANCELED DCache M_PFW miss!)
[control prefetch.r] S1: pf_ld=1 pf_st=0 -> dcache_s1_kill=1 (killed properly)

=== CASE B: U-mode prefetch.w to locked PMP (L=1, R=0, W=0, X=0) DDR block ===
[prefetch.w] S2: pmp_st=1 pmp_ld=0 pmp_mmio=0 -> dcache_s2_kill=0 prefetchTrain_valid=1 (BUG: pmp_st IGNORED!)
[control prefetch.r] S2: pmp_ld=1 pmp_st=0 -> dcache_s2_kill=1 prefetchTrain_valid=0 (killed properly)
BUG_REPRODUCED=true
```


### Expected behavior

Per the RISC-V Zicbop Specification v1.0 (§2.2, Cache-Block Prefetch Instructions): while a prefetch may proceed if any of R/W/X is permitted, it **must be suppressed without initiating a memory access and without raising an exception** when no access is permitted by address translation (e.g., `PTE.U = 0` in U-mode or `PTE.V = 0`) or by PMP/PMA (e.g., `R=0, W=0, X=0` PMP region):

```text
Expected for prefetch.w targeting an inaccessible page or R=W=X=0 PMP block:
- Case A (tlb_hit=1, pf_st=1): io_dcache_s1_kill == 1, io_prefetchTrain_valid == 0, line remains cold (71 cycles, matching prefetch.r)
- Case B (tlb_hit=1, pmp_st=1): io_dcache_s2_kill == 1, io_prefetchTrain_valid == 0, line remains cold (71 cycles, matching prefetch.r)
```


### Environment

- **Repository**: `OpenXiangShan/XiangShan`
- **Branch**: `kunminghu-v3`
- **XiangShan HEAD**: `015c647a026c519a437c7c20937458a62647c5a0`
- **Config Reachability**: `DefaultConfig(1)` -> `BaseConfig(1)` -> `XSTile`/`XSCore.memBlock` -> `MemBlockInlinedImp.newLoadUnits[0..2]` -> `LoadUnitS0`/`S1`/`S2` -> `dtlb_ld_tlb_ld` (`TLB_1`) + `pmp_checkers_0` (`PMPChecker_9`) -> `DCacheWrapper.LoadPipe`

### To Reproduce

PoC files under `poc/` [poc.zip](https://github.com/user-attachments/files/36839123/poc.zip):
1. `poc/poc.S` & `poc/link.ld`: Self-contained bare-metal RISC-V assembly program (`_start` at `0x80000000`) warming DTLB in S-mode (`SUM=1`), installing restrictive PMP0..3 (`R=W=X=0` for Case B, locked `L=1, R=1, W=0, X=0` for Case C) + catch-all NAPOT PMP4, evicting all test lines via `cbo.flush`, calibrating cold vs warm latency, and comparing U-mode `prefetch.r` vs `prefetch.w` across Case A (`PTE.U=0`), Case B (`PMP R=W=X=0`), and Case C (`RO PTE + Locked PMP`) via `rdcycle`.
2. `poc/run_poc.sh`: Compiles `poc.S`, executes `emu --no-diff -C 150000 -i build/poc.bin`, and asserts all three cases reproduce (`exit 0` = `BUG_REPRODUCED=true`).
3. `poc/reproduced.log`: Verbatim captured output on real full-core `emu`.
4. `poc/rtl_unit/`: Preserved Verilator 5.054 module-level harness (`NewLoadUnit.sv` + `TLB_1.sv` + `PMPChecker_9.sv`).

Commands:

```bash
./run_poc.sh
```

### Additional context

#### Exact RTL Locations & Verbatim Excerpts

1. **`src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala:413-434` (`LoadUnitS0`)**:

```scala
  val isWritePrefetch = sink.bits.accessType.isWritePrefetch()
  io.tlbReq.bits.cmd := Mux(isWritePrefetch, TlbCmd.write, TlbCmd.read)
  ...
  io.dcacheReq.bits.cmd := Mux(isPrefetch, Mux(isWritePrefetch, MemoryOpConstants.M_PFW, MemoryOpConstants.M_PFR), MemoryOpConstants.M_XRD)
```

2. **`src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala:634-639` (`LoadUnitS1`)** — Only checks `.ld`, ignoring `.st`:

```scala
  val pf = tlbHit && tlbResp.bits.excp.head.pf.ld
  val af = tlbHit && tlbResp.bits.excp.head.af.ld
  val gpf = tlbHit && tlbResp.bits.excp.head.gpf.ld
  val tlbException = pf || af || gpf

  val killDCache = kill || tlbMiss || tlbException || specialModeReplay
```

3. **`src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala:943, 1230, 1242` (`LoadUnitS2`)** — Only checks `pmp.ld`, ignoring `pmp.st`:

```scala
  val pmpUnaccessable = (pmp.ld || pmp.instr && LSUOpType.isHlvx(uop.fuOpType)) && tlbHit
  ...
  io.dcacheKill := kill || exception || isUncache || isUncacheReplay ||
    specialModeReplay
  ...
  io.prefetchTrain.valid := pipeIn.valid && tlbHit && !exception && !isUncache && !isUncacheReplay &&
    in.isFirstIssue() && !isVector
```

4. **Elaborated RTL confirmation (`build/rtl/NewLoadUnit.sv:376-383`)**:
   Only `io_tlb_resp_bits_excp_0_{gpf,pf,af}_ld` and `io_pmp_{ld,instr,mmio}` exist as ports; all `.st` fault and `pmp.st` signals are pruned.

#### Recommended RTL Fix

In `src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala`:
1. In `LoadUnitS1` (`:634-639`): compute `val stTlbDenied = accessType.isWritePrefetch() && tlbHit && (tlbResp.bits.excp.head.pf.st || tlbResp.bits.excp.head.af.st || tlbResp.bits.excp.head.gpf.st)` and include `stTlbDenied` in `killDCache` (without setting architectural `exceptionVec`).
2. In `LoadUnitS2` (`:943, 1230, 1242`): compute `val stPmpDenied = accessType.isWritePrefetch() && tlbHit && pmp.st` and include `stPmpDenied` in `io.dcacheKill` and `!stPmpDenied` in `io.prefetchTrain.valid` (keeping prefetch suppression separate from architectural `exceptionVec` so denied prefetches drop silently without trapping).
