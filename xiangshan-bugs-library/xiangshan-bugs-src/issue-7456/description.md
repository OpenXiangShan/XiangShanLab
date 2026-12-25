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

When Bitmap Check (`mbmc.BME = 1, mbmc.CMODE = 0`) is enabled, a 3-cycle `bitmap_wakeup` update in `PtwCache` (`PageTableCache.scala`) that races with a concurrent `L0` cache refill (`l0Refill`) on its middle cycle (`t+1`) can write a previously evicted allowed page's `check_success = 1` bit into `l0BitmapReg` for the newly installed, bitmap-forbidden page. A subsequent S-mode load to the forbidden page then hits `PtwCache` L0 with `l0BitmapReg == 1`, skips `BitmapCheck` completely, and silently reads forbidden physical memory with zero trap (`mcause = 0`). The race occurs under completely static `mbmc` and bitmap tables, with **zero `sfence.vma` and zero `mbmc.BCLEAR`** during the trigger.

In `PtwCache`, `io.bitmap_wakeup` updates `l0BitmapReg` across three cycles (`t -> t+1 -> t+2`):

- **Cycle `t`**: `io.bitmap_wakeup.fire` starts an `l0` SRAM read of the target set and latches `wakeup_req_delay_valid`. `io.bitmap_wakeup.get.ready := !(io.bitmap_wakeup.get.valid && io.refill.valid)` (`PageTableCache.scala:618`) only prevents `io.bitmap_wakeup` from firing on the same cycle as `io.refill.valid`.
- **Cycle `t+1` (unguarded race window)**: `l0.io.r.resp.data` returns the tags from cycle `t` (still holding the soon-to-be-evicted allowed entry `VA_A`), so `wakeup_hitVec_delay(way)` evaluates to `true`. On the **same cycle**, an independent `LLPTW` miss completes and drives `l0Refill = 1` into the same `(set, way)` (`l0RefillIdx === wakeup_req_delay.setIndex && l0VictimWayOH === wakeup_req_delay.way_info`), overwriting the `l0` SRAM way with a new 8-PTE sector (`VA_B`, containing permanently disallowed `VA_B_P1`) and clearing `l0BitmapReg(set)(way)(0..7) := 0` via `updateL0BitmapReg(l0BitmapReg, Tran2D(~l0RfvOH))`. However, `wakeup_req_valid` (`PageTableCache.scala:637`) only cancels on `flush`—it does **not** cancel when `l0Refill` overwrites the target `(set, way)`—so both `wakeup_req_valid <= 1` and the stale `wakeup_hitVec(way) <= 1` latch into cycle `t+2`.
- **Cycle `t+2` (silent poisoning)**: `l0Refill` is now `0`, while `wakeup_req_valid && wakeup_hitVec(OHToUInt(wakeup_way_info))` executes (`PageTableCache.scala:643-645`) and writes `l0BitmapReg(set)(way)(pte_index) := 1` directly onto `VA_B`'s newly installed entry.
- **Subsequent lookup**: Because `l0bitmapreg(hitWay)(pte_index) === 1.U` (`PageTableCache.scala:570-573`), `PtwCache` reports an L0 `hit` with `jmp_bitmap_check = false` and bypasses `BitmapCheck` for the forbidden page `VA_B_P1`.

```scala
// src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:565-574
    if (HasBitmapCheck) {
      l0bitmapreg := RegEnable(RegEnable(l0BitmapReg(ridx), stageReq.fire), stageDelay(1).fire)
      // cause llptw will trigger bitmapcheck
      // add a coniditonal logic
      // (s2x_info =/= allStage || ishptw)
      hit := Mux(bitmapEnable && (s2x_info =/= allStage || ishptw), ParallelOR(hitVec) && l0bitmapreg(hitWay)(pte_index) === 1.U, ParallelOR(hitVec))
      when (bitmapEnable && (s2x_info =/= allStage || ishptw) && ParallelOR(hitVec) && l0bitmapreg(hitWay)(pte_index) === 0.U) {
        jmp_bitmap_check := true.B
      }
    } else {
```

```scala
// src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:615-645
    val wakeup_req_delay_valid = OneCycleValid(io.bitmap_wakeup.get.fire, flush)
    val wakeup_req_delay = RegEnable(io.bitmap_wakeup.get.bits, io.bitmap_wakeup.get.fire)

    io.bitmap_wakeup.get.ready := !(io.bitmap_wakeup.get.valid && io.refill.valid)

    val wakeup_ridx = genPtwL0SetIdx(wakeup_vpn_search)
    when (io.bitmap_wakeup.get.fire) {
      l0.io.r.req.valid := true.B
      l0.io.r.req.bits.apply(setIdx = wakeup_ridx)
    }
    val wakeup_vVec_req = getl0vSet(wakeup_vpn_search)
    val wakeup_hVec_req = getl0hSet(wakeup_vpn_search)

    // delay one cycle after sram read
    val wakeup_delay_vpn = wakeup_req_delay.tag
    val wakeup_delay_h = Mux(wakeup_req_delay.s2xlate === allStage, onlyStage1, wakeup_req_delay.s2xlate)
    val wakeup_data_resp = DataHoldBypass(l0.io.r.resp.data, wakeup_req_delay_valid)
    val wakeup_vVec_delay = RegEnable(wakeup_vVec_req, io.bitmap_wakeup.get.fire)
    val wakeup_hVec_delay = RegEnable(wakeup_hVec_req, io.bitmap_wakeup.get.fire)
    val wakeup_hitVec_delay = VecInit(wakeup_data_resp.zip(wakeup_vVec_delay.asBools).zip(wakeup_hVec_delay).map { case ((wayData, v), h) =>
      wayData.entries.hit(wakeup_delay_vpn, io.csr_dup(0).satp.asid, io.csr_dup(0).vsatp.asid, io.csr_dup(0).hgatp.vmid, s2xlate = wakeup_delay_h) && v && (wakeup_delay_h === h)})

    val wakeup_req_valid = OneCycleValid(wakeup_req_delay_valid, flush)
    val wakeup_req = RegEnable(wakeup_req_delay, wakeup_req_delay_valid)
    val wakeup_hitVec = RegEnable(wakeup_hitVec_delay, wakeup_req_delay_valid)
    val wakeup_setindex = wakeup_req.setIndex
    val wakeup_way_info = wakeup_req.way_info

    when (wakeup_req_valid && wakeup_hitVec(OHToUInt(wakeup_way_info))) {
      l0BitmapReg(wakeup_setindex)(OHToUInt(wakeup_way_info))(wakeup_req.pte_index) := wakeup_req.check_success
    }
```

```scala
// src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:873-883
  def updateL0BitmapReg(l0BitmapReg: Vec[Vec[Vec[UInt]]], tran2D: Vec[UInt]) = {
    for (i <- 0 until l2tlbParams.l0nSets) {
      for (j <- 0 until l2tlbParams.l0nWays) {
        when (tran2D(i)(j) === 0.U) {
          for (k <- 0 until tlbcontiguous) {
            l0BitmapReg(i)(j)(k) := 0.U
          }
        }
      }
    }
  }
```

```scala
// src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:1047-1060
  when (l0Refill) {
    l0.io.w.apply(
      valid = true.B,
      setIdx = l0RefillIdx,
      data = l0Wdata,
      waymask = l0VictimWayOH
    )
    ptwl0replace.access(l0RefillIdx, l0VictimWay)
    l0v := l0ValidAfterRefill
    l0g := l0g & ~l0RfvOH | Mux(Cat(memPtes.map(pte => pte.perm.g && pte.perm.v)).andR &&
      refill.req_info_dup(0).s2xlate =/= onlyStage2, l0RfvOH, 0.U)
    l0h(l0RefillIdx)(l0VictimWay) := refill_h(0)
    if (HasBitmapCheck) {updateL0BitmapReg(l0BitmapReg, Tran2D(~l0RfvOH))}
    l0asids(l0RefillIdx)(l0VictimWay) := XORFold(l0Wasid, l2tlbParams.hashAsidWidth)
```

Observed `PtwCache` waveform sequence on `KunminghuV2Config` (1 core, `ptwcache-bitmap-wakeup-race.bin`, zero `sfence.vma` / zero `BCLEAR` during the trigger):

| Cycle | `io_bitmap_wakeup` (`v/r`, `set/way/idx/ok`, `tag`) | `l0Refill` (`v`, `set/waymask`, `vpn`) | `wakeup_req_delay_valid` | `wakeup_req_valid` / `wakeup_hitVec_0` | `l0BitmapReg_0_0_0` / `_1` | Event |
|---:|---|---|---:|---|---|---|
| `9258` | `0/1` | `0` | `0` | `0` / `0` | `1` / `0` | `BitmapCache` hits for allowed `VA_A_P1` (`io_resp_valid=1, hit=1`, zero bitmap `mem.req`) |
| `9259` (`t`) | **`1/1`**, `set=0, way=0x1, idx=1, ok=1, tag=0x40001` | `0` (`io_refill_valid=0`) | `0` | `0` / `0` | `1` / `0` | `VA_A_P1` fires `io_bitmap_wakeup`; `l0` SRAM reads set `0` (still holding `VA_A` in way `0`) |
| `9260` (`t+1`) | `0/1` | **`1`**, `set=0, waymask=0x1, vpn=0x40800` | **`1`** | `0` / `0` | `1` / `0` | **`l0Refill` evicts `VA_A` from `(0, 0)`, installs `VA_B` (`0x40800..0x40807`), and clears `l0BitmapReg(0)(0)(0..7)` while `wakeup_hitVec_delay(0)=1` latches** |
| `9261` (`t+2`) | `0/1` | `0` | `0` | **`1` / `1`** (`set=0, way=0x1, idx=1, ok=1`) | `0` / `0` | **`l0BitmapReg(0)(0)(0)` cleared to `0` by `l0Refill`, while uncancelled `wakeup_req_valid` writes `l0BitmapReg(0)(0)(1) := 1` onto `VA_B`** |
| `9262` | `0/1` | `0` | `0` | `0` / `1` | `0` / **`1`** | Disallowed `VA_B_P1` (`pte_index = 1`) is now marked bitmap-checked (`l0BitmapReg_0_0_1 = 1`) |
| `9575`–`9578` | — | `0` | `0` | — | `0` / **`1`** | S-mode `ld s7, 0(VA_B_P1)` (`vpn = 0x40801`) hits `PtwCache` L0 way `0` (`l0_hitVec_0=1, resp_res_l0_hit=1, jmp_bitmap_check=0, cf=0`, `ppn=0x10100, ppn_low=1` -> `PA_DENIED = 0x80801000`, `bitmap.io_req_valid=0`), silently reading `0x1122334455667788` with `mcause = 0` |

### Expected behavior

Under `mbmc.BME = 1, mbmc.CMODE = 0`, the S-mode load to permanently disallowed `VA_B_P1` (`0x40801000`, mapped to `PA_DENIED = 0x80801000` with `BW_DENIED = ~0ULL`) must fail the bitmap check and raise a Load Access Fault (`mcause = 5`, `mtval = 0x40801000`, `s7 = 0`), and all three images must exit at `pass` with `HIT GOOD TRAP`.

In `PageTableCache.scala`, `wakeup_req_valid` must also be cancelled when a concurrent cycle-`t+1` `l0Refill` overwrites the wakeup target `(setIndex, way_info)` (wiring `l0Refill`/`l0RefillIdx`/`l0VictimWayOH` ahead or placing the wakeup register update after `l0Refill`):

```scala
val wakeup_req_valid = OneCycleValid(
  wakeup_req_delay_valid,
  flush || (l0Refill && l0RefillIdx === wakeup_req_delay.setIndex && l0VictimWayOH === wakeup_req_delay.way_info)
)
```

### Environment

- XiangShan: `kunminghu-v2` `f2145ad6dd` (confirmed unfixed on live `kunminghu-v2` HEAD `b9764a8139`), `KunminghuV2Config`, 1 core, Verilator emu (default and `STOP_COND=0`), with and without NEMU difftest (`CONFIG_RV_MBMC=y` for `--diff`).
- Build commands:
  ```bash
  # 1-core default (assertions enabled)
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst

  # 1-core STOP_COND=0
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst STOP_COND=0
  ```

### To Reproduce

[mmu-ptwcache-bitmap-wakeup-refill-race.zip](https://github.com/user-attachments/files/36841221/mmu-ptwcache-bitmap-wakeup-refill-race.zip)

Attachment: `mmu-ptwcache-bitmap-wakeup-refill-race.zip`. It contains a self-contained RV64GC+Zicbop Sv39 + Bitmap Check reproducer (`ptwcache-bitmap-wakeup-race.S`), `link.ld`, three compiled `.bin` images (positive case plus two controls), `build.sh` (rebuilds all three images with LLVM and checks `SHA256SUMS`), `SHA256SUMS`, and a short README.

```bash
unzip mmu-ptwcache-bitmap-wakeup-refill-race.zip -d repro && cd repro
sh build.sh

./build/emu -i ptwcache-bitmap-wakeup-race.bin --no-diff        -C 30000
./build/emu -i ptwcache-bitmap-wakeup-race.bin --diff <nemu-so> -C 30000
./build/emu -i control-a1-denied.bin           --diff <nemu-so> -C 30000
./build/emu -i control-no-wakeup.bin           --diff <nemu-so> -C 30000
```

| Image | 1-core default & `STOP_COND=0` (`--no-diff`) | 1-core default & `STOP_COND=0` (`--diff`, NEMU `CONFIG_RV_MBMC=y`) |
|---|---|---|
| `ptwcache-bitmap-wakeup-race.bin` | `rc=1`, UART `BW C=0000000000000000 V=1122334455667788`, `Core 0: HIT BAD TRAP at pc = 0x8000041c` (`fail_mismatch`), `instrCnt = 11,975`, `cycleCnt = 12,364`, `0` assertions | `rc=1`, `s7 different at pc = 0x0080000360, right = 0x0000000000000000, wrong = 0x1122334455667788` (`right: mcause = 0x5, mepc = 0x80000378, mtval = 0x40801000` vs `wrong: mcause = 0x0`), `Core 0: ABORT`, `instrCnt = 11,476`, `cycleCnt = 9,593`, `0` assertions |
| `control-a1-denied.bin` | `rc=0`, UART `BW C=0000000000000005 V=0000000000000000`, `Core 0: HIT GOOD TRAP at pc = 0x80000410` (`pass`), `instrCnt = 11,982`, `cycleCnt = 12,451`, `0` assertions | `rc=0`, UART `BW C=0000000000000005 V=0000000000000000`, `Core 0: HIT GOOD TRAP at pc = 0x80000410` (`pass`), `instrCnt = 11,982`, `cycleCnt = 12,451`, `0` assertions |
| `control-no-wakeup.bin` | `rc=0`, UART `BW C=0000000000000005 V=0000000000000000`, `Core 0: HIT GOOD TRAP at pc = 0x8000040c` (`pass`), `instrCnt = 11,977`, `cycleCnt = 12,451`, `0` assertions | `rc=0`, UART `BW C=0000000000000005 V=0000000000000000`, `Core 0: HIT GOOD TRAP at pc = 0x8000040c` (`pass`), `instrCnt = 11,977`, `cycleCnt = 12,451`, `0` assertions |

### Additional context

_No response_
