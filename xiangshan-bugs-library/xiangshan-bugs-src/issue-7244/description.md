### What is wrong

A widening multiply-add whose `vs2` is the upper register of its `2*SEW` destination group executes normally. It should raise an illegal-instruction exception.

For `vwmaccu.vv v14, v9, v15` with LMUL=1, `vd` is the group v14–v15. `vwmacc*` reads `vd` as the accumulator at EEW=2\*SEW, and it also reads v15 as `vs2` at EEW=SEW. The V spec reserves this encoding ("Vector Register Groups", norm:vreg_source_eew_rsv): "A vector register cannot be used to provide source operands with more than one EEW for a single instruction. ... An encoding that would result in the same vector register being read with two or more different EEWs ... is reserved."

`vwmacc.vx v14, s0, v15` and `vfwmacc.vv v14, v6, v15` behave the same way.

This matters for Ssstrict, an RVA23S64 expansion option: "Attempts to execute unimplemented opcodes or access unimplemented CSRs in the standard or reserved encoding spaces raises an illegal instruction exception." Without Ssstrict, the spec does not say what a reserved encoding must do.

### Correct behavior

With Ssstrict, each of these encodings raises an illegal-instruction exception (mcause = 2). The fourth instruction in the program below, `vwmaccu.vv v14, v9, v8`, is legal and must not trap.

### Reproducer

Prebuilt ELF, source, run script and observed output: [xiangshan-vwmacc-reserved-eew](https://github.com/davidharrishmc/xiangshan-repros/tree/main/xiangshan-vwmacc-reserved-eew) ([tarball](https://github.com/davidharrishmc/xiangshan-repros/raw/main/xiangshan-vwmacc-reserved-eew.tar.gz)).

Tested at f2145ad (kunminghu-v2), `KunminghuV2Config`, `EMU_THREADS=0`. The program sets mtvec to a handler that saves mcause and skips the instruction, then prints mcause after each instruction (0 means no trap).

```asm
#define UART 0x40600004
  .section .text.init
  .globl _start
_start:
  la t0, handler
  csrw mtvec, t0
  li t0, (1 << 9) | (1 << 13)    # mstatus.VS = FS = Initial
  csrs mstatus, t0
  vsetivli zero, 4, e16, m1, ta, ma
  li s0, 3
  li s1, 0
  vwmaccu.vv v14, v9, v15         # reserved: v15 read at EEW=16 and EEW=32
  mv a1, s1
  jal ra, puthex
  li s1, 0
  vwmacc.vx v14, s0, v15          # reserved
  mv a1, s1
  jal ra, puthex
  li s1, 0
  vfwmacc.vv v14, v6, v15         # reserved
  mv a1, s1
  jal ra, puthex
  li s1, 0
  vwmaccu.vv v14, v9, v8          # legal control
  mv a1, s1
  jal ra, puthex
  li a0, 0
  .word 0x0005006b                # good trap
handler:
  csrr s1, mcause
  csrr t0, mepc
  addi t0, t0, 4
  csrw mepc, t0
  mret
puthex:
  li t3, 60
2: srl t4, a1, t3
  andi t4, t4, 15
  li t5, 10
  blt t4, t5, 3f
  addi t4, t4, 'a'-10
  j 4f
3: addi t4, t4, '0'
4: li t6, UART
  sb t4, 0(t6)
  addi t3, t3, -4
  bgez t3, 2b
  li t4, '\n'
  sb t4, 0(t6)
  ret
```

Build and run (linked at 0x80000000):

```
riscv64-unknown-elf-gcc -march=rv64gcv -mabi=lp64d -nostdlib -nostartfiles -T probe.ld vwmacc_eew.S -o vwmacc_eew.elf
./build/emu -i vwmacc_eew.elf --no-diff -C 200000
```

Output:

```
0000000000000000
0000000000000000
0000000000000000
0000000000000000
Core 0: HIT GOOD TRAP at pc = 0x8000004e
```

Expected with Ssstrict: `2`, `2`, `2`, `0`.

### Other simulators

- The Sail RISC-V model (0.17.1) traps on `vwmaccu.vv v14, v9, v15`. riscv-arch-test uses it as the reference, so XiangShan fails `Ssstrict_S_VectorInstr` and `Ssstrict_U_VectorInstr` there.
- Spike executes the two integer cases without trapping, like XiangShan.

The test was found while running riscv-arch-test on XiangShan.
