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

When Bitmap Check (`mbmc.BME = 1, mbmc.CMODE = 0`) is enabled, a stale TileLink memory response from a pre-`sfence.vma` bitmap read can hijack a newly enqueued bitmap check for a completely unrelated, permanently forbidden physical page and silently allow S-mode software to read forbidden memory with zero trap.

Two defects combine to defeat `L2TLB`'s `waiting_resp` / `req_mask` protection:

1. **`L2TLB` delivers flushed bitmap memory responses to `BitmapCheck` without checking `flush_latch(source)`**: When `sfence.vma` fires while a bitmap memory request is still in flight on TileLink (`waiting_resp(i) === true.B`), `L2TLB` records `flush_latch(i) := true.B` (`L2TLB.scala:741-746`), and passes `flush_latch` into `LLPTW` (`L2TLB.scala:449`) so `LLPTW` suppresses stale responses (`!io.mem.flush_latch(io.mem.resp.bits.id)`). However, `L2TLB` neither passes `flush_latch` into `BitmapCheck` nor gates `Bitmap.io.mem.resp.valid` with `!flush_latch(mem.d.bits.source)`:

```scala
// src/main/scala/xiangshan/cache/mmu/L2TLB.scala:447-455
  val llptw_out = llptw.io.out
  val llptw_mem = llptw.io.mem
  llptw_mem.flush_latch := flush_latch.take(l2tlbParams.llptwsize)
  llptw_mem.req_mask := waiting_resp.take(l2tlbParams.llptwsize)
  ptw.io.mem.mask := waiting_resp.apply(l2tlbParams.llptwsize)
  hptw.io.mem.mask := waiting_resp.apply(l2tlbParams.llptwsize + 1)
  if (HasBitmapCheck) {
    bitmap.get.io.mem.req_mask := waiting_resp.slice(MemReqWidth - (l2tlbParams.llptwsize + 2), MemReqWidth)
  }
```

```scala
// src/main/scala/xiangshan/cache/mmu/L2TLB.scala:566-569
      // mem -> bitmap
      Bitmap.io.mem.resp.valid := mem_resp_done && mem_resp_from_bitmap
      Bitmap.io.mem.resp.bits.id := DataHoldBypass(mem.d.bits.source, mem.d.valid)
      Bitmap.io.mem.resp.bits.value := DataHoldBypass(refill_data_tmp.asUInt, mem.d.valid)
```

```scala
// src/main/scala/xiangshan/cache/mmu/L2TLB.scala:740-753
  // sfence
  when (flush) {
    for (i <- 0 until MemReqWidth) {
      when (waiting_resp(i)) {
        flush_latch(i) := true.B
      }
    }
  }
  // mem -> control signal
  // waiting_resp and sfence_latch will be reset when mem_resp_done
  when (mem_resp_done) {
    waiting_resp(mem.d.bits.source) := false.B
    flush_latch(mem.d.bits.source) := false.B
  }
```

2. **`BitmapCheck` indexes `dup_vec_wait` by `resp.id - 8` without checking `entries(k).wait_id === k.U` (both on enqueue and on cache miss)**: While `waiting_resp(9) = 1` prevents new slot `1` from issuing its own memory request (`id = 9`), a new request (`VA_NEW1`) allocated in slot `1` can **coalesce** onto slot `0`'s in-flight request (`VA_NEW0`, `id = 8`), entering `state(1) = state_mem_waiting` with `entries(1).wait_id = 0` (`!= 1`). The normal `state_mem_waiting` response handler at `BitmapCheck.scala:304` properly compares `io.mem.resp.bits.id === entries(i).wait_id + 8.U`, so slot `1` ignores the stale `id = 9` reply. However, `dup_wait_resp` (enqueue bypass, `BitmapCheck.scala:175`) and `cm_dup_wait_resp` (cache-miss bypass, `BitmapCheck.scala:260`) index `dup_vec_wait` directly by `resp.id - 8`:

```scala
// src/main/scala/xiangshan/cache/mmu/BitmapCheck.scala:170-184
  val dup_vec = state.indices.map(i =>
    dupBitmapPPN(req_real_ppn, entries(i).ppn)
  )
  val dup_req_fire = mem_arb.io.out.fire && dupBitmapPPN(req_real_ppn, mem_arb.io.out.bits.ppn)
  val dup_vec_wait = dup_vec.zip(is_waiting).map{case (d, w) => d && w}
  val dup_wait_resp = io.mem.resp.fire && VecInit(dup_vec_wait)(io.mem.resp.bits.id - (l2tlbParams.llptwsize + 2).U)
  val wait_id = Mux(dup_req_fire, mem_arb.io.chosen, ParallelMux(dup_vec_wait zip entries.map(_.wait_id)))

  val to_wait = Cat(dup_vec_wait).orR || dup_req_fire
  val to_mem_out = dup_wait_resp

  val enq_state_normal = MuxCase(state_addr_check, Seq(
    to_mem_out -> state_mem_out,
    to_wait -> state_mem_waiting
  ))
```

```scala
// src/main/scala/xiangshan/cache/mmu/BitmapCheck.scala:206-214
    when (to_mem_out) {
      val index = getBitmapAddr(req_real_ppn)(log2Up(l2tlbParams.blockBytes)-1, log2Up(XLEN/8))
      entries(enq_ptr).cf := bitmapdata(index)(req_real_ppn(log2Up(XLEN)-1, 0))
      val ppnPart = req_real_ppn(log2Up(XLEN)-1, log2Up(8))
      val selectedBits = bitmapdata(index).asTypeOf(Vec(XLEN/8, UInt(8.W)))(ppnPart)
      for (j <- 0 until tlbcontiguous) {
        entries(enq_ptr).cfs(j) := selectedBits(j)
      }
    }
```

```scala
// src/main/scala/xiangshan/cache/mmu/BitmapCheck.scala:255-267
      val cm_dup_vec = state.indices.map(j =>
        dupBitmapPPN(entries(i).ppn, entries(j).ppn)
      )
      val cm_dup_req_fire = mem_arb.io.out.fire && dupBitmapPPN(entries(i).ppn, mem_arb.io.out.bits.ppn)
      val cm_dup_vec_wait = cm_dup_vec.zip(is_waiting).map{case (d, w) => d && w}
      val cm_dup_wait_resp = io.mem.resp.fire && VecInit(cm_dup_vec_wait)(io.mem.resp.bits.id - (l2tlbParams.llptwsize + 2).U)
      val cm_wait_id = Mux(cm_dup_req_fire, mem_arb.io.chosen, ParallelMux(cm_dup_vec_wait zip entries.map(_.wait_id)))
      val cm_to_wait = Cat(cm_dup_vec_wait).orR || cm_dup_req_fire
      val cm_to_mem_out = cm_dup_wait_resp
      val cm_next_state_normal = MuxCase(state_mem_req, Seq(
        cm_to_mem_out -> state_mem_out,
        cm_to_wait -> state_mem_waiting
      ))
```

```scala
// src/main/scala/xiangshan/cache/mmu/BitmapCheck.scala:302-316
  when (io.mem.resp.fire) {
    state.indices.map{i =>
      when (state(i) === state_mem_waiting && io.mem.resp.bits.id === entries(i).wait_id + (l2tlbParams.llptwsize + 2).U) {
        state(i) := state_mem_out
        val index = getBitmapAddr(entries(i).ppn)(log2Up(l2tlbParams.blockBytes)-1, log2Up(XLEN/8))
        entries(i).data := bitmapdata(index)
        entries(i).cf := bitmapdata(index)(entries(i).ppn(log2Up(XLEN)-1, 0))
        val ppnPart = entries(i).ppn(log2Up(XLEN)-1, log2Up(8))
        val selectedBits = bitmapdata(index).asTypeOf(Vec(XLEN/8, UInt(8.W)))(ppnPart)
        for (j <- 0 until tlbcontiguous) {
          entries(i).cfs(j) := selectedBits(j)
        }
      }
    }
  }
```

When a third request (`VA_NEW2`, sharing `dupBitmapPPN` with `VA_NEW0`/`VA_NEW1`, whose bitmap cache line `BW_NEW` is permanently `~0ULL`) arrives on the same cycle that the stale flushed `id = 9` reply (`BW_OLD = 0`) returns from DRAM, `dup_vec_wait(9 - 8 = 1)` is `true` because follower slot `1` is in `state_mem_waiting` with matching `dupBitmapPPN`. `VA_NEW2` immediately jumps into `state_mem_out` with `cf = 0` derived from `VA_OLD`'s stale zero bitmap word, installs a valid non-faulting translation in L1 dTLB, and allows an S-mode `ld` to read forbidden memory (`0xcafebabe00000002`) without trapping.

Observed `L2TLB` / `BitmapCheck` cycle sequence on `KunminghuV2Config` (1 core, `bitmap-stale-flush-bypass.bin`):

- Cycle `7518`–`7519`: `VA_OLD` (`slot 1`, `ppn = 0x90000`) issues `io_mem_req` with `id = 9`, `addr = 0x100012000` (`BW_OLD = 0`, cold in DRAM), setting `waiting_resp_9 = 1`.
- Cycle `7520`–`7521`: single-VA `sfence.vma VA_U, x0` pulses `io_sfence_valid = 1`, setting `flush_latch_9 = 1` (while `waiting_resp_9 = 1`) and resetting `BitmapCheck` `state_0 = state_1 = state_idle (0)`.
- Cycle `7547`–`7555`: `VA_NEW0` (`ppn = 0x80800`, `slot 0`) issues `io_mem_req` (`id = 8`, `addr = 0x100010100`, `BW_NEW = ~0ULL`) at cycles `7552`–`7553`, and `VA_NEW1` (`ppn = 0x80808`, `slot 1`) coalesces onto `slot 0` (`state_0 = state_1 = state_mem_waiting (5)`, `entries_0_wait_id = 0`, `entries_1_wait_id = 0`).
- Cycle `7569`: The flushed stale `id = 9` reply (`flush_latch_9 = 1`, `io_mem_resp_valid = 1`, `io_mem_resp_bits_id = 9`, `io_mem_resp_bits_value = 0`) arrives on the same cycle `VA_NEW2` (`vpn = 0x40070`, `ppn = 0x80810`) asserts `io_req_valid = 1`. `dup_wait_resp` indexes `dup_vec_wait(1)` (`true`) despite `entries_1_wait_id = 0 != 1`.
- Cycle `7570`: `VA_NEW2` (`slot 2`) transitions straight to `state_mem_out (6)` with `entries_2_cf = 0` and drives `io_resp_valid = 1, io_resp_bits_cf = 0`—17 cycles before the real `id = 8` reply (`BW_NEW = all 1s`) arrives at cycle `7587`. The subsequent S-mode load to `VA_NEW2` (`0x40070000`) completes with zero trap and returns `0xcafebabe00000002`.

### Expected behavior

Flushed bitmap memory responses (`flush_latch(mem.d.bits.source) === true.B`) must not be forwarded to `BitmapCheck`, and `dup_wait_resp` / `cm_dup_wait_resp` must only match a waiting owner entry whose `wait_id` equals the responding source slot (or match `entries(k).wait_id + (llptwsize + 2).U === io.mem.resp.bits.id` across `dup_vec_wait`). Every S-mode load to `VA_NEW2..5` must trap with Load Access Fault (`mcause = 5`), and all images exit at `pass` with `HIT GOOD TRAP`.

### Environment

- XiangShan: `kunminghu-v2` `f2145ad6dd` (confirmed unfixed on live `kunminghu-v2` HEAD `a959ea7f33`), `KunminghuV2Config`, 1 core, Verilator emu (default and `STOP_COND=0`), with and without NEMU difftest (`CONFIG_RV_MBMC=y` for `--diff`).
- Build commands:
  ```bash
  # 1-core default (assertions enabled)
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst

  # 1-core STOP_COND=0
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst STOP_COND=0
  ```

### To Reproduce

[mmu-bitmap-stale-flush-resp-bypass.zip](https://github.com/user-attachments/files/36838481/mmu-bitmap-stale-flush-resp-bypass.zip)

Attachment: `mmu-bitmap-stale-flush-resp-bypass.zip`. It contains a self-contained RV64GC+Zicbop Sv39 + Bitmap Check reproducer (`bitmap-stale-flush-bypass.S`), `link.ld`, three compiled `.bin` images (positive case plus two controls), `build.sh` (rebuilds all three images with LLVM and checks `SHA256SUMS`), `SHA256SUMS`, and a short README.

```bash
unzip mmu-bitmap-stale-flush-resp-bypass.zip -d repro && cd repro
sh build.sh

./build/emu -i bitmap-stale-flush-bypass.bin --no-diff        -C 30000
./build/emu -i bitmap-stale-flush-bypass.bin --diff <nemu-so> -C 30000
./build/emu -i control-old-bitmap-denied.bin --diff <nemu-so> -C 30000
./build/emu -i control-no-stale-inflight.bin --diff <nemu-so> -C 30000
```

| Image | 1-core default & `STOP_COND=0` (`--no-diff`) | 1-core default & `STOP_COND=0` (`--diff`, NEMU `CONFIG_RV_MBMC=y`) |
|---|---|---|
| `bitmap-stale-flush-bypass.bin` | `rc=1`, UART `BM H=0000000000000001 V=cafebabe00000002`, `Core 0: HIT BAD TRAP at pc = 0x80000584` (`fail_bypass`), `instrCnt = 6,197`, `cycleCnt = 10,699`, `0` assertions | `rc=1`, `t1 different at pc = 0x0080000454, right = 0x0, wrong = 0xcafebabe00000002` (`right: mcause = 0x5, mepc = 0x800004c8, mtval = 0x40070000` vs `wrong: mcause = 0x0`), `Core 0: ABORT`, `instrCnt = 5,681`, `cycleCnt = 7,853`, `0` assertions |
| `control-old-bitmap-denied.bin` | `rc=0`, UART `BM H=0000000000000000 V=0000000000000000`, `Core 0: HIT GOOD TRAP at pc = 0x800005a8` (`pass`), `instrCnt = 6,258`, `cycleCnt = 11,155`, `0` assertions | `rc=0`, UART `BM H=0000000000000000 V=0000000000000000`, `Core 0: HIT GOOD TRAP at pc = 0x800005a8` (`pass`), `instrCnt = 6,258`, `cycleCnt = 11,155`, `0` assertions |
| `control-no-stale-inflight.bin` | `rc=0`, UART `BM H=0000000000000000 V=0000000000000000`, `Core 0: HIT GOOD TRAP at pc = 0x80000574` (`pass`), `instrCnt = 6,245`, `cycleCnt = 11,177`, `0` assertions | `rc=0`, UART `BM H=0000000000000000 V=0000000000000000`, `Core 0: HIT GOOD TRAP at pc = 0x80000574` (`pass`), `instrCnt = 6,245`, `cycleCnt = 11,177`, `0` assertions |

### Additional context

_No response_
