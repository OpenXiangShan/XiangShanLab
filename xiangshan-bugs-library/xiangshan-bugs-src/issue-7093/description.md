### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue. 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant. 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the default branch. 我已经使用默认分支最新的 commit 复现了问题。
- [x] If this report was generated with AI assistance (otherwise leave unchecked), I have verified the correctness of its content. 如果这是由 AI 生成的（否则请不要勾选），我已经验证了内容的正确性。

### Branch

kunminghu-v2

### Describe the bug

An `amoadd.d` that misses in the DCache with a Branch-to-Trunk (BtoT) upgrade can execute twice. Difftest stops with `atomic instr mismatch goldenMem, mem: 0x0, t: 0x1`: the AMO returns the value written by its own first execution.

When the AMO's refill request is in MainPipe s2 and the set already has more than `nWays-2` BtoT ways, `s2_grow_perm_fail` is set and a replay response is sent to AtomicsUnit. The condition uses `s2_req.isAMO`, which checks only the source, so it also holds for the refill request that the MissQueue sends for the AMO:

```scala
// src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala:80
  def isAMO: Bool = source === AMO_SOURCE.U
```

```scala
// src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala:466-467
  val s2_has_more_then_3_ways_BtoT = PopCount(io.btot_ways_for_set) > (nWays-2).U
  val s2_grow_perm_fail = s2_has_more_then_3_ways_BtoT && s2_grow_perm
```

```scala
// src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala:897-898
  val atomic_replay_resp_valid = s2_valid && (s2_can_go_to_mq && replay || s2_grow_perm_fail) && s2_req.isAMO
  val atomic_hit_resp_valid = s3_valid && (s3_amo_can_go || s3_miss_can_go && s3_req.isAMO)
```

The same refill request still goes to s3 when the refill data is valid, performs the AMO there and sends the hit response (`atomic_hit_resp_valid` above):

```scala
// src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala:479-485
  val s2_can_go_to_s3 = (s2_sc || s2_req.replace || s2_req.probe ||
    Mux(
      s2_req.miss,
      io.refill_info.valid && !s2_replace_block,
      (s2_req.isStore || s2_req.isAMO) && s2_hit
    )
  ) && s3_ready
```

AtomicsUnit takes the replay and returns to `s_cache_req`. It uses DCache responses only in `s_cache_resp`, so the hit response of the first execution is ignored and the request is sent again:

```scala
// src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala:357-361
    when (io.dcache.resp.fire) {
      when (io.dcache.resp.bits.miss) {
        when (io.dcache.resp.bits.replay) {
          state := s_cache_req
        }
```

The re-sent request executes the AMO a second time, and its response carries the value written by the first execution.

### Expected behavior

Each AMO executes once. A refill request that continues to s3 does not also send a replay response.

### Environment

- XiangShan: kunminghu-v2 `3624cdcaa6`, KunminghuV2Config, 1 core, Verilator emu, difftest with NEMU.

### To Reproduce

[amo-refill-replay.zip](https://github.com/user-attachments/files/35603876/amo-refill-replay.zip)

Attachment: `amo-refill-replay.zip`. It contains `amo-refill-replay.S`, `amo-refill-replay.bin`, the control `amo-control.bin` (`-DCONTROL`: `prefetch.r` instead of `prefetch.w`, so no other BtoT miss is pending in the set), `build.sh` (rebuilds the images with LLVM and checks `SHA256SUMS`), and a short README.

For 64 DCache sets, the program makes lines A, B, C of the set Branch in the DCache (stored as code, then fetched), fills the L2 set of B and C with eight `prefetch.r`, issues `prefetch.w` to B and C, and then `amoadd.d` 1 to A+8. It checks that the AMO returns 0 and memory then holds 1, and traps with `a0` = number of failed checks.

```bash
./build/emu -i amo-refill-replay.bin -C 600000
./build/emu -i amo-control.bin       -C 600000
./build/emu -i amo-refill-replay.bin --no-diff -C 600000
```

| Image | Result |
|---|---|
| `amo-refill-replay.bin` | `atomic instr mismatch goldenMem, mem: 0x0, t: 0x1, op: 0xf, addr: 0x808000c8`, `ABORT` at pc `0x80000160` (cycle 15352). With `--no-diff`: `HIT BAD TRAP` at pc `0x800001b0` |
| `amo-control.bin` | `HIT GOOD TRAP` at pc `0x800001b0` (with and without difftest) |

### Additional context

The same case for sbuffer requests was fixed in #4720, which made the store replay response use `s2_isStore`. The atomic replay response still uses `s2_req.isAMO`.
