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

If the code of an LR/SC loop is on a page with Svpbmt type NC or IO, every SC of the loop fails, also when the data is in normal, cached memory and no other hart or device touches it. The loop has four instructions. With the same code on a cached page the loop ends at once.

A reservation in the L1 D-cache lasts a fixed number of cycles. `lrsc_count` starts at `LRSCCycles - 1` = 63 and counts down in every cycle; an SC succeeds only while it is above `LRSCBackOff` = 8 ([MainPipe.scala:609-640](https://github.com/OpenXiangShan/XiangShan/blob/f2145ad6dd8cd2568711123c28ea5859ef1a60f6/src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala#L609-L640), [Parameters.scala:872-876](https://github.com/OpenXiangShan/XiangShan/blob/f2145ad6dd8cd2568711123c28ea5859ef1a60f6/src/main/scala/xiangshan/Parameters.scala#L872-L876)). So the SC has about 55 cycles after the LR. Uncached code is fetched from memory again in each round, piece by piece, and this takes longer. In our runs one round takes about 220 cycles (we did not measure the part between LR and SC). The next LR starts the same count again, so no round is better than the one before.

After about 100 failures the simulator stops with XiangShan's own check in `MainPipe`:

```
L1DCache failed too many SCs in a row, resv set addr always match
```

In #6268 this message came from a program with many SCs and no LR between them. Here each SC has its own LR, with one `addi` between them.

`kunminghu-v3` has the same count and the same constants at `1b10e2b03` ([MainPipe.scala:781-810](https://github.com/OpenXiangShan/XiangShan/blob/1b10e2b03539c004eadbf8e69a580e8c5169ddd9/src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala#L781-L810)). We read that branch only and did not run it.

### Expected behavior

The SC succeeds after some rounds. The unprivileged manual, "Eventual Success of Store-Conditional Instructions", says: "If a hart H enters a constrained LR/SC loop, the execution environment must guarantee that one of the following events eventually occurs", and here only a successful SC is possible: there is one hart, interrupts are off, and the loop has no other exit. The conditions for such a loop limit the number and the kind of its instructions, and the memory region of the LR and SC *addresses*. They say nothing about the memory type of the code. The data page here is normal memory, for which XiangShan names Ziccrse.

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
  - Run command (if applicable): `./build/emu --no-diff -i lrsc_uncached.bin -C 200000`

### To Reproduce

`lrsc_uncached.S` below is complete. In S mode with Sv39 it runs the loop on one page and has its data on another. `PB` is the PBMT field of the code page only.

```
riscv64-unknown-elf-gcc -DPB=1 -march=rv64ia_zicsr_zifencei -mabi=lp64 -static -mcmodel=medany -nostdlib -nostartfiles -Wl,-n -Ttext=0x80000000 lrsc_uncached.S -o lrsc_uncached.elf
riscv64-unknown-elf-objcopy -O binary lrsc_uncached.elf lrsc_uncached.bin
```

Results on the unmodified simulator:

| Code page | `MinimalConfig` | `DefaultConfig` |
|---|---|---|
| `-DPB=0` (cached) | `HIT GOOD TRAP` | `HIT GOOD TRAP` |
| `-DPB=1` (NC) | stops with `failed too many SCs` | stops with `failed too many SCs` |
| `-DPB=2` (IO) | stops with `failed too many SCs` | stops with `failed too many SCs` |

<details><summary>lrsc_uncached.S</summary>

```asm
# S mode, Sv39. An LR/SC loop on normal, cached memory; only the page of the loop's code is mapped with PBMT = PB (Svpbmt).
# The SC must succeed at some time, then a0 = 0 (HIT GOOD TRAP). a0 = 2: an unexpected trap.
#ifndef PB
#define PB 1                            /* 0 = PMA (cached), 1 = NC, 2 = IO */
#endif
  .section .text.init, "ax", @progbits
  .option norvc
  .option norelax
  .globl _start
_start:
  la    t0, handler
  csrw  mtvec, t0
  li    t0, -1
  csrw  pmpaddr0, t0
  li    t0, 0x1f
  csrw  pmpcfg0, t0                     # all memory open
  csrw  medeleg, zero
  csrw  mie, zero
  li    t0, 1 << 62
  csrs  menvcfg, t0                     # PBMTE
  la    s0, root                        # VA 0x40000000: the code page; VA 0x40001000: the data page
  la    t1, mid
  srli  t1, t1, 2
  ori   t1, t1, 1
  sd    t1, 8(s0)
  la    s1, mid
  la    t1, leaf
  srli  t1, t1, 2
  ori   t1, t1, 1
  sd    t1, 0(s1)
  la    s1, leaf
  la    t1, loop_page
  srli  t1, t1, 2
  li    t2, 0xcb | (PB << 61)           # D A X R V
  or    t1, t1, t2
  sd    t1, 0(s1)
  la    t1, data
  srli  t1, t1, 2
  ori   t1, t1, 0xc7                    # D A W R V, PBMT = 0
  sd    t1, 8(s1)
  srli  s0, s0, 12
  li    t0, 8 << 60
  or    t0, t0, s0
  fence rw, rw
  csrw  satp, t0
  sfence.vma
  fence.i
  li    t0, 0x1800
  csrc  mstatus, t0
  li    t0, 0x0800
  csrs  mstatus, t0                     # MPP = S
  li    t0, 0x40000000
  csrw  mepc, t0
  li    a1, 0x40001000
  li    a0, 0
  mret
  .align 6
handler:
  csrr  t0, mcause
  addi  t0, t0, -9                      # the ecall from S mode
  beqz  t0, 1f
  li    a0, 2
1:.word 0x0005006b                      # NEMU trap, a0 = code
  j     1b

  .align 12
loop_page:
  ld    t0, 0(a1)                       # the data line is in the D-cache
  fence rw, rw
1:lr.d  t0, (a1)                        # a constrained LR/SC loop
  addi  t0, t0, 1
  sc.d  t1, t0, (a1)
  bnez  t1, 1b
  ecall
  .align 12
root: .fill 512, 8, 0
mid:  .fill 512, 8, 0
leaf: .fill 512, 8, 0
data: .fill 512, 8, 0
```

</details>

### Additional context

- We think that most of the 220 cycles come from the memory of the simulator. A slower memory makes it worse. A much faster one may hide it for a short loop; a loop with the 16 instructions that the manual allows needs more cycles.
- A trap, such as a timer interrupt, is also one of the events in the manual. After it the loop starts again under the same conditions, so we expect it to go on failing. We did not run this.
- A possible fix is to end the reservation not after a fixed number of cycles alone, for example to count only while another request waits for the block, or to make the time longer after some failures in a row. We did not build this.
- Code on such pages is rare. An example is code that runs from a device memory or a buffer mapped as non-cacheable. We found this by reading the code and do not know software that fails.
