# tlb-vleff-need-gpa-stale-mtval2 reproduction

Bare-metal 1-core images for XiangShan emu (`kunminghu-v2`, `KunminghuV2Config`, 1 core), loaded at `0x80000000`.

- `vleff-need-gpa-stale-mtval2.S`: source for both images.
- `link.ld`: linker script placing `.text` at `0x80000000`.
- `vleff-stale-mtval2.bin`: executes `vle8ff.v` crossing into `0x40001000` (faulting GPA `0xC0003000`), remaps `0x40001000` to faulting GPA `0x40005000` with `sfence.vma`, then loads `0x40001238`.
- `control-no-vleff.bin`: built with `-DCONTROL_NO_VLEFF`; replaces `vle8ff.v` with `nop`.
- `build.sh`: rebuilds both images and checks `SHA256SUMS`.

Run:

```bash
./build/emu -i vleff-stale-mtval2.bin --diff <nemu-so> -C 30000
./build/emu -i vleff-stale-mtval2.bin --no-diff -C 30000
./build/emu -i control-no-vleff.bin   --diff <nemu-so> -C 30000
./build/emu -i control-no-vleff.bin   --no-diff -C 30000
```

Expected vs observed:
- `vleff-stale-mtval2.bin`:
  - NEMU difftest: `mtval2 different ..., right = 0x000000001000148e, wrong = 0x0000000030000c8e`; `Core 0: ABORT`, `instrCnt = 74, cycleCnt = 5,296`.
  - `--no-diff`: prints `C=0000000000000015 V=0000000040001238 G=0000000030000c8e L=0000000000000010`; `Core 0: HIT BAD TRAP at pc = 0x800002d0`, `cycleCnt = 10,331`.
- `control-no-vleff.bin`: prints `C=0000000000000015 V=0000000040001238 G=000000001000148e L=0000000000000020`; `Core 0: HIT GOOD TRAP at pc = 0x800002c4`, `cycleCnt = 10,219` (both `--no-diff` and NEMU difftest).
