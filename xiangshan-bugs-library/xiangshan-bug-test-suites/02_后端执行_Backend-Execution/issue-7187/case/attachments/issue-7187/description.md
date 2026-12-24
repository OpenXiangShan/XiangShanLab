### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything relevant.
- [x] I have reproduced the issue using the latest commit on the target branch.
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.

### Branch

kunminghu-v2

### Describe the bug

For `vsetvl rd, rs1, rs2` with rd != x0, the instruction commit record sent to difftest (`DiffInstrCommit`) has `rfwen = 0` and `wdest = 0`, so `--dump-commit-trace` shows `wen 0 dst 00`. The architectural result is correct: rd holds the new vl, as the next instruction reads it back. `vsetvli` and `vsetivli` with the same rd have a correct record (`wen 1 dst 09` and the value). Difftest itself does not report anything, because it compares the register file, not the record; a tool that follows the commit record (a commit trace, an external checker) sees `vsetvl` as writing no register.

This affects every `vsetvl` with rd != x0 that we tried: a valid vtype with AVL 5, rs1 = x0 (vl = VLMAX), an unsupported vtype (vill), and AVL 0.

Our reading of the cause, which may be wrong:

1. `src/main/scala/xiangshan/backend/decode/DecodeUnitComp.scala:340-353` (at `ab00d4358`): for `vsetvl` with rd != x0, the two uops are swapped ("because vsetvl may modified src2 when src2 == rd"): uop 0 writes vl (`ldest := Vl_IDX`, `rfWen := false`) and uop 1 writes rd (`ldest := dest`, `rfWen := true`). For `vsetvli`/`vsetivli`, uop 0 writes rd.
2. `src/main/scala/xiangshan/backend/rob/Rob.scala:195`, `:202` and `RobBundles.scala:149`, `:159-160`: the ROB entry of the instruction takes `rfWen`, `ldest` and `pdest` from the uop with `firstUop`, which is uop 0.
3. `Rob.scala:1565-1570`: `difftest.rfwen := ... commitInfo.rfWen && basicDebug.ldest =/= 0.U`, `wpdest := basicDebug.pdest`, `wdest := ... basicDebug.ldest`. So the record of `vsetvl` carries uop 0's fields: no integer write.

Status on `kunminghu-v3`: the vset decoder there is rewritten. On `kunminghu-v3` at `0a43375a7` (2026-11-30) the record of case 1 below is correct (`wen 1 dst 09 data 4`); cases 2 to 4 and the current `kunminghu-v3` head are not verified.

### Expected behavior

The commit record of `vsetvl rd, rs1, rs2` with rd != x0 has `rfwen = 1`, `wdest = rd` and the physical register of rd, like `vsetvli`, so that `--dump-commit-trace` prints `wen 1 dst <rd> data <new vl>`.

### Environment

- Hardware
  - Memory (GB): 376
  - Storage (GB): 1800 (544 free)
- Software
  - Operating system: Ubuntu 24.04.4 LTS (Linux 6.8.0-151-generic)
  - gcc version: gcc (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0
  - clang version: Ubuntu clang version 18.1.3 (1ubuntu1)
  - java version: openjdk version "21.0.12" 2026-07-21
  - mill version: 0.12.3 (from the repository's `.mill-version`)
  - verilator version: Verilator 5.054 2026-11-01 rev v5.054
  - gsim version: not used
- Repo
  - XiangShan commit id: `ab00d4358062c21b334d02e8df73a0a0c8ddd766` (`kunminghu-v2`, difftest `e84e4f900`); the only later commit on `kunminghu-v2`, `be04022a0` (#7150), changes `scripts/` only
  - NEMU commit id (if difftest failed with NEMU): `75ef4aed4` (`riscv64-xs-kmhv2-ref_defconfig`)
  - SPIKE commit id (if difftest failed with SPIKE): not used
- Build & Run
  - Build command: `make NOOP_HOME=$XS_DIR CONFIG=MinimalConfig FIRTOOL=<firtool 1.62.1> JVM_XMX=40G NO_XSDEV_IMAGE=1 sim-verilog`, then the same line with `emu -j 16`
  - Run command (if applicable): `./build/emu -i vset_rd.bin --diff $NEMU_HOME/build/riscv64-nemu-interpreter-so -s 1 -C 60000 --dump-commit-trace -b 0 -e 60000`
  - The workload source and the commands that build its binary are in "To Reproduce".

### To Reproduce

Build with `riscv64-unknown-elf-gcc -march=rv64gcv -mabi=lp64d -nostdlib -nostartfiles -Ttext=0x80000000 vset_rd.S -o vset_rd.elf && riscv64-unknown-elf-objcopy -O binary vset_rd.elf vset_rd.bin`:

```asm
  .globl _start
_start:
  li t0, 0x200
  csrs mstatus, t0               # mstatus.VS = Initial
  li x2, 5                       # AVL
  li x17, 0xd0                   # vtype e32, m1, ta, ma
  li x18, 0x9fa84399d55d2534     # unsupported vtype (vill)
  li x9, 0x5555aaaa5555aaaa
  vsetvl x9, x2, x17             # 1: commit trace shows wen 0
  addi x20, x9, 0                #    x20 = 4: the register was written
  li x9, 0x5555aaaa5555aaaa
  vsetvli x9, x2, e32, m1, ta, ma  # 2: same vl via vsetvli: wen 1 dst 09
  addi x20, x9, 0
  li x9, 0x5555aaaa5555aaaa
  vsetvl x9, x0, x17             # 3: rs1 = x0 (vl = VLMAX): wen 0
  addi x20, x9, 0
  li x9, 0x5555aaaa5555aaaa
  vsetvl x9, x2, x18             # 4: vill (x9 = 0): wen 0
  addi x20, x9, 0
  li a0, 0
  .word 0x0005006b               # good trap
1:
  j 1b
```

Observed (the lines of the four `vset*` and of the `addi` after each; HIT GOOD TRAP, no difftest error):

```text
[16] commit pc 0000000080000042 inst 811174d7 wen 0 dst 00 data 5555aaaa5555b000 idx 010
[17] commit pc 0000000080000046 inst 00048a13 wen 1 dst 20 data 0000000000000004 idx 011
[21] commit pc 0000000080000062 inst 0d0174d7 wen 1 dst 09 data 0000000000000004 idx 015
[22] commit pc 0000000080000066 inst 00048a13 wen 1 dst 20 data 0000000000000004 idx 016
[27] commit pc 0000000080000082 inst 811074d7 wen 0 dst 00 data 0005555aaaa5555b idx 01b
[28] commit pc 0000000080000086 inst 00048a13 wen 1 dst 20 data 0000000000000004 idx 01c
[32] commit pc 00000000800000a2 inst 812174d7 wen 0 dst 00 data 0005555aaaa5555b idx 020
[33] commit pc 00000000800000a6 inst 00048a13 wen 1 dst 20 data 0000000000000000 idx 021
```

### Suggested fix

Our reading, which may be wrong; not built or tested. Two directions:

- Keep the swapped uop order (it is needed when rs2 == rd), but fill the ROB entry's `rfWen`, `ldest` and `pdest` used for the difftest record from the uop that writes rd (uop 1) for `vsetvl`, for example by carrying rd's `ldest`/`pdest` in uop 0's debug fields when the instruction is a `vsetvl` with rd != x0.
- Or swap the uops only when rs2 == rd (`src2 === dest`), so that in the other cases uop 0 writes rd as for `vsetvli`; the rs2 == rd case would still need the first change.
