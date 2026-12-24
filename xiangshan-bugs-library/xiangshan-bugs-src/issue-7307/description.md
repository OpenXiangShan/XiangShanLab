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

Under Sv39 + Sv39x4 two-stage translation with Svinval enabled, executing three consecutive `prefetch.i` instructions (`V_norm1 = 0x400f0000`, `V_gpf = 0x400f1000` with G-stage `X = 0`, `V_norm2 = 0x400f0040`) immediately followed by `sinval.vma zero, zero` (inside a valid `sfence.w.inval; sinval.vma; ...; sfence.inval.ir` sequence) permanently deadlocks the core with no assertion fired. Once instruction fetch advances past the prefetched region, the iTLB rejects every normal fetch miss and never issues another PTW request; the ROB drains and no further instructions commit (`EXCEEDING CYCLE/INSTR LIMIT` under `--no-diff`, 15,000-cycle stuck abort under NEMU difftest).

In `ICache.scala`, a new software `prefetch.i` unconditionally overwrites the single `softPrefetch` buffer even when a previous request has not fired into `IPrefetch`:

```scala
// src/main/scala/xiangshan/frontend/icache/ICache.scala:672-686
  when(io.softPrefetch.map(_.valid).reduce(_ || _)) {
    softPrefetchValid := true.B
    softPrefetch.fromSoftPrefetch(MuxCase(
      0.U.asTypeOf(new SoftIfetchPrefetchBundle),
      io.softPrefetch.map(req => req.valid -> req.bits)
    ))
  }.elsewhen(prefetcher.io.req.fire) {
    softPrefetchValid := false.B
  }
...
  prefetcher.io.req.valid                 := softPrefetchValid || io.ftqPrefetch.req.valid
  prefetcher.io.req.bits                  := Mux(softPrefetchValid, softPrefetch, ftqPrefetch)
```

In `IPrefetch.scala`, `toITLB(i).valid` is driven directly by `s0_valid` without gating on `s0_can_go`, so a stalled `s0` request is still presented to the iTLB before being overwritten in `ICache.scala`:

```scala
// src/main/scala/xiangshan/frontend/icache/IPrefetch.scala:113-116
  private val s0_can_go = s1_ready && toITLB(0).ready && toITLB(1).ready && toMeta.ready
  io.req.ready := s0_can_go

  s0_fire := s0_valid && s0_can_go && !s0_flush
```

```scala
// src/main/scala/xiangshan/frontend/icache/IPrefetch.scala:173-176
  (0 until PortNumber).foreach { i =>
    val vaddr = Mux(s1_need_itlb(i), s1_req_vaddr(i), s0_req_vaddr(i))
    toITLB(i).valid               := s1_need_itlb(i) || (s0_valid && (if (i == 0) true.B else s0_doubleline))
    toITLB(i).bits                := DontCare
```

While `V_norm1` occupies `IPrefetch` stage 1 (`s0_can_go = 0`), `V_gpf` is leaked into iTLB port 0 and then overwritten in `softPrefetch` by `V_norm2`. Because `V_gpf` hits a warmed G-stage `X = 0` entry (`hasGpf = 1`), the iTLB latches `need_gpa := true.B`, `need_gpa_vpn := 0x400f1`, `resp_gpa_refill := false.B`, and issues a `getGpa` PTW request.

Next, `sinval.vma zero, zero` commits. In `DecodeUnit.scala`, `SINVAL_VMA` does not set `flushPipe`:

```scala
// src/main/scala/xiangshan/backend/decode/DecodeUnit.scala:448-460
    SINVAL_VMA        -> XSDecode(SrcType.reg, SrcType.reg, SrcType.X, FuType.fence, FenceOpType.sfence, SelImm.X, noSpec = T, blockBack = T),
...
    SFENCE_W_INVAL    -> XSDecode(SrcType.DC, SrcType.DC, SrcType.X, FuType.fence, FenceOpType.nofence, SelImm.X, noSpec = T, blockBack = T),
...
    SFENCE_INVAL_IR   -> XSDecode(SrcType.DC, SrcType.DC, SrcType.X, FuType.fence, FenceOpType.nofence, SelImm.X, noSpec = T, blockBack = T, flushPipe = T)
```

`sinval.vma` asserts `flush_mmu = 1` with `flush_pipe = 0`, flushing the in-flight `getGpa` PTW request in L2TLB / `PTWFilter`. However, `TLB.scala` only clears `need_gpa` on `isitlb && flush_pipe(i)` (not `flush_mmu`):

```scala
// src/main/scala/xiangshan/cache/mmu/TLB.scala:337-345
    when (
      (!isitlb && need_gpa_robidx_valid && need_gpa_robidx.needFlush(redirect)) ||
      (isitlb && flush_pipe(i)) || need_clear_need_gpa || need_gpa_count_full || entries.io.multiHit
    ) {
      need_gpa := false.B
      need_gpa_state_clear_vec(i) := true.B
      resp_gpa_refill := false.B
      need_gpa_vpn := 0.U
      need_gpa_robidx_valid := false.B
```

With `need_gpa = 1` and `resp_gpa_refill = 0` orphaned in iTLB and `V_gpf` no longer queued in `IPrefetch`, every subsequent normal instruction-fetch miss hits the `need_gpa && !need_gpa_req_match && !resp_gpa_refill` branch and is forced to replay without issuing a PTW request:

```scala
// src/main/scala/xiangshan/cache/mmu/TLB.scala:599-609
    when (req_out_v(idx) && missVec(idx)) {
      // NOTE: for an miss tlb request: either send a ptw request, or ask for a replay
      when (ptw_just_back || ptw_already_back || need_replay(idx)) {
        io.tlbreplay(idx) := true.B;
      } .elsewhen (need_gpa && !need_gpa_req_match && !resp_gpa_refill) {
        // not send any unrelated ptw request when l1tlb is in need_gpa state
        io.tlbreplay(idx) := true.B;
      } .otherwise {
        io.ptw.req(idx).valid := true.B;
      }
    }
```

Fetch stalls permanently before reaching `sfence.inval.ir`, deadlocking the core.

### Expected behavior

The valid Svinval sequence with `prefetch.i` hints completes without deadlocking: the core executes through the sled, reaches `sfence.inval.ir`, prints `PASS`, and exits with `HIT GOOD TRAP`.

### Environment

- XiangShan: kunminghu-v2 `f2145ad6dd`, `KunminghuV2Config`, 1 core, Verilator emu, with and without NEMU difftest.
- Build command:
  ```bash
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst
  ```

### To Reproduce

[itlb-sinval-prefetchi-need-gpa-deadlock.zip](https://github.com/user-attachments/files/36614537/itlb-sinval-prefetchi-need-gpa-deadlock.zip)

Attachment: `itlb-sinval-prefetchi-need-gpa-deadlock.zip`. It contains `sinval-prefetchi-deadlock.S`, `link.ld`, `sinval-prefetchi-deadlock.bin`, two controls (`control-sfence.bin` replacing `sinval.vma` with `sfence.vma`, and `control-no-gpf.bin` setting `X = 1` on `VA_VGPF`'s G-stage PTE), `build.sh` (rebuilds all three images and checks `SHA256SUMS`), and a short README.

In VS-mode, the program warms `VA_VGPF` (`0x400f1000`, G-stage `X = 0`) into the iTLB, evicts the page-table cache lines, then executes `sfence.w.inval`, three back-to-back `prefetch.i` (`0x400f0000`, `0x400f1000`, `0x400f0040`), `sinval.vma zero, zero`, a 900-instruction `addi` sled, and a jump to `0x400d0000` (`sfence.inval.ir; ecall`).

```bash
./build/emu -i sinval-prefetchi-deadlock.bin --no-diff -C 30000
./build/emu -i sinval-prefetchi-deadlock.bin --diff <nemu-so> -C 30000
./build/emu -i control-sfence.bin            --diff <nemu-so> -C 30000
./build/emu -i control-no-gpf.bin            --diff <nemu-so> -C 30000
```

| Image | Mode | Result |
|---|---|---|
| `sinval-prefetchi-deadlock.bin` | `--no-diff` | `Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x400c02fc`, `instrCnt = 14,544, cycleCnt = 30,000` |
| `sinval-prefetchi-deadlock.bin` | NEMU difftest | `No instruction of core 0 commits for 15000 cycles, maybe get stuck`; `s8 different at pc = 0x00400c02fc, right = 0x000000000000015a, wrong = 0x0000000000000159`; `Core 0: ABORT at pc = 0x400c02fc`, `instrCnt = 14,544, cycleCnt = 25,354` |
| `control-sfence.bin` | `--no-diff` & NEMU difftest | `PASS`; `Core 0: HIT GOOD TRAP at pc = 0x80000314`, `instrCnt = 15,166, cycleCnt = 11,469` |
| `control-no-gpf.bin` | `--no-diff` & NEMU difftest | `PASS`; `Core 0: HIT GOOD TRAP at pc = 0x80000314`, `instrCnt = 15,166, cycleCnt = 11,373` |

### Additional context

_No response_
