### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue. 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant. 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the default branch. 我已经使用默认分支最新的 commit 复现了问题。
- [x] If this report was generated with AI assistance (otherwise leave unchecked), I have verified the correctness of its content. 如果这是由 AI 生成的（否则请不要勾选），我已经验证了内容的正确性。

### Branch

kunminghu-v3

### Describe the bug

With `vsatp` = Sv39 and `hgatp` = Bare, a load in VU mode from a page whose VS-stage leaf PTE has V = 0 completes and reads the page at that PTE's PPN. The program below maps 0x80000000-0x801fffff to itself with one L0 table (V R W X U A D) and clears V in the PTE of 0x8010d000. In VU mode it loads from 0x8010b000, runs `ebreak`, loads from 0x8010c000, runs `ebreak` and loads from 0x8010d000. NEMU takes a load page fault at the third load (`target`, 0x80000120); XiangShan does not:

```
   mode different at pc = 0x008000006c, right = 0x0000000000000003, wrong = 0x0000000000000000
mstatus different at pc = 0x008000006c, right = 0x000004ca00000000, wrong = 0x0000004a00000080
   mepc different at pc = 0x008000006c, right = 0x0000000080000120, wrong = 0x0000000080000114
  mtval different at pc = 0x008000006c, right = 0x000000008010d000, wrong = 0x0000000080000110
 mcause different at pc = 0x008000006c, right = 0x000000000000000d, wrong = 0x0000000000000003
      v different at pc = 0x008000006c, right = 0x0000000000000000, wrong = 0x0000000000000001
Core 0: ABORT at pc = 0x8000006c
```

The result is the same when the PTE has reserved bits 60:54 set instead of V = 0 (`-DPTE13=0x1bc00000000000df`). The third load faults as expected when the load from 0x8010b000 is left out (`-DSKIP11`) and in U mode with `satp` instead of `vsatp` (`-DNOVIRT`).

### Expected behavior

The third load raises a load page fault (mcause 13, mtval 0x8010d000), as in NEMU and Spike.

### Environment

- Software
  - Operating system: Ubuntu 24.04.5 LTS
  - gcc version: gcc (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0
  - clang version: not used
  - java version: openjdk version "17.0.20.1" 2026-08-18
  - mill version: 0.12.17
- Repo
  - XiangShan commit id: `d2bf6e04818f9a3cbb175fb7b1ee4d47b4ddf81d`
  - NEMU commit id (if difftest failed with NEMU): `513786c4c597dd628c6126144937372d6f7fc92e`
  - SPIKE commit id (if difftest failed with SPIKE): not used
- Build & Run
  - Build command: `make emu CONFIG=DefaultConfig NO_ZSTD_COMPRESSION=1 OPT_FAST=-O3 -j40`
  - Run command (if applicable): `./build/emu -i vsmerge.bin --diff ./ready-to-run/riscv64-nemu-interpreter-so`
  - Also upload workload (binary and source code) in "To Reproduce" section if applicable.

### To Reproduce

Workload: `vsmerge.S` and `link.ld` below. Build and run:

```
riscv64-unknown-elf-gcc -march=rv64gc -mabi=lp64d -nostdlib -nostartfiles -static -T link.ld -o vsmerge.elf vsmerge.S
riscv64-unknown-elf-objcopy -O binary vsmerge.elf vsmerge.bin
./build/emu -i vsmerge.bin --diff ./ready-to-run/riscv64-nemu-interpreter-so
```

<details><summary>vsmerge.S</summary>

```asm
# vsmerge.S: VU mode, VS-stage Sv39 with hgatp = Bare. All 512 L0 PTEs map 0x80000000-0x801fffff to themselves
# (V R W X U A D), except page 0x8010d000, whose PTE has V = 0. The program loads from 0x8010b000 and 0x8010c000
# (an ebreak after each), then from 0x8010d000, which must raise a load page fault.
# Good trap (a0 = 0): load page fault at `target`. Bad trap (a0 = 1): any other trap, e.g. the `ecall` after it.
#   -DPTE13=...  other flags for page 0x8010d000 (default 0xde: V = 0)
#   -DSKIP11     leave out the load from 0x8010b000
#   -DNOVIRT     U mode with satp instead of VU mode with vsatp
#ifndef PTE13
#define PTE13 0xde
#endif
.option norelax
.option norvc
.section .text.init
.globl _start
_start:
  la   t0, handler
  csrw mtvec, t0
  li   t0, -1
  csrw pmpaddr0, t0
  li   t0, 0x1f
  csrw pmpcfg0, t0
  li   s0, 0x80200000        # root
  li   s1, 0x80201000        # L1
  li   s2, 0x80202000        # L0
  srli t0, s1, 2
  ori  t0, t0, 1
  sd   t0, 16(s0)            # root[2] -> L1 (VA 0x80000000)
  srli t0, s2, 2
  ori  t0, t0, 1
  sd   t0, 0(s1)             # L1[0] -> L0
  li   t1, 0x80000000
  li   t2, 512
  mv   t3, s2
1:
  srli t0, t1, 2
  ori  t0, t0, 0xdf          # V R W X U A D
  sd   t0, 0(t3)
  li   t4, 4096
  add  t1, t1, t4
  addi t3, t3, 8
  addi t2, t2, -1
  bnez t2, 1b
  li   t0, (0x8010d000 >> 2)
  li   t1, PTE13
  or   t0, t0, t1
  li   t3, 8 * 0x10d
  add  t3, t3, s2
  sd   t0, 0(t3)             # L0[0x10d]: page 0x8010d000
  li   t0, 0x8000000000080200
#ifdef NOVIRT
  csrw satp, t0
  sfence.vma
#else
  csrw 0x280, t0             # vsatp: Sv39, ASID 0, root 0x80200000
  csrw 0x680, zero           # hgatp: Bare
  .word 0x22000073           # hfence.vvma
#endif
  li   t0, 0x1800
  csrc mstatus, t0           # MPP = U
#ifndef NOVIRT
  li   t0, 1
  slli t0, t0, 39
  csrs mstatus, t0           # MPV = 1
#endif
  la   t0, vu
  csrw mepc, t0
  mret
vu:
#ifndef SKIP11
  li   a1, 0x8010b000
  ld   a2, 0(a1)             # valid page
  ebreak
#endif
  li   a1, 0x8010c000
  ld   a2, 0(a1)             # valid page, same 8-page group as 0x8010d000
  ebreak
  li   a1, 0x8010d000
target:
  ld   a2, 0(a1)             # V = 0: load page fault expected
  ecall
handler:
  csrr t0, mcause
  li   t1, 3
  bne  t0, t1, 2f
  csrr t0, mepc              # ebreak: skip it
  addi t0, t0, 4
  csrw mepc, t0
  mret
2:
  li   a0, 1
  li   t1, 13
  bne  t0, t1, 3f
  csrr t1, mepc
  la   t2, target
  bne  t1, t2, 3f
  li   a0, 0                 # load page fault at target
3:
  .word 0x0005006b
```

</details>

<details><summary>link.ld</summary>

```
OUTPUT_ARCH("riscv")
ENTRY(_start)
SECTIONS { . = 0x80000000; .text : { *(.text.init) *(.text) } }
```

</details>

### Additional context

The load from 0x8010b000 walks memory, and the l0 refill stores the eight PTEs of 0x80108000-0x8010f000. `PtwEntries.genEntries` sets `vs` only for lanes that can be refilled (`MMUBundle.scala` line 1070), so the V = 0 lane has `vs = 0`. The response of the walk comes from `contiguous_pte_to_merge_ptwResp`, which sets `not_merge := hasS2xlate` (`L2TLB.scala` line 949), so the DTLB entry covers 0x8010b000 only.

The load from 0x8010c000 misses the DTLB and hits that l0 entry. For an l0 hit, `PtwCache` gives each lane `v = l0HitValid(i) = !onlypf(i)` (`PageTableCache.scala` lines 583 and 781) and `pf = !v` (line 806), and sets `not_merge := false.B` (line 812). `onlyPf` requires `s2xlate === noS2xlate` (`MMUBundle.scala` line 876), so for an `onlyStage1` request every lane is valid, the V = 0 lane included. `merge_ptwResp_to_sector_ptwResp` (`L2TLB.scala` line 978) then sets `valididx` for every lane whose PPN bits, PBMT, permission bits (V is not one of them), `v`, `af` and `pf` match the requested lane. The new DTLB entry covers 0x8010d000 with `pf = 0`, `TlbSectorEntry.hit` matches `onlyStage1` entries by `valididx` (`MMUBundle.scala` lines 157-160), and the third load is translated to 0x8010d000 without a fault. The `ebreak`s only keep the three loads apart in time.

Without two-stage translation, lanes with a page fault have `onlypf = 1`, and two-stage entries are matched by `pteidx`, so only `onlyStage1` is affected. Setting `not_merge` in the `PtwCache` response for requests with two-stage translation, as the walk path does, makes this program take the fault; a PR follows. d2bf6e048 is followed on kunminghu-v3 by 3b3f15c9b, 83266ca15 and 0a43375a7, which do not change `src/main/scala/xiangshan/cache/mmu`.
