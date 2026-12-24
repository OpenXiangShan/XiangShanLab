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

When an `HLV*` instruction targeting a negative high-canonical guest virtual address (`0xffffffff80200020` under `vsatp = Sv39`, with `satp = Bare` and `hgatp = Bare`) undergoes a fast replay due to a DCache bank conflict and then hits a late `hardwareError` (`mcause = 19`) or `loadAccessFault` (`mcause = 5`) on pass 2, `mtval` loses its upper 16 sign-extended bits and reports `0x0000ffff80200020` instead of `0xffffffff80200020`.

Per the RISC-V Privileged ISA Manual (`mtval` section, `norm:mtval_vaddr_wr_faulting_addr`), *"If `mtval` is written with a nonzero value when a breakpoint, address-misaligned, access-fault, page-fault, or hardware-error exception occurs on an instruction fetch, load, or store, then `mtval` will contain the faulting virtual address."* Truncating `mtval[63:48]` to zero violates this requirement.

First, `LoadUnit` skips the DTLB query on fast replay (`s0_tlb_valid` excludes the fast-replay source):

```scala
// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:361-369
   // if is hardware prefetch or fast replay, don't send valid to tlb
  s0_tlb_valid := (
    s0_src_valid_vec(mab_idx) ||
    s0_src_valid_vec(super_rep_idx) ||
    s0_src_valid_vec(lsq_rep_idx) ||
    s0_src_valid_vec(vec_iss_idx) ||
    s0_src_valid_vec(int_iss_idx) ||
    s0_src_valid_vec(l2l_fwd_idx)
  ) && io.dcache.req.ready
```

Second, when DTLB receives no request, `req_out_v(idx)` is `0`, so `TLB` outputs `excp(nDups).isHyper := 0`:

```scala
// src/main/scala/xiangshan/cache/mmu/TLB.scala:84-86
  val req_out_v = (0 until Width).map(i => ValidHold(req_in(i).fire && !req_in(i).bits.kill, resp(i).fire, flush_pipe(i)))

  val isHyperInst = (0 until Width).map(i => req_out_v(i) && req_out(i).hyperinst)
```

```scala
// src/main/scala/xiangshan/cache/mmu/TLB.scala:572
    resp(idx).bits.excp(nDups).isHyper := isHyperInst(idx)
```

Third, at `s1`, `LoadUnit` preserves `fullva` when `s1_in.isFastReplay` is set and preserves `isHyper` when `s1_nc_with_data` is set, but unconditionally overwrites `s1_out.isHyper` with `io.tlb.resp.bits.excp(0).isHyper` on fast replay:

```scala
// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1022-1028
  s1_out                   := s1_in
  s1_out.vaddr             := s1_vaddr
  s1_out.fullva            := Mux(s1_in.isFastReplay,
    RegEnable(io.fast_rep_in.bits.fullva, s0_sel_src.fast_rep),
    Mux(s1_in.isFrmMisAlignBuf, PointerMasking.clearTag16(s1_in.vaddr, io.tlb.resp.bits.pmTag16 && !s1_in.tlbNoQuery), io.tlb.resp.bits.fullva))
  s1_out.vaNeedExt         := io.tlb.resp.bits.excp(0).vaNeedExt
  s1_out.isHyper           := io.tlb.resp.bits.excp(0).isHyper
```

```scala
// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1040-1047
  when (s1_nc_with_data) {
    // NC returns do not query the TLB; preserve the completed access's exception metadata.
    s1_out.uop.exceptionVec := s1_in.uop.exceptionVec
    s1_out.fullva            := s1_in.fullva
    s1_out.vaNeedExt         := s1_in.vaNeedExt
    s1_out.isHyper           := s1_in.isHyper
    s1_out.gpaddr            := s1_in.gpaddr
    s1_out.isForVSnonLeafPTE := s1_in.isForVSnonLeafPTE
```

Fourth, when pass 2 encounters a late `hardwareError` (`mcause = 19`) or `loadAccessFault` (`mcause = 5`), `MemBlock.GenExceptionVa` sees `isVirt = tlbcsr.priv.virt || exceptionIsHyper = false` with `satp = Bare`, selects `useBareAddr` (`ZeroExt` from `PAddrBits = 48`) instead of `useSv39Addr` (`SignExt` from bit 38), and zeroes `mtval[63:48]`:

```scala
// src/main/scala/xiangshan/mem/MemBlock.scala:1983-2021
    val useBareAddr =
      (isVirt && vsatpNone && hgatpNone) ||
      (!isVirt && (mode === CSRConst.ModeM)) ||
      (!isVirt && (mode =/= CSRConst.ModeM) && satpNone)
    val useSv39Addr =
      (isVirt && vsatpSv39) ||
      (!isVirt && (mode =/= CSRConst.ModeM) && satpSv39)
    ...
    val bareAddr   = ZeroExt(vaddr(PAddrBits - 1, 0), XLEN)
    val sv39Addr   = SignExt(vaddr.take(39), XLEN)
    ...
  io.mem_to_ooo.lsqio.vaddr := RegNext(
    GenExceptionVa(tlbcsr.priv.dmode, tlbcsr.priv.virt || exceptionIsHyper, exceptionVaNeedExt,
    tlbcsr.satp, tlbcsr.vsatp, tlbcsr.hgatp, exceptionVaddr)
  )
```

### Expected behavior

On a fast-replayed `HLV*` that takes a late `hardwareError` (`mcause = 19`) or `loadAccessFault` (`mcause = 5`), `isHyper` remains `1` across fast replay (just as `fullva` is preserved on `s1_in.isFastReplay` and `isHyper` is preserved on `s1_nc_with_data`) and `mtval` reports the full canonical guest virtual address `0xffffffff80200020`.

### Environment

- XiangShan: `kunminghu-v2` `f2145ad6dd`, `KunminghuV2Config`, 1 core, Verilator emu (`--no-diff`, because L2 `CtrlUnit` `0x38022000` error injection is not modeled by NEMU, and NEMU guided `hardwareError` forwarding uses DUT's `mtval` rather than independently computing it).
- Golden reference note: Spike `1.1.1-dev` and Sail-RISCV `0.16` do not model L2 `CtrlUnit` ECC injection (Spike defines `CAUSE_HARDWARE_ERROR_FAULT = 0x13` in `encoding.h` and `medeleg`, but never raises it). Both were cross-checked on an equivalent non-replayed faulting `hlv.d` (PMP load access fault, `mcause = 5`) at `0xffffffff80200020` and confirm canonical Sv39 `mtval = 0xffffffff80200020`.
- Build command:
  ```bash
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst
  ```

### To Reproduce

[loadunit-hlv-fastreplay-ishyper-mtval.zip](https://github.com/user-attachments/files/36739137/loadunit-hlv-fastreplay-ishyper-mtval.zip)

Attachment: `loadunit-hlv-fastreplay-ishyper-mtval.zip`. It contains `hlv-fastreplay-mtval.S`, `link.ld`, `build.sh` (rebuilds both `.bin` images and checks `SHA256SUMS`), the positive image (`hlv-fastreplay-mtval.bin`, placing a concurrent DCache bank-4 load immediately before `hlv.d`), the 1-knob control (`control-fenced-hlv.bin`, adding only `fence rw, rw` before `hlv.d` to prevent fast replay), and a short README.

Disassembly at `pc_hlv` (`0x800001e4`, confirming `hlv.d`, `funct7 = 0x36`):

```text
00000000800001e4 <pc_hlv>:
    800001e4:   6c0ecaf3    hlv.d   s5,(t4)
```

```bash
unzip loadunit-hlv-fastreplay-ishyper-mtval.zip -d repro && cd repro && sh build.sh
./build/emu -i hlv-fastreplay-mtval.bin --no-diff -C 25000
./build/emu -i control-fenced-hlv.bin   --no-diff -C 25000
```

| Image | Target / Mode | Result |
|---|---|---|
| `hlv-fastreplay-mtval.bin` | 1C (`--no-diff`) | Prints `T=08 B=08 G=00 C=13 V=0000ffff80200020`; `HIT BAD TRAP at pc = 0x800002ac`, `Guest cycle spent: 10503` |
| `control-fenced-hlv.bin` | 1C (`--no-diff`) | Prints `T=08 B=00 G=08 C=13 V=ffffffff80200020`; `HIT GOOD TRAP at pc = 0x8000029c`, `Guest cycle spent: 10111` |

#### Direct `LoadUnit` waveform attribution (`pc_hlv = 0x800001e4`)

Sampling the full-dump FST from the 1C run directly confirms that the target `hlv.d` at `0x800001e4` takes fast replay in the positive case (`inner_LoadUnit_1`), loses `isHyper` on pass 2 while preserving `fullva = 0xffffffff80200020`, and delivers `io_exceptionAddr_isHyper = 0` to `MemBlock.GenExceptionVa` (whereas in `control-fenced-hlv.bin`, `inner_LoadUnit_2` completes pass 1 with no bank conflict and `isHyper = 1`):

| Case & Pipe | Cycle | Stage (`pc = 0x800001e4`) | Key signals |
|---|---:|---|---|
| Positive (`LoadUnit_1`) | `6398` | Pass 1 `s0` | `s0_valid=1`, `io_tlb_req_valid=1`, `io_tlb_req_bits_hyperinst=1` (co-issued with bank-4 loads at `0x800001e0`/`0x800001e8` on `LoadUnit_2`/`LoadUnit_0`) |
| Positive (`LoadUnit_1`) | `6399` | Pass 1 `s1` | `s1_in_r_isFastReplay=0`, `io_tlb_resp_bits_excp_0_isHyper=1` |
| Positive (`LoadUnit_1`) | `6400` | Pass 1 `s2` | `s2_in_r_isFastReplay=0`, `s2_in_r_isHyper=1`, **`s2_bank_conflict=1`** |
| Positive (`LoadUnit_1`) | `6401` | Pass 1 `s3` / Pass 2 `s0` | `io_lsq_ldin_valid=0` (cancelled), **`io_fast_rep_out_valid=1`**, **`s0_valid=1`**, **`io_tlb_req_valid=0`** |
| Positive (`LoadUnit_1`) | `6402` | Pass 2 `s1` | **`s1_in_r_isFastReplay=1`**, **`io_tlb_resp_bits_excp_0_isHyper=0`** -> `s1_out.isHyper` cleared |
| Positive (`LoadUnit_1`) | `6403` | Pass 2 `s2` | `s2_in_r_isFastReplay=1`, **`s2_in_r_isHyper=0`**, `s2_bank_conflict=0` |
| Positive (`LoadUnit_1`) | `6404` | Pass 2 `s3` | `io_lsq_ldin_valid=1`, `fullva=0xffffffff80200020`, **`io_lsq_ldin_bits_isHyper=0`**, `tl_corrupt=1`, `exceptionVec_19=1`, `exceptionBuffer.io_req_1_bits_isHyper=0` |
| Positive (`MemBlock`/CSR) | `6407` -> `6411` | `GenExceptionVa` -> Trap | `inner_lsq.io_exceptionAddr_isHyper=0`, `lsqio_vaddr=0x0000ffff80200020` (`6407`) -> `trapEntryMEvent.out_mtval=0x0000ffff80200020` (`6411`) |
| Control (`LoadUnit_2`) | `6433`..`6435` | Pass 1 `s0`..`s2` | `io_tlb_req_valid=1`, `excp_0_isHyper=1`, `s2_in_r_isHyper=1`, **`s2_bank_conflict=0`**, `io_fast_rep_out_valid=0` |
| Control (`LoadUnit_2`) | `6436` | Pass 1 `s3` | `io_lsq_ldin_valid=1`, `fullva=0xffffffff80200020`, **`io_lsq_ldin_bits_isHyper=1`**, `tl_corrupt=1`, `exceptionVec_19=1`, `exceptionBuffer.io_req_2_bits_isHyper=1` |
| Control (`MemBlock`/CSR) | `6439` -> `6443` | `GenExceptionVa` -> Trap | `inner_lsq.io_exceptionAddr_isHyper=1`, `lsqio_vaddr=0xffffffff80200020` (`6439`) -> `trapEntryMEvent.out_mtval=0xffffffff80200020` (`6443`) |

### Additional context

_No response_
