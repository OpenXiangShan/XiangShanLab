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

When `smblockctl[7]` (`UNCACHE_WRITE_OUTSTANDING_ENABLE`) is enabled (`1`) and two committed Non-Cacheable (`PBMT = NC`) stores `S1` (`0xaaaa5555bbbb6666`) and `S2` (`0xdeadbeefcafebabe`) target the same address `0x80200000`, `StoreQueue` deallocates `S2` as soon as `Uncache` accepts it (`idResp`), leaving `Uncache`'s load forwarding path (`ubuffer`) as the sole source of `S2` for younger NC loads. When `S1` receives its TileLink `mem_grant`, `Uncache` transitions `S1` to `waitReturn` (so `S1` still matches `isFwdOld()`) and clears `S2`'s `waitSame` bit to `0` while `S2` is still waiting to issue on TileLink (`inflight = 0, waitReturn = 0`). Because `UncacheEntryState.isFwdNew()` requires `waitSame`, `S2` matches neither `isFwdOld()` nor `isFwdNew()` on the next cycle. A younger NC load replaying via `LoadUnit` (`s1_nc_with_data`) on that cycle misses both `StoreQueue` and `S2`, forwards stale `S1` data instead of `S2`, and silently commits `a1 = 0xaaaa5555bbbb6666` instead of `0xdeadbeefcafebabe` with zero RTL assertions—immediately aborting NEMU difftest with an `a1` mismatch and failing the architectural self-check under `--no-diff` with `HIT BAD TRAP`.

First, when `io.uncacheOutstanding` (`smblockctl[7]`) is `1`, `StoreQueue` drives `ncDeqTrigger` from `ncSlaveAck` (`io.uncache.idResp.valid && io.uncache.idResp.bits.nc`), marking `completed(ncPtr) := true.B` and deallocating the NC store as soon as `Uncache` allocates an entry for it, before `S2` issues on TileLink or completes:

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:307-313
  val ncDoReq = Wire(Bool())
  val ncSlaveAck = Wire(Bool())
  val ncSlaveAckMid = Wire(UInt(uncacheIdxBits.W))
  val ncDoResp = Wire(Bool())
  val ncReadNextTrigger = Mux(io.uncacheOutstanding, ncSlaveAck, ncDoResp)
  val ncDeqTrigger = Mux(io.uncacheOutstanding, ncSlaveAck, ncDoResp)
  val ncPtr = Mux(io.uncacheOutstanding, ncSlaveAckMid, ncWaitRespPtrReg)
```

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:950-988
    is(nc_req_ack) {
      when(ncSlaveAck) {
        when(io.uncacheOutstanding) {
          ncState := nc_idle
        }.otherwise{
          ncState := nc_resp
        }
      }
    }
...
  ncSlaveAck := io.uncache.idResp.valid && io.uncache.idResp.bits.nc
  ncSlaveAckMid := io.uncache.idResp.bits.mid
...
  when (ncDeqTrigger) {
    completed(ncPtr) := true.B
  }
```

```scala
// src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:344-354
  val readyDeqVec = WireInit(VecInit((0 until EnsbufferWidth).map(i =>
    allocated(deqPtrExt(i).value) && completed(deqPtrExt(i).value)
  )))
  for (i <- 0 until EnsbufferWidth) {
    val ptr = deqPtrExt(i).value
    when(readyDeqVec.take(i + 1).reduce(_ && _)) {
      sqDeqCnt := (i + 1).U
      allocated(ptr) := false.B
      completed(ptr) := false.B
    }
  }
```

Second, in `Uncache`, when `S2` enters while older same-block store `S1` is already in flight (`canMerge2 = false`), `S2` is allocated as a separate entry with `valid = true, inflight = false, waitReturn = false, waitSame = true`:

```scala
// src/main/scala/xiangshan/cache/dcache/Uncache.scala:368-374
  }.elsewhen(e0_canAlloc && e0_fire){
    entries(e0_allocIdx).set(e0_req)
    states(e0_allocIdx).setValid(true.B)
    when(e0_allocWaitSame){
      states(e0_allocIdx).setWaitSame(true.B)
    }
  }
```

When `S1` receives `mem_grant.fire`, `states(id).updateUncacheResp()` sets `S1` to `(valid = true, inflight = false, waitReturn = true)`—so `S1.isFwdOld()` remains `true`—and simultaneously clears `waitSame := false.B` on the younger same-block entry `S2`:

```scala
// src/main/scala/xiangshan/cache/dcache/Uncache.scala:150-169
  def isValid(): Bool = valid
  def isInflight(): Bool = valid && inflight
  def isWaitReturn(): Bool = valid && waitReturn
  def isWaitSame(): Bool = valid && waitSame
  def can2Bus(): Bool = valid && !inflight && !waitSame && !waitReturn
  def can2Lsq(): Bool = valid && waitReturn
  def canMerge(): Bool = valid && !inflight
  def isFwdOld(): Bool = valid && (inflight || waitReturn)
  def isFwdNew(): Bool = valid && !inflight && !waitReturn && waitSame
...
  def updateUncacheResp(): Unit = {
    assert(inflight, "The request was not sent and a response was received")
    inflight := false.B
    waitReturn := true.B
  }
```

```scala
// src/main/scala/xiangshan/cache/dcache/Uncache.scala:463-476
  when (mem_grant.fire) {
    val id = mem_grant.bits.source
    entries(id).update(mem_grant.bits)
    states(id).updateUncacheResp()
    noPending(id) := true.B
    assert(refill_done, "Uncache response should be one beat only!")

    // remove state of wait same block
    (0 until UncacheBufferSize).map(j =>
      when(id =/= j.U && states(j).isValid() && states(j).isWaitSame() && addrMatch(entries(id), entries(j))){
        states(j).setWaitSame(false.B)
      }
    )
  }
```

Third, on the cycle immediately following `mem_grant.fire`, `S2` has `(valid = true, inflight = false, waitReturn = false, waitSame = false)`: it has not yet set `inflight` via `mem_acquire.fire`, so `isFwdOld()` is `false`, and because `isFwdNew()` requires `waitSame`, `isFwdNew()` is also `false`. Consequently, `f0_idleTagMatches` drops `S2` while `f0_flyTagMatches` still hits `S1`, and `doMerge(f1_flyData, f1_flyMask, f1_idleData, f1_idleMask)` returns `S1`'s stale data:

```scala
// src/main/scala/xiangshan/cache/dcache/Uncache.scala:524-549
    val f0_vtagMatches = sizeMap(w => addrMatch(entries(w).vaddr, forward.vaddr))
    val f0_flyTagMatches = sizeMap(w => f0_vtagMatches(w) && f0_validMask(w) && f0_fwdValid && states(w).isFwdOld())
    val f0_idleTagMatches = sizeMap(w => f0_vtagMatches(w) && f0_validMask(w) && f0_fwdValid && states(w).isFwdNew())
...
    /* f1 */
    val f1_flyTagMatches = RegEnable(f0_flyTagMatches, f0_fwdValid)
    val f1_idleTagMatches = RegEnable(f0_idleTagMatches, f0_fwdValid)
    val f1_fwdPAddr = RegEnable(forward.paddr, f0_fwdValid)
    // select
    val f1_flyMask = Mux1H(f1_flyTagMatches, f1_fwdMaskCandidates)
    val f1_flyData = Mux1H(f1_flyTagMatches, f1_fwdDataCandidates)
    val f1_idleMask = Mux1H(f1_idleTagMatches, f1_fwdMaskCandidates)
    val f1_idleData = Mux1H(f1_idleTagMatches, f1_fwdDataCandidates)
    // merge old(inflight) and new(idle)
    val (f1_fwdDataTmp, f1_fwdMaskTmp) = doMerge(f1_flyData, f1_flyMask, f1_idleData, f1_idleMask)
    val f1_fwdMask = shiftMaskToHigh(f1_fwdPAddr, f1_fwdMaskTmp).asTypeOf(Vec(VDataBytes, Bool()))
    val f1_fwdData = shiftDataToHigh(f1_fwdPAddr, f1_fwdDataTmp).asTypeOf(Vec(VDataBytes, UInt(8.W)))
```

Finally, when the younger NC load replays with its uncached bus response (`s1_nc_with_data`), `LoadUnit` queries `io.ubuffer` in stage 1 and merges `io.ubuffer.forwardMask` / `io.ubuffer.forwardData` in stage 2 whenever `StoreQueue` forwarding misses:

```scala
// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:984-990
  io.ubuffer.valid := s1_valid && s1_nc_with_data && !(s1_exception || s1_tlb_miss || s1_kill || s1_dly_err || s1_prf)
  io.ubuffer.vaddr := s1_vaddr
  io.ubuffer.paddr := s1_paddr_dup_lsu
  io.ubuffer.uop   := s1_in.uop
  io.ubuffer.sqIdx := s1_in.uop.sqIdx
  io.ubuffer.mask  := s1_in.mask
  io.ubuffer.pc    := s1_in.uop.pc // FIXME: remove it
```

```scala
// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1424-1430
  for (i <- 0 until VLEN / 8) {
    s2_fwd_mask(i) := io.lsq.forward.forwardMask(i) || io.sbuffer.forwardMask(i) || io.ubuffer.forwardMask(i)
    s2_fwd_data(i) :=
      Mux(io.lsq.forward.forwardMask(i), io.lsq.forward.forwardData(i),
      Mux(s2_nc_with_data, io.ubuffer.forwardData(i),
      io.sbuffer.forwardData(i)))
  }
```

Because `S2` has already left `StoreQueue` and is invisible to `Uncache.f0_idleTagMatches`, `LoadUnit` merges `S1`'s stale `0xaaaa5555bbbb6666` into `a1` and commits it.

Observed cycle sequence in `nc-outstanding-fwd-stale.bin` (1-core `KunminghuV2Config`):

| Cycle (`time`) | Observed event |
|---:|---|
| `8544` | Older NC store `S1` (`0xaaaa5555bbbb6666` to `0x80200000`) enters `Uncache` entry 0 (`valid = 1, inflight = 0, waitSame = 0, waitReturn = 0`); `StoreQueue` receives `ncSlaveAck = 1`. |
| `8549` | `S1` is in flight (`entry 0: valid = 1, inflight = 1`); newer same-block NC store `S2` (`0xdeadbeefcafebabe` to `0x80200000`) enters `Uncache` entry 1 (`valid = 1, inflight = 0, waitSame = 1, waitReturn = 0`) and `StoreQueue` receives `ncSlaveAck = 1`. |
| `8551` | `StoreQueue` deallocates `S2` (`StoreQueue` empty, `StoreQueue` forward mask = `0`), leaving `Uncache` as the only forwarding source for `S2`. |
| `8573` | `S1` (entry 0) receives TileLink `mem_grant` (`source = 0`), scheduling `entry 0` to enter `waitReturn = 1` and clearing `entry 1.waitSame` to `0`. |
| `8574` | `entry 0` (`S1`) is `(valid = 1, inflight = 0, waitSame = 0, waitReturn = 1)` (`isFwdOld() = 1`) and `entry 1` (`S2`) is `(valid = 1, inflight = 0, waitSame = 0, waitReturn = 0)` (`isFwdOld() = 0, isFwdNew() = 0`). Younger NC load `a1` (`0x80200000`) queries `Uncache` `f0` on port 1 (`forward(1).valid = 1, vaddr = 0x80200000`): `f0_flyTagMatches` matches entry 0 (`S1`), while `f0_idleTagMatches` is `0` (dropping `S2`). |
| `8575` | `Uncache` `f1` has `f1_flyTagMatches = (1, 0)` and `f1_idleTagMatches = (0, 0)`, forwarding stale `0xaaaa5555bbbb6666` from `S1` to `LoadUnit_1` while `entry 1` (`S2`) transitions to `inflight = 1`. |
| `8592` | `a1` commits `0xaaaa5555bbbb6666` instead of `0xdeadbeefcafebabe` (`--diff` aborts NEMU at `pc = 0x00800009dc`, `cycleCnt = 8,587`; `--no-diff` fails the self-check at `fail_stale_read` `pc = 0x80001bdc`, `cycleCnt = 9,148`, `0` assertions). |

### Expected behavior

An idle valid NC store waiting in `Uncache` (`valid && !inflight && !waitReturn`) remains visible to `Uncache` load forwarding even after an older same-block store receives `mem_grant` and clears `waitSame`. Younger NC loads to `0x80200000` forward `S2`'s value `0xdeadbeefcafebabe`, match NEMU, and exit with `HIT GOOD TRAP`.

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

[uncache-outstanding-nc-store-fwd-stale.zip](https://github.com/user-attachments/files/36828994/uncache-outstanding-nc-store-fwd-stale.zip)

Attachment: `uncache-outstanding-nc-store-fwd-stale.zip`. It contains `nc-outstanding-fwd-stale.S`, `link.ld`, `nc-outstanding-fwd-stale.bin` (`smblockctl[7] = 1`), the 1-bit control `control-outstanding-off.bin` (`smblockctl[7] = 0`, differing only in `csrs` vs `csrc` on `smblockctl`), `build.sh` (rebuilds both images and checks `SHA256SUMS`), `SHA256SUMS`, and a short README.

```bash
unzip uncache-outstanding-nc-store-fwd-stale.zip -d repro && cd repro
sh build.sh

./build/emu -i nc-outstanding-fwd-stale.bin --diff <nemu-so> -C 25000
./build/emu -i nc-outstanding-fwd-stale.bin --no-diff        -C 25000
./build/emu -i control-outstanding-off.bin  --diff <nemu-so> -C 25000
./build/emu -i control-outstanding-off.bin  --no-diff        -C 25000
```

| Image | Config / Build | Mode | Result |
|---|---|---|---|
| `nc-outstanding-fwd-stale.bin` | 1-core default & `STOP_COND=0` | `--diff` | `rc=1`, `a1 different at pc = 0x00800009dc, right = 0xdeadbeefcafebabe, wrong = 0xaaaa5555bbbb6666`, `Core 0: ABORT at pc = 0x800009dc`, `instrCnt = 3,716`, `cycleCnt = 8,587`, `0` assertions |
| `nc-outstanding-fwd-stale.bin` | 1-core default & `STOP_COND=0` | `--no-diff` | `rc=1`, `Core 0: HIT BAD TRAP at pc = 0x80001bdc` (`fail_stale_read`: `a1 != s3`), `instrCnt = 3,783`, `cycleCnt = 9,148`, `0` assertions |
| `control-outstanding-off.bin` | 1-core default & `STOP_COND=0` | `--diff` & `--no-diff` | `rc=0`, `Core 0: HIT GOOD TRAP at pc = 0x80001bcc`, `instrCnt = 4,803`, `cycleCnt = 17,579`, `0` assertions |

### Additional context

_No response_
