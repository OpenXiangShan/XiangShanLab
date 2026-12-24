### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue. 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant. 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the default branch. 我已经使用默认分支最新的 commit 复现了问题。
- [x] If this report was generated with AI assistance (otherwise leave unchecked), I have verified the correctness of its content. 如果这是由 AI 生成的（否则请不要勾选），我已经验证了内容的正确性。

### Branch

kunminghu-v3

### Describe the bug

A program fetches code from a PBMT=NC page and replaces a 2-byte `c.j` with a 4-byte `jal` that has the same target (store, then `fence.i`). The next time the jump runs, the emu stops with:

```
Assertion failed at .../build/rtl/Ftq.sv:46576.
Core 0: ABORT at pc = 0xfffffa1f0ff8bcc0
Core-0 instrCnt = 130, cycleCnt = 11,596, IPC = 0.011211
Assertion failed at LogUtils.scala:133
[ERROR][time=               11600] SimTop.cpu.l_soc.core_with_l2.core.frontend.inner.ftq: resolved branch's position cannot be greater than predicted jump's position
```

The execution itself is correct. With an emu whose `xs_assert_v2` returns without counting, the same run reaches `HIT GOOD TRAP` with DiffTest on (the message is printed six times), and NEMU and Spike both finish the program.

The same program does not stop when the page is cacheable, or when the store is left out (the `c.j` stays).

### Expected behavior

The run reaches the good trap. The check should not fail for a block whose end the IFU changed.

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
  - Run command (if applicable): `./build/emu -i ftq_nc_jal.bin --diff ./ready-to-run/riscv64-nemu-interpreter-so`
  - Also upload workload (binary and source code) in "To Reproduce" section if applicable.

### To Reproduce

Workload: `ftq_nc_jal.S` and `link.ld` below. Build and run:

```
riscv64-unknown-elf-gcc -march=rv64gc -mabi=lp64d -nostdlib -nostartfiles -static -T link.ld -o ftq_nc_jal.elf ftq_nc_jal.S
riscv64-unknown-elf-objcopy -O binary ftq_nc_jal.elf ftq_nc_jal.bin
./build/emu -i ftq_nc_jal.bin --diff ./ready-to-run/riscv64-nemu-interpreter-so
```

The program runs in S mode with Sv39. VA 0x40000000 maps PA 0x80020000 with PBMT=NC. The slot starts with `c.j` to slot+8, where `jalr x0, 0(ra)` returns. The program calls the slot 16 times, writes `jal x0, +8` (0x0080006f) over the `c.j` through the same VA, runs `fence.i`, and calls the slot 4 more times. Built with `-DSPIKE` it ends through `tohost` on Spike.

<details><summary>ftq_nc_jal.S</summary>

```asm
# ftq_nc_jal.S (2026-11-25): an instruction fetched from a PBMT=NC page changes from a 2-byte c.j to a 4-byte jal with
# the same target (store + fence.i). The BTB still predicts the old c.j (taken direct jump at the first 2-byte slot);
# the uncached fetch path ends the block after the jal and falls through, the backend resolves the jal at the second
# slot. Both versions jump to the same place, so the program's result does not depend on the version.
# Build: -DSPIKE for the Spike/tohost version, default for XiangShan DiffTest (good trap = a0 0 + 0x0005006b).
#   VA 0x40000000 -> PA 0x80020000, PBMT=NC, RWX (the code slot); 0x80000000 gigapage identity (G).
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
  li   t0, 1
  slli t0, t0, 62
  csrs menvcfg, t0                # PBMTE
  li   t0, 0x8000000000080010     # Sv39, ASID 0, root 0x80010000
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
  li   s4, 0x40000000             # slot (NC)
  li   s5, 16
1:jalr ra, 0(s4)                  # c.j version: train the BTB
  addi s5, s5, -1
  bnez s5, 1b
  li   t0, 0x0080006f             # jal x0, +8 (same target as the c.j)
  sw   t0, 0(s4)
  fence.i
  li   s5, 4
2:jalr ra, 0(s4)                  # jal version
  addi s5, s5, -1
  bnez s5, 2b
  li   a7, 93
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
.org 0x10000                      # root: VA 0x40000000 -> L1, 0x80000000 gigapage identity (VRWXAD G)
  .dword 0
  .dword (0x80011000 >> 12) << 10 | 1
  .dword (0x80000000 >> 12) << 10 | 0xef
.org 0x11000                      # L1: 0x40000000 2 MiB -> L0
  .dword (0x80012000 >> 12) << 10 | 1
.org 0x12000                      # L0: VA 0x40000000 -> PA 0x80020000, PBMT=NC (bit 61), V R W X A D
  .dword (1 << 61) | (0x80020000 >> 12) << 10 | 0xcf
.org 0x20000                      # the slot
.option push
.option rvc
  c.j  3f                         # slot+0: becomes "jal x0, +8"
  c.nop
  c.nop
  c.nop
3:
.option pop
  jalr x0, 0(ra)                  # slot+8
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

`BlameBpuSource` in `src/main/scala/xiangshan/frontend/Bundles.scala` (lines 348-431) sets `posError` when the resolved branch's position is after the predicted jump's position and the prediction came from RAS, ITTAGE or MBTB (line 428). The Ftq calls it at each backend redirect (`Ftq.scala` line 538) and at commit (lines 724 and 733), with the prediction recorded in `perfQueue` at s3 (line 230).

The IFU can end a block at another position than that prediction. An uncached fetch returns one instruction per block and writes back `taken = false` with the sequential target (`Ifu.scala` lines 668-673). In the workload, the BTB still holds the `c.j`, so the prediction is a taken direct jump at the block's first 2-byte slot. The uncached fetch delivers the 4-byte `jal` and ends the block after it. The backend redirects for the `jal` at its last 2-byte slot, one position after the prediction, and the check fails although the flow is correct. Instrumenting the Ftq on one of our longer workloads showed the same sequence (prediction at position 13, resolved `jal` at position 14, block start 0x40100ffa).

The same runs also stop on ae37b219f, a0c2a26 and 5c80ed989. A fix that records the IFU redirect in `perfQueue` and skips the check for such blocks follows in a PR.

This report was generated with AI assistance (model: Claude Opus 5.5 by Anthropic; framework: Claude Code). The workload, the emu output and the line references above were checked by running the emulator and reading the code at d2bf6e048.

Thanks!
