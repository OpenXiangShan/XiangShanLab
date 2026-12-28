### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything relevant.
- [x] I have reproduced the issue using the latest commit on the target branch.
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the [AI use requirements](https://github.com/OpenXiangShan/XiangShan/blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.
- [ ] (Optional) I plan to submit a PR to address this issue.

### Branch

kunminghu-v3

### Describe the bug

When BPU falsely predicts taken on a non-control-flow scalar instruction `S_0` (`notCfiTaken`, e.g., `addi s2, s2, 1` at `PC = P`, `ftqIdx = K0`, due to a virtual-address BTB tag alias across distinct `Sv39` pages) and 2-slot hybrid ROB compression is enabled (the reset default in `DefaultConfig`), a synchronous exception on a subsequent instruction `L_2` (`PC = P + 8`, `ftqIdx = K1 = K0 + 1`) retires `S_1` (`addi s3, s3, 1` at `PC = P + 4`) in the former ROB slot while recording `mepc` / `sepc` = `P + 4` (`-4` bytes early). Returning from the trap handler via `mret` / `sret` executes and retires `S_1` a second time.

In `kunminghu-v3` (`869d375d119a645b0dbb314fb1c9d2403f14053a`):

- [`Ifu.scala#L595-L598`](https://github.com/OpenXiangShan/XiangShan/blob/869d375d119a645b0dbb314fb1c9d2403f14053a/src/main/scala/xiangshan/frontend/ifu/Ifu.scala#L595-L598) and [`PredChecker.scala#L91-L118`](https://github.com/OpenXiangShan/XiangShan/blob/869d375d119a645b0dbb314fb1c9d2403f14053a/src/main/scala/xiangshan/frontend/ifu/PredChecker.scala#L91-L118)
- [`CompressUnit.scala#L149-L186`](https://github.com/OpenXiangShan/XiangShan/blob/869d375d119a645b0dbb314fb1c9d2403f14053a/src/main/scala/xiangshan/backend/rename/CompressUnit.scala#L149-L186)
- [`Rob.scala#L612-L638`](https://github.com/OpenXiangShan/XiangShan/blob/869d375d119a645b0dbb314fb1c9d2403f14053a/src/main/scala/xiangshan/backend/rob/Rob.scala#L612-L638) and [`Bundle.scala#L218-L222`](https://github.com/OpenXiangShan/XiangShan/blob/869d375d119a645b0dbb314fb1c9d2403f14053a/src/main/scala/xiangshan/Bundle.scala#L218-L222)

```scala
  // Ifu.scala:595-598
  io.toIBuffer.bits.instrEndOffset.zipWithIndex.foreach { case (a, i) =>
    a.predTaken := s2_expandedInstrVec(i).isPredTaken && !s2_useUncacheFetch
    a.offset    := s2_endOffsetVec(i)
  }
```

1. **Unfixed `isPredTaken` sent to `IBuffer` (`Ifu.scala#L596`)**:
   In Stage 2, `PredChecker` detects `notCfiTaken`, clears `checkerOutStage1.fixedTaken(i) = false`, keeps `S_0` valid for `IBuffer`, and redirects FTQ to fetch `K1 = K0 + 1` starting at `P + 4`. However, `Ifu.scala#L596` drives `io.toIBuffer.bits.instrEndOffset(i).predTaken` from raw `s2_expandedInstrVec(i).isPredTaken` rather than `checkerOutStage1.fixedTaken(i)`, stamping `predTaken = true` onto non-branch `S_0`.
2. **Cross-FTQ / cross-`predTaken` merging in `CompressUnit` (`CompressUnit.scala#L149-L186`)**:
   When `IBuffer` is briefly backpressured (e.g., behind an older `div` + `csrr`) so `[S_0 (in K0, predTaken = 1), S_1 (in K1), L_2 (in K1)]` enter `CompressUnit` in the same Rename cycle, `CompressUnit` does not break simple tokens or 2-slot CROB pairs across `ftqPtr` or `predTaken` boundaries. It packs `former = {S_0, S_1}` (`8` bytes) and `latter = {L_2}` into a single `CompressType.SC` ROB entry with `commitHeadEntry.ftqIdx = K0` and `commitHeadEntry.predTaken = true`.
3. **Zeroed `formerLen` on latter-slot trap (`Rob.scala#L617-L635`)**:
   When `L_2` (`PC = P + 8`) faults (`flushIsFormer = false`), `Rob` retires the surviving former slot `{S_0, S_1}` (`s2 += 1`, `s3 += 1`), sees `commitHeadEntry.predTaken == true`, switches `flushOut.bits.ftqIdx` to `K0 + 1` (`startPc = P + 4`), and zeroes `out.flushPcInfo.formerLen = 0`, producing `*epc = P + 4` instead of `P + 8`.

*(Note: even when `predTaken = false`, merging `S_0` (`ftqIdx = K0, ftqOffset = 1, isRVC = false`) in the former slot with a faulting/replaying `L_1` (`ftqIdx = K1`) in the latter slot causes `Redirect.newFtqIdx` at `Bundle.scala#L218-L222` to evaluate to `K0` instead of `K0 + 1` because `flushItself && ftqOffset === 1.U && !isRVC` holds.)*

### Expected behavior

Per the RISC-V Privileged Specification (§3.1.14 `mepc` / §4.1.7 `sepc`), on a synchronous exception `mepc` / `sepc` must be written with the virtual address of the faulting instruction (`L_2` at `0x0000_0002_0000_0408`), and older instructions that have already retired prior to the trap (`S_1` at `0x0000_0002_0000_0404`) must not re-execute after `mret` / `sret` (`s3` must equal `1`, matching Spike and `-DNOCOMP`).

### Environment

- Software: Ubuntu 24.04 LTS, Verilator 5.020, `riscv64-unknown-elf-gcc` 13.2.0 / 16.2.0, Spike 1.1.1-dev
- Repo:
  - Verified against `kunminghu-v3` HEAD `869d375d119a645b0dbb314fb1c9d2403f14053a` (`DefaultConfig`)
  - Full-core `XSTop` runs (`DefaultConfig`, 1 core): standalone Verilator C++ AXI4 testbench around `XSTop` (`Ifu.scala`, `CompressUnit.scala`, and `Rob.scala` `isPredTaken` / CROB `formerLen` logic are unchanged through `869d375d119a645b0dbb314fb1c9d2403f14053a`).

### To Reproduce

Reproducer files (`repro_ifu_crob_epc.S`, `link.ld`, `fix.diff`, and `xstop_spike.log`): `https://gist.github.com/fireceW/0d1f344f3f02f5ceb55a579b29a1a94a`

`repro_ifu_crob_epc.S` maps two separate read-only `Sv39` code pages whose virtual addresses share lower bits `[31:0]` (`VA_A = 0x0000_0001_0000_0000 -> PA 0x8002_0000` with `jal` at `+0x400`, and `VA_B = 0x0000_0002_0000_0000 -> PA 0x8003_0000` with `addi s2, s2, 1` at `+0x400`, `addi s3, s3, 1` at `+0x404`, and faulting `ld t5, 0(zero)` at `+0x408`; zero self-modifying code). On the Load Page Fault (`mcause = 13`), `m_handler` records `mepc`, maps VA `0x0`, executes `sfence.vma`, and returns via `mret` without modifying `mepc`:

```bash
riscv64-unknown-elf-gcc -march=rv64gc -mabi=lp64d -mno-relax -Wl,--no-relax,-N \
  -nostdlib -nostartfiles -static -T link.ld repro_ifu_crob_epc.S -o repro_ifu_crob_epc.elf
riscv64-unknown-elf-objcopy -O binary repro_ifu_crob_epc.elf repro_ifu_crob_epc.bin
```

| Target | Trapped `mepc` (exp `0x2_0000_0408`) | `s2` / `s3` at Fault | Final `s2` / `s3` after `mret` | Result |
|---|---|---|---|---|
| **Spike** (`--isa=rv64gch_zicbop_svadu_svpbmt_smrnmi_smdbltrp`) | `0x0000_0002_0000_0408` | `1` / `1` | `1` / **`1`** | **PASS** (`tohost = 0x1`) |
| **`XSTop`** (`-DNOCOMP`, `srnctl` bit 4 = 0) | `0x0000_0002_0000_0408` | `1` / `1` | `1` / **`1`** | **PASS** (`tohost = 0x1`) |
| **`XSTop`** (default ROB compression ON) | **`0x0000_0002_0000_0404`** (`-4` B) | `1` / `1` | `1` / **`2`** (double-executed) | **FAIL** (`tohost = 0xb`, `fail_code = 5`) |

Commit trace on unmodified `XSTop` (`DefaultConfig`):
```text
COMMIT c=10265 pc=000000020000037c instr=10002ef3 nFused=0   # csrr t4, sstatus
COMMIT c=10284 pc=0000000200000400 instr=00190913 nFused=1   # former slot retires 0x200000400 (addi s2) + 0x200000404 (addi s3)
COMMIT c=10508 pc=0000000200000404 instr=00198993 nFused=0   # after mret: 0x200000404 (addi s3, s3, 1) retires a SECOND time
COMMIT c=10508 pc=0000000200000408 instr=00003f03 nFused=0   # ld t5, 0(zero)
```

### Additional context

Driving `io.toIBuffer.bits.instrEndOffset(i).predTaken` from `checkerOutStage1.fixedTaken(i) && !s2_useUncacheFetch` in `Ifu.scala` and breaking `CompressUnit` tokens/pairs across `ftqPtr` or `predTaken` boundaries (`fix.diff`) ensures each compressed ROB entry stays within a single FTQ block and reports exact trap `*epc` and `Redirect.newFtqIdx`.
