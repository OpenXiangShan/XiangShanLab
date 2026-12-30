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

In `kunminghu-v3`'s `DefaultConfig(1)`, continuous vector memory operations (`vle*`, `vse*`, `vlnre*`, `vsnre*`, `vlm`, `vsm`) routed through the integer issue queues into `NewLoadUnit` and `NewStoreUnit` are misclassified as `InstrType.scalar`, while still carrying a 16-byte vector mask (`genVWmask128`). This causes five coupled RTL correctness and safety defects:

1. **First-Issue Misclassification as `InstrType.scalar` (`NewLoadUnit.scala:193-197`, `NewStoreUnit.scala:93`)**:
   - `NewLoadUnit` sets `scalarIssue.bits.accessType.instrType := Mux(isPrefetch, prefetch, scalar)` on first issue; `NewStoreUnit` unconditionally hardwires `scalarIssue.bits.accessType.instrType := InstrType.scalar.U`.
2. **Bypass of `afVectorUncache` & Silent Half-Transfer Corruption of 16-Byte Uncached Accesses (`NewLoadUnit.scala:949`, `NewStoreUnit.scala:632`, `LoadQueueUncache.scala:541`, `NewStoreQueue.scala:1092-1093`)**:
   - Both `afVectorUncache` checks depend on `accessType.isVector()` and are therefore bypassed for aligned 16-byte continuous vector accesses targeting `PBMT = NC` (`menvcfg.PBMTE = 1`) or MMIO regions.
   - Because the uncache bus interface (`DCacheWrapper.scala:590`) carries only a single 64-bit word and 8-bit byte mask:
     - **Load (`vle8.v` on `PBMT=NC`)**: Completes with **zero traps** (no Load Access Fault `mcause=5`), issues a single 8-byte uncache read (`mask=0xFF`), and `LoadQueueUncache.scala:541` duplicates the returned low 64-bit word into both halves (`Fill(VLEN / XLEN, s1RespData)`), silently corrupting bytes `8..15` (`0x1122334455667788` duplicated instead of `0x99aabbccddeeff00`)!
     - **Store (`vse8.v` on `PBMT=NC`)**: Completes with **zero traps** (no Store Access Fault `mcause=7`), and `NewStoreQueue.scala:1092-1093` transmits only the low 8 bytes, **silently dropping bytes `8..15`** (leaving the prior memory sentinel `0xdeadbeefdeadbeef` untouched)!
3. **Replay Mask Loss (`NewLoadUnit.scala:1625`, `LoadQueueReplay.scala:845`)**:
   - `NewLoadUnit` writes `lqWrite.isvec := isVector` (`false.B`) into `LoadQueueReplay`. On replay, `LoadQueueReplay.scala:845` discards the saved 16-bit mask (`0xFFFF`) and selects scalar `genVWmask(vaddr, size)` (e.g., 1 byte for `vle8`).
4. **Missing `ExceptionInfo` Valid for Faulting Vector Loads (`NewLoadUnit.scala:1556, 1581, 1721`, `MemBlock.scala:1273`)**:
   - `NewLoadUnit` excludes `uop.vecWen` from `ldoutValid` (routing vector load completions to `vldoutValid`), yet gates `exceptionInfoValid` strictly on `ldoutValid && !in.isMMIOReplay()`.
   - When a continuous `vle8.v` takes a Load Page Fault at unmapped `VA = 0xC0003670`, it traps to M-mode with `mcause = 13` while emitting `io_exceptionInfo_valid = 0`, so `ExceptionInfoGen` never receives the faulting VA and **`mtval` reads `0x0000000000000000`** (whereas a faulting scalar `ld` at `0xC0002230` accurately reports `mcause = 13, mtval = 0x00000000c0002230`)!
5. **Zero Crossing-Store Tail Mask (`NewStoreUnit.scala:382`)**:
   - `NewStoreUnit` generates the crossing-store tail mask via `genVWmask(vaddr, LSUOpType.size(fuOpType)) >> DCacheVWordBytes` (`>> 16`). For a 16-byte continuous vector store (`vse64`) starting at byte offset 8, the injected tail carries `mask = 0x0000` (instead of `0x00FF`), blinding `NewStoreUnit`'s local `staNukeQueryReq` store/load overlap check (`poc/rtl_unit/`).

#### Observed Full-Core `./build/emu` Bare-Metal `.S` Output (Verbatim from `poc/reproduced.log`)

```text
emu compiled at Dec 25 2026, 00:51:29
[INFO] init for constantin: loaded from init.
=== BUG-28 E2E ===
[T1 vle8.v PBMT=NC]
  scalar lo=0x1122334455667788 hi=0x99aabbccddeeff00
  vle8   traps=0 lo=0x1122334455667788 hi=0x1122334455667788
[T2 vse8.v PBMT=NC]
  vse8   traps=0 lo=0x0123456789abcdef hi=0xdeadbeefdeadbeef
[T3 Fault vle8.v mtval]
  scalar@0xC0002230 cause=13 mtval=0x00000000c0002230
  vle8@0xC0003670   cause=13 mtval=0x0000000000000000
[Summary]
test1_vle8_nc_bypasses_af_and_duplicates_lo64 = true
test2_vse8_nc_bypasses_af_and_drops_hi64      = true
test3_faulting_vle8_omits_exceptionInfo_mtval = true
BUG_REPRODUCED=true
Core  0's Commit SHA is: 015c647a02, dirty: 0
Using simulated 8386560MB RAM
The image is ./poc/build/poc.bin
Core 0: HIT GOOD TRAP at pc = 0x8000067a
Core-0 instrCnt = 6,955, cycleCnt = 49,000, IPC = 0.141939
[run_poc.sh] PASS: BUG-28 reproduced end-to-end on full-core XiangShan emu.
```

#### Supporting Module-Level RTL Output (All 5 Defects Including Replay `isvec=0` & Crossing Tail `mask=0x0000`, `poc/rtl_unit/reproduced.log`)

```text
  [Test1 cyc=11] LoadQueueUncache 128b bypass data: lo=0x1122334455667788 hi=0x1122334455667788 (UPPER 64b DUPLICATED!)
  [Test2 cyc=03] NewLoadUnit lqWrite(vle8 miss): need_rep=1 mask=0xffff isvec=0 (LoadQueueReplay falls back to 1B genVWmask!)
  [Test3a vecWen=1 cyc=03] vldout_toRob_valid=1 PF=1 ldout_toRob_valid=0 io_exceptionInfo_valid=0 (OMITTED!)
  [Test4a cyc=04] NewStoreUnit S4 stout_toRob: valid=1 exceptionVec[AF=7]=0 (NewStoreQueue drops upper 8B!)
  [Test4b cyc=02] NewStoreUnit staNukeQueryReq[1] (TAIL): paddr=0x80000010 mask=0x0000  <-- ZERO TAIL MASK BUG (expected 0x00ff)!
BUG_REPRODUCED=true
```

### Expected behavior

Per the RISC-V Vector Extension Specification and RISC-V Privileged/Hypervisor Specifications:
- A 16-byte continuous vector memory instruction on `PBMT=NC` must either transfer all 16 active bytes accurately (`vle8.v` returning `hi=0x99aabbccddeeff00`, `vse8.v` writing `hi=0xfedcba9876543210`) or raise Load/Store Access Fault (`mcause=5`/`mcause=7` via `afVectorUncache`); it must never silently corrupt or drop bytes `8..15`.
- A faulting vector load (`mcause=13`) must populate `mtval` with the faulting virtual address (`0x00000000c0003670`, matching scalar control behavior), not `0x0`.
- Replay metadata must preserve `isvec=1` and the full 16-bit mask, and crossing 16B vector stores at offset 8 must emit tail mask `0x00FF`.

### Environment

- Repository: `OpenXiangShan/XiangShan`
- Branch: `kunminghu-v3`
- Commit: `015c647a026c519a437c7c20937458a62647c5a0`
- Reachable Configuration: `DefaultConfig(1)` -> `BaseConfig(1)` -> `XSCoreParameters(HartId=0, XLEN=64, VLEN=128, HasVPU=true, EnableBackendV2Config=false)` -> `MemBlock.issueLda`/`issueSta` -> `NewLoadUnit`/`NewStoreUnit`

### To Reproduce

All PoC files are self-contained under `poc/` [poc.zip](https://github.com/user-attachments/files/36972738/poc.zip):

1. `poc/poc.S` & `poc/link.ld` — Bare-metal RISC-V assembly program (`_start` at `0x80000000`) enabling `mstatus.VS=Dirty`, `menvcfg.PBMTE=1`, and Sv39 paging with two `PBMT=NC` pages (`VA 0xC0000000`, `VA 0xC0001000`) and two unmapped pages (`0xC0002230`, `0xC0003670`), then executing Tests 1–3 in S-mode with M-mode trap capture.
2. `poc/run_poc.sh` — Compiles `poc.S`, runs `./build/emu --no-diff -C 150000 -i build/poc.bin`, and verifies all 3 architectural bug predicates (`exit 0` = `BUG_REPRODUCED=true`).
3. `poc/reproduced.log` — Captured real full-core `./build/emu` output from this machine.
4. `poc/rtl_unit/` — Preserved Verilator 5.054 module-level harness covering all 5 defects (including replay `isvec=0` and crossing tail `mask=0x0000`).

Run:

```bash
./run_poc.sh
```

### Additional context

#### Exact RTL Locations & Verbatim Excerpts

1. `src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala:193-197, 949, 1556, 1581, 1625, 1721`:

```scala
  scalarIssue.bits.accessType.instrType := Mux(
    LSUOpType.isPrefetch(ldin.fuOpType),
    InstrType.prefetch.U, // software prefetch
    InstrType.scalar.U
  )
...
  val afVectorUncache = accessType.isVector() && isUncache
...
  val ldoutValid = pipeIn.valid && shouldWriteback && !uop.vecWen && endPipe
...
  val vldoutValid = pipeIn.valid && shouldWriteback && uop.vecWen && endPipe
...
  lqWrite.isvec := isVector
...
  val exceptionInfoValid = ldoutValid && !in.isMMIOReplay() // MMIO replay sends exceptionInfo independently
```

2. `src/main/scala/xiangshan/mem/lsqueue/LoadQueueUncache.scala:541` & `LoadQueueReplay.scala:845-849`:

```scala
    io.bypass(w).s2Resp.bits.data := RegEnable(Fill(VLEN / XLEN, s1RespData), s1RespValid)
```

```scala
    replay_req(i).bits.mask := Mux(
      s1_vecReplay.isvec,
      s1_vecReplay.mask,
      genVWmask(replay_req_vaddr, replay_req_size)
    )
```

3. `src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala:93, 382, 632` & `NewStoreQueue.scala:1092-1093`:

```scala
  scalarIssue.bits.accessType.instrType := InstrType.scalar.U
...
  unalignTail.mask := genVWmask(vaddr, LSUOpType.size(fuOpType)) >> DCacheVWordBytes
...
  val afVectorUncache = isVector && isUncache
```

```scala
    io.toUncacheBuffer.req.bits.data := Mux(headDataEntry.vaddr(3), outData.head(VLEN - 1, 64), outData.head(63,0))
    io.toUncacheBuffer.req.bits.mask := Mux(headDataEntry.vaddr(3), outMask.head(VLENB - 1 , 8), outMask.head(7,0))
```

#### Recommended RTL Fix

1. Derive vector identity from `LSUOpType.isVecMemOp(fuOpType)` (or an explicit retained vector bit) so `afVectorUncache` faults before entering `LoadQueueUncache`/`NewStoreQueue` (auditing downstream uses of `isVector` such as `NewStoreUnit.scala:823` before changing `InstrType` directly).
2. Preserve `isvec` and the full 16-bit active-byte mask through `LoadQueueReplay`, and compute `NewStoreUnit`'s crossing tail mask from the full-width 16-byte mask (`genVWmask128` / shifted 32-bit mask) rather than 16-bit `genVWmask`.
3. Gate `NewLoadUnit`'s `exceptionInfoValid` on `(ldoutValid || vldoutValid) && !in.isMMIOReplay()` so faulting continuous vector loads consistently deliver VA/GPA metadata (`mtval`) to `ExceptionInfoGen`.
