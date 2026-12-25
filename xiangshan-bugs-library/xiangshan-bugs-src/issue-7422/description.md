### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [ ] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v2

### Describe the bug

When a scalar cross-page misaligned store (`sd` at `0x80200ffc`, spanning Page 0 `[0x80200000, 0x80201000)` with `PBMT = PMA` and Page 1 `[0x80201000, 0x80202000)` with `PBMT = NC`) encounters a higher-priority exception on Split 1 (`0x80201000`), `StoreMisalignBuffer` discards the exception and overwrites the trap with `mcause = 6` (`storeAddrMisaligned`) while reporting the 8-byte aligned split address `mtval = 0x80201000` instead of the original effective address `0x80200ffc`:

1. **Data address breakpoint (`mcontrol6`, `action = 0`) erased (`mcause = 3 -> 6`)**: With `mcontrol6` armed for stores at `0x80201000` (a byte within `[0x80200ffc, 0x80201003]`), the RISC-V Privileged Specification synchronous exception priority table mandates that `Load/store/AMO address breakpoint` (`mcause = 3`) strictly outranks `Load/store/AMO address misaligned` (`mcause = 6`) under all implementations. On `kunminghu-v2`, flipping only Page 1 from `PBMT = PMA` to `PBMT = NC` erases `mcause = 3` into `mcause = 6` with `mtval = 0x80201000`.
2. **Illegal `(mcause = 6, mtval = 0x80201000)` on Store Page Fault (`PTE.W = 0`) and PMP Store Access Fault (`PMP0 W = 0`)**: While the RISC-V Privileged Specification allows `storeAddrMisaligned` (`6`) to have either higher or lower priority than `storePageFault` (`15`) and `storeAccessFault` (`7`), a portion virtual address (`0x80201000`) is only permitted for access-fault, page-fault, or hardware-error exceptions—once `mcause = 6` is raised, a nonzero `mtval` must contain the original misaligned effective address (`0x80200ffc`), never the aligned split address `0x80201000`. Furthermore, `StoreUnit` stage 2 itself gives `15` and `7` priority over `6` (confirmed by same-page misaligned `sd @ 0x8020100c` on the same `PBMT = NC` faulting page, which traps with `mcause = 15` / `7` and `mtval = 0x8020100c`), whereas `StoreMisalignBuffer` overrides it into `(mcause = 6, mtval = 0x80201000)` (also aborting NEMU difftest on the page-fault case with `mcause: right = 0x0f, wrong = 0x06`).

First, `StoreUnit` stage 1 sets `s1_out.nc` directly from the leaf PTE's `pbmt` field alongside `breakPoint`, `storePageFault`, `storeAccessFault`, and `storeGuestPageFault`:

```scala
// src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:382-407
  s1_out           := s1_in
...
  s1_out.nc        := Pbmt.isNC(s1_pbmt)
  s1_out.mmio      := Pbmt.isIO(s1_pbmt)
...
  s1_out.uop.exceptionVec(storePageFault)      := (io.tlb.resp.bits.excp(0).pf.st  || io.tlb.resp.bits.excp(0).pf.ld ) && s1_vecActive
  s1_out.uop.exceptionVec(storeAccessFault)    := (io.tlb.resp.bits.excp(0).af.st  || io.tlb.resp.bits.excp(0).af.ld ) && s1_vecActive
  s1_out.uop.exceptionVec(storeGuestPageFault) := (io.tlb.resp.bits.excp(0).gpf.st || io.tlb.resp.bits.excp(0).gpf.ld) && s1_vecActive

  s1_out.uop.flushPipe                := false.B
  s1_out.uop.trigger                  := s1_trigger_action
  s1_out.uop.exceptionVec(breakPoint) := s1_trigger_breakpoint
```

Second, in `StoreUnit` stage 2, `s2_out.mmio` is explicitly cleared on `s2_exception`, and `s2_out.uop.exceptionVec(storeAddrMisaligned)` is gated by `!s2_un_misalign_exception` (which covers `breakPoint`, `storePageFault`, `storeAccessFault`, and `storeGuestPageFault`). However, `s2_out.nc` is copied from `s2_in` (`s2_out := s2_in`) and is never cleared when `s2_exception` is asserted:

```scala
// src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:493-504
  s2_out        := s2_in
  s2_out.af     := s2_out.uop.exceptionVec(storeAccessFault)
  s2_out.mmio   := s2_mmio && !s2_exception
  s2_out.memBackTypeMM := s2_memBackTypeMM
  s2_out.uop.exceptionVec(storeAccessFault) := (s2_in.uop.exceptionVec(storeAccessFault) ||
                                                s2_pmp.st ||
                                                s2_pmp.ld && s2_isCbo_noZero || // cmo need read permission but produce store exception
                                                (s2_in.isvec && s2_actually_uncache) ||
                                                s2_actually_all_mmio && (s2_in.isMisalign || s2_in.isFrmMisAlignBuf) ||
                                                s2_actually_mmio && s2_isCbo
                                                ) && s2_vecActive
  s2_out.uop.exceptionVec(storeAddrMisaligned) := s2_actually_pbmt_nc && !s2_in.isvec && (s2_in.isMisalign || s2_in.isFrmMisAlignBuf) && !s2_un_misalign_exception
```

`StoreUnit` then forwards `s2_out`—carrying `nc = true`, `fullva = 0x80201000`, `exceptionVec(storeAddrMisaligned) = false`, and `exceptionVec(breakPoint/storePageFault/storeAccessFault) = true`—to `StoreMisalignBuffer.io.splitStoreResp` (`MemBlock.scala:1303`):

```scala
// src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:530-534
  val s2_misalign_stout = WireInit(0.U.asTypeOf(io.misalign_stout))
  s2_misalign_stout.valid := s2_valid && s2_can_go && s2_frm_mabuf
  connectSamePort(s2_misalign_stout.bits, s2_out)
  s2_misalign_stout.bits.need_rep := RegEnable(s1_tlb_miss, s1_fire)
  io.misalign_stout := s2_misalign_stout
```

Third, `StoreMisalignBuffer` sets both `hasException` and `isUncache` from `io.splitStoreResp.bits`:

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:219-221
  val hasException = io.splitStoreResp.bits.vecActive && !io.splitStoreResp.bits.need_rep &&
    ExceptionNO.selectByFu(io.splitStoreResp.bits.uop.exceptionVec, StaCfg).asUInt.orR || TriggerAction.isDmode(io.splitStoreResp.bits.uop.trigger)
  val isUncache = (io.splitStoreResp.bits.mmio || io.splitStoreResp.bits.nc) && !io.splitStoreResp.bits.need_rep
```

In `s_resp`, `StoreMisalignBuffer` checks `when (isUncache)` before `.elsewhen (hasException)`. When both are true, the `isUncache` branch clears all exception bits (including `breakPoint`, `storePageFault`, and `storeAccessFault`), forces `exceptionVec(storeAddrMisaligned) := true.B`, overwrites `req.vaddr` / `req.fullva` with Split 1's `0x80201000`, and skips `.elsewhen (hasException)`:

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:542-574
  when (io.splitStoreResp.valid && bufferState === s_resp && req.uop.robIdx === io.splitStoreResp.bits.uop.robIdx) {
    val resp = io.splitStoreResp.bits
    splitStoreResp(curPtr) := io.splitStoreResp.bits
    when (isUncache) {
      unWriteStores := 0.U
      unSentStores := 0.U
      exceptionVec := ExceptionNO.selectByFu(0.U.asTypeOf(exceptionVec.cloneType), StaCfg)
      // delegate to software
      exceptionVec(storeAddrMisaligned) := true.B
      req.vaddr := resp.vaddr
      req.fullva := resp.fullva
...
    } .elsewhen (hasException) {
      unWriteStores := 0.U
      unSentStores := 0.U
      StaCfg.exceptionOut.map(no => exceptionVec(no) := exceptionVec(no) || resp.uop.exceptionVec(no))
      req.vaddr := resp.vaddr
...
    } .elsewhen (!io.splitStoreResp.bits.need_rep) {
...
    }
  }
```

In `s_wb`, `StoreMisalignBuffer` writes back the overwritten `exceptionVec` (`storeAddrMisaligned` only) to ROB (`StoreMisalignBuffer.scala:598-601`), retiring the store with `mcause = 6` and `mtval = 0x80201000`.

Observed `StoreMisalignBuffer` cycle sequence on `KunminghuV2Config` (1 core):

- **`crosspage-nc-store-breakpoint.bin`** (`mcontrol6` `tdata2 = 0x80201000`, Page 1 `RWAD, PBMT = NC`):
  - Cycle `6376` / `6377`: Split 0 (`curPtr = 0`, Page 0 `PMA`) completes cleanly (`nc = 0, exceptionVec(3) = 0`) and advances to Split 1 (`curPtr = 1`); `req.fullva = 0x80200ffc`.
  - Cycle `6388`: Split 1 response arrives in `s_resp` with `resp.nc = 1, resp.mmio = 0`, `resp.uop.exceptionVec(3) = 1`, `resp.uop.exceptionVec(6) = 0`, `resp.fullva = 0x80201000`.
  - Cycle `6389`: `StoreMisalignBuffer` enters `s_wb` and drives `io.writeBack.valid = 1` with `exceptionVec(3) = 0`, `exceptionVec(6) = 1`, and `req.fullva = 0x80201000`, retiring the store as `(mcause = 6, mtval = 0x80201000)`.
- **`crosspage-nc-store-pf.bin`** (Page 1 `W = 0, PBMT = NC`): Split 1 arrives in `s_resp` with `resp.nc = 1, resp.uop.exceptionVec(15) = 1, resp.uop.exceptionVec(6) = 0`, and `s_wb` on the next cycle writes back `exceptionVec(15) = 0, exceptionVec(6) = 1` with `mtval = 0x80201000`.
- **`crosspage-nc-store-pmp-af.bin`** (Page 1 `RWAD, PBMT = NC`, `PMP0 W = 0`): Split 1 arrives in `s_resp` with `resp.nc = 1, resp.uop.exceptionVec(7) = 1, resp.uop.exceptionVec(6) = 0`, and `s_wb` on the next cycle writes back `exceptionVec(7) = 0, exceptionVec(6) = 1` with `mtval = 0x80201000`.


### Expected behavior

A cross-page misaligned scalar store whose split triggers `breakPoint` (`3`) preserves `mcause = 3` over `storeAddrMisaligned` (`6`), and when Split 1 hits `storePageFault` (`15`) or PMP `storeAccessFault` (`7`) on a `PBMT = NC` page, it either preserves `(mcause = 15 / 7, mtval = 0x80201000)`—matching `StoreUnit.scala:504`, same-page `PBMT = NC` behavior, Spike, and Sail 0.16—or if raising `mcause = 6`, reports the original effective address `mtval = 0x80200ffc` (or `0`), never the illegal hybrid `(mcause = 6, mtval = 0x80201000)`. All positive and control images exit at `pass` with `HIT GOOD TRAP`.

### Environment

- XiangShan: `kunminghu-v2` `f2145ad6dd`, `KunminghuV2Config`, 1 core, Verilator emu (default and `STOP_COND=0`), with and without NEMU difftest.
- Build commands:
  ```bash
  # 1-core default (assertions enabled)
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst

  # 1-core STOP_COND=0
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst STOP_COND=0
  ```

### To Reproduce

[smb-pbmt-nc-erases-page-access-fault.zip](https://github.com/user-attachments/files/36828239/smb-pbmt-nc-erases-page-access-fault.zip)

Attachment: `smb-pbmt-nc-erases-page-access-fault.zip`. It contains three self-contained RV64GC Sv39 + Svpbmt reproducer sources (`crosspage-nc-store-breakpoint.S`, `crosspage-nc-store-pf.S`, `crosspage-nc-store-pmp-af.S`), `link.ld`, eight compiled `.bin` images (positive cases plus 1-bit `PBMT = PMA` controls and same-page `PBMT = NC` controls), `build.sh` (rebuilds all eight images with LLVM and checks `SHA256SUMS`), `SHA256SUMS`, and a short README. Both the PF and PMP-AF self-checks explicitly accept any spec-legal `(mcause, mtval)` (`(15/7, 0x80201000|0)` or `(6, 0x80200ffc|0)`) as `pass` and fail only on the illegal hybrid `(mcause = 6, mtval = 0x80201000)`.

```bash
unzip smb-pbmt-nc-erases-page-access-fault.zip -d repro && cd repro
sh build.sh

./build/emu -i crosspage-nc-store-breakpoint.bin    --no-diff        -C 20000
./build/emu -i control-crosspage-pma-breakpoint.bin --no-diff        -C 20000

./build/emu -i crosspage-nc-store-pf.bin            --diff <nemu-so> -C 20000
./build/emu -i crosspage-nc-store-pf.bin            --no-diff        -C 20000
./build/emu -i control-crosspage-pma-pf.bin         --diff <nemu-so> -C 20000
./build/emu -i control-samepage-nc-pf.bin           --diff <nemu-so> -C 20000

./build/emu -i crosspage-nc-store-pmp-af.bin        --no-diff        -C 20000
./build/emu -i control-crosspage-pma-pmp-af.bin     --no-diff        -C 20000
./build/emu -i control-samepage-nc-pmp-af.bin       --no-diff        -C 20000
```

| Image | Spike / Sail 0.16 | 1-core default & `STOP_COND=0` (`--no-diff`) | 1-core default & `STOP_COND=0` (`--diff`) |
|---|---|---|---|
| `crosspage-nc-store-breakpoint.bin` | Spike: `pass` (`mcause = 3, mtval = 0x80201000`, `4,723` insns); Sail 0.16: `pass` (`4,718` insns) | `rc=1`, `Core 0: HIT BAD TRAP at pc = 0x80000248` (`fail_illegal_c6_t1000`: `mcause = 6, mtval = 0x80201000`), `instrCnt = 4,724`, `cycleCnt = 6,477`, `0` assertions | `rc=1`, `Core 0: HIT BAD TRAP at pc = 0x80000248`, `instrCnt = 4,724`, `cycleCnt = 6,477`, `0` assertions\* |
| `control-crosspage-pma-breakpoint.bin` | Spike: `pass` (`mcause = 3`, `4,720` insns); Sail 0.16: `pass` (`4,715` insns) | `rc=0`, `Core 0: HIT GOOD TRAP at pc = 0x8000026c` (`pass`: `mcause = 3, mtval = 0x80201000`), `instrCnt = 4,720`, `cycleCnt = 6,478`, `0` assertions | NEMU does not raise the trigger breakpoint on Split 1 (`--no-diff` + Spike/Sail verify)\* |
| `crosspage-nc-store-pf.bin` | Spike: `pass` (`mcause = 15, mtval = 0x80201000`, `4,696` insns); Sail 0.16: `pass` (`4,691` insns) | `rc=1`, `Core 0: HIT BAD TRAP at pc = 0x800001b8` (`fail_illegal_c6_t1000`: `mcause = 6, mtval = 0x80201000`), `instrCnt = 4,702`, `cycleCnt = 6,323`, `0` assertions | `rc=1`, `mcause different at pc = 0x008000004c, right = 0x0f, wrong = 0x06`, `Core 0: ABORT`, `instrCnt = 4,684`, `cycleCnt = 6,234`, `0` assertions |
| `control-crosspage-pma-pf.bin` | Spike: `pass` (`4,693` insns); Sail 0.16: `pass` (`4,688` insns) | `rc=0`, `Core 0: HIT GOOD TRAP at pc = 0x800001d0` (`pass`: `mcause = 15, mtval = 0x80201000`), `instrCnt = 4,693`, `cycleCnt = 6,301`, `0` assertions | `rc=0`, `Core 0: HIT GOOD TRAP at pc = 0x800001d0`, `instrCnt = 4,693`, `cycleCnt = 6,301`, `0` assertions |
| `control-samepage-nc-pf.bin` | Spike: `pass` (`4,696` insns); Sail 0.16: `pass` (`4,691` insns) | `rc=0`, `Core 0: HIT GOOD TRAP at pc = 0x800001bc` (`pass`: `mcause = 15, mtval = 0x8020100c`), `instrCnt = 4,696`, `cycleCnt = 6,286`, `0` assertions | `rc=0`, `Core 0: HIT GOOD TRAP at pc = 0x800001bc`, `instrCnt = 4,696`, `cycleCnt = 6,286`, `0` assertions |
| `crosspage-nc-store-pmp-af.bin` | Spike: `pass` (`mcause = 7, mtval = 0x80201000`, `4,700` insns); Sail 0.16: `pass` (`4,695` insns) | `rc=1`, `Core 0: HIT BAD TRAP at pc = 0x800001f8` (`fail_illegal_c6_t1000`: `mcause = 6, mtval = 0x80201000`), `instrCnt = 4,706`, `cycleCnt = 6,343`, `0` assertions | `rc=1`, `Core 0: HIT BAD TRAP at pc = 0x800001f8`, `instrCnt = 4,706`, `cycleCnt = 6,343`, `0` assertions\* |
| `control-crosspage-pma-pmp-af.bin` | Spike: `pass` (`4,697` insns); Sail 0.16: `pass` (`4,692` insns) | `rc=0`, `Core 0: HIT GOOD TRAP at pc = 0x800001d0` (`pass`: `mcause = 7, mtval = 0x80201000`), `instrCnt = 4,697`, `cycleCnt = 6,312`, `0` assertions | `rc=0`, `Core 0: HIT GOOD TRAP at pc = 0x800001d0`, `instrCnt = 4,697`, `cycleCnt = 6,312`, `0` assertions |
| `control-samepage-nc-pmp-af.bin` | Spike: `pass` (`4,700` insns); Sail 0.16: `pass` (`4,695` insns) | `rc=0`, `Core 0: HIT GOOD TRAP at pc = 0x800001fc` (`pass`: `mcause = 7, mtval = 0x8020100c`), `instrCnt = 4,700`, `cycleCnt = 6,306`, `0` assertions | NEMU reports `mcause = 6` vs XiangShan's `mcause = 7` on same-page `PBMT = NC` PMP (`--no-diff` + Spike/Sail verify)\* |

\*NEMU differs from Spike and Sail 0.16 on the `mcontrol6` split-byte match and on `PBMT = NC` vs PMP priority; use `--no-diff` together with Spike and Sail 0.16 for those cases, and `--diff` / `--no-diff` on the Store Page Fault cases.

### Additional context

_No response_
