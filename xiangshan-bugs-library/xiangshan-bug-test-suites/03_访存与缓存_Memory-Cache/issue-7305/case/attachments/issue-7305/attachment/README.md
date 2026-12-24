# loadunit-prefetch-clears-pbmt-nc reproduction

Bare-metal 1-core images for XiangShan emu (`kunminghu-v2`, `KunminghuV2Config`, 1 core), loaded at `0x80000000`.

- `prefetch-pbmt-nc.S`: source for all four images.
- `link.ld`: linker script placing `.text.init` at `0x80000000`.
- `prefetch-nc-dram.bin`: maps DRAM `PA = 0x80030100` as `PBMT=NC` (`VA_nc`) and `PBMT=PMA` (`VA_c`), executes `prefetch.w` on `VA_nc`, writes `0xdeadbeefcafebabe` via `VA_nc`, and loads via `VA_c`.
- `prefetch-nc-mmio.bin`: built with `-DMODE_MMIO`; maps CLINT `PA = 0x38000100` as `PBMT=NC` and executes `prefetch.w`.
- `control-io-dram.bin`: built with `-DCONTROL_PBMT_IO`; identical to `prefetch-nc-dram.bin` with `PTE.PBMT = IO`.
- `control-io-mmio.bin`: built with `-DMODE_MMIO -DCONTROL_PBMT_IO`; identical to `prefetch-nc-mmio.bin` with `PTE.PBMT = IO`.
- `build.sh`: rebuilds all four images and checks `SHA256SUMS`.

Run:

```bash
./build/emu -i prefetch-nc-dram.bin --diff <nemu-so> -C 30000
./build/emu -i prefetch-nc-dram.bin --no-diff -C 30000
./build/emu -i prefetch-nc-mmio.bin --no-diff -C 30000
./build/emu -i control-io-dram.bin  --diff <nemu-so> -C 30000
./build/emu -i control-io-mmio.bin  --diff <nemu-so> -C 30000
```

Expected vs observed:
- `prefetch-nc-dram.bin`:
  - NEMU difftest: `t1 different at pc = 0x0080000d04, right = 0xdeadbeefcafebabe, wrong = 0x1111222233334444`; `Core 0: ABORT at pc = 0x80000d04`, `cycleCnt = 10,121`.
  - `--no-diff`: prints `NC_VAL=deadbeefcafebabe`, `ALIAS_VAL=1111222233334444`, `ALIAS_LAT=000000000000000d`; `Core 0: HIT BAD TRAP at pc = 0x80000cac`, `cycleCnt = 15,286`.
- `prefetch-nc-mmio.bin`: aborts at `DCacheWrapper.scala:1718` (`PmemRanges` assertion), `Core 0: ABORT at pc = 0x800005c0`, `cycleCnt = 6,054`.
- `control-io-dram.bin`: prints `ALIAS_VAL=deadbeefcafebabe`, `Core 0: HIT GOOD TRAP at pc = 0x80000cac`, `cycleCnt = 15,378`.
- `control-io-mmio.bin`: prints `TRAPS=0000000000000000`, `Core 0: HIT GOOD TRAP at pc = 0x80000dcc`, `cycleCnt = 7,829`.
