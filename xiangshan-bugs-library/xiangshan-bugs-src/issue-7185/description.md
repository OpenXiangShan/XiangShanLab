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

In `BranchUnit`, `AddrAddModule` computes the full 64-bit branch target (`redirect.bits.fullTarget := addModule.io.target`), but `BranchUnit` hardcodes all three backend instruction-address fault flags to `false.B` and gates `redirect.valid` solely on `isMisPred`:

- [`BranchUnit.scala#L55-L72`](https://github.com/OpenXiangShan/XiangShan/blob/266718a739ffcc3472c3ecf0d9852ec35aa636aa/src/main/scala/xiangshan/backend/fu/wrapper/BranchUnit.scala#L55-L72)
- Compare [`JumpUnit.scala#L35-L49`](https://github.com/OpenXiangShan/XiangShan/blob/266718a739ffcc3472c3ecf0d9852ec35aa636aa/src/main/scala/xiangshan/backend/fu/wrapper/JumpUnit.scala#L35-L49)

```scala
  io.out.bits.res.redirect.get match {
    case redirect =>
      redirect.valid := io.out.valid && isMisPred
      ...
      redirect.bits.fullTarget := addModule.io.target
      ...
      redirect.bits.backendIAF := false.B
      redirect.bits.backendIPF := false.B
      redirect.bits.backendIGPF := false.B
  }
```

By contrast, `JumpUnit` evaluates `checkAccessFault` / `checkPageFault` / `checkGuestPageFault` on `jumpTarget` and asserts `redirectValid := io.in.valid && (needRedirect || redirect.hasBackendFault)`.

Because `BranchUnit` never sets `hasBackendFault` (and suppresses `redirect.valid` altogether when BPU already predicted the low 50-bit target or when a not-taken fall-through crosses `2^48` in `Bare` mode):
1. `TrapTvalMod` never records the full 64-bit target (`updateFromFlush = false`), and `Ftq` never sets `backendException` / `isFetchMalAddr` ([`Ftq.scala#L161-L165`](https://github.com/OpenXiangShan/XiangShan/blob/266718a739ffcc3472c3ecf0d9852ec35aa636aa/src/main/scala/xiangshan/frontend/ftq/Ftq.scala#L161-L165)).
2. Only the truncated 50/51-bit frontend PC reaches IFU/ITLB and ROB exception commit (`isFetchMalAddr = false`).
3. While `SignExt` in `genTrapVA` masks the missing upper bits under `Sv39`/`Sv48`, all three unsigned address modes (`Bare`, `Sv39x4`, and `Sv48x4`) zero-extend the truncated PC in [`CSREvent.scala#L100-L114`](https://github.com/OpenXiangShan/XiangShan/blob/266718a739ffcc3472c3ecf0d9852ec35aa636aa/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/CSREvent.scala#L100-L114) (`ZeroExt(addr(47, 0), 64)`, `ZeroExt(addr.take(42), 64)`, `ZeroExt(addr.take(51), 64)`) and ITLB zero-extends `gpaddr` from 51 bits in [`TLB.scala#L367-L376`](https://github.com/OpenXiangShan/XiangShan/blob/266718a739ffcc3472c3ecf0d9852ec35aa636aa/src/main/scala/xiangshan/cache/mmu/TLB.scala#L367-L376):
   - **`Sv39x4` (`vsatp = Bare, hgatp = Sv39x4`)**: a taken backward branch across `0x0` (e.g. `beq x0, x0, -2048` at `GPA = 0x0400`, target `0xFFFF_FFFF_FFFF_FC00`) raises `EX_IGPF (cause = 20)` with `sepc = stval = 0x0000_03FF_FFFF_FC00` (42-bit zero-extended) and `htval = 0x0001_FFFF_FFFF_FF00` (51-bit `GPA >> 2`) instead of `sepc = stval = 0xFFFF_FFFF_FFFF_FC00` and `htval = 0x3FFF_FFFF_FFFF_FF00`.
   - **`Sv48x4` (`vsatp = Bare, hgatp = Sv48x4`)**: a taken backward branch across `0x0` (e.g. `blt t0, x0, -16` at `GPA = 0x0004`, target `0xFFFF_FFFF_FFFF_FFF4`) raises `EX_IGPF (cause = 20)` with `sepc = stval = 0x0007_FFFF_FFFF_FFF4` and `htval = 0x0001_FFFF_FFFF_FFFD` instead of `0xFFFF_FFFF_FFFF_FFF4` and `0x3FFF_FFFF_FFFF_FFFD`.
   - **`Bare` (`M-mode` / `satp = Bare`, 48-bit physical address)**: a taken backward branch across `0x0` (`PC = 0x0400, beq -2048 -> 0xFFFF_FFFF_FFFF_FC00`) reports `mepc = mtval = 0x0000_FFFF_FFFF_FC00`, and a forward branch or not-taken fall-through across `2^48` (`0x0001_0000_0000_0400` / `0x0001_0000_0000_0000`) wraps bit 48 to `0x0000_0000_0000_0400` / `0x0000_0000_0000_0000`.

Note that restoring only lines 68–70 without updating line 57 to `redirect.valid := io.out.valid && (isMisPred || redirect.bits.hasBackendFault)` still fails whenever BPU predicts the low 50-bit target (`isMisPred = false`) or on a not-taken fall-through across `2^48`.

### Expected behavior

Per the RISC-V Privileged Specification, when a conditional branch or fall-through targets an out-of-range / non-canonical instruction address, `*epc` and `*tval` must hold the full 64-bit target virtual address, and `htval` / `mtval2` on an instruction guest-page fault must hold `(full 64-bit GPA) >> 2` (matching `JumpUnit` and Spike).

### Environment

- Software: Ubuntu 22.04.5 LTS / 24.04 LTS, gcc 11.4 / 13.3, Verilator 5.052, `riscv64-unknown-elf-gcc` 10.2.0 / 13.2.0, Spike 1.1.1-dev
- Repo:
  - Standalone `BranchUnit + TrapTvalMod + TrapEntry{M,HS}Event` verification (`tb_branchunit_fault.sv`): matches `266718a739ffcc3472c3ecf0d9852ec35aa636aa` (`kunminghu-v3` HEAD, `DefaultConfig`)
  - Full-core `XSTop` runs (`DefaultConfig`, 1 core): `3c75c53c90` (`BranchUnit.scala`, `JumpUnit.scala`, `TrapTvalMod.scala`, and `CSREvent.scala` are byte-identical through `266718a739ff`)
- Simulation setup (not `emu`/`difftest`/`TestHarness`):
  - Full-core runs use our standalone Verilator C++ AXI4 testbench around `XSTop` (topdown DPI stubbed, read-only commit/store signature monitors).
  - Full-core `fix` check applies `fix.diff` to `BranchUnit` (`BranchUnit.sv` + connecting the existing `jmp_io_instrAddrTransType_REG_{bare,sv39x4,sv48x4}` signals in `ExeUnitImp_1.sv`).

### To Reproduce

Reproducer files (`repro_branchunit.S`, `link.ld`, `tb_branchunit_fault.sv`, `BranchUnitNaiveFix.sv`, `BranchUnitFix.sv`, `xstop_vs_spike.log`, and `fix.diff`): https://gist.github.com/ttkxclr/704d721811d83b037b880190e7c31f63

1. **Full-core `XSTop` vs `Spike` bare-metal test (`repro_branchunit.S`)**:
   - Maps `GPA 0x0000..0x0FFF -> HPA 0x8002_0000` (4 KiB leaf) and `GPA 0x8000_0000..0xBFFF_FFFF` identity (1 GiB leaf) under `vsatp = Bare` and `hgatp = Sv39x4` / `Sv48x4`, delegating `EX_IGPF (20)` and `EX_VSCALL (10)` to HS-mode.
   - Executes 5 cases in VS-mode and records `(scause, sepc, stval, htval)`:

| Case | Instruction & GPA | `Spike` (`sepc` / `stval` / `htval`) | `XSTop` `orig` (`sepc` / `stval` / `htval`) | `XSTop` `fix` |
|---|---|---|---|---|
| 1 (`Sv39x4`, cold BPU) | `beq x0, x0, -2048` @ `0x0400` | `0xfffffffffffffc00` / `0xfffffffffffffc00` / `0x3fffffffffffff00` | **`0x000003fffffffc00` / `0x000003fffffffc00` / `0x0001ffffffffff00`** | matches `Spike` |
| 2 (`Sv39x4`, warm BPU hit) | `beq x0, x0, -2048` @ `0x0400` | `0xfffffffffffffc00` / `0xfffffffffffffc00` / `0x3fffffffffffff00` | **`0x000003fffffffc00` / `0x000003fffffffc00` / `0x0001ffffffffff00`** | matches `Spike` |
| 3 (`Sv48x4`, `t0 = -5`) | `blt t0, x0, -16` @ `0x0004` | `0xfffffffffffffff4` / `0xfffffffffffffff4` / `0x3ffffffffffffffd` | **`0x0007fffffffffff4` / `0x0007fffffffffff4` / `0x0001fffffffffffd`** | matches `Spike` |
| 4 (Control 1, `JumpUnit`) | `jal x0, -2048` @ `0x0400` | `0xfffffffffffffc00` / `0xfffffffffffffc00` / `0x3fffffffffffff00` | `0xfffffffffffffc00` / `0xfffffffffffffc00` / `0x3fffffffffffff00` | matches `Spike` |
| 5 (Control 2, not-taken) | `bne x0, x0, -2048; ecall` @ `0x0400` | `scause=10, sepc=0x404, stval=0, htval=0` | `scause=10, sepc=0x404, stval=0, htval=0` | matches `Spike` |

2. **Standalone Verilator subsystem check (`tb_branchunit_fault.sv`)**:

```text
[Test 1 Bare BEQ -2048 @ PC=0x400 (pred=NT)]
  EXP (Spec & JumpUnit) : mepc=0xfffffffffffffc00 mtval=0xfffffffffffffc00
  ORIG (HEAD 266718a739): mepc=0x0000fffffffffc00 mtval=0x0000fffffffffc00 -> FAIL
  NAIVE                 : mepc=0xfffffffffffffc00 mtval=0xfffffffffffffc00 -> PASS
  FIX (Certified)       : mepc=0xfffffffffffffc00 mtval=0xfffffffffffffc00 -> PASS
[Test 2 Bare BEQ +2048 @ PC=0xFFFF_FFFF_FC00 (BPU pred=TAKEN hit!)]
  EXP (Spec & JumpUnit) : mepc=0x0001000000000400 mtval=0x0001000000000400
  ORIG (HEAD 266718a739): mepc=0x0000000000000400 mtval=0x0000000000000400 -> FAIL
  NAIVE (no ||hasFault) : mepc=0x0000000000000400 mtval=0x0000000000000400 -> FAIL
  FIX (Certified)       : mepc=0x0001000000000400 mtval=0x0001000000000400 -> PASS
[Test 3 Sv48x4 BLT -16 @ GPA=0x0004 -> EX_IGPF to HS-mode]
  EXP (Spec & JumpUnit) : sepc=0xfffffffffffffff4 stval=0xfffffffffffffff4 htval=0x3ffffffffffffffd
  ORIG (HEAD 266718a739): sepc=0x0007fffffffffff4 stval=0x0007fffffffffff4 htval=0x0001fffffffffffd -> FAIL
  FIX (Certified)       : sepc=0xfffffffffffffff4 stval=0xfffffffffffffff4 htval=0x3ffffffffffffffd -> PASS
[Test 4 Sv39x4 BNE -32 @ GPA=0x0010 (BPU pred=TAKEN) -> EX_IGPF to HS-mode]
  EXP (Spec & JumpUnit) : sepc=0xfffffffffffffff0 stval=0xfffffffffffffff0 htval=0x3ffffffffffffffc
  ORIG (HEAD 266718a739): sepc=0x000003fffffffff0 stval=0x000003fffffffff0 htval=0x0001fffffffffffc -> FAIL
  NAIVE (no ||hasFault) : sepc=0x000003fffffffff0 stval=0x000003fffffffff0 htval=0x0001fffffffffffc -> FAIL
  FIX (Certified)       : sepc=0xfffffffffffffff0 stval=0xfffffffffffffff0 htval=0x3ffffffffffffffc -> PASS
[Test 5 Bare NOT-TAKEN BEQ Fall-Through @ PC=0xFFFF_FFFF_FFFC + 4 -> 0x0001_0000_0000_0000]
  EXP (Spec)            : mepc=0x0001000000000000 mtval=0x0001000000000000
  ORIG (HEAD 266718a739): mepc=0x0000000000000000 mtval=0x0000000000000000 -> FAIL
  NAIVE                 : mepc=0x0000000000000000 mtval=0x0000000000000000 -> FAIL
  FIX (Certified)       : mepc=0x0001000000000000 mtval=0x0001000000000000 -> PASS
[Random 10,000-Vector Sweep & Negative Controls]
  Non-interference (!hasBackendFault => FIX === ORIG) mismatches : 0 / 10000
  Directed + Random Error Summary: ORIG_FAILS=5 | NAIVE_FAILS=3 | FIX_FAILS=0
```

### Additional context

- Commit `67e78a5755` introduced `AddrAddModule` in `BranchUnit.scala` to compute the 64-bit branch target, but left `backend{IAF,IPF,IGPF}` hardcoded to `false.B` and `redirect.valid` gated only on `isMisPred`. Aligning lines 57 and 68–70 of `BranchUnit.scala` with `JumpUnit.scala` (`redirect.valid := io.out.valid && (isMisPred || redirect.bits.hasBackendFault)` and `io.instrAddrTransType.get.check{Access,Page,GuestPage}Fault(addModule.io.target)`) resolves all cases without affecting non-faulting branches.
- Note: `kunminghu-v2` (`be04022a0137`, `BranchUnit.scala#L53,#L65-L67`) also hardcodes `cfiUpdate.backend{IAF,IPF,IGPF} := false.B` and gates `redirect.valid` solely on `mispredict`.
