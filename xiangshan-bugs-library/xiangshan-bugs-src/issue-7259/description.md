## Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything relevant. *(Historical PRs `#4594` + `OpenXiangShan/NEMU#853` set `MISELECT_MAX = 0xff` and `SISELECT_MAX`/`VSISELECT_MAX = 0xfff`, and `#6113` covered `vsiselect ∈ 0x30-0x3F` trap cause; no existing issue reports this `xiselect` upper-bit truncation behavior.)*
- [x] I have reproduced the issue on `kunminghu-v2@7a1bbc60873e61307c0c8cbe7c7242392f9c07bb` and verified the identical RTL is present on `kunminghu-v2` HEAD (`f2145ad6dd8cd2568711123c28ea5859ef1a60f6`) and `kunminghu-v3` (`7b0dd7002da9ef82ba792fe0a901344a46e78a84`).
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the [AI use requirements](https://github.com/OpenXiangShan/XiangShan/blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.
- [ ] (Optional) I plan to submit a PR to address this issue.

## Branch

`kunminghu-v2` *(also affects `kunminghu-v3`)*

## Describe the bug

When writing an out-of-range value to `miselect` (`> 0xff`), `siselect` (`> 0xfff`), or `vsiselect` (`> 0xfff`), XiangShan NewCSR silently truncates the write value to the bundle's bit width (`w_wdata[8:0]` for `miselect`, `w_wdata[12:0]` for `siselect`/`vsiselect`) **before** performing the WARL range legality check (`isLegal`: `value <= maxValue`).

While the RISC-V Privileged / Smcsrind specification grants WARL fields implementation-defined deterministic legal-value mapping on out-of-range writes, the current synthesized RTL exhibits an unintended width/slicing inconsistency that:
1. **Alternates inconsistently across out-of-range intervals** every `0x100` (for `miselect`) or `0x1000` (for `siselect`/`vsiselect`):
   - Values with `w_wdata[8] == 1` (`0x100..0x1ff`, e.g. `0x155`) for `miselect` — or `w_wdata[12] == 1` (`0x1000..0x1fff`, e.g. `0x1055`) for `siselect`/`vsiselect` — fail the range check and **preserve the previous value** (e.g. `0x30`).
   - Values with `w_wdata[8] == 0` (`0x200..0x2ff`, e.g. `0x255`, `0x6ec6`, `0x9a55`, `0x8000000000000000`) for `miselect` — or `w_wdata[12] == 0` (`0x2000..0x2fff`, e.g. `0x2055`) for `siselect`/`vsiselect` — pass the sliced range check and **overwrite the CSR with the truncated low bits** (`0x55`, `0xc6`, `0x55`, `0x0`).
2. **Synthesizes a redundant always-zero register bit** (`reg [8:0]` for `miselect`, `reg [12:0]` for `siselect`/`vsiselect`).
3. **Breaks XiangShan–NEMU difftest consistency** established by the paired PRs `OpenXiangShan/XiangShan#4594` + `OpenXiangShan/NEMU#853`: NEMU retains the previous selector on all `src > 0xff` / `src > 0xfff` writes across the full 64 bits.

Subsequent accesses to `mireg`/`sireg`/`vsireg` then diverge between DUT and NEMU:
- Starting from `miselect = 0x30` (mapping `iprio0`), writing `0x9a55` (`wdata[8] == 0`) or `0x8000000000000000` overwrites `miselect` to `0x55` / `0x0` in DUT so reading/writing `mireg` raises an illegal-instruction exception (`mcause = 2`), whereas NEMU preserves `miselect = 0x30` and accesses `iprio0` without trapping.
- Writing `0x6ec6` (`wdata[8] == 0`) overwrites `miselect` to `0xc6` (an even IMSIC selector window) so DUT neither traps nor accesses `iprio0` (reading `0x0`), whereas NEMU preserves `miselect = 0x30` and returns the written `iprio0` value.

## Expected behavior

Consistent with NEMU (paired in `OpenXiangShan/XiangShan#4594` / `OpenXiangShan/NEMU#853`) and `TselectBundle` (`DebugLevel.scala:112-119`, `TselectModule.sv:100`):
- Legality checks should evaluate the full 64-bit write operand (`w.wdata <= 0xFF.U` for `miselect`; `w.wdata <= 0xFFF.U` for `siselect`/`vsiselect`), rather than slicing `wdata` before comparing.
- All out-of-range writes (including `0x255`, `0x6ec6`, `0x9a55`, and `0x8000000000000000` for `miselect`, and `0x2055` for `siselect`/`vsiselect`) should consistently retain the previous legal selector value—matching `0x155` / `0x1055` and NEMU behavior.
- Additionally, `log2Up(0xFF) == 8` synthesizes `miselect` as 9 bits (`reg [8:0]`) and `log2Up(0xFFF) == 12` synthesizes `siselect`/`vsiselect` as 13 bits (`reg [12:0]`) with bit 8 / bit 12 stuck at 0, rather than exact 8-bit (`[7:0]`) and 12-bit (`[11:0]`) storage.

## Environment

- Hardware
  - Memory (GB): 247 GiB
  - Storage (GB): 3.7 TiB filesystem
- Software
  - Operating system: Linux (Ubuntu 26.04.1 LTS, kernel 7.0.0-44-generic)
  - RISC-V GCC version: `riscv64-unknown-elf-gcc (14.2.0+19) 14.2.0`
  - Verilator version: `Verilator 5.032 2025-01-01 rev (Debian 5.032-1)`
- Repo
  - XiangShan commit id (`kunminghu-v2`): `7a1bbc60873e61307c0c8cbe7c7242392f9c07bb` (also verified present on `kunminghu-v2` HEAD `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` and `kunminghu-v3` `7b0dd7002da9ef82ba792fe0a901344a46e78a84`)
  - NEMU commit id (`master`): `cbecc75d2fe9ea82e3aec23c587cdf7c4099e436`
- Build & Run
  - Compile command: `riscv64-unknown-elf-gcc -march=rv64g -mabi=lp64 -nostdlib -nostartfiles -T xs.ld repro.S -o repro.elf`
  - Run command (`--no-diff`): `./build/emu -i repro.elf --no-diff -C 60000`
  - Run command (`--diff`): `./build/emu -i repro.elf --diff /path/to/riscv64-nemu-interpreter-so -C 60000`

## To Reproduce

1. Save `xs.ld` and `repro.S`:

`xs.ld`:
```ld
OUTPUT_ARCH("riscv")
ENTRY(_start)
SECTIONS {
  . = 0x80000000;
  .text.init : { KEEP(*(.text.init)) }
  . = ALIGN(0x1000); .text : { *(.text .text.*) }
  . = ALIGN(0x1000); .data : { *(.data .data.* .sdata .sdata.*) }
  .bss (NOLOAD) : { *(.bss .bss.* COMMON) }
  /DISCARD/ : { *(.comment) *(.note*) *(.riscv.attributes) }
}
```

`repro.S`:
```asm
.option norvc
.section .text.init
.globl _start
_start:
    li t0, -1
    .4byte 0x3b029073 # csrw pmpaddr0, t0
    li t0, 0x1f
    .4byte 0x3a029073 # csrw pmpcfg0, t0
    li t0, 0x6600
    csrw mstatus, t0
    csrw medeleg, x0
    la t0, trap_handler
    csrw mtvec, t0

    # 1. Legal baseline: miselect = 0x30
    li t0, 0x30
    csrw 0x350, t0
    csrr s0, 0x350

    # 2. Out-of-range with bit 8 == 1 (0x155): rejected in both DUT and NEMU -> stays 0x30
    li t0, 0x155
    csrw 0x350, t0
    csrr s1, 0x350

    # 3. Out-of-range with bit 8 == 0, bit 9 == 1 (0x255): DUT truncates to 0x55, NEMU keeps 0x30
    li t0, 0x255
    csrw 0x350, t0
    csrr s2, 0x350

    # 4. Out-of-range with bit 63 == 1 (0x8000000000000000): DUT truncates to 0x0, NEMU keeps 0x30
    li t0, 1
    slli t0, t0, 63
    csrw 0x350, t0
    csrr s3, 0x350

    # 5. Same pattern for siselect (0x150): 0x1055 rejected, 0x2055 truncated to 0x55 in DUT
    li t0, 0x30
    csrw 0x150, t0
    li t0, 0x1055
    csrw 0x150, t0
    csrr s4, 0x150
    li t0, 0x2055
    csrw 0x150, t0
    csrr s5, 0x150

    # 6. Same pattern for vsiselect (0x250): 0x1055 rejected, 0x2055 truncated to 0x55 in DUT
    li t0, 0x30
    csrw 0x250, t0
    li t0, 0x1055
    csrw 0x250, t0
    csrr s6, 0x250
    li t0, 0x2055
    csrw 0x250, t0
    csrr s7, 0x250

    # Verify DUT truncation signature in s0..s7
    li a0, 1
    li t1, 0x30
    bne s0, t1, done
    bne s1, t1, done
    bne s4, t1, done
    bne s6, t1, done
    li t2, 0x55
    bne s2, t2, done
    bne s5, t2, done
    bne s7, t2, done
    bnez s3, done
    li a0, 0
done:
    .4byte 0x0000006b
1:  j 1b

.align 2
trap_handler:
    li a0, 2
    .4byte 0x0000006b
2:  j 2b
```

2. Compile:
```bash
riscv64-unknown-elf-gcc -march=rv64g -mabi=lp64 -nostdlib -nostartfiles -T xs.ld repro.S -o repro.elf
```

3. Run without difftest (`--no-diff`) to verify DUT self-check passes (confirming `s0=s1=s4=s6=0x30`, `s2=s5=s7=0x55`, `s3=0x0`):
```bash
./build/emu -i repro.elf --no-diff -C 60000
```
Observed output:
```text
Core 0: HIT GOOD TRAP at pc = 0x800000e0
```

4. Run with NEMU difftest (`--diff`):
```bash
./build/emu -i repro.elf --diff /path/to/riscv64-nemu-interpreter-so -C 60000
```
Observed output:
```text
     s2 different at pc = 0xf5520af3f46a, right = 0x0000000000000030, wrong = 0x0000000000000055
Core 0: ABORT at pc = 0xf5520af3f46a
```

## Additional context

### Root Cause in RTL & Chisel Source

1. In `src/main/scala/xiangshan/backend/fu/NewCSR/CSRAIA.scala` (lines 232–285 on `kunminghu-v2`; identical logic on `kunminghu-v3` lines 162–215):
   - `MISelectField(maxValue = 0xFF, ...)` and `SISelectField`/`VSISelectField(maxValue = 0xFFF, ...)` use `ISelectField.legalRange = Some(0, maxValue)`.
   - `MISelectBundle.ALL = MISelectField(log2Up(0xFF), 0, null)` creates a 9-bit field `[8:0]` (`log2Up(0xFF) == 8`), and `SISelectBundle.ALL` / `VSISelectBundle.ALL` create 13-bit fields `[12:0]` (`log2Up(0xFFF) == 12`).
2. `CSRAddrWriteBundle.wdataFields` (`CSRModule.scala:93-97`) converts the 64-bit `wdata` via `CSRBundle.:=` (`CSRBundle.scala:42`), slicing `that(field.lsb + field.getWidth - 1, field.lsb)` (`wdata[8:0]` / `wdata[12:0]`) and discarding all upper bits `wdata[63:9]` / `wdata[63:13]`.
3. `CSRModule` (`CSRModule.scala:32-33, 54`) checks `wfield.isLegal` only on the sliced field. Thus the synthesized Verilog becomes:
   - `MiselectModule.sv:101`:
     ```systemverilog
     else if (w_wen & ~(w_wdata[8]))
       value <= w_wdata[8:0];
     ```
   - `SiselectModule.sv:101` / `VSiselectModule.sv:101`:
     ```systemverilog
     else if (w_wen & ~(w_wdata[12]))
       value <= w_wdata[12:0];
     ```
4. For comparison:
   - `TselectBundle` (`DebugLevel.scala:112-119`, `TselectModule.sv:100`) uses `wNoEffectWhen(wdata >= triggerNum.U)` on the full 64-bit `w_wdata` (`else if (w_wen & w_wdata < 64'h4) reg_ALL <= w_wdata[1:0];`).
   - NEMU (`src/isa/riscv64/system/priv.c:815-817, 2343-2353, 2500-2502, 2742-2744`, aligned via `XiangShan#4594` + `NEMU#853`) checks the full 64-bit `src` (`if (src <= MISELECT_MAX) *dest = src;`).

### Suggested Fix

In `src/main/scala/xiangshan/backend/fu/NewCSR/CSRAIA.scala`:
- Enforce legality on the full 64-bit write data before bundle slicing, e.g. using `wNoEffectWhen(wdata > 0xFF.U)` for `miselect` and `wNoEffectWhen(wdata > 0xFFF.U)` for `siselect` / `vsiselect` (the same pattern used by `TselectBundle` in `DebugLevel.scala`), and adjust field MSB to `7` (`log2Up(0xFF) - 1`, or literal `7`) and `11` (`log2Up(0xFFF) - 1`, or literal `11`).
- Also note whether other `WARLApply` enums using `legalRange` in `CSRFields.scala` rely on bits wider than their sliced bundle width; a quick check across `CSRDefines.scala` / `CSRPMP.scala` / `DebugLevel.scala` may prevent similar silent upper-bit truncation in other CSRs.

### AI Disclosure

AI-assisted tooling (an internal LLM coding/verification agent using Gemini) was used to help inspect the RTL source, construct the minimal assembly reproducer, and draft this report; all source citations and Verilator/DiffTest runs were directly executed and verified by us.
