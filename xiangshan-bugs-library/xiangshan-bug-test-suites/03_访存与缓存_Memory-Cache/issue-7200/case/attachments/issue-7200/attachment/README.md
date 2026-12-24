# Reproducer Package: Faulting V=1 PTE with G=1 Cached as Global

This archive contains minimal standalone Sv39 S-mode reproducers for both `kunminghu-v3` (primary, default configuration, zero custom CSRs) and `kunminghu-v2` (when `smblockctl[32]` / `PF_REFRESH_ENABLE` is cleared to `0`).

## Contents

- `common/`: Minimal bare-metal RISC-V startup, linker script, and trap/page-table helper headers needed to compile both reproducers standalone.
- `v3_repro/`:
  - `probe.c`, `hs.S`, `build.sh`: Reproducer for `kunminghu-v3` (`CONFIG=DefaultConfig`, zero custom CSR writes) covering three faulting `V=1` PTE cases (`A`: `L0 V=1,R=0,W=1`; `B`: `L0 V=1,R=W=X=0`; `C`: `L1 2 MiB misaligned superpage PPN[0]=1`) with `G=1` vs `G=0` controls, testing both cross-ASID poisoning (`xas`) and ASID-scoped `SFENCE.VMA` (`rev`).
  - `probe.bin`, `probe.elf`: Prebuilt binaries verified on `kunminghu-v3 @ 9a65d57ba2a7b3dab3152485bdfb28a62542f54b` and Spike (`02b1dc182164bb73b19b050676dd89f0834f8b2e`).
  - `logs/`: EMU summary (`emu-summary.md`, `parsed.json`, `verdict.txt`), Spike reference trace summary (`spike-summary.txt`), CSR/SFENCE disassembly audit (`csr-sfence.disasm`), and focused C-case waveform timeline/events (`signal-notes.txt`, `selected-events.txt`).
- `v2_repro/`:
  - `probe.c`, `hs.S`, `build.sh`: Reproducer for `kunminghu-v2 @ be04022a013780b1c6d81b6dfff0cc9804aa7dd2`, comparing `smblockctl[32]` (`PF_REFRESH_ENABLE`) = `0` vs default `1`.
  - `probe.bin`, `probe.elf`: Prebuilt binaries verified on `kunminghu-v2`.
  - `logs/`: EMU `parsed.json`, `verdict.txt`, and L1 TLB waveform signal notes (`signal-notes.txt`).

## Quick Run

### 1. Run prebuilt `kunminghu-v3` binary on XiangShan EMU
```bash
./build/emu --no-diff --ram-size=128MB --max-cycles=4000000 --image=v3_repro/probe.bin
```
Expected failing observations on `kunminghu-v3`: all six `G=1` scenarios (`xas/rev` x `A/B/C`) report `mcause=13` on the second load (before full `SFENCE.VMA x0, x0`), while all six `G=0` controls succeed directly with `0xc0045afe00000001`.

### 2. Run the exact same `v3_repro/probe.elf` on Spike
```bash
spike --pc=0x80000000 --isa=rv64imah_zicntr_zihpm --priv=msu \
  -m0x40600000:0x1000,0x80000000:0x1000000 \
  -l --log=spike.log --instructions=3000000 v3_repro/probe.elf
```
On Spike, all 12 initial ASID1 loads fault with `mcause=13`, and all 24 second/post-fence loads succeed without faulting for both `G=0` and `G=1`.

### 3. Rebuild from source
```bash
cd v3_repro && ./build.sh
cd ../v2_repro && ./build.sh
```
