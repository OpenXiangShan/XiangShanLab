### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue. 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant. 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the default branch. 我已经使用默认分支最新的 commit 复现了问题。
- [x] If this report was generated with AI assistance (otherwise leave unchecked), I have verified the correctness of its content. 如果这是由 AI 生成的（否则请不要勾选），我已经验证了内容的正确性。

### Branch

kunminghu-v3

### Describe the bug

When two misaligned stores that each cross a 4 KiB page reach the Sbuffer back to back, the second-page bytes of the second store are written to the physical page that follows its first-page bytes, not to its translated second page. The translated second page keeps its old data.

In the workload below (S mode, Sv39, four 4 KiB pages mapped to non-adjacent physical pages), the second store `sd s1, -4(a5)` covers 0x80022ffc..0x80022fff and 0x80026000..0x80026003. DiffTest stops at the 61st instruction:

```
Mismatch for store commits
  REF commits addr 0x0000000080026000, data 0x0000000099aabbcc, mask 0x0f
  DUT commits addr 0x0000000080023000, data 0x0000000099aabbcc, mask 0x0f
```

The same workload passes on 5c80ed989 (before #6822).

### Expected behavior

The second-page bytes of each store are written to its translated second page (0x80026000 for the second store), as NEMU and Spike do, and 0x80023000 is not written.

### Environment

- Software
  - Operating system: Ubuntu 24.04.5 LTS
  - gcc version: gcc (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0
  - clang version: not used
  - java version: openjdk version "17.0.20.1" 2026-08-18
  - mill version: 0.12.17
- Repo
  - XiangShan commit id: `ae37b219f03fc3156f2bec179a2f8d37416e0e38`
  - NEMU commit id (if difftest failed with NEMU): `513786c4c597dd628c6126144937372d6f7fc92e`
  - SPIKE commit id (if difftest failed with SPIKE): not used
- Build & Run
  - Build command: `make emu CONFIG=DefaultConfig NO_ZSTD_COMPRESSION=1 OPT_FAST=-O3 -j20`
  - Run command (if applicable): `./build/emu -i crosspage_pair.bin --diff ./ready-to-run/riscv64-nemu-interpreter-so`
  - Also upload workload (binary and source code) in "To Reproduce" section if applicable.

### To Reproduce

Workload: `crosspage_pair.S` and `link.ld` below. Build and run:

```
riscv64-unknown-elf-gcc -march=rv64gc -mabi=lp64d -nostdlib -nostartfiles -static -T link.ld -o crosspage_pair.elf crosspage_pair.S
riscv64-unknown-elf-objcopy -O binary crosspage_pair.elf crosspage_pair.bin
./build/emu -i crosspage_pair.bin --diff ./ready-to-run/riscv64-nemu-interpreter-so
```

The same source built with `-DSPIKE` passes on Spike.

Mappings: `0x40000000 -> 0x80020000`, `0x40001000 -> 0x80024000`, `0x40002000 -> 0x80022000`, `0x40003000 -> 0x80026000`. After one load from each page (with a cold TLB the second store arrives too late):

```asm
  li   s0, 0x1122334455667788
  li   s1, 0x99aabbccddeeff00
  li   a4, 0x40001000
  li   a5, 0x40003000
  sd   s0, -4(a4)        # 0x80020ffc..0x80020fff + 0x80024000..0x80024003
  sd   s1, -4(a5)        # 0x80022ffc..0x80022fff + 0x80026000..0x80026003
  fence rw, rw
```

<details><summary>crosspage_pair.S</summary>

```asm
# crosspage_pair.S: two back-to-back misaligned stores, each crossing a 4 KiB page into a physically NON-adjacent
# page. Expected: C's upper bytes land in C's translated upper page P3; the page physically after C's lower page (V) is
# untouched. Build: -DSPIKE for the Spike/tohost version, default for XiangShan DiffTest (good trap = a0 0 + 0x0005006b).
#   VA 0x40000000 -> P0 0x80020000   VA 0x40001000 -> P1 0x80024000     (store B crosses P0 -> P1)
#   VA 0x40002000 -> P2 0x80022000   VA 0x40003000 -> P3 0x80026000     (store C crosses P2 -> P3)
#   V = 0x80023000: physically after P2 (where a misdirected upper half of C would go)
.option norelax
.section .text.init
.globl _start
_start:
  la   t0, trap
  csrw mtvec, t0
  csrw medeleg, zero
  csrw mideleg, zero
  csrw mie, zero
  li   t0, -1
  srli t0, t0, 10
  csrw pmpaddr0, t0
  li   t0, 0x1f
  csrw pmpcfg0, t0
  li   t0, 0x8000100000080010     # Sv39, ASID 1, root 0x80010000
  csrw satp, t0
  sfence.vma x0, x0
  li   t0, 0x1800
  csrc mstatus, t0
  li   t0, 0x800
  csrs mstatus, t0                # MPP = S
  la   t0, s_entry
  csrw mepc, t0
  mret
s_entry:
  li   s0, 0x1122334455667788
  li   s1, 0x99aabbccddeeff00
  li   a4, 0x40001000
  li   a5, 0x40003000
  ld   t0, -8(a4)                 # warm the four TLB entries and lines (a cold walk delays C past B's dequeue)
  ld   t0, 0(a4)
  ld   t0, -8(a5)
  ld   t0, 0(a5)
  add  x0, x0, t0
  sd   s0, -4(a4)                 # B: 0x40000ffc..0x40001003, P0 end -> P1 start
  sd   s1, -4(a5)                 # C: 0x40002ffc..0x40003003, P2 end -> P3 start
  fence rw, rw
  li   t0, 0x80026000
  lw   t1, 0(t0)                  # P3[0..3] = upper half of C = 0x99aabbcc
  li   t0, 0x80023000
  lw   t2, 0(t0)                  # V[0..3] unchanged = 0x5a5a5a5a
  li   t0, 0x80024000
  lw   t3, 0(t0)                  # P1[0..3] = upper half of B = 0x11223344
  li   t4, 0xffffffff99aabbcc
  bne  t1, t4, fail
  li   t4, 0x5a5a5a5a
  bne  t2, t4, fail
  li   t4, 0x11223344
  bne  t3, t4, fail
  li   a7, 93
  ecall
fail:
  li   a7, 1
  ecall
.align 4
trap:
  li   t6, 93
  bne  a7, t6, 1f
#ifdef SPIKE
  li   t5, 1
  j    tohost_w
1:li   t5, 3
tohost_w:
  la   t6, tohost
  sd   t5, 0(t6)
2:j    2b
#else
  li   a0, 0
  .word 0x0005006b
1:li   a0, 1
  .word 0x0005006b
#endif
.org 0xf000
.globl tohost
tohost: .dword 0
.globl fromhost
fromhost: .dword 0
.org 0x10000                      # root: 0x80000000 gigapage identity (VRWXAD G), 0x40000000 -> L1
  .dword 0
  .dword (0x80011000 >> 12) << 10 | 1
  .dword (0x80000000 >> 12) << 10 | 0xef
.org 0x11000                      # L1: 0x40000000 2 MiB -> L0
  .dword (0x80012000 >> 12) << 10 | 1
.org 0x12000                      # L0: four 4 KiB pages, VRW AD
  .dword (0x80020000 >> 12) << 10 | 0xc7
  .dword (0x80024000 >> 12) << 10 | 0xc7
  .dword (0x80022000 >> 12) << 10 | 0xc7
  .dword (0x80026000 >> 12) << 10 | 0xc7
.org 0x20000
  .fill 0x8000, 1, 0x5a           # P0..P3 and their neighbours, all 0x5a
```

</details>

<details><summary>link.ld</summary>

```
OUTPUT_ARCH(riscv)
ENTRY(_start)
SECTIONS {
  . = 0x80000000;
  .text.init : { *(.text.init) }
  .sup1 0x80220000 : { *(.sup1) }
  .sup2 0x80420000 : { *(.sup2) }
}
```

</details>

### Additional context

In `src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala`, `DeqModule` treats the store at the rdata head as cross-page only if it matches the UnalignQueue head (`headCrossPage`, line 1184); otherwise the second Sbuffer write goes to `paddrLow + 16` (lines 1204-1206). Since #6822 the UnalignQueue head is released when its store dequeues (line 1318), a few cycles after its Sbuffer write. The next cross-page store can reach the rdata head in that window, while the head entry still belongs to the previous store, so its second-page bytes take `paddrLow + 16`.

`NewStoreQueue.scala` has not changed between ae37b219f and the current head of kunminghu-v3. A fix that looks the rdata head up in every valid UnalignQueue entry follows in a PR.

#7028 shows the same symptom on kunminghu-v2, where the StoreMisalignBuffer entry is cleared by a redirect after the ROB wraps around. The cause here is a different one, in the kunminghu-v3 store queue, and needs no redirect.

This report was generated with AI assistance (model: Claude Opus 5.5 by Anthropic; framework: Claude Code). The workload, the DiffTest output and the line references above were checked by running the emulator and reading the code at ae37b219f.

Thanks!
