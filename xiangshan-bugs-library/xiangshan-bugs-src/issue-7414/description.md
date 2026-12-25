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

If the L2 cache returns a line with `corrupt` for an AMO, the AMO raises a hardware error exception (cause 19). However, the L1 D-cache still computes the result and writes it into the line. When the line has left the caches, a normal load reads the new value without an exception. If software executes the AMO again after the trap, the operation is applied more than once. In our test, three trapping `amoadd.d` instructions increased the word by three. The same happens with `sc.d` and `amocas.d`: they take the exception, and the word has the new value afterwards.

In `MainPipe`, neither the error of the refill nor the error flag of the line stops the write. If the AMO hits, the write is controlled by `s3_can_do_amo_write`, which does not depend on the error flag ([MainPipe.scala:623-624](https://github.com/OpenXiangShan/XiangShan/blob/f2145ad6dd8cd2568711123c28ea5859ef1a60f6/src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala#L623-L624)):

```scala
val s3_can_do_amo = (s3_req.miss && !s3_req.probe && s3_req.isAMO) || s3_amo_hit
val s3_can_do_amo_write = s3_can_do_amo && isWrite(s3_req.cmd) && !s3_sc_fail && !s3_cas_fail
```

If the AMO misses, the whole line is written because of `s3_req.miss` ([line 684](https://github.com/OpenXiangShan/XiangShan/blob/f2145ad6dd8cd2568711123c28ea5859ef1a60f6/src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala#L684)), and the result of the AMO is merged into it without a check for the error of the refill ([lines 698-707](https://github.com/OpenXiangShan/XiangShan/blob/f2145ad6dd8cd2568711123c28ea5859ef1a60f6/src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala#L698-L707)). The error is stored in the error flag of the line and passed on in the response (`atomic_hit_resp.tl_error`, line 882), and `AtomicsUnit` raises the exception from it.

On `kunminghu-v3`, commit 3f9319c6c added `s3_amo_uec`, which prevents the write if the L1 D-cache itself finds an uncorrectable error on a hit. As far as we can see from the code at 015c647a0, it does not cover an error that comes with the refill from the L2 cache. We have not run `kunminghu-v3`.

A possible fix is to leave the word unchanged if the refill has an error or the line is marked with one. This has to be done in the three places where the word is merged, because AMOs, SC and AMOCAS have separate masks:

```scala
val s3_amo_tl_error = s3_l2_error_wb.asUInt.orR || s3_flag_error_beu.asUInt.orR
// in the loop over the banks (lines 699-727)
val wmask = Mux(s3_req.word_idx === i.U && !s3_amo_tl_error, ~0.U(wordBytes.W), 0.U(wordBytes.W))
// SC: the mask of s3_sc_data_merged(i), which is assigned at line 708 and again at line 799
Mux(s3_req.word_idx === i.U && !s3_sc_fail && !s3_amo_tl_error, s3_req.amo_mask, 0.U(wordBytes.W))
// AMOCAS
val l_select = !s3_cas_fail && !s3_amo_tl_error && s3_req.word_idx === i.U
val h_select = !s3_cas_fail && !s3_amo_tl_error && s3_req.cmd === M_XA_CASQ && ...
```

We tested this change by hand in the generated Verilog of f2145ad6d with `MinimalConfig`, not as the Chisel code above, which we have not compiled. The tree had two other small local changes that are not related to this issue. With the change, the word is still 100 after the trapping AMO, SC and AMOCAS, also with three AMOs in a row and in U mode, and the runs without an injected error give 101 as before. When we changed only the mask of the AMOs, SC and AMOCAS still wrote the word.

### Expected behavior

An AMO that raises an exception should not change the memory. The word should still hold the old value after the trap.

### Environment

- Hardware
  - Memory (GB): 376
  - Storage (GB): 1800 (97 free)
- Software
  - Operating system: Ubuntu 24.04.4 LTS
  - gcc version: gcc (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0
  - clang version: Ubuntu clang version 18.1.3 (1ubuntu1)
  - java version: openjdk version "21.0.12" 2026-07-21
  - mill version: 0.12.3
  - verilator version: Verilator 5.054 2026-11-01
  - gsim version: not used
- Repo
  - XiangShan commit id: e1a63206ecbca2688d598ae9e720545913ef2fde (head of `kunminghu-v2` on 2026-12-25), and f2145ad6dd8cd2568711123c28ea5859ef1a60f6
  - NEMU commit id (if difftest failed with NEMU): not used
  - SPIKE commit id (if difftest failed with SPIKE): not used
- Build & Run
  - Build command: `make emu CONFIG=MinimalConfig -j 10`
  - Run command (if applicable): `./build/emu --no-diff -C 200000 -i amo.bin`

### To Reproduce

The program below is complete. It uses the error injection of the L1 D-cache (control unit at `0x38022000`) and does the following:

1. It stores 100 to a word, and then toggles one bit of another word of the same line while the line is written back to the L2 cache. The L2 cache now holds the line and marks it as corrupt.
2. It executes `amoadd.d` with the value 1 on the first word. The AMO takes cause 19, and the handler skips it.
3. It loads other lines until the line has left the caches, and then reads the word with a normal load.

```
riscv64-unknown-elf-gcc -march=rv64g -mabi=lp64d -static -mcmodel=medany -nostdlib -nostartfiles -Wl,-n -Ttext=0x80000000 amo_corrupt.S -o amo.elf
riscv64-unknown-elf-objcopy -O binary amo.elf amo.bin
```

| Program | Result |
|---|---|
| `amo_corrupt.S` | `HIT BAD TRAP`: the AMO takes cause 19, and the load returns 101 without an exception |
| with `-DTHREE` (three AMOs in a row, each one traps) | `HIT BAD TRAP`: the load returns 103 without an exception |
| with `-DUSER` (the AMO is executed in U mode) | `HIT BAD TRAP`: the load returns 101 without an exception |
| with `-DCAS` (an `amocas.d` instead of the `amoadd.d`) | `HIT BAD TRAP`: the `amocas.d` takes cause 19, and the load returns 101 without an exception |
| with `-DSC` (an `lr.d` and an `sc.d` instead of the `amoadd.d`) | `HIT BAD TRAP`: both take cause 19, and the load returns 101 without an exception |
| with `-DLOAD` (a load instead of the AMO) | `HIT GOOD TRAP`: the first load takes cause 19, and the word is still 100 |
| with `-DCONTROL` (nothing is injected) | `HIT GOOD TRAP`: no exception, and the word is 101 |

These are the results with `MinimalConfig`, and they are the same at e1a63206e and f2145ad6d. We also ran the first and the last program with `DefaultConfig` at f2145ad6d, with the same results. With `-DCONTROL`, the `sc.d` and the `amocas.d` also complete without an exception and the word is 101.

<details><summary>amo_corrupt.S</summary>

```asm
# An atomic instruction (AMO) that takes a hardware error exception still writes its result.
# The error is made with XiangShan's own L1 D-cache error injection (control unit at 0x38022000).
# The word at data+8 holds 100. Bit 10 of another word of the same line (data+40) is toggled on the way to the L2 cache.
# amoadd.d adds 1 to the word and takes cause 19. The line then leaves the caches, and a plain load reads the word.
# a0 at the end: 0 = the word is still 100, or the last load trapped, or (-DCONTROL) the AMO did not trap and the word is 101
#                1 = the AMO took cause 19, and the plain load returns 101 without a trap
#                2 = anything else (the simulator prints ABORT)
# -DCONTROL: the same program, nothing injected.   -DLOAD: a plain load in place of the AMO   -DUSER: the AMO is executed in U mode
# -DTHREE: three AMOs in a row (each one traps), and the word is then compared with 103
# -DCAS: an amocas.d in place of the amoadd.d   -DSC: an lr.d and an sc.d in place of it; the cause is the one of the sc.d
.equ CTRL,   0x38022000                 # L1D error injection: control, then delay, then 8 bank masks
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
    la    s5, data
    li    t0, 100
    sd    t0, 8(s5)
    fence

    # Push the line out of the L1 D-cache with one toggled bit (bank 5, bit 10).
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

    # The AMO on this line.
    li    a4, 0
    addi  s6, s5, 8
    li    t2, 1
#ifdef USER
    li    t0, 0x1800
    csrc  mstatus, t0
    la    t0, 5f
    csrw  mepc, t0
    mret
5:
#endif
#ifdef LOAD
    ld    a1, 0(s6)
#elif defined(CAS)
    li    a1, 100
    li    t2, 101
    .insn r 0x2f, 3, 0x14, a1, s6, t2   # amocas.d a1, t2, (s6): 100 becomes 101
#elif defined(SC)
    li    a1, 7                         # stays 7 if the sc.d traps
    li    t2, 101
    li    t5, 0
    la    t0, 6f
    csrw  mtvec, t0
    lr.d  t1, (s6)                      # takes the error too, and continues at 6
.balign 4
6:  bnez  t5, 7f
    li    t5, 1
    sc.d  a1, t2, (s6)
7:  la    t0, handler
    csrw  mtvec, t0
    li    t0, 7
    bne   a1, t0, 8f
    csrr  a4, mcause
8:
#else
    amoadd.d a1, t2, (s6)
#ifdef THREE
    amoadd.d a1, t2, (s6)
    amoadd.d a1, t2, (s6)
#endif
#endif
#ifdef USER
    ecall
#endif
    mv    a2, a4                        # its cause, 0 = no trap

    # The line leaves all caches: loads of other lines of the same set, 1 MiB apart.
    li    a4, 0
    andi  s9, s5, -64
    li    s10, 0x100000
    li    s11, 64
1:  add   s9, s9, s10
    ld    t0, 8(s9)
    addi  s11, s11, -1
    bnez  s11, 1b
    fence
    li    a4, 0
    li    a3, 0
    ld    a3, 0(s6)
    mv    a5, a4                        # its cause, 0 = no trap

    li    t0, 100
#ifdef THREE
    li    t1, 103
#else
    li    t1, 101
#endif
#ifdef CONTROL
    li    a0, 2
    bnez  a2, end
    bne   a3, t1, end
    li    a0, 0
    j     end
#endif
    li    a0, 2
    li    t2, 19
    bne   a2, t2, end                   # the AMO did not take the hardware error
    li    a0, 0
    bnez  a5, end                       # the plain load trapped
    beq   a3, t0, end                   # the word did not change
    li    a0, 2
    bne   a3, t1, end
    li    a0, 1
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
handler:                                # a4 = the first cause since it was cleared; continue after the instruction, in M mode
    csrw  mscratch, t0
    bnez  a4, 1f
    csrr  a4, mcause
1:  li    t0, 0x1800
    csrs  mstatus, t0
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
data:  .zero 4096 * 41
other: .zero 4096
```

</details>

### Additional context

The last load reads the word without an exception, although the L2 cache had marked the line as corrupt. This may have the same cause as #7300, and it is not part of this report.

We do not know a way for an unprivileged program to cause such an error by itself, unless the injection unit is mapped for it.
