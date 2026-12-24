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

In a single-core `KunminghuV2Config` Sv39 + Svpbmt program whose architectural path never crosses a page boundary or executes past `0x80000fe0` (`bne t0, zero, right_exit` is always taken), wrong-path speculation across a 4-byte instruction straddling a `PBMT=PMA` (`0x80000000`) to `PBMT=NC` (`0x80001000`) boundary injects a stale unwritten `IBuffer` entry into the pipeline:

- With default assertions enabled, simulation aborts at `Frontend.sv:2329`, `Frontend.sv:2365`, and `Frontend.sv:2395` (`taken instr should follow target pc`, `taken br should have consecutive ftqPtr`, `not-taken br should have consecutive pc`).
- With `STOP_COND=0`, the stale wrong-path branch redirects FTQ using a committed `ftqIdx`, rewinding `bpuPtr`/`ifuPtr`/`ifuWbPtr` behind `commPtr` and overwriting live uncommitted `ftq_pc_mem` entries. When the right-path `bne` resolves, it computes a corrupted PC and target (`0x800008f2` instead of `0x80000200`), taking a spurious M-mode illegal-instruction trap (`mcause = 2`, `mepc = 0x800016b2`): NEMU difftest aborts with a privilege/CSR mismatch (`mode different at pc = 0x00800016a4, right = 1, wrong = 3`), and `--no-diff` reaches `HIT BAD TRAP` inside the M-mode trap handler.

Changing only the four unexecuted bytes at `0x80000ffe..0x80001001` to two `c.nop` instructions eliminates the issue across all configurations (`HIT GOOD TRAP`, `0` assertions).

In `NewIFU`, when `f3_lastHalf.valid` is set (because the previous fetch block ended with the low halfword of a 32-bit instruction at `0x80000ffe`), `io.toIbuffer.bits.valid` is masked by `f3_lastHalf_mask` (which clears bit 0). If the current block is an uncacheable fetch (`f3_req_is_mmio`, e.g., `PBMT=NC` at `0x80001000`), the subsequent `when(f3_req_is_mmio)` block overrides `io.toIbuffer.bits.enqEnable` to `f3_mmio_range.asUInt` (`16'h0001`) without overriding `io.toIbuffer.bits.valid`, leaving `enqEnable(0) === 1` while `valid(0) === 0`:

```scala
// src/main/scala/xiangshan/frontend/IFU.scala:986-989
  when(f3_lastHalf.valid) {
    io.toIbuffer.bits.enqEnable := checkerOutStage1.fixedRange.asUInt & f3_instr_valid.asUInt & f3_lastHalf_mask
    io.toIbuffer.bits.valid     := f3_lastHalf_mask & f3_instr_valid.asUInt
  }
```

```scala
// src/main/scala/xiangshan/frontend/IFU.scala:1057-1084
  when(f3_req_is_mmio) {
...
    io.toIbuffer.bits.exceptionType(0) := mmio_exception
    // exception can happens in next page only when resend
    io.toIbuffer.bits.crossPageIPFFix(0) := mmio_has_resend && ExceptionType.hasException(mmio_exception)
    io.toIbuffer.bits.illegalInstr(0)    := mmioRVCExpander.io.ill

    io.toIbuffer.bits.enqEnable := f3_mmio_range.asUInt
...
  }
```

In `IBuffer`, `numFromFetch` (and thus `numTryEnq` and `enqPtrVec`) advances by `PopCount(io.in.bits.enqEnable)` (`1`), whereas each entry's write-enable `validOH` requires `io.in.bits.valid(i) && io.in.bits.enqEnable(i)` (`0`). When `useBypass` is false (decode/issue backpressure from preceding instructions), `enqPtrVec` advances across an unwritten slot, exposing whatever stale instruction and committed `ftqPtr` remained in that `IBuffer` entry:

```scala
// src/main/scala/xiangshan/frontend/IBuffer.scala:228-233
  val numFromFetch = Mux(io.in.valid, PopCount(io.in.bits.enqEnable), 0.U)
...
  val enqOffset = VecInit.tabulate(PredictWidth)(i => PopCount(io.in.bits.valid.asBools.take(i)))
```

```scala
// src/main/scala/xiangshan/frontend/IBuffer.scala:310-333
      val validOH = Range(0, PredictWidth).map {
        i =>
          val useBypassMatch = enqOffset(i) >= DecodeWidth.U &&
            enqPtrVec(enqOffset(i) - DecodeWidth.U).value === idx.asUInt
          val normalMatch = enqPtrVec(enqOffset(i)).value === idx.asUInt
          val m = Mux(useBypass, useBypassMatch, normalMatch) // when using bypass, bypassed entries do not enqueue

          io.in.bits.valid(i) && io.in.bits.enqEnable(i) && m
      } // Should be OneHot
      val wen = validOH.reduce(_ || _) && io.in.fire && !io.flush

      // Write port
      // Each IBuffer entry has a PredictWidth -> 1 Mux
      val writeEntry = Mux1H(validOH, enqData)
      entry := Mux(wen, writeEntry, entry)
...
  // Pointer maintenance
  when(io.in.fire && !io.flush) {
    enqPtrVec := VecInit(enqPtrVec.map(_ + numTryEnq))
  }
```

When that stale entry is a branch from an earlier committed FTQ slot (`ftqIdx < commPtr`) and executes on the wrong path before the older branch resolves, `NewFtq` unconditionally rewinds `bpuPtr`, `ifuPtr`, and `ifuWbPtr` to `idx + 1.U` (behind `commPtr`):

```scala
// src/main/scala/xiangshan/frontend/NewFtq.scala:1282-1295
  when(redirectVec.map(r => r.valid).reduce(_ || _)) {
    val r                          = PriorityMux(redirectVec.map(r => r.valid -> r.bits))
    val notIfu                     = redirectVec.dropRight(1).map(r => r.valid).reduce(_ || _)
    val (idx, offset, flushItSelf) = (r.ftqIdx, r.ftqOffset, RedirectLevel.flushItself(r.level))
    val next                       = idx + 1.U
    bpuPtr := next
    copied_bpu_ptr.map(_ := next)
    ifuPtr_write      := next
    ifuWbPtr_write    := next
    ifuPtrPlus1_write := idx + 2.U
    ifuPtrPlus2_write := idx + 3.U
    pfPtr_write       := next
    pfPtrPlus1_write  := idx + 2.U
  }
```

```scala
// src/main/scala/xiangshan/frontend/NewFtq.scala:1360-1363
  XSError(
    io.toBpu.redirect.valid && isBefore(io.toBpu.redirect.bits.ftqIdx, commPtr),
    "Ftq received a redirect after its commit, check backend or replay"
  )
```

With `bpuPtr` rewound behind `commPtr`, BPU streams wrong-path allocations forward and overwrites `ftq_pc_mem` entries belonging to live uncommitted right-path instructions, corrupting the right-path branch target and triggering a spurious architectural trap.

Observed cycle sequence in the `STOP_COND=0` run of `ifu-lasthalf-mmio-ftq.bin`:

| Cycle (`time`) | Observed event |
|---:|---|
| `6803` | `ifu.io.toIbuffer.valid = 1` with `f3_lastHalf_valid = 1`, `f3_req_is_mmio = 1`, `valid = 0xfffe`, `enqEnable = 0x0001`, `ftqPtr = 0x1b`, while `ibuffer.useBypass = 0` (`decodeCanAccept = 0`); `enqPtr` advances without writing the slot. |
| `6998` | `ibuffer.io.out(1)` dequeues the stale unwritten branch (`0xfe0492e3`) carrying committed `ftqPtr = (1, 0x0f)` alongside `io.out(0)` (`ftqPtr = (1, 0x1a)`), triggering `Frontend.sv:2329/2365/2395`. |
| `7012` | Stale wrong-path branch fires `ftq.io.fromBackend.redirect` with `ftqIdx = (1, 0x0f)` while `commPtr = (1, 0x15)` (`Ftq received a redirect after its commit`). |
| `7013` | `bpuPtr`, `ifuPtr`, and `ifuWbPtr` rewind to `(1, 0x10)` behind `commPtr = (1, 0x15)` (`commPtr is before ifuWbPtr!`). |
| `7014..7024` | BPU writes wrong-path `startAddr` (`0x800016a0..0x800017e0`) into `ftq_pc_mem[0x10..0x1a]`, overwriting live right-path slot `0x1a`. |
| `7495` | Right-path `bne t0, zero, right_exit` (`ftqIdx = (1, 0x1a)`) resolves using corrupted `ftq_pc_mem[0x1a]` (`cfiUpdate.pc = 0x800016d2`), redirecting to `0x800008f2` instead of `0x80000200`. |
| `7531` / `7555` | `--diff` aborts with NEMU mismatch (`mode different at pc = 0x00800016a4, right = 1, wrong = 3`, `mcause = 2`, `mepc = 0x800016b2`); `--no-diff` reaches `HIT BAD TRAP` at `0x80000230` (`mtrap`). |

### Expected behavior

Wrong-path speculation across an unexecuted 4-byte instruction at `0x80000ffe..0x80001001` does not expose an unwritten `IBuffer` entry or corrupt live FTQ entries; the right-path `bne t0, zero, right_exit` at `0x80000fe0` branches to `right_exit` (`0x80000200`) and completes with `HIT GOOD TRAP` and zero assertions, matching Spike, Sail, and NEMU.

### Environment

- XiangShan: `kunminghu-v2` `f2145ad6dd`, `KunminghuV2Config`, 1 core, Verilator emu (default and `STOP_COND=0`), with and without NEMU difftest.
- Build commands:
  ```bash
  # Default (assertions enabled)
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst

  # STOP_COND=0 (assertions print diagnostics without aborting simulation)
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst STOP_COND=0
  ```

### To Reproduce

[frontend-ifu-lasthalf-mmio-ibuf-ftq.zip](https://github.com/user-attachments/files/36754259/frontend-ifu-lasthalf-mmio-ibuf-ftq.zip)

Attachment: `frontend-ifu-lasthalf-mmio-ibuf-ftq.zip`. It contains `ifu-lasthalf-mmio-ftq.S`, `ifu-lasthalf-mmio-ftq.bin`, `control-rvc-boundary.bin`, `build.sh` (rebuilds both images with LLVM and checks `SHA256SUMS`), `SHA256SUMS`, and a short README.

- `ifu-lasthalf-mmio-ftq.bin` (`CONTROL=0`): sets up Sv39 with `0x80000000` mapped `PBMT=PMA` and `0x80001000` mapped `PBMT=NC`, warms iTLB, fills the 48-entry `IBuffer` with not-taken branches (`beq s1, zero, ghost_target` while `s1 != 0`), then executes a `divu` chain followed by an always-taken cold branch `bne t0, zero, right_exit` at `0x80000fe0`. An unexecuted 4-byte `beq zero, s4, .+8` sits at `0x80000ffe..0x80001001`.
- `control-rvc-boundary.bin` (`CONTROL=1`): identical except the four unexecuted bytes at `0x80000ffe..0x80001001` are replaced with two `c.nop` instructions.

```bash
unzip frontend-ifu-lasthalf-mmio-ibuf-ftq.zip -d repro && cd repro
sh build.sh

# Default 1-core emu (assertions enabled)
./build/emu -i ifu-lasthalf-mmio-ftq.bin --no-diff -C 30000
./build/emu -i control-rvc-boundary.bin  --no-diff -C 30000

# STOP_COND=0 1-core emu (assertions print diagnostics without aborting)
./build/emu -i ifu-lasthalf-mmio-ftq.bin --no-diff -C 30000
./build/emu -i ifu-lasthalf-mmio-ftq.bin --diff <nemu-so> -C 30000
./build/emu -i control-rvc-boundary.bin  --diff <nemu-so> -C 30000
```

| Image | Build | Mode | Result |
|---|---|---|---|
| `ifu-lasthalf-mmio-ftq.bin` | default | `--no-diff` / `--diff` | `rc=1`, `Assertion failed` at `Frontend.sv:2329, 2365, 2395` (`taken instr should follow target pc`, `taken br should have consecutive ftqPtr`, `not-taken br should have consecutive pc`), `Core 0: ABORT at pc = 0x80000f98`, `instrCnt = 4,985`, `cycleCnt = 6,994` |
| `control-rvc-boundary.bin` | default | `--no-diff` / `--diff` | `rc=0`, `Core 0: HIT GOOD TRAP at pc = 0x80000204`, `instrCnt = 5,027`, `cycleCnt = 7,513`, `0` assertions |
| `ifu-lasthalf-mmio-ftq.bin` | `STOP_COND=0` | `--no-diff` | `rc=1`, `Ftq received a redirect after its commit`, `commPtr is before ifuWbPtr!`, `Core 0: HIT BAD TRAP at pc = 0x80000230` (`mtrap`), `instrCnt = 5,027`, `cycleCnt = 7,555` |
| `ifu-lasthalf-mmio-ftq.bin` | `STOP_COND=0` | `--diff` | `rc=1`, NEMU mismatch: `mode different at pc = 0x00800016a4, right = 1, wrong = 3`, `mepc: right = 0x80000180, wrong = 0x800016b2`, `mcause: right = 0, wrong = 2`, `Core 0: ABORT at pc = 0x800016a4`, `instrCnt = 5,026`, `cycleCnt = 7,531` |
| `control-rvc-boundary.bin` | `STOP_COND=0` | `--no-diff` / `--diff` | `rc=0`, `Core 0: HIT GOOD TRAP at pc = 0x80000204`, `instrCnt = 5,027`, `cycleCnt = 7,513`, `0` assertions |

### Additional context

_No response_
