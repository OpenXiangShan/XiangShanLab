# lqr-vload-need-gpa-livelock reproduction

Bare-metal 1-core images for XiangShan emu (`kunminghu-v2`, `KunminghuV2Config`, 1 core), loaded at `0x80000000`.

- `vload-need-gpa-livelock.S`: source for all three images.
- `link.ld`: linker script placing `.text.init` at `0x80000000`, `.text` at `0x80001000`, `.trap` at `0x80002000`.
- `vload-need-gpa-livelock.bin`: built with `-DGPF_ELEM=4 -DN_YOUNG=48 -DMUL_N=12`; `vlse16.v` faults on element 4 (`lqIdx = L + 4`) behind 48 cold scalar loads.
- `control-elem3.bin`: built with `-DGPF_ELEM=3 -DN_YOUNG=48 -DMUL_N=12`; moves the G-stage fault to element 3 (`lqIdx = L + 3`, inside `OldestSelectStride = 4`).
- `control-no-young.bin`: built with `-DGPF_ELEM=4 -DN_YOUNG=0 -DMUL_N=12`; removes the competing younger scalar loads.
- `build.sh`: rebuilds all three images and checks `SHA256SUMS`.

Run:

```bash
./build/emu -i vload-need-gpa-livelock.bin --no-diff -C 250000
./build/emu -i vload-need-gpa-livelock.bin --diff <nemu-so> -C 250000
./build/emu -i control-elem3.bin           --diff <nemu-so> -C 250000
./build/emu -i control-no-young.bin        --diff <nemu-so> -C 250000
```

Expected vs observed:
- `vload-need-gpa-livelock.bin`:
  - `--no-diff`: no UART output; `Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x800015d4`, `instrCnt = 144,282, cycleCnt = 250,000`.
  - NEMU difftest: `No instruction of core 0 commits for 15000 cycles, maybe get stuck`; `Core 0: ABORT at pc = 0x800015d4`, `instrCnt = 144,282, cycleCnt = 69,907`.
- `control-elem3.bin`: prints `C=0000000000000015 V=00000000c0003000 G=0000000030000c00 W=0000000000000001`; `Core 0: HIT GOOD TRAP at pc = 0x800020b0`, `instrCnt = 145,008, cycleCnt = 60,250`.
- `control-no-young.bin`: prints `C=0000000000000015 V=00000000c0004000 G=0000000030001000 W=0000000000000001`; `Core 0: HIT GOOD TRAP at pc = 0x800020b0`, `instrCnt = 145,007, cycleCnt = 60,103`.
