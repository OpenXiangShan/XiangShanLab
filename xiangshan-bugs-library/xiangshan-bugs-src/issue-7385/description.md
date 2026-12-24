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

Every trigger supports type 15 (disabled): `tdata1` accepts it, returns it, and every write of an unsupported type is turned into it. But bit 15 of `tinfo` is 0, so `tinfo` says that type 15 is not supported.

After writing `0xf000000000000000` to `tdata1` of trigger 0, `tdata1` reads back `0xf000000000000000` and `tinfo` reads `0x01000040`: version 1 and only bit 6 (mcontrol6).

`TinfoBundle` has a bit for mcontrol6 but none for the disabled type (`DebugLevel.scala`, `f2145ad6d`, descriptions left out):

```scala
class TinfoBundle extends CSRBundle{
  val VERSION     = TriggerVer(31, 24).withReset(TriggerVer.Spec_1dot0)
  val MCONTROL6EN = RO(6).withReset(1.U)
}
```

while `Tdata1Type` in the same file uses type 15 for every other write:

```scala
override protected def illegalValueBehavior: Option[String] =
  Some(s"Other writes are legalized to ${Disabled.litValue}=disabled.")
```

By reading, `kunminghu-v3` (`d42c05513b`) is the same: f72b599e1 added bits 4 and 5 to `tinfo` and b9638259e added bit 3, but bit 15 is still missing. We ran only `kunminghu-v2`.

### Expected behavior

Bit 15 of `tinfo` is 1, so `tinfo` reads `0x01008040` on `kunminghu-v2`.

RISC-V Debug Specification 1.0, section 5.7.5, field `info`: "One bit for each possible type enumerated in tdata1. Bit N corresponds to type N. If the bit is set, then that type is supported by the currently selected trigger." Type 15 (disabled) is one of the types listed for `tdata1` in section 5.7.2.

### Environment

- Hardware
  - Memory (GB): 376
- Software
  - Operating system: Ubuntu 24.04.4 LTS
  - gcc version: gcc (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0
  - java version: openjdk version "21.0.12" 2026-07-21
  - mill version: 0.12.3
  - verilator version: Verilator 5.054 2026-11-01
- Repo
  - XiangShan commit id: `f2145ad6d`
- Build & Run
  - Build command: `make emu CONFIG=DefaultConfig -j16`
  - Run command: `./build/emu --no-diff -i t0.bin -C 30000`

### To Reproduce

`tinfo_type15.S` below is complete. It writes type 15 to `tdata1`, checks that it reads back, and then checks bit 15 of `tinfo`. With `-DCONTROL` it does the same with type 6 and bit 6.

```
riscv64-unknown-elf-gcc -march=rv64gc_zicsr -mabi=lp64d -static -mcmodel=medany -nostdlib -nostartfiles -Wl,-n -Ttext=0x80000000 -DTRIGGER=0 tinfo_type15.S -o t0.elf
riscv64-unknown-elf-objcopy -O binary t0.elf t0.bin
```

| Program | Built with | Unmodified | With the change below |
|---|---|---|---|
| `t0` | `-DTRIGGER=0` | `HIT BAD TRAP at pc = 0x80000040` | `HIT GOOD TRAP` |
| `t1` | `-DTRIGGER=1` | `HIT BAD TRAP at pc = 0x80000040` | `HIT GOOD TRAP` |
| `c0` | `-DTRIGGER=0 -DCONTROL` | `HIT GOOD TRAP` | `HIT GOOD TRAP` |
| `c1` | `-DTRIGGER=1 -DCONTROL` | `HIT GOOD TRAP` | `HIT GOOD TRAP` |

The unmodified simulator is `DefaultConfig`, the changed one `MinimalConfig`.

<details><summary>tinfo_type15.S</summary>

```asm
# Trigger 0 (or 1) gets type 15 (disabled). tdata1 returns type 15, so the trigger supports it; tinfo must have bit 15 set.
# a0 at the end: 0 = right; 1 = tdata1 keeps type 15, but bit 15 of tinfo is 0; 2 = tdata1 does not keep type 15 (nothing to test).
# -DCONTROL: the same with type 6 (mcontrol6) and bit 6.
#ifdef CONTROL
#define TYPE 6
#else
#define TYPE 15
#endif
#ifndef TRIGGER
#define TRIGGER 0
#endif
.option norvc
.section .text.init,"ax",@progbits
.globl _start
_start:
    csrsi 0x744, 8              # mnstatus.NMIE
    csrwi tselect, TRIGGER
    li    t0, TYPE << 60
    csrw  tdata1, t0
    csrr  t1, tdata1
    srli  t1, t1, 60
    li    t2, TYPE
    li    a0, 2
    bne   t1, t2, 1f
    csrr  t3, 0x7a4             # tinfo
    srli  t3, t3, TYPE
    andi  t3, t3, 1
    li    a0, 1
    beqz  t3, 1f
    li    a0, 0
1:  .word 0x0005006b            # end of simulation, a0 = 0: good trap
2:  j     2b
```

</details>

### Additional context

A possible fix is one more field in `TinfoBundle`:

```scala
val DISABLEDEN = RO(15).withReset(1.U)
```

We built the simulator with it, and all four programs pass. We did not run your regression tests.
