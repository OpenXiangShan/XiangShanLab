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

When Bitmap Check (`mbmc.BME = 1, mbmc.CMODE = 0`) is enabled and a leaf page-table walk in `LLPTW` hits a bitmap check fault (`cf = 1`) on `VA_0` (`L0[0]`) without any PMP/PMA fault on the page-table fetch itself (`entries(mem_ptr).af = 0`), `LLPTW` ORs the post-PTE bitmap fault `cf` into the line-wide pre-PTE access-fault signal `io.out.bits.af`. `L2TLB` then passes `llptw_out.bits.af` into `contiguous_pte_to_merge_ptwResp(..., af_first = true)`, which treats `af` as a pre-PTE fetch access fault and suppresses `isPf` for **all 8 PTEs in the 64-byte leaf sector**—including illegal sibling PTEs in `L0[1..7]` that must raise a Load Page Fault (`mcause = 13`) under the RISC-V Privileged Specification:

1. **Sv39 reserved PTE bits `[60:54]` nonzero**: Per the RISC-V Privileged Specification (Sv39 PTE encoding), reserved bits `[60:54]` must be zeroed by software and setting any reserved bit must raise a page-fault exception (`mcause = 13` for load).
2. **Svnapot reserved encoding (`N = 1, ppn[3:0] = 1 != 8`)**: Per the Svnapot specification, an encoding with `N = 1` and an unsupported `ppn[3:0]` pattern is reserved and must raise a page-fault exception (`mcause = 13` for load).

Because `ptw_resp.pf` is masked to `false` and `ptw_resp.v := !ptw_resp.pf` becomes `true`, the sibling PTE merges with `VA_0` in `ptwResp_to_sector_4kptwResp` (`valididx[1] = 1, af = 1, pf = 0`) and is installed in L1 dTLB. A subsequent load to sibling `VA_1` hits L1 dTLB and traps with **Load Access Fault (`mcause = 5`)** instead of **Load Page Fault (`mcause = 13`)**.

First, `LLPTW` folds the post-PTE bitmap check fault `entries(mem_ptr).cf` directly into `io.out.bits.af`:

```scala
// src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala:1062-1072
  io.out.valid := ParallelOR(is_having).asBool
  io.out.bits.req_info := entries(mem_ptr).req_info
  io.out.bits.id := mem_ptr
  if (HasBitmapCheck) {
    io.out.bits.af := Mux(bitmap_enable, entries(mem_ptr).af || entries(mem_ptr).cf, entries(mem_ptr).af)
    io.out.bits.bitmapCheck.get.jmp_bitmap_check := entries(mem_ptr).jmp_bitmap_check
    io.out.bits.bitmapCheck.get.ptes := entries(mem_ptr).ptes
    io.out.bits.bitmapCheck.get.cfs := entries(mem_ptr).cfs
  } else {
    io.out.bits.af := entries(mem_ptr).af
  }
```

Second, `L2TLB` passes `llptw_out.bits.af` into `contiguous_pte_to_merge_ptwResp` with `af_first = true`:

```scala
// src/main/scala/xiangshan/cache/mmu/L2TLB.scala:693-702
    mergeArb(i).in(outArbMqPort).bits.s1 := Mux(
      llptw_out.bits.first_s2xlate_fault, llptw_stage1(llptw_out.bits.id),
      // When G-stage triggers gpf | gaf, `first_s2xlate_fault` will be true
      // So Here only including pf | af in Stage1, or Stage1Gpf (gpf = llptw_out.bits.h_resp.gpf)
      contiguous_pte_to_merge_ptwResp(
        if (HasBitmapCheck) Mux(llptw_out.bits.bitmapCheck.get.jmp_bitmap_check, llptw_out.bits.bitmapCheck.get.ptes.asUInt, resp_pte_sector(llptw_out.bits.id).asUInt) else resp_pte_sector(llptw_out.bits.id).asUInt, llptw_out.bits.req_info.vpn, llptw_out.bits.af,
        true, s2xlate = llptw_out.bits.req_info.s2xlate, mPBMTE = mPBMTE, hPBMTE = hPBMTE, gpf = llptw_out.bits.h_resp.gpf,
        cfs = cfsValue.getOrElse(VecInit(Seq.fill(tlbcontiguous)(false.B)))
      )
    )
```

Third, inside `contiguous_pte_to_merge_ptwResp`, `af_first = true` suppresses `isPf` for every sibling PTE `i = 0..7` in the 64-byte line and sets `ptw_resp.v := true`, `ptw_resp.af := true`, `ptw_resp.pf := false`:

```scala
// src/main/scala/xiangshan/cache/mmu/L2TLB.scala:805-814
      // priority: af (pmp check) > pf (pte check) > af (pte check)
      val isPf = pte_in.isPf(0.U, pbmte) || !pte_in.isLeaf()
      val isAf = pte_in.isAf() && (s2xlate === noS2xlate || s2xlate === onlyStage1) && !isPf
      ptw_resp.pf := (if (af_first) !af else true.B) && isPf
      ptw_resp.af := (if (af_first) true.B else !isPf) && (af || isAf)
      ptw_resp.cf := cfs(ptw_resp.ppn_low)
      ptw_resp.v := !ptw_resp.pf
      ptw_resp.prefetch := DontCare
      ptw_resp.asid := Mux(hasS2xlate, vsatp.asid, satp.asid)
      ptw_resp.vmid.map(_ := hgatp.vmid)
```

Fourth, when sibling `L0[1]` shares the same upper PPN, `pbmt`, `perm`, and `cf` as `L0[0]`, `ptwResp_to_sector_4kptwResp` sees `v_equal && af_equal && pf_equal && cf_equal == true` and sets `valididx(1) := true.B`:

```scala
// src/main/scala/xiangshan/cache/mmu/L2TLB.scala:873-883
    for (i <- 0 until tlbcontiguous) {
      val ppn_equal = pte.entry(i).ppn === pte.entry(OHToUInt(pte.pteidx)).ppn
      val pbmt_equal = pte.entry(i).pbmt === pte.entry(OHToUInt(pte.pteidx)).pbmt
      val perm_equal = pte.entry(i).perm.getOrElse(0.U.asTypeOf(new PtePermBundle)).asUInt === pte.entry(OHToUInt(pte.pteidx)).perm.getOrElse(0.U.asTypeOf(new PtePermBundle)).asUInt
      val v_equal = pte.entry(i).v === pte.entry(OHToUInt(pte.pteidx)).v
      val af_equal = pte.entry(i).af === pte.entry(OHToUInt(pte.pteidx)).af
      val pf_equal = pte.entry(i).pf === pte.entry(OHToUInt(pte.pteidx)).pf
      val cf_equal = pte.entry(i).cf === pte.entry(OHToUInt(pte.pteidx)).cf
      ptw_sector_resp.valididx(i) := (ppn_equal && pbmt_equal && perm_equal && v_equal && af_equal && pf_equal && cf_equal) && !pte.not_merge
      ptw_sector_resp.ppn_low(i) := pte.entry(i).ppn_low
    }
```

Observed `LLPTW` / `L2TLB` cycle sequence on `KunminghuV2Config` (1 core, `llptw-cf-suppresses-rsv-pf.bin`):

- Cycle `6262`: Priming load to `VA_PRIME` (`0x40008000`, `L0[8]`, `entry_tag = 0x8001`) fills `PtwCache.l1` cleanly (`af = 0, pf = 0`).
- Cycle `6356`: S-mode load to `VA_0` (`0x40000000`, `L0[0]`, `entry_tag = 0x8000`) completes `LLPTW` with `entries_0_af = 0` (no PMP/PMA fault on the PTE fetch) and `entries_0_cf = 1` (`cfs_0 = 1, cfs_1 = 1`), yet `llptw.io_out_bits_af = 1`. On the same cycle, `L2TLB` drives `io_tlb_1_resp_valid = 1` with `s1_af = 1, s1_pf = 0, s1_valididx_0 = 1, s1_valididx_1 = 1`.
- The immediately following S-mode load to sibling `VA_1` (`0x40001000`, reserved bit 54 set) hits L1 dTLB (`valididx[1] = 1`) and traps with `mcause = 5` (Load Access Fault) instead of `mcause = 13` (Load Page Fault).

### Expected behavior

Post-PTE bitmap check faults (`cf` / `cfs`) must remain strictly lower priority than PTE validity/encoding checks (`isPf`), separate from pre-PTE page-table fetch access faults (`entries(mem_ptr).af`). An illegal sibling PTE (`L0[1]` with reserved bit 54 set or Svnapot `N = 1, ppn[3:0] = 1`) must retain `isPf = true`, must not merge as `valididx[1] = 1, af = 1, pf = 0` under `VA_0`'s bitmap fault, and must raise Load Page Fault (`mcause = 13`, `mtval = 0x40001000`), exiting at `pass` with `HIT GOOD TRAP`.

### Environment

- XiangShan: `kunminghu-v2` `f2145ad6dd` (confirmed unfixed on live `kunminghu-v2` HEAD `a959ea7f33`, where `PageTableWalker.scala:1050` shifted to `:1066` with identical logic), `KunminghuV2Config`, 1 core, Verilator emu (default and `STOP_COND=0`), with and without NEMU difftest (`CONFIG_RV_MBMC=y` for `--diff`).
- Build commands:
  ```bash
  # 1-core default (assertions enabled)
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst

  # 1-core STOP_COND=0
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst STOP_COND=0
  ```

### To Reproduce

[mmu-llptw-bitmap-cf-suppresses-sibling-pf.zip](https://github.com/user-attachments/files/36838515/mmu-llptw-bitmap-cf-suppresses-sibling-pf.zip)

Attachment: `mmu-llptw-bitmap-cf-suppresses-sibling-pf.zip`. It contains a self-contained RV64GC Sv39 + Bitmap Check reproducer (`llptw-cf-suppresses-sibling-pf.S`), `link.ld`, four compiled `.bin` images (two positive cases plus two controls), `build.sh` (rebuilds all four images with LLVM and checks `SHA256SUMS`), `SHA256SUMS`, and a short README.

```bash
unzip mmu-llptw-bitmap-cf-suppresses-sibling-pf.zip -d repro && cd repro
sh build.sh

./build/emu -i llptw-cf-suppresses-rsv-pf.bin   --no-diff        -C 30000
./build/emu -i llptw-cf-suppresses-rsv-pf.bin   --diff <nemu-so> -C 30000
./build/emu -i llptw-cf-suppresses-napot-pf.bin --diff <nemu-so> -C 30000
./build/emu -i control-sibling-first-order.bin  --diff <nemu-so> -C 30000
./build/emu -i control-bitmap-allowed.bin       --diff <nemu-so> -C 30000
```

| Image | 1-core default & `STOP_COND=0` (`--no-diff`) | 1-core default & `STOP_COND=0` (`--diff`, NEMU `CONFIG_RV_MBMC=y`) |
|---|---|---|
| `llptw-cf-suppresses-rsv-pf.bin` | `rc=1`, UART `CF C0=0000000000000005 C1=0000000000000005 T1=0000000040001000`, `Core 0: HIT BAD TRAP at pc = 0x80000324` (`fail_af`), `instrCnt = 5,489`, `cycleCnt = 10,773`, `0` assertions | `rc=1`, `mcause different at pc = 0x0080000038, right = 0x0d, wrong = 0x05` (`mepc = 0x800001ac, mtval = 0x40001000`), `Core 0: ABORT`, `instrCnt = 4,723`, `cycleCnt = 6,485`, `0` assertions |
| `llptw-cf-suppresses-napot-pf.bin` | `rc=1`, UART `CF C0=0000000000000005 C1=0000000000000005 T1=0000000040001000`, `Core 0: HIT BAD TRAP at pc = 0x80000324` (`fail_af`), `instrCnt = 5,489`, `cycleCnt = 10,773`, `0` assertions | `rc=1`, `mcause different at pc = 0x0080000038, right = 0x0d, wrong = 0x05` (`mepc = 0x800001ac, mtval = 0x40001000`), `Core 0: ABORT`, `instrCnt = 4,723`, `cycleCnt = 6,485`, `0` assertions |
| `control-sibling-first-order.bin` | `rc=0`, UART `CF C0=0000000000000000 C1=000000000000000d T1=0000000040001000`, `Core 0: HIT GOOD TRAP at pc = 0x800002f4` (`pass`), `instrCnt = 5,478`, `cycleCnt = 10,665`, `0` assertions | `rc=0`, UART `CF C0=0000000000000000 C1=000000000000000d T1=0000000040001000`, `Core 0: HIT GOOD TRAP at pc = 0x800002f4` (`pass`), `instrCnt = 5,478`, `cycleCnt = 10,665`, `0` assertions |
| `control-bitmap-allowed.bin` | `rc=0`, UART `CF C0=0000000000000000 C1=000000000000000d T1=0000000040001000`, `Core 0: HIT GOOD TRAP at pc = 0x80000314` (`pass`), `instrCnt = 5,486`, `cycleCnt = 10,743`, `0` assertions | `rc=0`, UART `CF C0=0000000000000000 C1=000000000000000d T1=0000000040001000`, `Core 0: HIT GOOD TRAP at pc = 0x80000314` (`pass`), `instrCnt = 5,486`, `cycleCnt = 10,743`, `0` assertions |

### Additional context

_No response_
