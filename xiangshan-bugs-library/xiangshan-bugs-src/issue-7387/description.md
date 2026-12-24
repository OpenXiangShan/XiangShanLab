### Before start

- [x] I have read the RISC-V ISA Manual and XiangShan Documents, and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything relevant.
- [x] I have reproduced the issue using the latest commit on the target branch.
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the AI use requirements, manually reviewed the AI-assisted content, and verified its accuracy.
- [ ] (Optional) I plan to submit a PR to address this issue.

### Branch

kunminghu-v2

### Describe the bug

A 64 KiB NAPOT range may also contain an ordinary 4 KiB PTE that gives the same translation. If this ordinary PTE is in the upper half of the range and its page is used first, later loads, stores and fetches to other pages of the upper half go to the wrong physical page, without an exception.

Example: VA `0x40000000` to PA `0x80030000`, 64 KiB. PTE 9 is an ordinary PTE for `0x80039000`, the other 15 are NAPOT PTEs. After one access to page 9, pages a to f all reach the physical page `0x80038000`.

The L2 TLB builds a sector entry from the eight PTEs of one group ([L2TLB.scala:841-851](https://github.com/OpenXiangShan/XiangShan/blob/f2145ad6dd8cd2568711123c28ea5859ef1a60f6/src/main/scala/xiangshan/cache/mmu/L2TLB.scala#L841-L851), `merge_ptwResp_to_sector_ptwResp`). A neighbour is added if its upper PPN bits, PBMT, permissions and fault bits are equal to those of the requested PTE. The N bit is not compared. The neighbour's `ppn_low` is then copied from its PTE. In a NAPOT PTE these low bits are the encoding of the size (`ppn[3:0] = 1000`) and not a part of the address, so each NAPOT neighbour gets `ppn_low = 0`, the first page of the group.

The N bit was compared before #4396. That PR added `not_super` for the case in which the requested PTE is the NAPOT PTE, and removed the comparison of N (`n_equal`). The other case is left open: the requested PTE is ordinary and its neighbour is NAPOT.

`kunminghu-v3` has the same comparison at `1b10e2b03` ([L2TLB.scala:1000-1008](https://github.com/OpenXiangShan/XiangShan/blob/1b10e2b03539c004eadbf8e69a580e8c5169ddd9/src/main/scala/xiangshan/cache/mmu/L2TLB.scala#L1000-L1008)). We read that branch only and did not run it. The open PR #6778 for `kunminghu-v3` rewrites this function and no longer merges a NAPOT neighbour (`ordinaryCandidate`). Its description does not name this problem, and `kunminghu-v2` is not changed.

### Expected behavior

Every page of the range reaches its own physical page. All 16 PTEs give the same translations here, so there is no inconsistency between them. The Svnapot chapter does not forbid such a mix. Its note makes the OS responsible that "there are no inconsistencies between NAPOT PTEs and other NAPOT or non-NAPOT PTEs that overlap the same address range". A cached copy of a NAPOT PTE for page j must have its low PPN bits "replaced by" those of j. No PTE of the program translates page a to `0x80038000`.

This differs from #7101: there one PTE was invalid, so the PTEs did not agree. Here all 16 PTEs are valid and agree.

### Environment

- Hardware
  - Memory (GB): 376
  - Storage (GB): 1800 (375 free)
- Software
  - Operating system: Ubuntu 24.04.4 LTS
  - gcc version: gcc (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0
  - clang version: Ubuntu clang version 18.1.3 (1ubuntu1)
  - java version: openjdk version "21.0.12" 2026-07-21
  - mill version: 0.12.3
  - verilator version: Verilator 5.054 2026-11-01
  - gsim version: not used
- Repo
  - XiangShan commit id: `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` (latest of `kunminghu-v2`, `MinimalConfig` and `DefaultConfig`)
  - NEMU commit id (if difftest failed with NEMU): the `riscv64-nemu-interpreter-so` of `ready-to-run` at `05f8ea6`
  - SPIKE commit id (if difftest failed with SPIKE): not used
- Build & Run
  - Build command: `make emu CONFIG=MinimalConfig -j 10`
  - Run command (if applicable): `./build/emu --no-diff -i napot_mix.bin -C 60000`

### To Reproduce

`napot_mix.S` below is complete (S mode, Sv39). It prints one digit for each of the 16 virtual pages: the physical page that the access reached.

```
riscv64-unknown-elf-gcc -march=rv64gc_zicsr_zifencei -mabi=lp64 -mcmodel=medany -nostdlib -nostartfiles -Ttext=0x80000000 -DODD=1 -DFIRST=9 -DFENCE=0 -DACC=0 napot_mix.S -o napot_mix.elf
riscv64-unknown-elf-objcopy -O binary napot_mix.elf napot_mix.bin
```

Results on the unmodified simulator, the same with `MinimalConfig` and `DefaultConfig`:

| ODD | FIRST | FENCE | ACC | PTEs | Printed | End |
|---|---|---|---|---|---|---|
| 1 | 9 | 0 | 0 (load) | PTE 9 ordinary | `0123456789888888` | `EXIT` (6 pages wrong) |
| 1 | 9 | 0 | 1 (store) | PTE 9 ordinary | `0123456789888888` | `EXIT` (6 pages wrong) |
| 1 | 9 | 0 | 2 (fetch) | PTE 9 ordinary | `0123456789888888` | `EXIT` (6 pages wrong) |
| 0 | 9 | 0 | 0, 1, 2 | all NAPOT | `0123456789abcdef` | `HIT GOOD TRAP` |
| 1 | 10 | 0 | 0 | PTE 9 ordinary, page a used first | `0123456789abcdef` | `HIT GOOD TRAP` |
| 1 | 9 | 1 | 0 | PTE 9 ordinary, `sfence.vma` after the first access | `0123456789abcdef` | `HIT GOOD TRAP` |
| 3 | 3 | 0 | 0 | PTE 3 ordinary, page 3 used first | `0123456789abcdef` | `HIT GOOD TRAP` |

The complete source is at the end.

In the last row the upper PPN bits differ (`0x80030 >> 3` and `0x80038 >> 3`), so nothing is merged. The wrong page is therefore always the first page of the upper half of the same 64 KiB range.

With difftest (NEMU) the first program stops with `a0` different: right = `0x000000000000000a`, wrong = `0x0000000000000008`, the value of the load from page a. Spike with `Svnapot` reaches the right page in all nine runs (with a version of the program that ends through `tohost`).

### Additional context

**A possible fix.** Compare N again, in addition to `not_super`. With this change all nine runs above end with `0123456789abcdef` (`MinimalConfig`). We ran no other tests with it.

```diff
diff --git a/src/main/scala/xiangshan/cache/mmu/L2TLB.scala b/src/main/scala/xiangshan/cache/mmu/L2TLB.scala
index f97ab49ab0..10105c9226 100644
--- a/src/main/scala/xiangshan/cache/mmu/L2TLB.scala
+++ b/src/main/scala/xiangshan/cache/mmu/L2TLB.scala
@@ -842,11 +842,13 @@ class L2TLBImp(outer: L2TLB)(implicit p: Parameters) extends PtwModule(outer) wi
       val ppn_equal = pte.entry(i).ppn === pte.entry(OHToUInt(pte.pteidx)).ppn
       val pbmt_equal = pte.entry(i).pbmt === pte.entry(OHToUInt(pte.pteidx)).pbmt
       val perm_equal = pte.entry(i).perm.getOrElse(0.U.asTypeOf(new PtePermBundle)).asUInt === pte.entry(OHToUInt(pte.pteidx)).perm.getOrElse(0.U.asTypeOf(new PtePermBundle)).asUInt
+      // the low PPN bits of a NAPOT PTE are an encoding, not an address: do not merge it with a 4 KiB PTE
+      val n_equal = pte.entry(i).n.getOrElse(0.U) === pte.entry(OHToUInt(pte.pteidx)).n.getOrElse(0.U)
       val v_equal = pte.entry(i).v === pte.entry(OHToUInt(pte.pteidx)).v
       val af_equal = pte.entry(i).af === pte.entry(OHToUInt(pte.pteidx)).af
       val pf_equal = pte.entry(i).pf === pte.entry(OHToUInt(pte.pteidx)).pf
       val cf_equal = if (HasBitmapCheck) pte.entry(i).cf === pte.entry(OHToUInt(pte.pteidx)).cf else true.B
-      ptw_sector_resp.valididx(i) := ((ppn_equal && pbmt_equal && perm_equal && v_equal && af_equal && pf_equal && cf_equal) || !pte.not_super) && !pte.not_merge
+      ptw_sector_resp.valididx(i) := ((ppn_equal && n_equal && pbmt_equal && perm_equal && v_equal && af_equal && pf_equal && cf_equal) || !pte.not_super) && !pte.not_merge
       ptw_sector_resp.ppn_low(i) := pte.entry(i).ppn_low
     }
     ptw_sector_resp.valididx(OHToUInt(pte.pteidx)) := true.B
```

<details><summary>napot_mix.S</summary>

```asm
# An ordinary 4 KiB PTE inside a 64 KiB NAPOT range, consistent with it; Sv39, S mode.
# VA 0x40000000..0x4000ffff -> PA 0x80030000..0x8003ffff: 16 NAPOT PTEs (N = 1, ppn[3:0] = 8). With ODD=1, PTE 9 is the
# ordinary PTE of the same translation (ppn = 0x80039, same bits 7:0); with ODD=3 PTE 3 is (ppn = 0x80033).
# The program uses page FIRST, then pages 8..15, 0..7, and prints for each page 0..f the physical page that it reached
# ("0123456789abcdef" is right). a0 at the end = number of wrong pages (0: HIT GOOD TRAP).
# ACC: 0 load, 1 store, 2 fetch. FENCE=1: sfence.vma after the first access.
#define VA 0x40000000
  .globl _start
_start:
  la t0, handler
  csrw mtvec, t0
  li t0, -1
  csrw pmpaddr0, t0
  li t0, 0x1f
  csrw pmpcfg0, t0
  csrw medeleg, zero
  csrw mideleg, zero
  csrw mie, zero
  li s0, 0x80010000                # root
  li t1, (0x80000000>>2) | 0xcf
  sd t1, 16(s0)
  li t1, (0x80011000>>2) | 1
  sd t1, 8(s0)
  li s1, 0x80011000
  li t1, (0x80012000>>2) | 1
  sd t1, 0(s1)
  li s2, 0x80012000
  li t1, (0x80038000>>2) | 0xcf    # NAPOT leaf V R W X A D
  li t2, 1
  slli t2, t2, 63
  or t1, t1, t2
  li t3, 0
1: slli t4, t3, 3
  add t4, t4, s2
  sd t1, 0(t4)
  addi t3, t3, 1
  li t5, 16
  bne t3, t5, 1b
#if ODD == 3
  li t1, (0x80033000>>2) | 0xcf
  sd t1, 24(s2)
#elif ODD
  li t1, (0x80039000>>2) | 0xcf
  sd t1, 72(s2)
#endif
  # fill the 16 pages
  li t3, 0
  li t4, 0x80030000
2: sd t3, 0(t4)
  li t5, 0
3: slli t6, t5, 3
  add t6, t6, t4
  li a0, 0xee
  sd a0, 8(t6)
  addi t5, t5, 1
  li a0, 16
  bne t5, a0, 3b
  slli a0, t3, 20
  ori a0, a0, 0x513                # addi a0, x0, i
  sw a0, 0x200(t4)
  li a0, 0x8067                    # ret
  sw a0, 0x204(t4)
  li a0, 4096
  add t4, t4, a0
  addi t3, t3, 1
  li a0, 16
  bne t3, a0, 2b
  fence rw, rw
  fence.i
  li t0, 0x80010
  li t1, 8
  slli t1, t1, 60
  or t0, t0, t1
  csrw satp, t0
  sfence.vma
  li t0, 0x1800
  csrc mstatus, t0
  li t0, 0x0800
  csrs mstatus, t0
  la t0, smode
  csrw mepc, t0
  mret

  .align 6
acc:                               # a1 = page index; a0 = result (load, fetch)
  mv s5, ra
  slli t0, a1, 12
  li t1, VA
  add t0, t0, t1
#if ACC == 0
  ld a0, 0(t0)
#elif ACC == 1
  slli t2, a1, 3
  add t0, t0, t2
  li a0, 0x50
  sd a0, 8(t0)
  fence rw, rw
#else
  addi t0, t0, 0x200
  jalr ra, 0(t0)
#endif
  mv ra, s5
  ret
  .align 6
smode:
  li s7, 0x80014000                # results
  li a1, FIRST
  jal acc
  and t3, a0, zero
#if FENCE
  sfence.vma
#endif
  li s8, 0
4: addi a1, s8, 8
  andi a1, a1, 15
  add a1, a1, t3
  jal acc
  slli t4, a1, 3
  add t4, t4, s7
  sd a0, 0(t4)
  and t3, a0, zero
  addi s8, s8, 1
  li t5, 16
  bne s8, t5, 4b
  fence rw, rw
  ecall

  .align 6
handler:
  li s9, 0x40600004                # uartlite tx
  csrr s3, mcause
  li t0, 9
  beq s3, t0, 5f
  li t0, 'T'
  sb t0, 0(s9)
  addi a0, s3, 0x40
  j fin
5: li s7, 0x80014000
  li s8, 0                         # index
  li s6, 0                         # wrong pages
6: 
#if ACC == 1
  li t1, 0                         # look for the physical page that got the store
  li t2, 0x80030000
  slli t3, s8, 3
  add t2, t2, t3
7: ld t4, 8(t2)
  li t5, 0x50
  beq t4, t5, 8f
  li t5, 4096
  add t2, t2, t5
  addi t1, t1, 1
  li t5, 16
  bne t1, t5, 7b
8:
#else
  slli t1, s8, 3
  add t1, t1, s7
  ld t1, 0(t1)
#endif
  beq t1, s8, 9f
  addi s6, s6, 1
9: la t2, hex
  andi t3, t1, 31
  add t2, t2, t3
  lb t2, 0(t2)
  sb t2, 0(s9)
  addi s8, s8, 1
  li t5, 16
  bne s8, t5, 6b
  mv a0, s6
fin:
  li t0, 10
  sb t0, 0(s9)
  fence
  .word 0x0005006b
1: j 1b
hex: .ascii "0123456789abcdef????????????????"
```

</details>
