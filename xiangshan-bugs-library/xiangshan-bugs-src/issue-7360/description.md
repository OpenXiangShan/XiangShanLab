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

When a returning `PBMT=NC` load (`s1_nc_with_data` / `s2_nc_with_data`) misses `StoreQueue` and the uncache store buffer (`ubuffer`) while an older committed store to the same physical address sits in `Sbuffer`, `LoadUnit` validates the forwarding mask from `Sbuffer` (`1`) while selecting the forwarding data from the missing `ubuffer` (`0x00`). This overwrites the valid NC bus load response (`0x5555555555555555`) with `0x0000000000000000`—a value never written by any store (DRAM holds `0x5555555555555555` and the committed `Sbuffer` entry holds `0x1122334455667788`).

First, at `s1`, `LoadUnit` gates `io.ubuffer.valid` with `s1_nc_with_data` but omits `!s1_nc_with_data` on `io.sbuffer.valid`, so a returning `PBMT=NC` load still issues a current-cycle `Sbuffer` lookup:

```scala
// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:975-990
  // store to load forwarding
  io.sbuffer.valid := s1_valid && !(s1_exception || s1_tlb_miss || s1_kill || s1_dly_err || s1_prf)
  io.sbuffer.vaddr := s1_vaddr
  io.sbuffer.paddr := s1_paddr_dup_lsu
  ...
  io.ubuffer.valid := s1_valid && s1_nc_with_data && !(s1_exception || s1_tlb_miss || s1_kill || s1_dly_err || s1_prf)
  io.ubuffer.vaddr := s1_vaddr
  io.ubuffer.paddr := s1_paddr_dup_lsu
```

Second, at `s2`, `s2_fwd_mask(i)` ORs all three forward masks (`lsq`, `sbuffer`, and `ubuffer`), whereas `s2_fwd_data(i)` selects `io.ubuffer.forwardData(i)` whenever `s2_nc_with_data` is true:

```scala
// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1420-1430
  val s2_fwd_mask = Wire(Vec((VLEN/8), Bool()))
  val s2_fwd_data = Wire(Vec((VLEN/8), UInt(8.W)))
  s2_full_fwd := ((~s2_fwd_mask.asUInt).asUInt & s2_in.mask) === 0.U && !io.lsq.forward.dataInvalid
  // generate XLEN/8 Muxs
  for (i <- 0 until VLEN / 8) {
    s2_fwd_mask(i) := io.lsq.forward.forwardMask(i) || io.sbuffer.forwardMask(i) || io.ubuffer.forwardMask(i)
    s2_fwd_data(i) :=
      Mux(io.lsq.forward.forwardMask(i), io.lsq.forward.forwardData(i),
      Mux(s2_nc_with_data, io.ubuffer.forwardData(i),
      io.sbuffer.forwardData(i)))
  }
```

When `s2_nc_with_data = 1`, `io.lsq.forward` misses, `io.ubuffer` misses, and the current-cycle `io.sbuffer` lookup hits the committed store, the byte-level forwarding merge produces a mask/data mismatch (shown for byte 0 and the full 8-byte word `bytes[7:0]`):

| Source | `forwardMask(0)` | `forwardData(0)` | `forwardMask[7:0]` | `forwardData[7:0]` (little-endian) |
|---|---:|---:|---:|---:|
| `io.lsq.forward` | `0` | `0x00` (miss) | `0x00` | `0x0000000000000000` |
| `io.sbuffer` (current-cycle hit) | `1` | `0x88` | `0xFF` | `0x1122334455667788` |
| `io.ubuffer` (miss) | `0` | `0x00` | `0x00` | `0x0000000000000000` |
| **Merged `s2_fwd_*`** | **`1`** | **`0x00`** | **`0xFF`** | **`0x0000000000000000`** |

In a 1-core `nc-sbuf-fwd.bin` (`--no-diff`) waveform capture on `LoadUnit_2` (`ld s5, 0(s0)` at `pc = 0x800002e8`, `paddr = 0x80200000`):

- `t=7310` (`s0`): `io_lsq_nc_ldin_valid = 1`, `paddr = 0x80200000`, `data = 0x5555555555555555`.
- `t=7311` (`s1`): `s1_valid = 1`, `s1_nc_with_data = 1`, `io_sbuffer_valid = 1` (`paddr = 0x80200000`), `io_ubuffer_valid = 1` (`paddr = 0x80200000`) — confirming a current-cycle `Sbuffer` query.
- `t=7312` (`s2`): `s2_valid = 1`, `s2_nc_with_data = 1`, `s2_in.data = 0x5555555555555555`; `io.lsq.forward.forwardMask[7:0] = 0x00`, `io.sbuffer.forwardMask[7:0] = 0xFF` (`forwardData = 0x1122334455667788`), `io.ubuffer.forwardMask[7:0] = 0x00` (`forwardData = 0x0000000000000000`) -> `s2_fwd_mask[7:0] = 0xFF`, selecting `ubuffer.forwardData = 0x00` for every byte.
- `t=7313` (`s3`): `s3_merged_data_frm_pipe = 0x0`, `io_ldout_valid = 1`, `io_ldout_bits_data = 0x0000000000000000`.

### Expected behavior

For a returning `PBMT=NC` load (`s2_nc_with_data`), `LoadUnit` must not validate `io.ubuffer.forwardData` with `io.sbuffer.forwardMask`: each forwarded byte's mask bit and data byte must come from the same valid forwarding source, so bytes missed by both `lsq` and `ubuffer` preserve the returning NC bus response rather than being overwritten with `0x00`.

### Environment

- XiangShan: `kunminghu-v2` `f2145ad6dd`, `KunminghuV2Config`, 1 core and 2 cores, Verilator emu, with and without NEMU difftest.
- Golden reference cross-check: Spike `1.1.1-dev` and Sail-RISCV `0.16` both return `0x1122334455667788` on the equivalent pure S-mode Sv39 + Svpbmt sequence.
- Build commands:
  ```bash
  make emu CONFIG=KunminghuV2Config NUM_CORES=1 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst
  make emu CONFIG=KunminghuV2Config NUM_CORES=2 WITH_CHISELDB=1 WITH_CONSTANTIN=1 EMU_THREADS=8 EMU_TRACE=fst EMU_TRACE_ALL=1
  ```

### To Reproduce

Attachment: `loadunit-nc-sbuffer-fwd-zero.zip`. It contains `nc-sbuf-fwd.S`, `link.ld`, `build.sh` (rebuilds both `.bin` images and checks `SHA256SUMS`), the positive image (`nc-sbuf-fwd.bin`), a 1-knob mechanism-isolation control (`control-fence-drain.bin`, inserting only `fence rw, rw` before switching back to `PBMT=NC` to drain `Sbuffer` and confirm that removing the `Sbuffer` hit eliminates the fabricated zero), and a short README.

```bash
unzip loadunit-nc-sbuffer-fwd-zero.zip -d repro && cd repro && sh build.sh
./build/emu -i nc-sbuf-fwd.bin         --diff <nemu-so> -C 25000
./build/emu -i nc-sbuf-fwd.bin         --no-diff        -C 25000
./build/emu -i control-fence-drain.bin --no-diff        -C 25000
```

| Image | Target / Mode | Result |
|---|---|---|
| `nc-sbuf-fwd.bin` | 1C (`--diff`) | `s5 different at pc = 0x00800002fc, right = 0x1122334455667788, wrong = 0x0000000000000000`; `ABORT at pc = 0x800002fc`, `Guest cycle spent: 7271` |
| `nc-sbuf-fwd.bin` | 1C (`--no-diff`) | Prints `R V=0000000000000000 BUG`; `HIT BAD TRAP at pc = 0x8000033c`, `Guest cycle spent: 8862` |
| `nc-sbuf-fwd.bin` | 2C (`--diff` & `--no-diff`) | Both cores print `R V=0000000000000000 BUG` (interleaved on shared UART); `HIT BAD TRAP at pc = 0x8000033c`, `Guest cycle spent: 8,928` (`--diff` also logs `load check of uncache mm store flag / DUT data: 0x0`) |
| `control-fence-drain.bin` | 1C (`--no-diff`) | Prints `R V=5555555555555555 OK`; `HIT GOOD TRAP at pc = 0x800002a4`, `Guest cycle spent: 8835` |
| `control-fence-drain.bin` | 2C (`--diff` & `--no-diff`) | Both cores print `R V=5555555555555555 OK` (interleaved on shared UART); `HIT GOOD TRAP at pc = 0x800002a4`, `Guest cycle spent: 8,901` |
| `control-fence-drain.bin` | 1C (`--diff`) | `s5 different at pc = 0x0080000240, right = 0x1122334455667788, wrong = 0x5555555555555555` (mechanism-isolation control: without `cbo.flush`, DRAM holds `0x5555...` while cache-unaware NEMU reads `0x1122...`; draining `Sbuffer` eliminates the fabricated `0`) |

### Additional context

- **Svpbmt specification boundary**: Accessing the same physical address through aliases with different cacheability attributes (`PBMT=PMA` vs `PBMT=NC`) without the `fence iorw, iorw` → `cbo.flush` → `fence iorw, iorw` sequence may cause loss of coherence (RISC-V Svpbmt, `svpbmt.adoc:103-106`). Accordingly, `control-fence-drain.bin` (which omits `cbo.flush`) is a mechanism-isolation control showing that draining `Sbuffer` eliminates the zero-fabrication path, not a ruling between `0x5555555555555555` and `0x1122334455667788`. The defect here is the direct RTL mask/data mismatch at `LoadUnit.scala:1425-1429`, which takes `forwardMask = 1` from `Sbuffer` while reading `forwardData = 0x00` from a missing `ubuffer`, fabricating an unwritten zero value.
