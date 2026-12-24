### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [ ] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v2

### Describe the bug

When `menvcfg.PBMTE = 1` and a page is mapped with `PTE.PBMT = NC` (`0b01`), executing a Zicbop software prefetch (`prefetch.w` or `prefetch.r`) bypasses `io.dcache.s2_kill` and allocates into DCache. When the target physical address is DRAM (`0x80030100`), the prefetch illegally installs a cache line into L1D; after a subsequent non-cacheable store through the `PBMT=NC` mapping writes `0xdeadbeefcafebabe` directly to memory, a load through a cacheable alias (`PBMT=PMA`) to the same physical address hits the stale L1D line and silently reads `0x1111222233334444` (triggering a NEMU difftest mismatch and self-check failure). When the target physical address is MMIO (CLINT `0x38000100`), DCache issues an illegal TileLink `AcquireBlock` to the MMIO address and aborts on the `PmemRanges` assertion.

In `LoadUnit.scala` stage 1, `s1_out.nc` is masked by `!s1_prf`, clearing the `PBMT=NC` attribute for software prefetches, while `s1_out.mmio` is only set for `PBMT=IO`:

```scala
// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1037-1038
  s1_out.nc := (s1_nc || Pbmt.isNC(s1_pbmt)) && !s1_prf
  s1_out.mmio := Pbmt.isIO(s1_pbmt)
```

In stage 2, `s2_actually_uncache` gates `s2_pmp.mmio` with `Pbmt.isPMA(s2_pbmt)` and otherwise relies on `s2_in.nc || s2_in.mmio`. Because `Pbmt.isPMA(NC)` is `false.B`, `s2_in.nc` was cleared in stage 1, and `s2_in.mmio` is `false.B`, `s2_actually_uncache` evaluates to `false.B`:

```scala
// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1231-1242
  val s2_un_access_exception =  s2_vecActive && (
    s2_in.uop.exceptionVec(loadAccessFault) ||
    s2_in.uop.exceptionVec(loadPageFault)   ||
    s2_in.uop.exceptionVec(loadGuestPageFault)
  )
  // This real physical address is located in uncache space.
  val s2_actually_uncache = !s2_in.tlbMiss && !s2_un_access_exception && Pbmt.isPMA(s2_pbmt) && (s2_pmp.mmio && !s2_pmp.ld) || s2_in.nc || s2_in.mmio
...
  val s2_uncache = !s2_prf && s2_actually_uncache
```

`io.dcache.s2_kill` therefore stays `false.B`, letting the software prefetch proceed into DCache:

```scala
// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1555
  io.dcache.s2_kill := s2_pmp.ld || s2_pmp.st || s2_actually_uncache || s2_kill
```

When DCache misses and emits an `AcquireBlock` on TileLink channel A for an MMIO physical address, `DCacheWrapper.scala` triggers its main-memory range assertion:

```scala
// src/main/scala/xiangshan/cache/dcache/DCacheWrapper.scala:1717-1719
  when (bus.a.fire) {
    assert(PmemRanges.map(_.cover(bus.a.bits.address)).reduce(_ || _))
  }
```

For a DRAM physical address, the `AcquireBlock` succeeds and caches the old value (`0x1111222233334444`) in L1D, causing the later cacheable alias load to return stale data after the `PBMT=NC` store updates DRAM to `0xdeadbeefcafebabe`.

### Expected behavior

Software prefetch instructions targeting a `PTE.PBMT = NC` page are killed before entering DCache (`io.dcache.s2_kill = true`), so no L1D line is allocated for DRAM (`VA_c` reads `0xdeadbeefcafebabe`) and no TileLink `AcquireBlock` is issued to MMIO addresses.

### Environment

- XiangShan: kunminghu-v2 `f2145ad6dd`, `KunminghuV2Config`, 1 core, Verilator emu, with and without NEMU difftest.
- Build command:
  ```bash
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst
  ```

### To Reproduce

[loadunit-prefetch-clears-pbmt-nc.zip](https://github.com/user-attachments/files/36614360/loadunit-prefetch-clears-pbmt-nc.zip)

Attachment: `loadunit-prefetch-clears-pbmt-nc.zip`. It contains `prefetch-pbmt-nc.S`, `link.ld`, `prefetch-nc-dram.bin`, `prefetch-nc-mmio.bin`, the controls `control-io-dram.bin` and `control-io-mmio.bin` (identical except changing `PTE.PBMT` from `NC (1)` to `IO (2)`), `build.sh` (rebuilds all four images and checks `SHA256SUMS`), and a short README.

In DRAM mode, S-mode maps `PA = 0x80030100` at both `VA_nc = 0x100000100` (`PBMT=NC`, or `IO` in control) and `VA_c = 0x100004100` (`PBMT=PMA`), stores `0x1111222233334444` via `VA_nc`, primes the four L1D ways of that set, executes `prefetch.w` on `VA_nc`, stores `0xdeadbeefcafebabe` via `VA_nc`, and reads `VA_c` (exiting with `a0 = 1` if it does not read `0xdeadbeefcafebabe`). In MMIO mode, S-mode maps CLINT `PA = 0x38000100` with `PBMT=NC` (`IO` in control) and executes `prefetch.w`.

```bash
./build/emu -i prefetch-nc-dram.bin --diff <nemu-so> -C 30000
./build/emu -i prefetch-nc-dram.bin --no-diff -C 30000
./build/emu -i prefetch-nc-mmio.bin --no-diff -C 30000
./build/emu -i control-io-dram.bin  --diff <nemu-so> -C 30000
./build/emu -i control-io-mmio.bin  --diff <nemu-so> -C 30000
```

| Image | Mode | Result |
|---|---|---|
| `prefetch-nc-dram.bin` | NEMU difftest | `NC_VAL=deadbeefcafebabe`; `t1 different at pc = 0x0080000d04, right = 0xdeadbeefcafebabe, wrong = 0x1111222233334444`; `Core 0: ABORT at pc = 0x80000d04`, `instrCnt = 1,706, cycleCnt = 10,121` |
| `prefetch-nc-dram.bin` | `--no-diff` | `NC_VAL=deadbeefcafebabe`, `ALIAS_VAL=1111222233334444`, `ALIAS_LAT=000000000000000d`; `[PERF] LoadUnit_2: s2_prefetch_accept = 1`, `missQueue: miss_req_prefetch_allocate = 1`; `Core 0: HIT BAD TRAP at pc = 0x80000cac`, `instrCnt = 2,749, cycleCnt = 15,286` |
| `prefetch-nc-mmio.bin` | `--no-diff` & NEMU difftest | `BEFORE_PREFETCH`; `Assertion failed at .../DCache.sv:2032` (`at DCacheWrapper.scala:1718 assert(PmemRanges.map(_.cover(bus.a.bits.address)).reduce(_ \|\| _))`); `Core 0: ABORT at pc = 0x800005c0`, `instrCnt = 540, cycleCnt = 6,054` |
| `control-io-dram.bin` | `--no-diff` & NEMU difftest | `NC_VAL=deadbeefcafebabe`, `ALIAS_VAL=deadbeefcafebabe`, `ALIAS_LAT=000000000000003f`; `s2_prefetch_accept = 0`, `miss_req_prefetch_allocate = 0`; `Core 0: HIT GOOD TRAP at pc = 0x80000cac`, `instrCnt = 2,765, cycleCnt = 15,378` |
| `control-io-mmio.bin` | `--no-diff` & NEMU difftest | `BEFORE_PREFETCH`, `TRAPS=0000000000000000` (no assertion); `Core 0: HIT GOOD TRAP at pc = 0x80000dcc`, `instrCnt = 1,370, cycleCnt = 7,829` |

### Additional context

`kunminghu-v3` (`NewLoadUnit.scala`) preserves `isNC` for prefetches and kills them before DCache, so this issue is specific to `kunminghu-v2`. Replacing `prefetch.w` with `prefetch.r` hits the same `s1_out.nc` masking expression.
