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

In a 2-core `KunminghuV2Config` run, `OpenNCB`'s `NCBOrderAddressCAM` triggers `multiple query result hit` whenever two in-flight narrow writes in the same 64B cache line are queried by a wider overlapping request:

- **Pure `PBMT=NC` (single mapping, no cacheability aliasing)**: Core 0 and Core 1 issue non-overlapping 4B `PBMT=NC` stores (`+0x00` and `+0x04`) to a page mapped solely as `PBMT=NC`, and Core 0 issues an overlapping 8B `PBMT=NC` load (`+0x00`). With default assertions enabled, simulation aborts at `NCBOrderAddressCAM.sv:1607` (`NCBOrderAddressCAM.scala:213`); with `STOP_COND=0`, it logs `205`× `multiple query result hit`.
- **Deadlock under `STOP_COND=0`**: Core 0 and Core 1 issue non-overlapping 8B `PBMT=NC` stores (`+0x00` and `+0x08`) to the same 64B cache line while Core 0 issues a 64B `PBMT=PMA` load (`+0x30`). With default assertions enabled, simulation aborts at `NCBOrderAddressCAM.sv:1607`. With `STOP_COND=0`, `ParallelMux` bitwise-ORs the matching slot indices into a corrupted `order.index`, producing `ResponseBuf Leak(id: 0)` and permanently deadlocking both cores (`EXCEEDING CYCLE/INSTR LIMIT`).

On `kunminghu-v2 @ f2145ad6dd` (`src/main/scala/top/Top.scala:125-137`), `chi_llcBridge_opt` instantiates `OpenNCB` (`5073e2c2ef`, pinned via `openLLC @ 9e6f78209b`) with `outstandingDepth = 64` and `axiMasterOrder = EnumAXIMasterOrder.WriteAddress`. `NCBUpstreamRXREQ` derives a variable per-transaction mask from CHI `Size` via `funcGetOrderMask` (`6'b111111` for 1B down to `6'b000000` for 64B) for both CAM allocation and CAM query:

```scala
// src/main/scala/openncb/logical/NCBUpstreamRXREQ.scala:391-425
    def funcGetOrderMask(size: UInt): UInt = {
        MuxLookup(size, 0.U)(Seq(
            CHIFieldSize.Size1B .U  -> "b111111".U(6.W),
            CHIFieldSize.Size2B .U  -> "b111110".U(6.W),
            CHIFieldSize.Size4B .U  -> "b111100".U(6.W),
            CHIFieldSize.Size8B .U  -> "b111000".U(6.W),
            CHIFieldSize.Size16B.U  -> "b110000".U(6.W),
            CHIFieldSize.Size32B.U  -> "b100000".U(6.W),
            CHIFieldSize.Size64B.U  -> "b000000".U(6.W)
        ))
    }
...
        case EnumAXIMasterOrder.WriteAddress => {
            io.addressOrderAllocate.en      := logicTransactionWrite
            io.addressOrderAllocate.strb    := io.freeListAllocate.strb
            io.addressOrderAllocate.addr    := regRXREQ.flit.Addr.get
            io.addressOrderAllocate.mask    := funcGetOrderMask(regRXREQ.flit.Size.get)
        }
```

```scala
// src/main/scala/openncb/logical/NCBUpstreamRXREQ.scala:550-573
    io.addressOrderQuery.addr   := regRXREQ.flit.Addr.get
    io.addressOrderQuery.mask   := funcGetOrderMask(regRXREQ.flit.Size.get)
...
        case EnumAXIMasterOrder.WriteAddress => {
            io.queueAllocate.bits.order.valid   := io.addressOrderQuery.resultValid
            io.queueAllocate.bits.order.index   := io.addressOrderQuery.resultIndex
        }
```

In `NCBOrderAddressCAM`, two non-overlapping narrow writes in the same 64B line (e.g., 4B writes at `+0x00` and `+0x04` with `mask = 0x3c`, or 8B writes at `+0x00` and `+0x08` with `mask = 0x38`) fail `funcCompare(entry.addr, io.allocate.addr, entry.mask & io.allocate.mask)`, so the second write does not invalidate the first CAM entry. Both entries stay valid simultaneously. When a wider overlapping request queries the CAM (an 8B `ReadNoSnp` at `+0x00` with `mask = 0x38`, or a 64B `ReadNoSnp` with `mask = 0x00`), `entry.mask & io.query.mask` narrows to the wider request's mask and matches every live narrow entry covered by that query. `ParallelMux` computes the output index by bitwise-ORing all matching indices (`i | j`), violating `QueryResultMultipleHit`:

```scala
// src/main/scala/openncb/logical/NCBOrderAddressCAM.scala:119-165
    def funcCompare(a: UInt, b: UInt, mask: UInt) = {

        require(a.isWidthKnown && b.isWidthKnown && mask.isWidthKnown)
        require(a.getWidth == b.getWidth)

        val wireUpperA  = a.head(a.getWidth - mask.getWidth)
        val wireUpperB  = b.head(b.getWidth - mask.getWidth)

        val logicLowerA = a(mask.getWidth - 1, 0) & mask
        val logicLowerB = b(mask.getWidth - 1, 0) & mask

        (wireUpperA === wireUpperB) && (logicLowerA === logicLowerB)
    }
...
        when (io.allocate.en) {
            when (io.allocate.strb(i)) {
                entry.valid := true.B
                entry.mask  := io.allocate.mask
                entry.addr  := io.allocate.addr

            }.elsewhen (funcCompare(entry.addr, io.allocate.addr, entry.mask & io.allocate.mask)) {
                entry.valid := false.B
            }
        }
...
    val logicCAMHit = regCAM.map(entry => {
        ValidMux(entry.valid,
            funcCompare(entry.addr, io.query.addr, entry.mask & io.query.mask))
    })

    io.query.resultValid    := VecInit(logicCAMHit).asUInt.orR
    io.query.resultIndex    := ParallelMux(logicCAMHit.zipWithIndex.map({ case(entry, i) => {
        (entry, i.U(paramNCB.outstandingIndexWidth.W))
    }}))
```

```scala
// src/main/scala/openncb/logical/NCBOrderAddressCAM.scala:209-214
    private val debugWireQueryHit = regCAM.map(entry => {
        XZBarrier(entry.valid, funcCompare(entry.addr, io.query.addr, entry.mask & io.query.mask))
    })
    debug.QueryResultMultipleHit := PopCount(debugWireQueryHit) > 1.U
    assert(!debug.QueryResultMultipleHit,
        "multiple query result hit")
```

`NCBTransactionQueue` latches the single corrupted `order.index` and only clears `entry.bits.order.valid` when a different slot `j != i` frees with `entry.bits.order.index === j.U`, while blocking AXI `AW`/`AR` issue until `order.valid` drops:

```scala
// src/main/scala/openncb/logical/NCBTransactionQueue.scala:643-675
    regQueue.zipWithIndex.foreach({ case (entry, i) => {
        // free order relation
        val logicOrderHit = VecInit(logicEntryFree.zipWithIndex.map({ case (free, j) => {
            if (i == j) false.B else free && entry.bits.order.index === j.U
        }})).asUInt.orR

        when(logicOrderHit) {
            entry.bits.order.valid  := false.B
        }
    }})
...
    regQueue.zipWithIndex.foreach({ case (entry, i) => {

        when (io.allocate.en & io.allocate.strb(i)) {

            val logicOrderHit   = VecInit(logicEntryFree.zipWithIndex.map({ case (free, j) => {
                if (i == j) false.B else free && logicAllocateOrderOrdinal(j)
            }})).asUInt.orR
...
            entry.bits.order.index  := io.allocate.bits.order.index
            entry.bits.order.valid  := ValidMux(!logicOrderHit, io.allocate.bits.order.valid)
        }
    }})
```

```scala
// src/main/scala/openncb/logical/NCBTransactionQueue.scala:746-757
    io.downstreamAw.opValid.valid.zipWithIndex.map({ case (valid, i) => {
        (valid, regQueue(i).bits.op, regQueue(i).bits.order)
    }}).foreach({ case (valid, entry, order) => {
        valid := entry.axi.WriteAddress.ready & !order.valid
    }})

    // AXI AR op valid output logic
    io.downstreamAr.opValid.valid.zipWithIndex.map({ case (valid, i) => {
        (valid, regQueue(i).bits.op, regQueue(i).bits.order)
    }}).foreach({ case (valid, entry, order) => {
        valid := entry.axi.ReadAddress.ready & !order.valid
    }})
```

When the bitwise-OR result `i | j` equals an unallocated slot or the newly allocated slot's own index, `entry.bits.order.valid` never clears, leaving the transaction permanently wedged in `NCBTransactionQueue` and hanging the simulation with `ResponseBuf Leak(id: 0)`.

### Expected behavior

A wider request overlapping multiple in-flight narrow writes in the same 64B line does not trigger `QueryResultMultipleHit`, corrupt `order.index`, or deadlock `NCBTransactionQueue`; both cores complete and reach `HIT GOOD TRAP`.

### Environment

- XiangShan: `kunminghu-v2` `f2145ad6dd` (`openLLC` `9e6f78209b`, `OpenNCB` `5073e2c2ef`), `KunminghuV2Config`, 2 cores, Verilator emu (default and `STOP_COND=0`), with and without NEMU difftest.
- Build commands:
  ```bash
  # Default (assertions enabled)
  make emu CONFIG=KunminghuV2Config NUM_CORES=2 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst EMU_TRACE_ALL=1

  # STOP_COND=0 (assertions print diagnostics without aborting simulation)
  make emu CONFIG=KunminghuV2Config NUM_CORES=2 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst EMU_TRACE_ALL=1 STOP_COND=0
  ```

### To Reproduce

[openncb-cam-multihit-deadlock.zip](https://github.com/user-attachments/files/36754708/openncb-cam-multihit-deadlock.zip)

Attachment: `openncb-cam-multihit-deadlock.zip`. It contains two positive/control reproducer pairs (`ncb-cam-multihit-pure-nc-2c.S` -> `ncb-cam-multihit-pure-nc-2c.bin` / `control-pure-nc-2c.bin`, and `ncb-cam-multihit-2c.S` -> `ncb-cam-multihit-2c.bin` / `control-2c-other-line.bin`), `build.sh` (rebuilds all four images and checks `SHA256SUMS`), `SHA256SUMS`, and a short README.

- **Pure `PBMT=NC` pair** (`0x80200000` mapped `PBMT=NC` only): Core 0 issues a 4B `PBMT=NC` store at `+0x00`, Core 1 issues a 4B `PBMT=NC` store at `+0x04`, and Core 0 issues an 8B `PBMT=NC` load at `+0x00` (`ncb-cam-multihit-pure-nc-2c.bin`, overlapping both stores) or `+0x08` (`control-pure-nc-2c.bin`, 1-byte difference).
- **Deadlock pair**: Core 0 and Core 1 issue cold `PBMT=PMA` loads to occupy transaction-queue slots, then Core 0 issues an 8B `PBMT=NC` store at `+0x00` while Core 1 issues an 8B `PBMT=NC` store at `+0x08` on the same 64B cache line, and Core 0 issues a 64B `PBMT=PMA` load at `+0x30` (`ncb-cam-multihit-2c.bin`, overlapping both stores) or `+0x40` (`control-2c-other-line.bin`, next 64B cache line).

```bash
unzip openncb-cam-multihit-deadlock.zip -d repro && cd repro
sh build.sh

# Default 2-core emu (assertions enabled)
./build/emu -i ncb-cam-multihit-pure-nc-2c.bin --no-diff -C 45000
./build/emu -i control-pure-nc-2c.bin          --no-diff -C 45000
./build/emu -i ncb-cam-multihit-2c.bin         --no-diff -C 45000
./build/emu -i control-2c-other-line.bin       --no-diff -C 45000

# STOP_COND=0 2-core emu (assertions print diagnostics without aborting)
./build/emu -i ncb-cam-multihit-pure-nc-2c.bin --no-diff -C 45000
./build/emu -i control-pure-nc-2c.bin          --no-diff -C 45000
./build/emu -i ncb-cam-multihit-2c.bin         --no-diff -C 45000
./build/emu -i control-2c-other-line.bin       --no-diff -C 45000
# Replacing `--no-diff` with `--diff <nemu-dual-so>` reproduces the same results.
```

| Image | Build | Mode | Result |
|---|---|---|---|
| `ncb-cam-multihit-pure-nc-2c.bin` | default | `--no-diff` / `--diff` | `rc=1`, `Assertion failed: multiple query result hit` at `NCBOrderAddressCAM.sv:1607` (`NCBOrderAddressCAM.scala:213`), `Core 0: ABORT at pc = 0x80000240` (`instrCnt = 6,338`), `Core 1: ABORT at pc = 0x800002d4` (`instrCnt = 4,507`), `cycleCnt = 7,692` |
| `control-pure-nc-2c.bin` | default | `--no-diff` / `--diff` | `rc=0`, `Core 0: HIT GOOD TRAP at pc = 0x8000028c` (`instrCnt = 14,337`), `Core 1: HIT GOOD TRAP at pc = 0x8000035c` (`instrCnt = 16,560`), `cycleCnt = 23,189`, `0` assertions |
| `ncb-cam-multihit-pure-nc-2c.bin` | `STOP_COND=0` | `--no-diff` / `--diff` | `rc=0`, `205`× `Assertion failed: multiple query result hit`, `Core 0: HIT GOOD TRAP at pc = 0x8000028c` (`instrCnt = 14,325`), `Core 1: HIT GOOD TRAP at pc = 0x8000035c` (`instrCnt = 17,474`), `cycleCnt = 23,650` |
| `control-pure-nc-2c.bin` | `STOP_COND=0` | `--no-diff` / `--diff` | `rc=0`, `Core 0: HIT GOOD TRAP at pc = 0x8000028c` (`instrCnt = 14,337`), `Core 1: HIT GOOD TRAP at pc = 0x8000035c` (`instrCnt = 16,560`), `cycleCnt = 23,189`, `0` assertions |
| `ncb-cam-multihit-2c.bin` | default | `--no-diff` / `--diff` | `rc=1`, `Assertion failed: multiple query result hit` at `NCBOrderAddressCAM.sv:1607` (`NCBOrderAddressCAM.scala:213`), `Core 0: ABORT at pc = 0x80000250` (`instrCnt = 6,824`), `Core 1: ABORT at pc = 0x80000294` (`instrCnt = 5,472`), `cycleCnt = 9,200` |
| `control-2c-other-line.bin` | default | `--no-diff` / `--diff` | `rc=0`, `NC:OK`, `Core 0: HIT GOOD TRAP at pc = 0x80000308` (`instrCnt = 16,248`), `Core 1: HIT GOOD TRAP at pc = 0x800002c8` (`instrCnt = 12,800`), `cycleCnt = 21,681`, `0` assertions |
| `ncb-cam-multihit-2c.bin` | `STOP_COND=0` | `--no-diff` | `37`× `multiple query result hit`, `30,160`× `ResponseBuf Leak(id: 0)`, `Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x80000250` (`instrCnt = 7,239`), `Core 1: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x80000294` (`instrCnt = 75,776`), `cycleCnt = 45,000` |
| `ncb-cam-multihit-2c.bin` | `STOP_COND=0` | `--diff` | `rc=1`, `37`× `multiple query result hit`, `No instruction of core 0 commits for 15000 cycles, maybe get stuck`, `Core 0: ABORT at pc = 0x80000250` (`instrCnt = 7,239`), `Core 1: ABORT at pc = 0x80000294` (`instrCnt = 35,590`), `cycleCnt = 24,907` |
| `control-2c-other-line.bin` | `STOP_COND=0` | `--no-diff` / `--diff` | `rc=0`, `NC:OK`, `Core 0: HIT GOOD TRAP at pc = 0x80000308` (`instrCnt = 16,248`), `Core 1: HIT GOOD TRAP at pc = 0x800002c8` (`instrCnt = 12,800`), `cycleCnt = 21,681`, `0` assertions |

### Additional context

_No response_
