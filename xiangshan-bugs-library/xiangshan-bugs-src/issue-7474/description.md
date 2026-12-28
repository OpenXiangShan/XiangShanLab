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

Under Sv39 + Sv39x4 two-stage translation in VS-mode, a software `prefetch.i` targeting a page whose G-stage PTE is valid but non-executable (`V=1, R=1, X=0`, so `instrGpf = 1`) can permanently lock `inner_itlb.need_gpa = 1` with an empty `PTWFilter` and deadlock all subsequent instruction fetch.

#### Root cause

1. **`IPrefetchPipe` stage 0 issues an iTLB lookup without checking `toMeta.ready` or `!s0_flush`** (`s0_fire`):

```scala
// src/main/scala/xiangshan/frontend/icache/IPrefetch.scala:113-116
  private val s0_can_go = s1_ready && toITLB(0).ready && toITLB(1).ready && toMeta.ready
  io.req.ready := s0_can_go

  s0_fire := s0_valid && s0_can_go && !s0_flush
```

```scala
// src/main/scala/xiangshan/frontend/icache/IPrefetch.scala:173-176
  (0 until PortNumber).foreach { i =>
    val vaddr        = Mux(s1_need_itlb(i), s1_req_vaddr(i), s0_req_vaddr(i))
    val s0_need_itlb = s0_valid && s1_ready && (if (i == 0) true.B else s0_doubleline)
    toITLB(i).valid               := s1_need_itlb(i) || s0_need_itlb
```

2. **Meta-array write collision + single-entry `softPrefetch` overwrite**: when an ICache MSHR refill writes a tag, `ICacheMetaArray` deasserts `io.read.ready` (`ICache.scala:322`), blocking `s0_fire` even when `s1_ready = 1`. A pending software `prefetch.i` (`A`) still queries `inner_itlb`, and can be overwritten on the same cycle in `ICache.softPrefetch` by a following `prefetch.i` (`H`):

```scala
// src/main/scala/xiangshan/frontend/icache/ICache.scala:672-680
  when(io.softPrefetch.map(_.valid).reduce(_ || _)) {
    softPrefetchValid := true.B
    softPrefetch.fromSoftPrefetch(MuxCase(
      0.U.asTypeOf(new SoftIfetchPrefetchBundle),
      io.softPrefetch.map(req => req.valid -> req.bits)
    ))
  }.elsewhen(prefetcher.io.req.fire) {
    softPrefetchValid := false.B
  }
```

3. **Collision with an in-flight `getGpa` response permanently locks `need_gpa = 1`**: an earlier `prefetch.i` (`A`) cleared by a branch redirect leaves `A` resident in `TLBFA` and its `getGpa` PTW walk in flight (`PTWFilter.flush` ignores branch redirects, `Repeater.scala:469`). If that orphaned `ptw.resp(A)` returns on the cycle immediately after the unaccepted lookup:
   - `req_out(0)` (`A`) latches `need_gpa <= 1`, `need_gpa_vpn <= A`, `resp_gpa_refill <= 0` (`TLB.scala:346-365`);
   - `ptw_just_back = 1` suppresses the new `io.ptw.req(0).valid` (`TLB.scala:589-608`);
   - `req_in(0)` has already changed to `H != A`, so `p_hit_fast = 0` (`TLB.scala:731`) and `need_clear_need_gpa` stays `0`.

```scala
// src/main/scala/xiangshan/cache/mmu/TLB.scala:599-608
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

With `need_gpa = 1`, `resp_gpa_refill = 0`, and `PTWFilter` empty (`need_gpa_count` at `TLB.scala:113-115` never increments), the next cold page (`C`) entering stage 1 hits `io.tlbreplay = 1` every cycle, stalls `s1_ready = 0`, and permanently deadlocks instruction fetch.

#### Waveform trace

From `fetch_needgpa_pos.bin` on `kunminghu-v2` (`b9764a8139`):

- `t = 84909..84912`: `prefetch.i 0xc000c000` (`A`) enters stage 1, enqueues `(A, getGpa = 1)` into `PTWFilter`, and latches `need_gpa = 1`.
- `t = 84913..84914`: Mispredicted branch asserts `io_flush = 1`, clearing stage 1 and `need_gpa = 0` while `A` stays in `TLBFA` and `(A, getGpa = 1)` remains in flight.
- `t = 84947`: `A` in `ICache.softPrefetch` queries iTLB (`s1_ready = 1`, `s0_need_itlb = 1`) while `io_metaRead_toIMeta_ready = 0` holds `s0_fire = 0`; on the same cycle, `prefetch.i 0x80021840` overwrites `ICache.softPrefetch`.
- `t = 84948`: `req_out(0) = 0xc000c000` latches `need_gpa <= 1, resp_gpa_refill <= 0`; the orphaned `ptw.resp(A)` sets `ptw_just_back = 1` (`io_ptw_req_0_valid = 0`); `req_in(0) = 0x80021840 != A` keeps `p_hit_fast = 0` and `need_clear_need_gpa = 0`.
- `t = 84952..150000`: Cold page `C` (`0x14000c000`) enters stage 1, replays forever (`need_gpa = 1, resp_gpa_refill = 0`), stalls `s1_ready = 0`, and stops retirement at `instrCnt = 102643` (> 65,000 consecutive zero-commit cycles).


### Expected behavior

An unaccepted stage-0 `prefetch.i` should not leave `inner_itlb.need_gpa` permanently locked. Executing `fetch_needgpa_pos.bin` should complete with `HIT GOOD TRAP`, matching `fetch_needgpa_ctrl.bin`.

### Environment

- XiangShan: `kunminghu-v2` `b9764a813920b83b3e93794ea1b592835b3adad9` (`difftest` `9c8bd2b004`, `ready-to-run` `d7c4ecac0f`), `KunminghuV2Config`, 1 core, Verilator 5.052 (`clang++` 21.1.8).
- Build command:
  ```bash
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst
  ```

### To Reproduce

[frontend-iprefetch-softprefetch-need-gpa-deadlock.zip](https://github.com/user-attachments/files/36893872/frontend-iprefetch-softprefetch-need-gpa-deadlock.zip)

Attachment: `frontend-iprefetch-softprefetch-need-gpa-deadlock.zip` (`repro.S`, `link.ld`, `build.sh`, `README.md`, `SHA256SUMS`, `fetch_needgpa_pos.bin`, `fetch_needgpa_ctrl.bin`).

Both images configure Sv39 over Sv39x4 in M-mode and run the same sequence in VS-mode; the only difference is `g_root[3]` for page `A` (`0xc000_0000`): `0x200000d3` (`X=0`) in `fetch_needgpa_pos.bin` vs `0x200000df` (`X=1`) in `fetch_needgpa_ctrl.bin`.

```bash
./build/emu -i fetch_needgpa_pos.bin -C 150000 --diff ./ready-to-run/riscv64-nemu-interpreter-so --stuck-check=5000
./build/emu -i fetch_needgpa_pos.bin -C 150000 --no-diff
./build/emu -i fetch_needgpa_ctrl.bin -C 200000 --diff ./ready-to-run/riscv64-nemu-interpreter-so --stuck-check=5000
```

| Image | `g_root[3]` | Mode | Result |
|---|---|---|---|
| `fetch_needgpa_pos.bin` | `0x200000d3` (`X=0`) | `--diff` (NEMU) `--stuck-check=5000` | **Deadlock**: `Stuck check failed for core 0: instrCnt = 102643 at cycleCnt = 90000`, `Core 0: ABORT at pc = 0x80003cdc` |
| `fetch_needgpa_pos.bin` | `0x200000d3` (`X=0`) | `--no-diff -C 150000` | **Deadlock**: `EXCEEDING CYCLE/INSTR LIMIT at pc = 0x80003cdc`, `instrCnt = 102643, cycleCnt = 150000` |
| `fetch_needgpa_ctrl.bin` | `0x200000df` (`X=1`) | `--diff` (NEMU) `--stuck-check=5000` | **Pass**: `Core 0: HIT GOOD TRAP at pc = 0x80003b68`, `instrCnt = 240308, cycleCnt = 168377` |

### Additional context

_No response_
