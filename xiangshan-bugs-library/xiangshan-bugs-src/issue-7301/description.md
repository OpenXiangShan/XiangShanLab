## Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything relevant.
- [x] I have reproduced the issue using the latest commit on the target branch.
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the [AI use requirements](https://github.com/OpenXiangShan/XiangShan/blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.
- [x] (Optional) I plan to submit a PR to address this issue.

## Branch

`kunminghu-v3`

## Describe the bug

PR #6185 (`4f6732c0aa`) added `s3_kill = RegEnable(io.lsu.s2_kill, s2_fire)` in `LoadPipe` S3 to suppress `replace_access`, `access_flag_write`, and `prefetch_flag_write` for loads killed at S2, but left the four delayed error/replay signals right above them ungated (`src/main/scala/xiangshan/cache/dcache/loadpipe/LoadPipe.scala:626-636`):

```scala
val s3_kill = RegEnable(io.lsu.s2_kill, s2_fire)

resp.bits.error_delayed := ((s3_uec && !s3_clean_data_uec) || s3_flag_error) && (s3_hit || s3_tag_error) && s3_valid
resp.bits.ecc_replay_delayed := (s3_ce || s3_clean_data_uec) && s3_valid
resp.bits.tl_error_delayed.tl_denied := s3_tl_error.tl_denied & s3_valid
resp.bits.tl_error_delayed.tl_corrupt := s3_tl_error.tl_corrupt & s3_valid
...
io.replace_access.valid := s3_valid && s3_hit && !s3_kill
```

For a legal scalar MMIO or Svpbmt-NC load:
1. S0 issues a normal DCache lookup; S1 `killDCache` (`NewLoadUnit.scala`, `LoadUnitS1`) does not include `isUncache`, so `LoadPipe` advances with `s2_valid = 1`.
2. S2 asserts `io.dcacheKill` (`NewLoadUnit.scala`, wired directly to `LoadPipe.io.lsu.s2_kill` via `MemBlock.scala:937` and `DCacheWrapper.scala:1476`). Meanwhile, if any valid way in the same L1D set has a tag UEC, `LoadPipe.scala:452` asserts `s2_tag_error = s2_valid && s2_tag_errors.orR` regardless of hit.
3. At S3, `LoadPipe` asserts `error_delayed = 1` (or `tl_error_delayed`) even though `s3_kill = 1`.
4. `NewLoadUnit` (`LoadUnitS3`) checks those delayed signals with `cacheErrorEnable && troubleMaker` without excluding `mmio` / `nc` / uncache replays.
5. `ldout.toRob` raises synchronous `hardwareError` (`mcause=19`) or `loadAccessFault` (`mcause=5`) on the same cycle `lqWrite` emits `C_UNCACHE`; `LoadQueueUncache` rejects entries with an exception, so the legal MMIO/NC read never reaches the bus and the core takes a synchronous trap.

Trigger conditions: `DefaultConfig` enables `EnableTagEcc = true` and `smblockctl.CACHE_ERROR_ENABLE = 1` out of reset; triggering requires a tag UEC on any valid way in the same set (or a `tl_denied` / `tl_corrupt` line), followed by a scalar MMIO or NC load to that set.

## Expected behavior

A scalar MMIO or Svpbmt-NC load killed at S2 should not assert `error_delayed` / `ecc_replay_delayed` / `tl_error_delayed`, and `NewLoadUnit` S3 should not report delayed DCache errors as `mcause=19/5` on an uncache load. The load should complete cleanly via `C_UNCACHE` with no ROB exception, while non-killed cacheable loads hitting the same tag UEC continue to report `mcause=19`.

## Environment

- Software
  - Operating system: Ubuntu 24.04.3 LTS
  - gcc version: gcc (Ubuntu 13.3.0-6ubuntu2~24.04.2) 13.3.0
  - java version: openjdk version "21.0.13.1"
  - mill version: 0.12.17
  - verilator version: Verilator 5.052 2026-09-05 rev v5.052
- Repo
  - XiangShan commit id: `03e7d62e9596882d9937e88454f0f40fabbcb8a9` (verified on `7b0dd7002da9ef82ba792fe0a901344a46e78a84`; at HEAD `03e7d62e9`, `LoadPipe.scala` is unchanged and the affected `killDCache` / `dcacheKill` / `LoadUnitS3` logic in `NewLoadUnit.scala` is unchanged)
- Build & Run
  - Build command: `make sim-verilog NO_XSDEV_IMAGE=1 CONFIG=DefaultConfig`
  - Run command (joint unit): `./run_joint.sh <XiangShan>/build/rtl before`
  - Run command (full-core external SV bind): `./build_emu.sh <XiangShan>/build /tmp/loadpipe-fc <XiangShan> && /tmp/loadpipe-fc/design/build/emu --no-diff --max-cycles=200000 --image=fc_repro.bin +inject_tag_uec=1`

## To Reproduce

Reproducer package (`issue-7301-repro.zip`, containing both tests below with zero core RTL edits) will be attached below.

### A. Joint `LoadPipe` + `NewLoadUnit` standalone Verilator test (seconds)

Directly wires `NewLoadUnit.io.dcache` to `LoadPipe.io.lsu` matching `MemBlock.scala:937` and `DCacheWrapper.scala:1476` (`run_joint.sh`, `LoadPipeNewLoadUnitWrap.sv`, `tb_joint_loadpipe_nlu.cpp`):

| Case | Observed at S3 on unpatched `7b0dd7002` |
| --- | --- |
| MMIO + unhit way tag UEC (`s3_kill=1`) | `error_delayed=1`, `ldout` `exceptionVec(19)=1`, `C_UNCACHE=1`, `lq.mmio=1` |
| Svpbmt-NC + unhit way tag UEC (`s3_kill=1`) | `error_delayed=1`, `ldout` `exceptionVec(19)=1`, `C_UNCACHE=1`, `lq.nc=1` |
| Svpbmt-NC + `tl_denied=1` (`s3_kill=1`) | `tl_denied=1`, `ldout` `exceptionVec(5)=1`, `C_UNCACHE=1`, `lq.nc=1` |
| Positive control: cacheable + tag UEC (`s3_kill=0`) | `error_delayed=1`, `ldout` `exceptionVec(19)=1` |
| Negative control: clean MMIO (`s3_kill=1`, no tag error) | no exception, `C_UNCACHE=1` only |

### B. Full-core `XSTop` reproduction (zero core RTL edits)

On unmodified `DefaultConfig` `SimTop` / `XSTop` RTL, attach only an external SV `bind` (`inject_tag_uec.sv`) on `array_256x86` that flips 2 low tag bits of L1D set `0x80` (holding valid line `0x80005000`) when armed by a load to `0x84000000`, then run bare-metal `fc_repro.c`: (1) fill `0x80005000` → (2) arm → (3) legal scalar MMIO `lw` to UARTLite `0x40600000` (same L1D set `0x80`) → (4) cacheable `lw 0x8000a000` (same set):

- **`+inject_tag_uec=0` (clean control)**: finishes MMIO + cacheable loads and exits from `main` at `pc = 0x80001154` with no LoadPipe/NLU exceptions.
- **`+inject_tag_uec=1` (2-bit tag UEC on unhit way)**:
  - `cyc=12217` (`ldu_0`): `s2_valid=1, s2_kill=1, s2_tag_error=1`
  - `cyc=12218` (`ldu_0` + `inner_LoadUnit_0`): `s3_valid=1, s3_kill=1, error_delayed=1`, and **`ldout=1, hwe19=1, laf5=0, lq=1, c0=1 (C_UNCACHE), mmio=1`**
  - Core immediately enters `mtvec` trap handler (exits at handler `pc = 0x80001058`) and never reaches the subsequent cacheable loads.

*(Note: the minimal test uses xstrap `0x0005006b` with `rd=x0`, so difftest prints `HIT GOOD TRAP` for both exits; exit PC `0x80001154` vs trap-handler `0x80001058` together with the S2/S3 observers show the trap. Full-core tests scalar MMIO; Svpbmt-NC and `tl_denied` are covered by the joint unit test.)*

## Additional context

Proposed fix:
1. In `LoadPipe.scala`, gate `error_delayed`, `ecc_replay_delayed`, `tl_error_delayed.tl_denied`, and `tl_error_delayed.tl_corrupt` with `!s3_kill` (leaving `data_evict` untouched as a data-ECC repair hint).
2. In `NewLoadUnit.scala` (`LoadUnitS3`), also gate `dcacheDenied` and `dcacheCorrupt` with `!s3IsUncache` (`in.mmio.getOrElse(false.B) || in.nc.getOrElse(false.B) || in.isMMIOReplay() || in.isNCReplay()`).
- A verified patch (tested before/after on both the joint unit test and full-core `XSTop`, confirming MMIO completes without trapping while the subsequent cacheable load still reports `mcause=19`) is ready; I can submit a PR once maintainers confirm.

[issue-7301-repro.zip](https://github.com/user-attachments/files/36551087/issue-7301-repro.zip)
