# dcache-btot-zero-onehot reproduction

Bare-metal 2-core images for XiangShan emu (`kunminghu-v2`, `KunminghuV2Config`, 2 cores), loaded at `0x80000000`.

- `btot-lost-store.S`: source for both images.
- `link.ld`: linker script placing `.text.init` at `0x80000000`.
- `btot-lost-store.bin`: Core 1 probes `0x8500c800` via `amoswap.d` during Core 0's BtoT upgrades on set `0x20`.
- `control-noprobe.bin`: built with `-DCONTROL_NOPROBE`; Core 1 omits the `amoswap.d` probe.
- `build.sh`: rebuilds both images and checks `SHA256SUMS`.

Run:

```bash
./build/emu -i btot-lost-store.bin --no-diff -C 15000
./build/emu -i btot-lost-store.bin --diff <nemu-dual-so> -C 15000
./build/emu -i control-noprobe.bin --diff <nemu-dual-so> -C 15000
```

Expected vs observed:
- `btot-lost-store.bin`:
  - Default emu build: aborts at `MissEntry.sv:522` (`missQueue.entries_1: BtoT request will never evict a way`), `Core 0: ABORT at pc = 0x8000036c`, `cycleCnt = 9,023`.
  - `STOP_COND=0` emu build: logs the same `MissQueue` error, continues to drop the store at `0x85014800`, fails difftest refill check (`Gold: 5a5a5a5a5a5a5a5a...` vs `Core: 1111222233334444...`), and exits with `Core 0: HIT BAD TRAP at pc = 0x80000570`, `cycleCnt = 9,268`.
- `control-noprobe.bin`: exits with `Core 0: HIT GOOD TRAP at pc = 0x8000052c`, `cycleCnt = 9,265`, and zero assertion or difftest errors.
