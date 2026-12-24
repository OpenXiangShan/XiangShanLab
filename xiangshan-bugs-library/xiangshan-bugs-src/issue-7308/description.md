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

Under Sv39 with `menvcfg.PBMTE = 1` and Svinval enabled, when a cross-page instruction (`0x80020ffe` spanning into `0x80021000`, mapped with `PTE.PBMT = NC`) triggers an iTLB port 2 miss one cycle before `sinval.vma t0, zero` asserts `flush_mmu = 1` (with `flush_pipe = 0`), the iTLB port 2 retry request is dropped inside `PTWFilter` while `iTLB` clears `miss_req_v` and keeps `miss_v = 1`. No PTW response ever returns, permanently deadlocking instruction fetch and retirement (`EXCEEDING CYCLE/INSTR LIMIT` under `--no-diff`, 15,000-cycle stuck abort under NEMU difftest).

For blocking iTLB port 2, `TLB.scala` tracks a pending miss with `miss_v` and re-arms `miss_req_v` on `flush_mmu && !mmu_flush_pipe`, clearing `miss_req_v` as soon as `io.ptw.req(idx).fire` asserts:

```scala
// src/main/scala/xiangshan/cache/mmu/TLB.scala:645-648
    val miss_wire = new_coming && missVec(idx)
    val miss_v = ValidHoldBypass(miss_wire, resp(idx).fire, flush_pipe(idx))
    val miss_req_v = ValidHoldBypass(miss_wire || (miss_v && flush_mmu && !mmu_flush_pipe),
      io.ptw.req(idx).fire || resp(idx).fire, flush_pipe(idx))
```

```scala
// src/main/scala/xiangshan/cache/mmu/TLB.scala:691-693
    val ptw_req = io.ptw.req(idx)
    ptw_req.valid := miss_req_v
    ptw_req.bits.vpn := miss_req_vpn
```

In `Repeater.scala`, `PTWFilter` drives `io.tlb.req(i).ready := canEnqueue_fake`, latches incoming requests into `tlb_req(i)` unless filtered by `lastReqMatchVec_early`, and clears the filter queue on `flush`—without clearing `tlb_req(i).valid`:

```scala
// src/main/scala/xiangshan/cache/mmu/Repeater.scala:493-502
  val lastReqMatchVec_early = io.tlb.req.map(a => tlb_req.map{ b => b.valid && b.bits.vpn === a.bits.vpn && canEnqueue && b.bits.s2xlate === a.bits.s2xlate})
  val newMatchVec_early = io.tlb.req.map(a => io.tlb.req.map(b => a.bits.vpn === b.bits.vpn && a.bits.s2xlate === b.bits.s2xlate))

  (0 until Width) foreach { i =>
    tlb_req(i).valid := GatedValidRegNext(io.tlb.req(i).valid &&
      !(ptwResp_valid && ptwResp_hit(io.tlb.req(i).bits.vpn, io.tlb.req(i).bits.s2xlate, ptwResp)) &&
      !Cat(lastReqMatchVec_early(i)).orR,
      init = false.B)
    tlb_req(i).bits := RegEnable(io.tlb.req(i).bits, io.tlb.req(i).valid)
  }
```

```scala
// src/main/scala/xiangshan/cache/mmu/Repeater.scala:548-550
  val enqNum_fake = PopCount(io.tlb.req.map(_.valid))
  val canEnqueue_fake = counter +& enqNum_fake <= Size.U
  io.tlb.req.map(_.ready := canEnqueue_fake) // NOTE: just drop un-fire reqs
```

```scala
// src/main/scala/xiangshan/cache/mmu/Repeater.scala:629-639
  when (flush) {
    v.map(_ := false.B)
    deqPtr := 0.U
    enqPtr := 0.U
    issPtr := 0.U
    ptwResp_valid := false.B
    mayFullDeq := false.B
    mayFullIss := false.B
    counter := 0.U
    inflight_counter := 0.U
  }
```

When iTLB port 2 misses on cycle `t`, `io.ptw.req(2)` fires (`canEnqueue_fake = 1`), setting `tlb_req(2).valid := true.B` in `PTWFilter` and clearing `miss_req_v` in `iTLB`. On cycle `t + 1`, `sinval.vma` raises `flush_mmu = 1` (`mmu_flush_pipe = 0`): `iTLB` re-asserts `miss_req_v` and immediately fires the retry for the same VPN (`canEnqueue_fake = 1`), while `PTWFilter` simultaneously flushes its queue (`when (flush)`) and still holds `tlb_req(2).valid = 1` from cycle `t`. Because `lastReqMatchVec_early(2)` matches the stale `tlb_req(2)` from cycle `t`, `PTWFilter` drops the cycle `t + 1` retry (`tlb_req(2).valid` becomes `0`) and never enqueues it. From cycle `t + 2` onward, `iTLB` remains stuck with `miss_v = 1, miss_req_v = 0` and `PTWFilter` has `counter = 0, tlb_req(2).valid = 0`, deadlocking the core.

### Expected behavior

After `sinval.vma t0, zero`, the cross-page instruction fetch at `0x80020ffe` completes translation for `0x80021000`, branches back to `train_done`, prints `PASS`, and exits with `HIT GOOD TRAP`.

### Environment

- XiangShan: kunminghu-v2 `f2145ad6dd`, `KunminghuV2Config`, 1 core, Verilator emu, with and without NEMU difftest.
- Build command:
  ```bash
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst
  ```

### To Reproduce

[itlb-sinval-port2-miss-req-deadlock.zip](https://github.com/user-attachments/files/36614705/itlb-sinval-port2-miss-req-deadlock.zip)

Attachment: `itlb-sinval-port2-miss-req-deadlock.zip`. It contains `sinval-port2-deadlock.S`, `link.ld`, `sinval-port2-deadlock.bin` (`DELAY = 59`, `PBMT = NC`), two controls (`control-pma.bin` changing only `PTE.PBMT` from `NC` to `PMA` at `DELAY = 59`, and `control-delay50.bin` shifting `DELAY` to `50`), `build.sh` (rebuilds all three images and checks `SHA256SUMS`), and a short README.

M-mode maps `0x80020000` and `0x80021000` with `PTE.PBMT = NC` (`PMA` in `control-pma.bin`), trains BTB on the cross-page jump at `0x80020ffe` so the second page is translated via iTLB port 2, enables Sv39, enters S-mode, runs a `DELAY`-tuned instruction sequence ending in `sinval.vma t0, zero`, and jumps to `0x80020ffe`.

```bash
./build/emu -i sinval-port2-deadlock.bin --no-diff -C 30000
./build/emu -i sinval-port2-deadlock.bin --diff <nemu-so> -C 30000
./build/emu -i control-pma.bin           --diff <nemu-so> -C 30000
./build/emu -i control-delay50.bin       --diff <nemu-so> -C 30000
```

| Image | Mode | Result |
|---|---|---|
| `sinval-port2-deadlock.bin` | `--no-diff` | `Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x800000cc`, `instrCnt = 5,146, cycleCnt = 30,000` |
| `sinval-port2-deadlock.bin` | NEMU difftest | `No instruction of core 0 commits for 15000 cycles, maybe get stuck`; `Core 0: ABORT at pc = 0x800000cc`, `instrCnt = 5,146, cycleCnt = 21,592` |
| `control-pma.bin` | `--no-diff` & NEMU difftest | `PASS`; `Core 0: HIT GOOD TRAP at pc = 0x800003d8`, `instrCnt = 5,203, cycleCnt = 7,065` |
| `control-delay50.bin` | `--no-diff` & NEMU difftest | `PASS`; `Core 0: HIT GOOD TRAP at pc = 0x800003d8`, `instrCnt = 5,203, cycleCnt = 7,133` |

### Additional context

_No response_
