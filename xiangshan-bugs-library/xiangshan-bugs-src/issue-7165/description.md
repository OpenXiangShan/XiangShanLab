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

When the first instruction fetch after a guest `csrw satp` (`vsatp`) takes an instruction guest-page fault (`satpFlushFirstFetchFault = true`), `TrapEntryMEvent` and `TrapEntryHSEvent` pass `in.trapPcGPA` through `genTrapVA(iMode, oldSatp, oldVsatp, hgatp, in.trapPcGPA)` even when VS-stage translation remains active (`vsatp.MODE != Bare`):

- [`TrapEntryMEvent.scala#L50-L58`](https://github.com/OpenXiangShan/XiangShan/blob/97cca814d9544c914661faabae0d68ea77ebefa3/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/TrapEntryMEvent.scala#L50-L58), [`#L109-L114`](https://github.com/OpenXiangShan/XiangShan/blob/97cca814d9544c914661faabae0d68ea77ebefa3/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/TrapEntryMEvent.scala#L109-L114), [`#L143-L145`](https://github.com/OpenXiangShan/XiangShan/blob/97cca814d9544c914661faabae0d68ea77ebefa3/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/TrapEntryMEvent.scala#L143-L145)
- [`TrapEntryHSEvent.scala#L52-L60`](https://github.com/OpenXiangShan/XiangShan/blob/97cca814d9544c914661faabae0d68ea77ebefa3/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/TrapEntryHSEvent.scala#L52-L60), [`#L111-L116`](https://github.com/OpenXiangShan/XiangShan/blob/97cca814d9544c914661faabae0d68ea77ebefa3/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/TrapEntryHSEvent.scala#L111-L116), [`#L148`](https://github.com/OpenXiangShan/XiangShan/blob/97cca814d9544c914661faabae0d68ea77ebefa3/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/TrapEntryHSEvent.scala#L148)
- [`CSREvent.scala#L76-L116`](https://github.com/OpenXiangShan/XiangShan/blob/97cca814d9544c914661faabae0d68ea77ebefa3/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/CSREvent.scala#L76-L116)

```scala
private val trapPCGPA = in.trapPcGPA
private val trapPCGPAFromSatpFlush = genTrapVA(iMode, oldSatp, oldVsatp, hgatp, in.trapPcGPA)
...
out.mtval2.bits.ALL := Mux(isDTExcp, precause, Mux(satpFlushFirstFetchFault, tval2FromSatpFlush >> 2, tval2 >> 2))
```

When `oldVsatp.MODE == Sv39` and `hgatp.MODE == Sv39x4` (41-bit GPA space), `genTrapVA` selects `isSv39` and computes `SignExt(addr.take(40), XLEN)`. That formatting is valid for a virtual PC (`mepc`/`sepc`/`mtval`/`stval`, or an untranslated PC when `vsatp` just switched to `Bare`), but when `vsatp.MODE != Bare`, `in.trapPcGPA` is a translated 41-bit guest physical address (from a VS leaf PTE or an implicit VS page-table walk):
- any legal Sv39x4 GPA with bit 39 = `1` (e.g. `0x080_0000_1000`) is sign-extended across bits `[63:40]` to `0xFFFF_FF80_0000_1000`, reporting `mtval2`/`htval` = **`0x3FFF_FFE0_0000_0400`** instead of **`0x0000_0020_0000_0400`**;
- any legal Sv39x4 GPA with bit 40 = `1` and bit 39 = `0` (e.g. `0x100_0000_1000`) has bit 40 truncated to `0`, reporting **`0x0000_0000_0000_0400`** instead of **`0x0000_0040_0000_0400`**.

The normal path (`!satpFlushFirstFetchFault`) already uses `trapPCGPA = in.trapPcGPA` directly and reports the exact `GPA >> 2`.

### Expected behavior

Per the RISC-V Privileged Architecture (Hypervisor extension), `mtval2` / `htval` on an instruction guest-page fault holds `GPA >> 2` with zero upper bits (e.g. `0x080_0000_1000 >> 2 = 0x20_0000_0400`), matching the fault without a preceding `csrw satp`.

### Environment

- Hardware / OS: Intel Xeon Platinum 8163, Ubuntu 22.04.5 LTS
- Tools: gcc 11.4.0, OpenJDK 21, Verilator 5, `riscv64-unknown-elf-gcc` 10.2.0
- Repo:
  - Standalone `TrapEntry` verification (`tb_trap_gpa.sv`): matches `97cca814d9544c914661faabae0d68ea77ebefa3` (`kunminghu-v3` HEAD, `DefaultConfig`)
  - Full-core `XSTop` runs (`DefaultConfig`, 1 core): `120f25407b34454154b8ef8a5605784ceac908b0` (`TrapEntryMEvent.scala`, `TrapEntryHSEvent.scala`, and `CSREvent.scala` are byte-identical through `97cca814d954`)
- Simulation setup (not `emu`/`difftest`/`TestHarness`): our own Verilator C++ AXI4 testbench around `XSTop` (topdown DPI stubbed, read-only commit/store monitors, and an unused ECC injection hook left disabled).

### To Reproduce

Reproducer files (`hgpf.S`, `link.ld`, `tb_trap_gpa.sv`, and `fix.diff`): https://gist.github.com/fireceW/977665298a5f9f7b1bfbb1ed51d04809

1. **Full-core `XSTop` bare-metal test (`hgpf.S`)**:
   - `hgatp` = `Sv39x4`: maps `GPA 0x8000_0000 .. 0xBFFF_FFFF` identity (1 GiB leaf); all other GPAs unmapped.
   - `vsatp` = `Sv39` (4 KiB pages): maps `VA 0x8000_0000+` identity, except `VA 0x8003_1000 -> GPA 0x080_0000_1000` (unmapped in G-stage).
   - VS-mode executes the last word of page `0x8003_0000` (`0x8003_0ffc`), so the next fetch at `0x8003_1000` raises an instruction guest-page fault (`cause = 20`) at `GPA = 0x080_0000_1000` (or at the new VS root `GPA = 0x080_0000_0010` for `-DVAR=0`).

| Last instruction of page `0x8003_0000` | Trap to M (`mtval2`) | Delegated to HS (`htval`, `-DDELEG`) |
|---|---|---|
| `nop` (`-DVAR=5` control) | `0x0000_0020_0000_0400` | `0x0000_0020_0000_0400` |
| `csrw satp, t0` (`-DVAR=4`, new `Sv39` root) | **`0x3FFF_FFE0_0000_0400`** | **`0x3FFF_FFE0_0000_0400`** |

2. **Standalone Verilator check (`tb_trap_gpa.sv`)**:

```text
Sv39 (no satp flush) GPA=0x080_0000_1000     orig=0x0000002000000400 fix=0x0000002000000400 exp=0x0000002000000400
Sv39->Sv39 flush     GPA=0x080_0000_1000     orig=0x3fffffe000000400 fix=0x0000002000000400 exp=0x0000002000000400 <-- ORIG BUG / FIX OK
Sv39->Sv39 flush     GPA=0x100_0000_1000     orig=0x0000000000000400 fix=0x0000004000000400 exp=0x0000004000000400 <-- ORIG BUG / FIX OK
Sv39->Bare flush (#6058) PC=0xffc0_8000_0004 orig=0x3ffffff020000001 fix=0x3ffffff020000001 exp=0x3ffffff020000001
```

### Additional context

PR #6058 / #6014 added `trapPCGPAFromSatpFlush = genTrapVA(...)` for the case where `vsatp` changes from `Sv39`/`Sv48` to `Bare` (where the untranslated virtual PC becomes the GPA). Gating `tval2FromSatpFlush` on `satpFlushFirstFetchFault && vsatp.MODE === SatpMode.Bare` in `TrapEntryMEvent.scala` and `TrapEntryHSEvent.scala` preserves #6058 while keeping translated / VS-walk GPAs intact when `vsatp.MODE != Bare`.
