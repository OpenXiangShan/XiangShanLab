# itlb-port2-stale-s2xlate-deadlock reproduction

Bare-metal images for XiangShan emu (`kunminghu-v2`, `KunminghuV2Config`, 1 core), loaded at `0x80000000`.

- `itlb-port2-deadlock.S`: source for both images.
- `link.ld`: linker script placing `.text.init` at `0x80000000`.
- `itlb-port2-deadlock.bin`: built with `-DFETCH_BUBBLE=1`; first uses iTLB port 2 in HS mode (`noS2xlate`), then enters VS mode (`allStage`) and aligns an IFU port 2 uncacheable 8-byte-crossing instruction re-translation on the exact cycle an earlier port 0/1 PTW response for the same page arrives.
- `control-nobubble.bin`: built with `-DFETCH_BUBBLE=0`; shifts the port 2 request by 1 cycle so the PTW response arrives after `miss_req_s2xlate_reg` updates.
- `build.sh`: rebuilds both images and checks `SHA256SUMS`.

Build:

```bash
sh build.sh
```

Run:

```bash
./build/emu -i itlb-port2-deadlock.bin --diff <nemu-so> -C 200000
./build/emu -i control-nobubble.bin    --diff <nemu-so> -C 200000
./build/emu -i itlb-port2-deadlock.bin --no-diff -C 200000
./build/emu -i control-nobubble.bin    --no-diff -C 200000
```

Expected vs observed:
- `itlb-port2-deadlock.bin`: with NEMU difftest, hangs with zero commits for 15,000 cycles and exits `Core 0: ABORT at pc = 0x80001234` (`instrCnt = 61,186, cycleCnt = 55,809`); with `--no-diff`, reaches `EXCEEDING CYCLE/INSTR LIMIT at pc = 0x80001234` (`instrCnt = 61,186, cycleCnt = 200,000`).
- `control-nobubble.bin`: prints `OK` and exits `Core 0: HIT GOOD TRAP at pc = 0x800012e4` (`instrCnt = 61,198, cycleCnt = 41,182`) in both modes.
