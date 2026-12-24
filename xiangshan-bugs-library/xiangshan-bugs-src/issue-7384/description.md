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

When the L2 cache answers the page-table walker with a line that it marks `corrupt`, the walker takes the data as if it were good. The walk ends without an exception, and the access goes to the page that the damaged entry names. A plain load of the same entry raises the hardware-error exception (cause 19).

The L2 TLB reads only the data of the answer ([L2TLB.scala:512-518](https://github.com/OpenXiangShan/XiangShan/blob/f2145ad6dd8cd2568711123c28ea5859ef1a60f6/src/main/scala/xiangshan/cache/mmu/L2TLB.scala#L512-L518)):

```scala
when (mem.d.valid) {
  assert(mem.d.bits.source < MemReqWidth.U)
  refill_data(refill_helper._4) := mem.d.bits.data
}
// refill_data_tmp is the wire fork of refill_data, but one cycle earlier
val refill_data_tmp = WireInit(refill_data)
refill_data_tmp(refill_helper._4) := mem.d.bits.data
```

No file in `cache/mmu` uses `corrupt` or `denied`. In the generated `MemBlock.sv` both signals are left open where the answer reaches the walker (instance `inner_ptw_to_l2_buffer`: `.auto_in_d_bits_denied (/* unused */)`, `.auto_in_d_bits_corrupt (/* unused */)`). The load unit does use them ([LoadUnit.scala:1666-1668](https://github.com/OpenXiangShan/XiangShan/blob/f2145ad6dd8cd2568711123c28ea5859ef1a60f6/src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala#L1666-L1668)).

`kunminghu-v3` has the same two assignments at `d42c05513` ([L2TLB.scala:588-594](https://github.com/OpenXiangShan/XiangShan/blob/d42c05513be1dc1dee9e1541bbcc8bbf85ed3dc2/src/main/scala/xiangshan/cache/mmu/L2TLB.scala#L588-L594)). We read that branch only and did not run it.

### Expected behavior

The access whose walk reads the corrupt entry should raise a hardware-error exception. The privileged manual says in a note that this exception is "triggered when corrupted or uncorrectable data is accessed explicitly or implicitly by an instruction", and a read of the page table is an implicit access.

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
  - NEMU commit id (if difftest failed with NEMU): not used
  - SPIKE commit id (if difftest failed with SPIKE): not used
- Build & Run
  - Build command: `make emu CONFIG=MinimalConfig -j 10`
  - Run command (if applicable): `./build/emu --no-diff -i ptw_corrupt.bin -C 200000`

### To Reproduce

`ptw_corrupt.S` below is complete. It makes the data error with XiangShan's own L1 D-cache error injection (control unit at `0x38022000`):

1. It maps one page to `PAGE_A` and flushes the TLB.
2. It toggles one bit of the leaf entry (the lowest PPN bit) while the line leaves the L1 D-cache. The L2 cache now holds the line and marks it corrupt.
3. It loads through the mapping, then loads the entry itself.

```
riscv64-unknown-elf-gcc -march=rv64g_zicsr -mabi=lp64d -static -mcmodel=medany -nostdlib -nostartfiles -Wl,-n -Ttext=0x80000000 ptw_corrupt.S -o ptw_corrupt.elf
riscv64-unknown-elf-objcopy -O binary ptw_corrupt.elf ptw_corrupt.bin
```

Results on the unmodified simulator, the same with `MinimalConfig` and `DefaultConfig`:

| Program | Result |
|---|---|
| `ptw_corrupt.bin` | `HIT BAD TRAP`: the translated load returns the data of `PAGE_B`, no exception; the plain load of the entry takes cause 19 |
| the same with `-DCONTROL` (nothing injected) | `HIT GOOD TRAP`: the data of `PAGE_A` |

<details><summary>ptw_corrupt.S</summary>

```asm
# A leaf page-table entry whose cache line carries a data error is still used by the page-table walk.
# The error is made with XiangShan's own L1 D-cache error injection (control unit at 0x38022000).
# a0 at the end: 0 = the translated load trapped, or (-DCONTROL) returned the right value;
#                1 = it returned the data of the page that the damaged entry names, without a trap,
#                    and the plain load of the same entry took cause 19;
#                2 = anything else (the simulator prints ABORT).
# -DCONTROL: the same program, nothing injected.
.equ CTRL,   0x38022000                 # L1D error injection: control, then delay, then 8 bank masks
.equ PAGE_A, 0x80400000                 # the page that the entry maps
.equ PAGE_B, 0x80401000                 # the page that it names after bit 10 (lowest PPN bit) is toggled
.equ VA,     (129 << 30) | (83 << 21) | (165 << 12)
.section .text.init,"ax",@progbits
.globl _start
.option norvc
.option norelax
_start:
    csrsi 0x744, 8                      # mnstatus.NMIE
    li    t0, 1 << 42                   # mstatus.MDT is 1 after reset
    csrc  mstatus, t0
    la    t0, handler
    csrw  mtvec, t0
    li    t0, -1
    csrw  pmpaddr0, t0
    li    t0, 0x1f
    csrw  pmpcfg0, t0                   # all memory open
    li    s1, PAGE_A
    li    s2, PAGE_B
    li    s3, 0xaaaaaaaaaaaaaaaa
    li    s4, 0xbbbbbbbbbbbbbbbb
    sd    s3, 0(s1)
    sd    s4, 0(s2)
    la    t0, root                      # Sv39: root[129] -> mid, mid[83] -> leaf, leaf[165] -> PAGE_A
    la    t1, mid
    srli  t2, t1, 2
    ori   t2, t2, 1
    sd    t2, 129*8(t0)
    la    s5, leaf
    srli  t2, s5, 2
    ori   t2, t2, 1
    sd    t2, 83*8(t1)
    addi  s5, s5, 165*8                 # s5: address of the leaf entry
    li    s6, (PAGE_A >> 2) | 0xc7      # D A R W V
    sd    s6, 0(s5)
    srli  t0, t0, 12
    li    t1, 8 << 60
    or    t0, t0, t1
    csrw  satp, t0
    fence

    # Push the line of the entry out of the L1 D-cache with one toggled bit (bank 5, bit 10).
    li    s7, CTRL
    li    t0, 1 << 10
    sd    t0, 0x10 + 5*8(s7)
#ifdef CONTROL
    li    s8, 0
#else
    li    s8, (1 << (4 + 5)) | 8 | 1    # bank 5, data array, once, enable
#endif
    andi  s9, s5, -64
    li    s10, 4096
    li    s11, 20
1:  fence
    sd    s8, 0(s7)
    fence iorw, iorw
    ld    t0, 0(s7)
    add   s9, s9, s10                   # a line of the same set
    ld    t0, 8(s9)
    fence
    li    t1, 200
2:  addi  t1, t1, -1
    bnez  t1, 2b
    addi  s11, s11, -1
    bnez  s11, 1b
    la    t0, other
    ld    t0, 5*8(t0)                   # takes an injection that is still waiting
    sfence.vma

    # The translated load, as S mode.
    li    a4, 0
    li    a1, 0
    li    t2, VA
    li    t0, 0x1800
    csrc  mstatus, t0
    li    t0, 0x20800                   # MPRV, MPP = S
    csrs  mstatus, t0
    ld    a1, 0(t2)
    li    t0, 0x20000
    csrc  mstatus, t0
    mv    a2, a4                        # its cause, 0 = no trap

    # A plain load of the entry itself.
    li    a4, 0
    li    a3, 0
    ld    a3, 0(s5)
    mv    a5, a4                        # its cause, 0 = no trap

    li    a0, 0
    bnez  a2, end                       # the walk trapped
    beq   a1, s3, end                   # right value
    li    a0, 1
    bne   a1, s4, 8f                    # not the page of the damaged entry
    li    t1, 19
    bne   a5, t1, 8f                    # the plain load did not take the hardware error
    j     end
8:
    li    a0, 2
end:
#ifdef TOHOST
    slli  t0, a0, 1
    ori   t0, t0, 1
    la    t1, tohost
    sd    t0, 0(t1)
#else
    .word 0x0005006b                    # end of simulation, a0 = 0: good trap
#endif
3:  j     3b

.balign 4
handler:                                # a4 = cause; continue after the instruction, in M mode without MPRV
    csrw  mscratch, t0
    li    t0, 0x20000
    csrc  mstatus, t0
    li    t0, 0x1800
    csrs  mstatus, t0
    csrr  a4, mcause
    csrr  t0, mepc
    addi  t0, t0, 4
    csrw  mepc, t0
    csrr  t0, mscratch
    mret

.section .tohost,"aw",@progbits
.balign 64
.globl tohost
tohost: .dword 0
.balign 64
.globl fromhost
fromhost: .dword 0
.bss
.balign 4096
root:  .zero 4096
mid:   .zero 4096
leaf:  .zero 4096
other: .zero 4096 * 21
```

</details>

### Additional context

- We saw the same with a damaged pointer entry, and with a G-stage entry (a guest's load and store then reach a host page that the undamaged entry does not name). When the damaged bit is `U` or `W`, a U-mode load reads a supervisor page, or a U-mode store writes a read-only page. PMP still holds.
- An error in the line is needed first. In our runs the error comes only from the injection unit, which an unprivileged program reaches only if it is mapped for it. The same mark is set by the L2's data ECC and by a CHI answer with a data error or poison; we did not run those.
- `denied` is dropped in the same place. We did not see it happen.
- A possible fix is to collect `denied` and `corrupt` over both beats, to keep such a line out of the page cache, and to end the walk with a hardware error (`corrupt`) or an access fault (`denied`). We built `MinimalConfig` with such a change: our other programs, which print the cause, then take cause 19, and the program above ends in `HIT GOOD TRAP`. Of 28 riscv-tests, 24 pass on both builds, and the same 4 reach our limit of 60,000 cycles on both. We can send the change if it is useful.
