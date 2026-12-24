# itlb-sinval-port2-miss-req-deadlock reproduction

Bare-metal 1-core images for XiangShan emu (`kunminghu-v2`, `KunminghuV2Config`, 1 core), loaded at `0x80000000`.

- `sinval-port2-deadlock.S`: source for all three images.
- `link.ld`: linker script placing `.text.init` at `0x80000000` and the cross-page target at `0x80020ffe`.
- `sinval-port2-deadlock.bin`: built with `-DDELAY=59 -DMAX_DELAY=128`; maps `0x80020000` and `0x80021000` with `PTE.PBMT = NC` and jumps to cross-page `0x80020ffe` after `sinval.vma t0, zero`.
- `control-pma.bin`: built with `-DDELAY=59 -DMAX_DELAY=128 -DCONTROL_PMA`; changes `PTE.PBMT` from `NC` to `PMA`.
- `control-delay50.bin`: built with `-DDELAY=50 -DMAX_DELAY=128`; shifts the `sinval.vma` timing phase.
- `build.sh`: rebuilds all three images and checks `SHA256SUMS`.

Run:

```bash
./build/emu -i sinval-port2-deadlock.bin --no-diff -C 30000
./build/emu -i sinval-port2-deadlock.bin --diff <nemu-so> -C 30000
./build/emu -i control-pma.bin           --diff <nemu-so> -C 30000
./build/emu -i control-delay50.bin       --diff <nemu-so> -C 30000
```

Expected vs observed:
- `sinval-port2-deadlock.bin`:
  - `--no-diff`: `Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x800000cc`, `instrCnt = 5,146, cycleCnt = 30,000`.
  - NEMU difftest: `No instruction of core 0 commits for 15000 cycles, maybe get stuck`; `Core 0: ABORT at pc = 0x800000cc`, `instrCnt = 5,146, cycleCnt = 21,592`.
- `control-pma.bin`: prints `PASS`, `Core 0: HIT GOOD TRAP at pc = 0x800003d8`, `instrCnt = 5,203, cycleCnt = 7,065`.
- `control-delay50.bin`: prints `PASS`, `Core 0: HIT GOOD TRAP at pc = 0x800003d8`, `instrCnt = 5,203, cycleCnt = 7,133`.
