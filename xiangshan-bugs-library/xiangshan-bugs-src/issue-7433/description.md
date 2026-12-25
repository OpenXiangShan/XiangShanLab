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

When Bitmap Check (`mbmc.BME = 1, mbmc.CMODE = 0`) is enabled and a PMP or PMA check denies a bitmap memory read (`accessFault = io.pmp.resp.ld || io.pmp.resp.mmio`), `BitmapCheck` skips the memory fetch, transitions directly to `state_mem_out` with `entries(ptr).hit = false` and unwritten/zero `entries(ptr).data`, and asserts `io.refill.valid = true`. This poisons `BitmapCache` with a valid entry (`bcv = 1`) holding `data = 64'h0` (all 64 pages in that bitmap word allowed).

When M-mode subsequently relaxes PMP permissions for the bitmap region and executes `sfence.vma x0, x0` (as required by the RISC-V Privileged Specification after modifying PMP CSRs; the bitmap contents in memory never changed, so `mbmc.BCLEAR` is not pulsed), `BitmapCache` retains the poisoned zero entry across `sfence.vma`. Subsequent S-mode loads to forbidden pages covered by that bitmap word pass the relaxed PMP check, hit the poisoned `BitmapCache` entry, receive `cf = 0`, and silently read forbidden physical memory (`0x123456789abcdef0`) with zero trap.

First, when a fresh request enqueues into `BitmapCheck` (`state_addr_check`), `entries(enq_ptr).hit` is cleared to `false.B` while `entries(enq_ptr).data` is left untouched (zero after reset, or stale data from an unrelated earlier entry in that slot):

```scala
// src/main/scala/xiangshan/cache/mmu/BitmapCheck.scala:196-215
  when (io.req.fire) {
    state(enq_ptr) := enq_state
    entries(enq_ptr).ppn := req_real_ppn
    entries(enq_ptr).vpn := io.req.bits.vpn
    entries(enq_ptr).id := io.req.bits.id
    entries(enq_ptr).wait_id := Mux(to_wait, wait_id, enq_ptr)
    entries(enq_ptr).cf := false.B
    for (i <- 0 until tlbcontiguous) {
      entries(enq_ptr).cfs(i) := false.B
    }
    when (to_mem_out) {
      val index = getBitmapAddr(req_real_ppn)(log2Up(l2tlbParams.blockBytes)-1, log2Up(XLEN/8))
      entries(enq_ptr).cf := bitmapdata(index)(req_real_ppn(log2Up(XLEN)-1, 0))
      val ppnPart = req_real_ppn(log2Up(XLEN)-1, log2Up(8))
      val selectedBits = bitmapdata(index).asTypeOf(Vec(XLEN/8, UInt(8.W)))(ppnPart)
      for (j <- 0 until tlbcontiguous) {
        entries(enq_ptr).cfs(j) := selectedBits(j)
      }
    }
    entries(enq_ptr).hit := to_wait || to_mem_out
```

Second, when `pmp_resp_valid` reports `accessFault = true`, `BitmapCheck` sets `cf`/`cfs` to `true` and transitions straight to `state_mem_out` without updating `entries(ptr).data` or suppressing cache refill:

```scala
// src/main/scala/xiangshan/cache/mmu/BitmapCheck.scala:224-233
  when (pmp_resp_valid) {
    val ptr = enq_ptr_reg
    val accessFault = io.pmp.resp.ld || io.pmp.resp.mmio
    entries(ptr).cf := accessFault
    for (i <- 0 until tlbcontiguous) {
      entries(ptr).cfs(i) := accessFault
    }
    // firstly req bitmap cache
    state(ptr) := Mux(accessFault, state_mem_out, state_cache_req)
  }
```

Third, when the faulting entry responds from `state_mem_out`, `io.refill.valid` checks only `io.resp.valid && !entries(mem_ptr).hit` and omits any exclusion for PMP/PMA `accessFault`:

```scala
// src/main/scala/xiangshan/cache/mmu/BitmapCheck.scala:361-364
  // when don't hit, refill the data to bitmap cache
  io.refill.valid := io.resp.valid && !entries(mem_ptr).hit
  io.refill.bits.tag := entries(mem_ptr).ppn
  io.refill.bits.data := entries(mem_ptr).data
```

Fourth, `BitmapCache` writes the un-fetched `entries(mem_ptr).data` (`0`) into SRAM, marks `bcv` valid, and only clears `bcv` on `mbmc.BCLEAR` (`bitmap_cache_clear === 1.U`)—not on `sfence.vma`:

```scala
// src/main/scala/xiangshan/cache/mmu/BitmapCheck.scala:511-523
  when (io.refill.valid) {
    bitmapcache.io.w.apply(
      valid = true.B,
      setIdx = bcRefillIdx,
      data = bcWdata,
      waymask = bcVictimWayOH
    )
    bitmapReplace.access(bcRefillIdx, bcVictimWay)
    bcv := bcv | bcRfvOH
  }
  when (bitmap_cache_clear === 1.U) {
    bcv := 0.U
  }
```

Observed `BitmapCheck` / `BitmapCache` cycle sequence on `KunminghuV2Config` (1 core, `bitmapcache-pmp-poison-bypass.bin`):

- Cycle `6292`–`6293`: Phase 1 S-mode load to `VA_P` (`0x40000000`, `ppn = 0x80100`) enters `BitmapCheck` while `PMP0` denies S-mode reads to `[0x1_0000_0000, 0x1_0002_0000)`. `io_pmp_resp_ld = 1` skips `io_mem_req` (`io_mem_req_valid = 0`) and moves slot `0` straight to `state_mem_out` with `hit = 0, data = 0`.
- Cycle `6294`–`6295`: `BitmapCheck` outputs `io_resp_valid = 1, io_resp_bits_cf = 1` (trapping Phase 1 with `mcause = 5`) and simultaneously asserts `io_refill_valid = 1, io_refill_bits_tag = 0x80100, io_refill_bits_data = 0`, setting `bitmapcache.bcv = 0x10000` at cycle `6295`.
- Cycle `6394`–`6404`: M-mode relaxes `pmpcfg0` (`0x1f18 -> 0x1f1f`) and executes `sfence.vma x0, x0` (`io_sfence_valid = 1` at cycle `6404`; `bitmapcache.bcv` remains `0x10000`).
- Cycle `6509`–`6514`: Phase 2 S-mode load to forbidden `VA_P2` (`0x40001000`, `ppn = 0x80101`, bitmap bit 1 = `1`) passes PMP, queries `BitmapCache` at cycle `6511`, hits the poisoned entry at cycle `6513` (`io_resp_valid = 1, io_resp_bits_hit = 1, hitVec_0 = 1`), and returns `io_resp_valid = 1, io_resp_bits_cf = 0` at cycle `6514` without accessing memory. The load completes with zero trap and returns secret `0x123456789abcdef0`.

### Expected behavior

A PMP/PMA-faulted bitmap check must never refill `BitmapCache` (e.g., track `entries(ptr).af` on `accessFault` and gate `io.refill.valid` with `!entries(mem_ptr).af`, or set `entries(ptr).hit := true.B` on `accessFault`). After M-mode relaxes PMP and executes `sfence.vma x0, x0`, the Phase 2 S-mode load to forbidden `VA_P2` must miss `BitmapCache`, fetch the true bitmap word (`3`), and trap with Load Access Fault (`mcause = 5`), exiting at `pass` with `HIT GOOD TRAP`.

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

[mmu-bitmapcache-pmp-fault-poison-bypass.zip](https://github.com/user-attachments/files/36838459/mmu-bitmapcache-pmp-fault-poison-bypass.zip)

Attachment: `mmu-bitmapcache-pmp-fault-poison-bypass.zip`. It contains a self-contained RV64GC Sv39 + PMP + Bitmap Check reproducer (`bitmapcache-pmp-poison-bypass.S`), `link.ld`, three compiled `.bin` images (positive case plus two controls), `build.sh` (rebuilds all three images with LLVM and checks `SHA256SUMS`), `SHA256SUMS`, and a short README.

```bash
unzip mmu-bitmapcache-pmp-fault-poison-bypass.zip -d repro && cd repro
sh build.sh

./build/emu -i bitmapcache-pmp-poison-bypass.bin --no-diff        -C 30000
./build/emu -i bitmapcache-pmp-poison-bypass.bin --diff <nemu-so> -C 30000
./build/emu -i control-pmp-initially-allowed.bin --diff <nemu-so> -C 30000
./build/emu -i control-with-bclear.bin           --diff <nemu-so> -C 30000
```

| Image | 1-core default & `STOP_COND=0` (`--no-diff`) | 1-core default & `STOP_COND=0` (`--diff`, NEMU `CONFIG_RV_MBMC=y`) |
|---|---|---|
| `bitmapcache-pmp-poison-bypass.bin` | `rc=1`, UART `BC C1=0000000000000005 C2=0000000000000000 V2=123456789abcdef0`, `Core 0: HIT BAD TRAP at pc = 0x80000334` (`fail_bypass`), `instrCnt = 5,494`, `cycleCnt = 10,784`, `0` assertions | `rc=1`, `t1 different at pc = 0x008000004c, right = 0x0, wrong = 0x123456789abcdef0` (`right: mcause = 0x5, mepc = 0x800001c0, mtval = 0x40001000` vs `wrong: no trap`), `Core 0: ABORT`, `instrCnt = 4,729`, `cycleCnt = 6,530`, `0` assertions |
| `control-pmp-initially-allowed.bin` | `rc=0`, UART `BC C1=0000000000000005 C2=0000000000000005 V2=0000000000000000`, `Core 0: HIT GOOD TRAP at pc = 0x80000328` (`pass`), `instrCnt = 5,495`, `cycleCnt = 10,862`, `0` assertions | `rc=0`, UART `BC C1=0000000000000005 C2=0000000000000005 V2=0000000000000000`, `Core 0: HIT GOOD TRAP at pc = 0x80000328` (`pass`), `instrCnt = 5,495`, `cycleCnt = 10,862`, `0` assertions |
| `control-with-bclear.bin` | `rc=0`, UART `BC C1=0000000000000005 C2=0000000000000005 V2=0000000000000000`, `Core 0: HIT GOOD TRAP at pc = 0x80000338` (`pass`), `instrCnt = 5,499`, `cycleCnt = 10,890`, `0` assertions | `rc=0`, UART `BC C1=0000000000000005 C2=0000000000000005 V2=0000000000000000`, `Core 0: HIT GOOD TRAP at pc = 0x80000338` (`pass`), `instrCnt = 5,499`, `cycleCnt = 10,890`, `0` assertions |

### Additional context

_No response_
