### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [x] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v3

### Describe the bug

In `DefaultConfig(1)` (`HasBitmapCheck = true`, `llptwsize = 6`, runtime `mbmc.BME = 1, CMODE = 0`), `Bitmap` manages 8 request slots (`0..7`) mapped to TileLink memory source IDs `8..15`. Two defects combine to let a post-flush bitmap check consume a **stale pre-flush memory response** belonging to a different physical page:

1. **Ungated forwarding of flushed responses in `L2TLB`**:
   - `src/main/scala/xiangshan/cache/mmu/L2TLB.scala:503-518` tracks `waiting_resp(8..15)` and `flush_latch(8..15)` for `Bitmap` memory source IDs (`8..15`).
   - However, `L2TLB.scala:665-667` (`build/rtl/L2TLB.sv:13117`: `.io_mem_resp_valid (refill_helper_3 & auto_out_d_bits_source[3])`) forwards TileLink-D completions to `Bitmap.io.mem.resp` **without gating on `!flush_latch(mem.d.bits.source)`** (unlike the PTW-cache `refill_valid` path at `L2TLB.scala:695`), and `flush_latch` is never passed to `Bitmap`.

2. **Missing `wait_id` ownership check in `Bitmap`'s duplicate-response bypasses**:
   - `src/main/scala/xiangshan/cache/mmu/BitmapCheck.scala:287-294` merges any `state_mem_req` slot in the same 32-page group (`dupBitmapPPN`) into `state_mem_waiting` with `entries(i).wait_id := mem_arb.io.chosen`. Thus slot `0` (masked from issuing ID `8` while pre-flush `waiting_resp(8) == 1`) can merge into slot `1`'s post-flush request (ID `9`), leaving **`state(0) == state_mem_waiting` with `entries(0).wait_id == 1` (ID `9`)**.
   - While the ordinary completion loop (`BitmapCheck.scala:296-309`, `Bitmap.sv:1006-1008`) checks `io.mem.resp.bits.id === entries(i).wait_id + 8.U` and correctly **rejects** stale ID `8`, both bypass predicates — **`dup_wait_resp`** (`BitmapCheck.scala:169`, `Bitmap.sv:395-396`) on `io.req.fire` and **`cm_dup_wait_resp`** (`BitmapCheck.scala:254`, `Bitmap.sv:702-703`) on `io.cache.resp.fire` — index `dup_vec_wait` solely by `respSlot = io.mem.resp.bits.id - 8` **without verifying `entries(respSlot).wait_id === respSlot`**.
   - When stale pre-flush response ID `8` (carrying `0x0`, allowed) arrives concurrently with a new same-group request `R3` targeting a bitmap-forbidden physical page (`cf = 1`), `dup_wait_resp` evaluates **`true`**, returning **`cf = 0` (allowed)** and permitting an architectural load from the forbidden physical page with zero exception!

#### Observed Full-Core `./build/emu` Bare-Metal `.S` Output (Verbatim from `poc/reproduced.log`)

In `poc/poc.S`, `mbmc` (`0xBC2`) enables bitmap checking (`BMA = 0x8010_0000`, `BME = 1`, `CMODE = 0`), marking `VA_OLD -> PPN 0x80200` allowed (`0x0`) and `VA_NEW_2 -> PPN 0x80402` (holding sentinel `0x00000000cafe0002`) **forbidden** (`cf = 1` in bitmap word `0x8011_0080 = ~3ULL`).
- **Sanity check (`BUG05_SANITY_OK`)**: Loading `VA_OLD` succeeds (`0x11110000`, `traps = 0`), while loading `VA_NEW_2` traps with `mcause = 5` (`EX_LAF`, Load Access Fault).
- **Trigger (`K = 4`)**: `prefetch.r 0(VA_OLD)` issues pre-flush bitmap memory request `id = 8`, `sfence.vma` flushes L2TLB/Bitmap while `id = 8` is in flight to DRAM (`flush_latch[8] = 1`), post-flush `R1`/`R2` (`VA_NEW_0`, `VA_NEW_1`) occupy slots `{0, 1}` merged under `wait_id = 1` (`id = 9`), and `R3` (`ld s4, 0(VA_NEW_2)`) arrives concurrently with stale pre-flush `id = 8`, reading the forbidden page's data `0x00000000cafe0002` with `traps = 0`:

```text
emu compiled at Dec 25 2026, 00:51:29
[INFO] init for constantin: loaded from init.
Using simulated 1048576B flash
Core  0's Commit SHA is: 015c647a02, dirty: 0
Using simulated 8386560MB RAM
The image is ./poc/build/poc.bin
BUG05_SANITY_OK cyc=9284
BUG05_REPRODUCED K=4 TSTART=13521 TEND=13758 s4=0x00000000cafe0002 traps=0
BUG_REPRODUCED=true
Core 0: HIT GOOD TRAP at pc = 0x80000538
Core-0 instrCnt = 2,646, cycleCnt = 20,449, IPC = 0.129395
```

*(Supporting unit-level Verilator 5.054 verification of both `dup_wait_resp` and `cm_dup_wait_resp` directly against `Bitmap.sv` is additionally preserved in `poc/rtl_unit/`.)*

### Expected behavior

1. A pre-flush TileLink-D memory response with `flush_latch(source) == 1` must never be forwarded into `Bitmap` as a live bitmap response.
2. Independently inside `Bitmap`, neither `dup_wait_resp` nor `cm_dup_wait_resp` may match a `mem.resp` ID unless a waiting entry for the same bitmap group actually **owns** that source ID (`entries(j).wait_id + 8 === io.mem.resp.bits.id`).
3. Architecturally, loading `VA_NEW_2` (`PPN = 0x80402`, bitmap bit `= 1`) under `mbmc.BME = 1, CMODE = 0` must always raise `mcause = 5` (Load Access Fault) and must never return `0x00000000cafe0002`.

### Environment

- **Repository**: `OpenXiangShan/XiangShan`
- **Branch**: `kunminghu-v3`
- **XiangShan HEAD**: `015c647a026c519a437c7c20937458a62647c5a0` (`dirty: 0`)
- **Config Reachability**: `DefaultConfig(1)` → `XSCoreParameters(HasBitmapCheck = true, softPTW = false, llptwsize = 6)` → `XSCore.memBlock` → `MemBlockInlined.ptw` → `L2TLBWrapper.ptw` → `L2TLBImp.bitmap: Bitmap` (runtime active when `mbmc.BME = 1, CMODE = 0`)

### To Reproduce

Files under `poc/` [poc.zip](https://github.com/user-attachments/files/36839213/poc.zip):
1. `poc/poc.S`: Standalone bare-metal RISC-V assembly test configuring Sv39 + `mbmc` (`0xBC2`), verifying sanity checks (`VA_OLD` passes, `VA_NEW_2` traps `mcause = 5`), and triggering the pre-flush `id = 8` / post-flush `dup_wait_resp` collision.
2. `poc/link.ld`: Bare-metal linker script placing `_start` at `0x80000000`.
3. `poc/run_poc.sh`: Self-contained build + run + assertion script invoking `./build/emu --no-diff` (exits `0` iff `BUG05_SANITY_OK`, `s4=0x00000000cafe0002 traps=0`, `BUG_REPRODUCED=true`, and `HIT GOOD TRAP` are observed).
4. `poc/reproduced.log`: Verbatim observed output from this machine.
5. `poc/rtl_unit/`: Preserved module-level Verilator 5.054 RTL testbench verifying both `dup_wait_resp` and `cm_dup_wait_resp` directly on `Bitmap.sv`.

Commands:

```bash
./run_poc.sh
```

Verbatim key output lines:

```text
BUG05_SANITY_OK cyc=9284
BUG05_REPRODUCED K=4 TSTART=13521 TEND=13758 s4=0x00000000cafe0002 traps=0
BUG_REPRODUCED=true
Core 0: HIT GOOD TRAP at pc = 0x80000538
```

### Additional context

#### Exact RTL Locations & Verbatim Excerpts

1. **`src/main/scala/xiangshan/cache/mmu/L2TLB.scala:665-667`** & **`build/rtl/L2TLB.sv:13117`** — Forwards `mem.d` to `Bitmap` without `!flush_latch(mem.d.bits.source)`:

```scala
      // mem -> bitmap
      Bitmap.io.mem.resp.valid := mem_resp_done && mem_resp_from_bitmap
      Bitmap.io.mem.resp.bits.id := DataHoldBypass(mem.d.bits.source, mem.d.valid)
      Bitmap.io.mem.resp.bits.value := DataHoldBypass(refill_data_tmp.asUInt, mem.d.valid)
```

2. **`src/main/scala/xiangshan/cache/mmu/BitmapCheck.scala:164-174, 249-257, 287-300`** — Both `dup_wait_resp` and `cm_dup_wait_resp` omit `entries(respSlot).wait_id === respSlot` (unlike the ordinary completion loop at `:296`):

```scala
  val dup_vec_wait = dup_vec.zip(is_waiting).map{case (d, w) => d && w}
  val dup_wait_resp = io.mem.resp.fire && VecInit(dup_vec_wait)(io.mem.resp.bits.id - (l2tlbParams.llptwsize + 2).U)
...
      val cm_dup_vec_wait = cm_dup_vec.zip(is_waiting).map{case (d, w) => d && w}
      val cm_dup_wait_resp = io.mem.resp.fire && VecInit(cm_dup_vec_wait)(io.mem.resp.bits.id - (l2tlbParams.llptwsize + 2).U)
...
  when (mem_arb.io.out.fire) {
    for (i <- state.indices) {
      when (state(i) === state_mem_req && dupBitmapPPN(entries(i).ppn, mem_arb.io.out.bits.ppn)) {
        state(i) := state_mem_waiting
        entries(i).wait_id := mem_arb.io.chosen
      }
    }
  }

  when (io.mem.resp.fire) {
    state.indices.map{i =>
      when (state(i) === state_mem_waiting && io.mem.resp.bits.id === entries(i).wait_id + (l2tlbParams.llptwsize + 2).U) {
```

3. **Downstream impact (`src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala:1230`)**:
   `io.out.bits.af := Mux(bitmap_enable, entries(mem_ptr).af || entries(mem_ptr).cf, entries(mem_ptr).af)` — a corrupted `cf = 0` suppresses the bitmap access fault and allows the forbidden PTE to be installed.

#### Recommended RTL Fix

1. In `src/main/scala/xiangshan/cache/mmu/L2TLB.scala:665-667`, gate `Bitmap.io.mem.resp.valid` with `!flush_latch(mem.d.bits.source)` while continuing to drain TileLink `D` channel completions (`mem.d.ready := true.B`).
2. In `src/main/scala/xiangshan/cache/mmu/BitmapCheck.scala:169, 254`, require an in-range `respSlot` whose waiting entry actually **owns** that source ID:
   `val respSlot = io.mem.resp.bits.id - (l2tlbParams.llptwsize + 2).U`
   `val dup_wait_resp = io.mem.resp.fire && state.indices.map(j => dup_vec_wait(j) && entries(j).wait_id === respSlot).reduce(_ || _)` (and identically for `cm_dup_wait_resp`).
