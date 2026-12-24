# itlb-sinval-prefetchi-need-gpa-deadlock reproduction

Bare-metal 1-core images for XiangShan emu (`kunminghu-v2`, `KunminghuV2Config`, 1 core), loaded at `0x80000000`.

- `sinval-prefetchi-deadlock.S`: source for all three images.
- `link.ld`: linker script placing `.text.init` at `0x80000000` and VS-mode code sections at `0x400c0000`, `0x400d0000`, `0x400f0000`.
- `sinval-prefetchi-deadlock.bin`: issues `sfence.w.inval`, three consecutive `prefetch.i` (including G-stage `X = 0` page `0x400f1000`), and `sinval.vma zero, zero`, followed by a sled and `sfence.inval.ir`.
- `control-sfence.bin`: built with `-DCONTROL_SFENCE`; replaces `sinval.vma zero, zero` with `sfence.vma zero, zero`.
- `control-no-gpf.bin`: built with `-DCONTROL_NO_GPF`; sets `X = 1` on `0x400f1000`'s G-stage PTE.
- `build.sh`: rebuilds all three images and checks `SHA256SUMS`.

Run:

```bash
./build/emu -i sinval-prefetchi-deadlock.bin --no-diff -C 30000
./build/emu -i sinval-prefetchi-deadlock.bin --diff <nemu-so> -C 30000
./build/emu -i control-sfence.bin            --diff <nemu-so> -C 30000
./build/emu -i control-no-gpf.bin            --diff <nemu-so> -C 30000
```

Expected vs observed:
- `sinval-prefetchi-deadlock.bin`:
  - `--no-diff`: `Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x400c02fc`, `instrCnt = 14,544, cycleCnt = 30,000`.
  - NEMU difftest: `No instruction of core 0 commits for 15000 cycles, maybe get stuck`; `Core 0: ABORT at pc = 0x400c02fc`, `instrCnt = 14,544, cycleCnt = 25,354`.
- `control-sfence.bin`: prints `PASS`, `Core 0: HIT GOOD TRAP at pc = 0x80000314`, `instrCnt = 15,166, cycleCnt = 11,469`.
- `control-no-gpf.bin`: prints `PASS`, `Core 0: HIT GOOD TRAP at pc = 0x80000314`, `instrCnt = 15,166, cycleCnt = 11,373`.
