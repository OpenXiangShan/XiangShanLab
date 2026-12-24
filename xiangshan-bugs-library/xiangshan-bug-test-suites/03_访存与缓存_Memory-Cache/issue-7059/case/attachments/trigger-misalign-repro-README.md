# Minimal standalone trigger-misalignment reproducers

Two self-contained RV64 assembly workloads for OpenXiangShan/XiangShan issue #7059. No C runtime, SpecTrace-harness, difftest model, or external scratch memory is required. Each `.bin` is a raw image linked at `0x80000000` and uses the EMU's raw UART and GOOD-TRAP terminator.

## Files

- `store_misalign_trigger.S` / `store_misalign_trigger.bin`
  - `sd` at `EA = buf+13`, accessing `[EA, EA+8)`.
  - Store `mcontrol6` trigger at `tdata2 = buf+8 = EA-5`, outside the accessed byte set.
- `vector_misalign_trigger.S` / `vector_misalign_trigger.bin`
  - `vlseg2e32.v` with `vl=1, EEW=32, LMUL=1, nf=2, vstart=0` at `EA = buf+13`.
  - Accesses 4 bytes at `EA` and 4 bytes at `EA+4`; `tdata2 = buf+8 = EA-5` is outside both.
- `link.ld`: linker script used for both images.
- `Makefile`: rebuild and disassembly-audit commands.
- `disassembly/`: disassembly of the exact tested ELFs.

The specification-conforming result for both false-hit probes is `FALSE_HIT_COUNT=0`. A count of 1 with `mcause=3` demonstrates the spurious breakpoint. `HIT GOOD TRAP` only indicates that the workload reached its intended terminator; it is not the defect verdict.

## Run

```bash
/path/to/emu --no-diff --ram-size=128MB --max-cycles=1000000 \
  --image=store_misalign_trigger.bin

/path/to/emu --no-diff --ram-size=128MB --max-cycles=1000000 \
  --image=vector_misalign_trigger.bin
```

Observed on current `kunminghu-v2` commit `5c94a1cc1074dfcde70c24bc5af746c9e7623d8b` (EMU SHA-256 `9d6dbb2001bfd623d718c4d8682f9258e72d32b11d371e7e46514ab6a9ca4443`):

```text
STORE_FALSE_HIT_COUNT=0000000000000001
TRAP_MCAUSE=0000000000000003
TRAP_MEPC=0000000080000188
TRAP_MTVAL=00000000800003B8
TDATA2_READ=00000000800003B8
```

```text
VECTOR_FALSE_HIT_COUNT=0000000000000001
TRAP_MCAUSE=0000000000000003
TRAP_MEPC=0000000080000198
TRAP_MTVAL=00000000800003C8
TDATA2_READ=00000000800003C8
```

The same store binary on current `kunminghu-v3` commit `120f25407b34454154b8ef8a5605784ceac908b0` (EMU SHA-256 `c53616ab4d4f9a54e3029e073e9fffe1fac56fee8bc2ef82dc3fca66a8224446`):

```text
STORE_FALSE_HIT_COUNT=0000000000000000
TRAP_MCAUSE=0000000000000000
TRAP_MEPC=0000000000000000
TRAP_MTVAL=0000000000000000
TDATA2_READ=00000000800003B8
```

The v3 vector configuration was not tested. Each standalone run took about 15 seconds on the verification host; the v2 workloads execute about 1.3k instructions and 14k cycles.

For a positive control, change `addi t0, s0, 8` to `addi t0, s0, 13` in either source: the trigger is then at the architectural EA and should fire. Leaving `tdata1=0` is the disabled negative control.

## Rebuild

Requirements: clang with RVV support, LLD, and LLVM objcopy/objdump. On the verification host:

```bash
make LD_PATH=/usr/bin/ld.lld-17
```

The Makefile checks that the store probe is `sd zero,0xd(s0)` and the vector probe is `vlseg2e32.v v2,(s0)`. The prebuilt binaries can be used without rebuilding.

## SHA-256

```text
99c6c581e909c117faef1f57cb093a32f7149f0827ae7d35a00186106264d890  store_misalign_trigger.S
6c330c6d1e66fead543392921b706e6cbe36191250cd01f462850ad29ad0ce7b  vector_misalign_trigger.S
6f0341b5ec512f455cdbfa6b0e4d18988fbd6c687e20027fe828beba282ee005  store_misalign_trigger.bin
3e994078c82053dbcc3ce2170f026c3f89c91b267abbef74bff4c939b61c6a9e  vector_misalign_trigger.bin
```
