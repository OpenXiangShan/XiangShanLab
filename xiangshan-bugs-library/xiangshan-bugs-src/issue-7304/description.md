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

In a 2-core SMP run, when a line with an in-flight BtoT upgrade in `MissQueue` is invalidated by a remote `Probe(toN)` and a different line refills that same way and starts another BtoT upgrade, four BtoT entries can coexist in the same 4-way L1D set. When the invalidated entry later takes the BtoT-eviction retry path, `io.btot_ways_for_set` becomes `4'hf` and `PriorityEncoderOH(~io.btot_ways_for_set)` returns `4'h0`. A non-BtoT store miss in the same set then latches `req.occupy_way = 4'h0`, writes tag/meta/data with `way_en = 4'h0` while still completing the store, and silently drops the committed store data (`Refill test failed!` in NEMU difftest and a self-check failure reading the stale value from L2).

`MissQueue` computes `io.btot_ways_for_set` and the per-set BtoT occupancy limit by bitwise-ORing each entry's `occupy_way` mask rather than counting valid BtoT entries:

```scala
// src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala:1268-1284
  val btot_evict_set_hit = entries.map(e => e.io.req_isBtoT && e.io.req_vaddr.valid && addr_to_dcache_set(e.io.req_vaddr.bits) === io.evict_set) ++
    Seq(miss_req_pipe_reg.evict_set_match(io.evict_set))
  val btot_occupy_ways = entries.map(e => e.io.occupy_way) ++ Seq(miss_req_pipe_reg.req.occupy_way)
  io.btot_ways_for_set := btot_evict_set_hit.zip(btot_occupy_ways).map {
    case (hit, way) => Fill(nWays, hit) & way
  }.reduce(_|_)
...
    val occupy_ways = occupy_set_hits.zip(btot_occupy_ways).map {
      case (hit, way) => Fill(nWays, hit) & way
    }.reduce(_|_)
    io.occupy_fail(i) := PopCount(occupy_ways) > (nWays-2).U
```

When a remote `Probe(toN)` invalidates the way held by an in-flight BtoT entry (before `w_grantfirst`, so `io.probe.block` does not block it), the entry retains `req.isBtoT = true` and its original `req.occupy_way`. After a new line refills into that now-invalid way and allocates a second BtoT entry with the same `occupy_way` bit, both entries collapse to a single set bit in `io.btot_ways_for_set`. `PopCount(occupy_ways)` undercounts the in-flight BtoT entries in that set and admits a third and fourth BtoT entry (3 bits set, 4 valid BtoT entries).

When the invalidated BtoT entry later enters `MainPipe` s2 and hits `s2_can_go_to_mq_evict_fail`, `MainPipe` sends `PriorityEncoderOH(~io.btot_ways_for_set)` as `s2_next_evict_way`, and `MissQueue` latches it into `req.occupy_way`:

```scala
// src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala:1047-1051
  io.mainpipe_info.s2_valid := s2_valid && s2_req.miss
  io.mainpipe_info.s2_miss_id := s2_req.miss_id
  io.mainpipe_info.s2_replay_to_mq := s2_can_go_to_mq_no_data
  io.mainpipe_info.s2_evict_BtoT_way := s2_can_go_to_mq_evict_fail
  io.mainpipe_info.s2_next_evict_way := PriorityEncoderOH(~io.btot_ways_for_set)
```

```scala
// src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala:706-715
  when (io.main_pipe_replay || io.main_pipe_evict_BtoT_way) {
    s_mainpipe_req := false.B
  }
  when (io.main_pipe_replay) {
    evict_BtoT_way := false.B
  } .elsewhen (io.main_pipe_evict_BtoT_way) {
    evict_BtoT_way := true.B
    req.occupy_way := io.main_pipe_next_evict_way
  }
  XSError(req_valid && req.isBtoT && io.main_pipe_evict_BtoT_way, "BtoT request will never evict a way")
```

Updating the invalidated entry to the sole remaining bit sets `io.btot_ways_for_set` to `4'hf`, so `PriorityEncoderOH(~io.btot_ways_for_set)` becomes `4'h0`. A non-BtoT store miss (`entries_0`) in the same set then hits `s2_evict_BtoT_way` and latches `req.occupy_way := 4'h0` with `evict_BtoT_way := true.B`. On its retry, `MainPipe` takes `s1_req.occupy_way` as `s1_repl_way_en` and forwards `s3_way_en = 4'h0` to all array write ports:

```scala
// src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala:375-384
  val s1_repl_way_en = WireInit(0.U(nWays.W))
  s1_repl_way_en := Mux(
    GatedValidRegNext(s0_fire),
    Mux(
      io.pseudo_error.valid && s1_has_real_tag_eq_way,
      s1_real_tag_match_way,
      Mux(s1_req.miss_fail_cause_evict_btot, s1_req.occupy_way, UIntToOH(io.replace_way.way)
    )),
    RegEnable(s1_repl_way_en, s1_valid)
  )
```

```scala
// src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala:807-811
  for (i <- 0 until DCacheBanks) {
    io.data_write_dup(i).valid := s3_valid && s3_update_data_cango && update_data
    io.data_write_dup(i).bits.way_en := s3_way_en
    io.data_write_dup(i).bits.addr := s3_req.vaddr
  }
```

```scala
// src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala:906-909
  io.meta_write.valid := s3_fire && update_meta
  io.meta_write.bits.idx := s3_idx
  io.meta_write.bits.way_en := s3_way_en
  io.meta_write.bits.meta.coh := new_coh
```

```scala
// src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala:944-947
  io.tag_write.valid := s3_fire && s3_req.miss
  io.tag_write.bits.idx := s3_idx
  io.tag_write.bits.way_en := s3_way_en
  io.tag_write.bits.tag := get_tag(s3_req.addr)
```

Because `s3_way_en` is `4'h0`, the tag, meta, and data writes are no-ops, yet the store miss completes and releases its `MissQueue` entry. A subsequent load to that address misses in L1D and reads the old value (`0x1111222233334444`) from L2 instead of the stored value (`0x5a5a5a5a5a5a5a5a`).

Key cycles observed in `btot-lost-store.bin`:

| Cycle | Observation |
|---|---|
| 8936 – 8937 | `entries_1` allocates BtoT for `0x8500c800` with `req_isBtoT = 1`, `req_occupy_way = 0x8` |
| 8941 – 8948 | `Probe(toN)` hits way 3 (`0x8`), sets meta to `Nothing`; `entries_1` keeps `req_isBtoT = 1`, `req_occupy_way = 0x8` |
| 8951 | `0x85010800` refills into way 3 (`Branch`) |
| 8974 – 8983 | `entries_2` (`0x85010800`, `0x8`), `entries_3` (`0x85000800`, `0x1`), and `entries_4` (`0x85008800`, `0x2`) allocate BtoT; `btot_ways_for_set = 0xb` |
| 9022 – 9023 | `entries_1` hits `s2_evict_BtoT_way = 1`, latches `req_occupy_way = 0x4`; `btot_ways_for_set` becomes `0xf` and `s2_next_evict_way` becomes `0x0` |
| 9025 – 9026 | `entries_0` (`0x85014800`, non-BtoT store) hits `s2_evict_BtoT_way = 1`, latches `req_occupy_way = 0x0` |
| 9027 – 9029 | `entries_0` retries through s1–s3 with `way_en = 0x0` on tag/meta/data write ports and completes |
| 9191 | Subsequent `ld` from `0x85014800` misses in L1D and reads stale `0x1111222233334444` from L2 |

### Expected behavior

At most three BtoT entries occupy ways of a 4-way set, `s2_next_evict_way` is never `0`, and Core 0's committed store of `0x5a5a5a5a5a5a5a5a` to `0x85014800` is read back intact without firing any assertion.


### Environment


- XiangShan: kunminghu-v2 `f2145ad6dd`, `KunminghuV2Config`, 2 cores, Verilator emu, with and without NEMU difftest.
- Build command (default, assertion halts at cycle 9,023):
  ```bash
  make emu CONFIG=KunminghuV2Config NUM_CORES=2 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst EMU_TRACE_ALL=1 EMU_OPTIMIZE="-O3 -fno-table"
  ```
- Build command (`STOP_COND=0`, continues past the `MissQueue` assertion to observe the dropped store):
  ```bash
  make emu CONFIG=KunminghuV2Config NUM_CORES=2 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst EMU_TRACE_ALL=1 EMU_OPTIMIZE="-O3 -fno-table" STOP_COND=0
  ```

### To Reproduce

[dcache-btot-zero-onehot.zip](https://github.com/user-attachments/files/36613735/dcache-btot-zero-onehot.zip)

Attachment: `dcache-btot-zero-onehot.zip`. It contains `btot-lost-store.S`, `link.ld`, `btot-lost-store.bin`, the control `control-noprobe.bin` (Core 1 omits the `amoswap.d` that probes `0x8500c800`), `build.sh` (rebuilds both images and checks `SHA256SUMS`), and a short README.

Core 0 maps six lines to L1D set `0x20` (`0x85000800` .. `0x85014800`, stride `0x4000`), initializes `0x85014800` to `0x1111222233334444`, issues concurrent BtoT upgrades and a non-BtoT store of `0x5a5a5a5a5a5a5a5a` to `0x85014800` while Core 1 probes `0x8500c800` to `Nothing`, then evicts and reloads `0x85014800`. If the reload does not return `0x5a5a5a5a5a5a5a5a`, Core 0 traps at `lost_store_trap` (`0x80000570`, `HIT BAD TRAP`); otherwise it exits at `done0` (`0x8000052c`, `HIT GOOD TRAP`).

Build images (or run `sh build.sh`):

```bash
clang --target=riscv64-unknown-elf -march=rv64gcv_zicboz -mabi=lp64d -mno-relax -c btot-lost-store.S -o btot-lost-store.o
riscv64-unknown-linux-gnu-ld -T link.ld btot-lost-store.o -o btot-lost-store.elf
riscv64-unknown-linux-gnu-objcopy -O binary --only-section=.text.init btot-lost-store.elf btot-lost-store.bin

clang --target=riscv64-unknown-elf -march=rv64gcv_zicboz -mabi=lp64d -mno-relax -DCONTROL_NOPROBE -c btot-lost-store.S -o control-noprobe.o
riscv64-unknown-linux-gnu-ld -T link.ld control-noprobe.o -o control-noprobe.elf
riscv64-unknown-linux-gnu-objcopy -O binary --only-section=.text.init control-noprobe.elf control-noprobe.bin
```

Run:

```bash
./build/emu -i btot-lost-store.bin --no-diff -C 15000
./build/emu -i btot-lost-store.bin --diff <nemu-dual-so> -C 15000
./build/emu -i control-noprobe.bin --diff <nemu-dual-so> -C 15000
```

| Image | Build / Mode | Result |
|---|---|---|
| `btot-lost-store.bin` | Default build, `--no-diff` & NEMU difftest | `Assertion failed at .../MissEntry.sv:522`; `[ERROR][time=9027] ...missQueue.entries_1: BtoT request will never evict a way`; `Core 0: ABORT at pc = 0x8000036c`, `instrCnt = 9,261, cycleCnt = 9,023` |
| `btot-lost-store.bin` | `STOP_COND=0`, `--no-diff` | Logs the same `MissQueue` error and continues; `Core 0: HIT BAD TRAP at pc = 0x80000570`, `instrCnt = 9,292, cycleCnt = 9,268` |
| `btot-lost-store.bin` | `STOP_COND=0`, NEMU difftest | Logs the same `MissQueue` error; `cacheid=1,mask=ff,realpaddr=0x85014820: Refill test failed! addr: 85014800 Gold: 5a5a5a5a5a5a5a5a... Core: 1111222233334444...`; `Core 0: HIT BAD TRAP at pc = 0x80000570`, `cycleCnt = 9,268` |
| `control-noprobe.bin` | Default & `STOP_COND=0`, `--no-diff` & NEMU difftest | No assertion or difftest error; `Core 0: HIT GOOD TRAP at pc = 0x8000052c`, `instrCnt = 9,293, cycleCnt = 9,265` |

### Additional context

`kunminghu-v3` retains the same bitwise-OR `btot_ways_for_set`, `PriorityEncoderOH(~io.btot_ways_for_set)`, and `req.occupy_way` latch path (along with the `BtoT grow permission, but all ways are BtoT` check in `MainPipe.scala`).
