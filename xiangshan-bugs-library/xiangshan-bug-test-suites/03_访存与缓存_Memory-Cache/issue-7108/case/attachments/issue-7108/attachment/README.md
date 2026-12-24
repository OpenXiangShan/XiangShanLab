# load-fwd-err-replay reproduction

Bare-metal images for the XiangShan emu (kunminghu-v2, KunminghuV2Config, 1 core), loaded at 0x80000000, M mode.

- `fwd-err.S`: source. See its header comment for the sequence.
- `fwd-err.bin`: error injection armed; the store of each attempt overlaps the load.
- `control-noerr.bin`: built with `-DNOINJ`, no error injection.
- `control-nonuke.bin`: built with `-DNONUKE`, error injection armed, the store writes 8 bytes after the load address (no overlap).
- `build.sh`: rebuilds the three images with clang 19 and llvm-objcopy 19 and checks `SHA256SUMS`.

Run without difftest (the reference model does not produce the injected hardware error):

```bash
./build/emu -i fwd-err.bin        --no-diff -C 700000
./build/emu -i control-noerr.bin  --no-diff -C 700000
./build/emu -i control-nonuke.bin --no-diff -C 700000
```

UART: `S`, `D`, `R` mark the start, the end of the preparation and the end of the warm-up run; `A ii cccccc` is printed before attempt `ii` (hex; `cccccc` = low 24 bits of `mcycle`); `t` is printed for each cause-19 trap; `X cc pppppppp` for any other trap (mcause, mepc); `E nnn xxx` at the end (number of traps, number of other traps), then the program exits with code 0.
