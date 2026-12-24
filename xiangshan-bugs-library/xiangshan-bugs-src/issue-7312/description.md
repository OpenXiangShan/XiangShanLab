### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [ ] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v3

### Describe the bug

When a single core issues a stream of cold demand loads (`AcquireBlock`, `opcode = 6`, `reqSource = CPULoadData`) with non-uniform tag strides targeting the same L2 cache set (`slice 0, set 0x4`) under high memory latency, entries in the L2 `RequestBuffer` repeatedly enter `chosenQ` on the exact cycle a same-set sibling fires on `io.out`, get cancelled on the following cycle by `s1A_Block`, and advance the round-robin arbiter state without rollback. Newly arrived same-set loads continuously refill the freed slots and overtake older entries until `bufferTimer_2` hits `20,001` cycles and aborts simulation with `Assertion failed: ReqBuf Leak` (`RequestBuffer.sv:1607`). All four `RequestBuffer` slots hold pure CPU demand loads (`opcode = 6`, `reqSource = 2`) with `pfThrottleByMSHR = 0` throughout; without simulation assertions (`STOP_COND=0`), the starved demand load livelocks indefinitely and hangs the core.

In `XSCache` (`8233594664`, pinned by `kunminghu-v3 @ 0028c75b86`), `RequestBuffer` arbitrates ready entries through a `TwoLevelRRArbiter` into a 1-entry `pipe = true` `chosenQ`:

```scala
// src/main/scala/coupledL2/RequestBuffer.scala:103-107
  val buffer = RegInit(VecInit(Seq.fill(entries)(0.U.asTypeOf(new ReqEntry))))
  val issueArb = Module(new TwoLevelRRArbiter(new ReqEntry, entries))
  ArbPerf(issueArb, "issueArb")
  val chosenQ = Module(new Queue(new ChosenQBundle(entries), entries = 1, pipe = true, flow = false))
  val chosenQValid = chosenQ.io.deq.valid
```

`issueArb.io.in` does not gate same-set entries against a same-cycle `io.out.valid` (`s1A_Block`) or `io.s1Entrance.valid` (`s1B_Block`). Because `chosenQ` has `pipe = true`, on the exact cycle `chosenQ` dequeues slot `A` onto `io.out`, `chosenQ.io.enq.ready` is `true` and `issueArb` grants same-set slot `B` into `chosenQ`, advancing the round-robin grant mask past slot `B`:

```scala
// src/main/scala/coupledL2/RequestBuffer.scala:253-266
  issueArb.io.in zip buffer foreach {
    case(in, e) =>
      in.valid := e.valid && e.rdy && !prefetchBlockedByMSHR(e.task)
      in.bits  := e
  }
...
  chosenQ.io.enq.valid := issueArb.io.out.valid
  chosenQ.io.enq.bits.bits := issueArb.io.out.bits
  chosenQ.io.enq.bits.idOH := issueArb.io.chosenOH
  issueArb.io.out.ready := chosenQ.io.enq.ready
```

On that same cycle, slot `A`'s fire on `io.out` asserts `s1A_Block` on slot `B` (or a same-set MSHR refill/probe/release asserts `s1B_Block` via `io.s1Entrance`), loading `e.waitMP` and clearing `e.rdy := false.B` for the next cycle:

```scala
// src/main/scala/coupledL2/RequestBuffer.scala:297-309
      // set waitMP if fired-s1-req is the same set
      val s1A_Block = io.out.fire && sameSet(e.task, io.out.bits)
      val s1B_Block = io.s1Entrance.valid && io.s1Entrance.bits.set === e.task.set
      val s1_Block  = s1A_Block || s1B_Block
      when(s1_Block) {
        e.waitMP := (e.waitMP >> 1) | "b0100".U // fired-req at s2 next cycle
      }

      // update info
      e.waitMS  := waitMSUpdate
//      e.depMask := depMaskUpdate
      e.rdy     := !waitMSUpdate.orR && !e.waitMP && !s1_Block && !noFreeWay(e.task)
```

On the next cycle, `cancel` fires because `buffer(B).rdy` is now `0`. `chosenQ` discards slot `B` while leaving `buffer(B).valid = true`, without restoring `issueArb`'s round-robin priority. Meanwhile, the newly freed slot `A` accepts a fresh same-set demand load that takes priority ahead of `B` on the next arbitration round, repeating until `bufferTimer` exceeds `20,000` cycles:

```scala
// src/main/scala/coupledL2/RequestBuffer.scala:316-330
  val cancel = !Mux1H(chosenQ.io.deq.bits.idOH, buffer.map(e => e.rdy && !prefetchBlockedByMSHR(e.task)))

  chosenQ.io.deq.ready := io.out.ready || cancel
  io.out.valid := chosenQValid && !cancel || io.in.valid && canFlow
  io.out.bits := {
    if (!flow) chosenQ.io.deq.bits.bits.task
    else Mux(chosenQValid, chosenQ.io.deq.bits.bits.task, io.in.bits)
  }

  buffer.zip(chosenQ.io.deq.bits.idOH.asBools).foreach {
    case (e, y) =>
      when(chosenQ.io.deq.fire && y && !cancel) {
        e.valid := false.B
      }
  }
```

```scala
// src/main/scala/coupledL2/RequestBuffer.scala:358-364
    val bufferTimer = RegInit(VecInit(Seq.fill(entries)(0.U(16.W))))
    buffer zip bufferTimer map {
      case (e, t) =>
        when(e.valid) { t := t + 1.U }
        when(RegNext(RegNext(e.valid) && !e.valid)) { t := 0.U }
        assert(t < 20000.U, "ReqBuf Leak")
```

Key cycles observed in `reqbuf-demand-livelock.bin` (`slices_0.reqBuf`, `pfThrottleByMSHR = 0` and `io.s1Entrance.valid = 0` on every cancel edge):

| Cycle | Event |
|---|---|
| 27280 – 27281 | Demand `AcquireBlock` (`opcode = 6, reqSource = 2`) `b2` (`tag = 0x239d`) and `b3` (`tag = 0x23dd`) allocate (`timer = 0`) |
| 27780 | `b1` (`0x216d`) fires on `io.out`; same cycle `b2` (`0x239d`) enters `chosenQ`, advancing round-robin priority |
| 27781 | `s1A_Block` cancels `b2` out of `chosenQ` (`b2.rdy = 0`); `b1` refills with fresh `0x223d` |
| 46650 – 46651 | `b0` (`0x2841`) fires on `io.out`, `b2` (`timer = 19,370`) enters `chosenQ` and is cancelled; `hiR` rotates `0 -> 2` without rollback |
| 47164 – 47165 | `b1` (`0x281d`) fires on `io.out`, `b3` (`timer = 19,884`) enters `chosenQ` and is cancelled; `hiR` rotates `2 -> 0` without rollback |
| 47281 | `b2` reaches `timer = 20,001` (`b3` at `20,000`); `Assertion failed: ReqBuf Leak` at `RequestBuffer.sv:1607` |

### Expected behavior

Same-set demand requests queued in `RequestBuffer` are not repeatedly cancelled and deprioritized behind younger same-set arrivals; every admitted `AcquireBlock` drains in bounded time without firing `ReqBuf Leak`.

### Environment

- XiangShan: `kunminghu-v3` `0028c75b86` (`XSCache` `8233594664`), `DefaultConfig`, 2 cores, Verilator emu with DRAMSim3 (`XiangShan_slow_ddr4.ini` included in the attachment), with and without NEMU difftest.
- Build command:
  ```bash
  make emu CONFIG=DefaultConfig NUM_CORES=2 WITH_DRAMSIM3=1 DRAMSIM3_HOME=<path-to-DRAMsim3> EMU_THREADS=8 EMU_TRACE=fst EMU_TRACE_ALL=1
  ```

### To Reproduce

[l2cache-reqbuf-demand-chosenq-livelock.zip](https://github.com/user-attachments/files/36632594/l2cache-reqbuf-demand-chosenq-livelock.zip)

Attachment: `l2cache-reqbuf-demand-chosenq-livelock.zip`. It contains `reqbuf-demand-livelock.S`, `XiangShan_slow_ddr4.ini`, `build.sh` (rebuilds both images and checks `SHA256SUMS`), `reqbuf-demand-livelock.bin` (`SET_BUMP = 0`, 80 cold demand loads with coprime tag strides mapping to L2 slice 0, set `0x4`), the 1-knob control `control-diffset.bin` (`SET_BUMP = 0x400`, spreads loads across different L2 sets), and a short README.

```bash
unzip l2cache-reqbuf-demand-chosenq-livelock.zip -d repro && cd repro
sh build.sh
./build/emu -i reqbuf-demand-livelock.bin --dramsim3-ini XiangShan_slow_ddr4.ini --dramsim3-outdir dramsim3_out --no-diff -C 60000
./build/emu -i reqbuf-demand-livelock.bin --dramsim3-ini XiangShan_slow_ddr4.ini --dramsim3-outdir dramsim3_out --diff <nemu-dual-so> -C 60000
./build/emu -i control-diffset.bin        --dramsim3-ini XiangShan_slow_ddr4.ini --dramsim3-outdir dramsim3_out --no-diff -C 60000
./build/emu -i control-diffset.bin        --dramsim3-ini XiangShan_slow_ddr4.ini --dramsim3-outdir dramsim3_out --diff <nemu-dual-so> -C 60000
```

| Image | Mode | Result |
|---|---|---|
| `reqbuf-demand-livelock.bin` | `--no-diff` | `Assertion failed: ReqBuf Leak` at `RequestBuffer.sv:1607`; `Core 0: ABORT at pc = 0x800001b0`, `instrCnt = 126, cycleCnt = 47,281` |
| `reqbuf-demand-livelock.bin` | NEMU difftest (`--diff`) | `Assertion failed: ReqBuf Leak` at `RequestBuffer.sv:1607`; `Core 0: ABORT at pc = 0x800001b0`, `instrCnt = 126, cycleCnt = 47,281` |
| `control-diffset.bin` | `--no-diff` & NEMU difftest (`--diff`) | Zero assertions, zero difftest errors through `-C 60000` (`instrCnt = 392`, `max_reqBuf_timer_max <= 9,141`) |


### Additional context

`kunminghu-v2` (`coupledL2 @ 88c39b9e3e`, `RequestBuffer.scala:236-238, 279-297`) retains `pipeBlockOut` for `s1A_Block` (`io.out.valid`), which prevents pure `s1A_Block` cancellation, but still leaves `s1B_Block` (`io.s1Entrance.valid` from same-set MSHR refills, probes, or releases) unguarded on `issueArb.io.in`. Consequently, `s1B_Block` produces the same `chosenQ` cancel and arbiter rotation without rollback on both `kunminghu-v2` and `kunminghu-v3`, and restoring `pipeBlockOut` alone on `kunminghu-v3` does not close the `s1B_Block` starvation path.
