### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything relevant.
- [x] I have reproduced the issue using the latest commit on the target branch.
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the [AI use requirements](https://github.com/OpenXiangShan/XiangShan/blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.
- [ ] (Optional) I plan to submit a PR to address this issue.

### Branch

kunminghu-v3

### Describe the bug

In `StoreUnitS1` (`NewStoreUnit.scala`), `toSqAddr.vaddr` clears bits `[3:0]` via `alignVWordAddr` for all `isCbo` instructions and takes the unmasked `vaddr` rather than the DTLB's pointer-masked `fullva`, while `DeqModule` (`NewStoreQueue.scala`) directly reports `dataEntries.head.vaddr` to `ExceptionInfoGen` when a committed `Zicbom` request (`cbo.clean`, `cbo.flush`, `cbo.inval`) receives a bus-denied response (`io.toDCache.resp.bits.denied`) and raises `StoreAccessFault` (`cause = 7`):

- [`NewStoreUnit.scala#L348`](https://github.com/OpenXiangShan/XiangShan/blob/03e7d62e9596882d9937e88454f0f40fabbcb8a9/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala#L348) & [`NewStoreUnit.scala#L439-L443`](https://github.com/OpenXiangShan/XiangShan/blob/03e7d62e9596882d9937e88454f0f40fabbcb8a9/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala#L439-L443)
- [`NewStoreQueue.scala#L1141-L1152`](https://github.com/OpenXiangShan/XiangShan/blob/03e7d62e9596882d9937e88454f0f40fabbcb8a9/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala#L1141-L1152) & [`NewStoreQueue.scala#L2010-L2013`](https://github.com/OpenXiangShan/XiangShan/blob/03e7d62e9596882d9937e88454f0f40fabbcb8a9/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala#L2010-L2013)
- [`ExceptionInfoGen.scala#L102-L118`](https://github.com/OpenXiangShan/XiangShan/blob/03e7d62e9596882d9937e88454f0f40fabbcb8a9/src/main/scala/xiangshan/mem/lsqueue/ExceptionInfoGen.scala#L102-L118)

```scala
  // NewStoreUnit.scala#L439-L443 (StoreUnitS1)
  def alignVWordAddr(addr: UInt) = {
    Cat(addr(addr.getWidth - 1, DCacheVWordOffset), 0.U(DCacheVWordOffset.W))
  }
  toSqAddr.paddr := Mux(isCbo, alignVWordAddr(paddr), paddr)
  toSqAddr.vaddr := Mux(isCbo, alignVWordAddr(vaddr), vaddr)

  // NewStoreQueue.scala#L1144-L1145 (DeqModule)
  // TODO: why not fullVaddr and why don't have gpaddr ?
  io.exceptionInfo.bits.vaddr        := dataEntries.head.vaddr
```

This causes two `mtval`/`stval`/`vstval` (`xtval`) mismatches on post-commit `Zicbom` `StoreAccessFault` traps:

1. **Low 4 bits `rs1[3:0]` are zeroed in `xtval`**:
   - For any `cbo.clean`, `cbo.flush`, or `cbo.inval` whose `rs1[3:0] != 0` (e.g., `rs1 = 0x8000_0049`), `alignVWordAddr` stores `0x8000_0040` in `PhysicalStoreQueue.dataEntries`, so `DeqModule` -> `ExceptionInfoGen` reports `xtval = rs1 & ~0xf` (`0x8000_0040`) instead of `rs1` (`0x8000_0049`).
2. **Unmasked pointer-masking tag bits `rs1[49:48]` remain in `xtval`**:
   - PR `#6742` updated `stageInfo.fullva` for S1/S3 synchronous faults to use pointer-masked `tlbResp.bits.fullva`, but `toSqAddr.vaddr` still uses raw `vaddr`. Under `V = 1, vsatp.MODE = Bare, hgatp.MODE = Sv48x4` with `PMM = PMLEN16` (for example `rs1 = 0xabcd_0003_8000_0040`), `ExceptionInfoGen` zero-extends 50-bit `vaddr` (`sv48x4Addr = ZeroExt(vaddr.take(50), XLEN)`), reporting `0x0001_0003_8000_0040` instead of the pointer-masked effective address `0x0000_0003_8000_0040`.

### Expected behavior

- Per RISC-V CMO Specification (`cmo.adoc`, `[#norm:fault_excep_csr]`) and Spike (`riscv/mmu.h#L265`): although cache-block management instructions operate on an entire cache block, *"the effective address written to the `xtval` CSR on an exception caused by a cache-block management instruction is the effective address specified by the instruction"* (preserving `rs1[3:0]`).
- Per RISC-V Pointer Masking (`Ssnpm` / `Smnpm`, `[#norm:pm_csr_hw_apply]`), `xtval` on memory access exceptions must report the pointer-masked effective address (`fullva`).

### Environment

- Software: Ubuntu 22.04.5 LTS / macOS, Verilator 5.052, Python 3
- Repo:
  - Verified against `kunminghu-v3` HEAD `03e7d62e9596882d9937e88454f0f40fabbcb8a9` (`DefaultConfig`)
  - Elaborated 9-module `StoreUnitS1.sv` + `DeqModule.sv` + `EnterSbufferQueue.sv` + `ForwardModule.sv` + `ExceptionInfoGen.sv` (`DefaultConfig`, identical on the cited lines through `03e7d62e9596`)
- Simulation setup (not `emu`/`difftest`/`TestHarness`):
  - Standalone Verilator testbench (`tb_cbo_sq_tval.sv` + `mk_cbo_sq_dut.py`) instantiating unmodified 9-module `StoreUnitS1` + `DeqModule` + `ForwardModule` + `ExceptionInfoGen` (`ORIG`) side-by-side with patched RTL (`FIX`, matching `fix.diff`) across 50 `Zicbom` bus-denied `StoreAccessFault` cases and 100 negative controls (`cbo.zero` 16-byte `Sbuffer` mask, `ForwardModule` younger `lw` overlap blocking against uncommitted `cbo.*`, and 16B-aligned `PMM=Off` cases).

### To Reproduce

Reproducer files (`tb_cbo_sq_tval.sv`, `mk_cbo_sq_dut.py`, `run.sh`, and `fix.diff`): `https://gist.github.com/ttkxclr/2fd3528ecd4b282f4eca7f909a8ae653`

Run `./run.sh <path-to-xiangshan-build-rtl>`:

```text
[TEST 1] Zicbom StoreAccessFault (V=1, Bare+Sv48x4, PMLEN16, rs1=0xabcd000380000040): SPIKE=0x0000000380000040 | ORIG=0x0001000380000040(FAIL (unmasked [49:48] tag bits retained!)) | FIX=0x0000000380000040(PASS)
[TEST 2] Zicbom StoreAccessFault (V=1, Bare+Sv48x4, PMLEN16, rs1=0xabcd000380000047): SPIKE=0x0000000380000047 | ORIG=0x0001000380000040(FAIL (both [49:48] tag & [3:0] wrong!)) | FIX=0x0000000380000047(PASS)
[TEST 3] Zicbom StoreAccessFault (PMM=Off, rs1=0x0000000080000049): SPIKE=0x0000000080000049 | ORIG=0x0000000080000040(FAIL (low 4 bits zeroed!)) | FIX=0x0000000080000049(PASS)
[CTRL A] cbo.zero full 16B Sbuffer mask with unaligned rs1[3:0] (40 cases): ORIG=PASS | FIX=PASS
[CTRL B] ForwardModule younger lw overlap against uncommitted cbo.* (30 cases): ORIG=PASS | FIX=PASS
[CTRL C] 16B-aligned Zicbom with PMM=Disable (30 cases): ORIG=PASS | FIX=PASS
================================================================================
 SUMMARY: ZICBOM_TVAL_FAILS ORIG=50/50 | FIX=0/50 | CTRL_FAILS=0/100
```

### Additional context

Note that `dataEntries.vaddr[3:0] == 0` is relied upon internally by both `DeqModule` / `EnterSbufferQueue` (for `cbo.zero` 16-byte mask rotation `selectOffset = 0.U - dataEntries(i).vaddr(3, 0)` at `NewStoreQueue.scala#L954`) and `ForwardModule` (for full-block overlap blocking `storeRangeStart <= loadRangeEnd` at `NewStoreQueue.scala#L502-L505`). Sourcing `toSqAddr.vaddr` from pointer-masked `fullva(VAddrBits - 1, 0)` (keeping `alignVWordAddr` on `dataEntries.vaddr` for `isCbo`) while carrying the 4-bit `cboOffset = fullva(3, 0)` alongside `dataEntries` to reconstruct `DeqModule.io.exceptionInfo.bits.vaddr` preserves both `cbo.zero` mask generation and `ForwardModule` overlap blocking while reporting the exact pointer-masked `rs1` in `xtval`.
