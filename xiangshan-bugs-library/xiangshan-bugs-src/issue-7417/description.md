### Before start

- [x] I have read the RISC-V ISA Manual and XiangShan Documents, and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and found related reports but no duplicate. *(Checked merged PR #6074 / cherry-pick #6243 / #6061, open #7134 / PR #7135 / PR #7136, and NEMU #1327 / #1328 — see scope distinction below.)*
- [ ] I have reproduced the issue using the latest commit on the target branch. *(Verified on live `kunminghu-v3@015c647a026c` and `master@e1a63206ecbc` RTL source inspection [historical patch base `adcc43ae`], plus live execution of the standalone reproducer below on official `Spike 1.1.1-dev`; `OpenXiangShan/NEMU@b7302526`, `Sail master`, `QEMU master`, and full-core `./build/emu` outcomes are source-level predictions, not locally executed on `./build/emu`.)*
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the [AI use requirements](https://github.com/OpenXiangShan/XiangShan/blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.
- [ ] (Optional) I plan to submit a PR to address this issue.

### Branch

kunminghu-v3

### Describe the bug

**Summary & Scope (Non-VU Guest-CSR Write-Enable Defect)**:
- Merged PR `#6074` (merged on `kunminghu-v2` in `c26e82f` and cherry-picked to `kunminghu-v3` via `#6243`, fixing `#6061`) added `out.vsstatus .valid := valid` at `MretEvent.scala:61` so M→VU `mret` clears `vsstatus.SDT`.
- However, on live `kunminghu-v3` (`015c647a026c519a437c7c20937458a62647c5a0`, checked `2026-12-24`) — and identically on `master` (`e1a63206ecbc`) — **all three return event modules (`MretEvent`, `MNretEvent`, and `DretEvent`) unconditionally assert `out.vsstatus.valid := valid` even on non-VU returns**, feeding DTE-masked `vsstatus.regOut.SDT (= 0)` back into `VSstatus.reg.SDT` whenever `!(menvcfg.DTE && henvcfg.DTE)`.
- **Relationship to open `#7134` / PR `#7135` / PR `#7136` and `NEMU#1327`/`#1328`**:
  - `#7134` and open PRs `#7135` / `#7136` (whose diffs touch only `VirtualSupervisorLevel.scala`) address **explicit CSR writes** (`w.wen`) to `vsstatus` while `DTE=0`. Under an explicit-write-only guard (such as masking `w.wen` while retaining `VSstatus.reg.SDT` across `DTE` disablement), `MretEvent`/`MNretEvent`/`DretEvent` continue to overwrite `VSstatus.reg.SDT` via `EventSinkBundle.addOtherUpdate` (`retFromM`/`retFromMN`/`retFromD`), bypassing `w.wen`. *(Either actively clearing `VSstatus.reg.SDT` upon `!dteEnable` or adding a storage-side event-update guard could alter this symptom; actively clearing on `!dteEnable` would in turn differ from `NEMU` on `menvcfg.DTE` toggle-only.)*
  - `OpenXiangShan/NEMU#1327` / `#1328` address a separate NEMU bug where `mnret` clears `mnstatus.MNPV` before checking `mnretTo(VS/VU)`.

#### Root Cause (`kunminghu-v3@015c647a026c`)

1. `HypervisorLevel.scala:73-83` masks `henvcfg.regOut.DTE := 0.U` when `!menvcfg.DTE` without modifying stored `henvcfg.reg.DTE`, and `VirtualSupervisorLevel.scala:46-48` (`master:43-45`) masks `vsstatus.regOut.SDT := false.B` while `!(menvcfg.DTE && henvcfg.DTE)` without modifying stored `VSstatus.reg.SDT`:
   ```scala
   // src/main/scala/xiangshan/backend/fu/NewCSR/VirtualSupervisorLevel.scala:46-48
   when (!(this.menvcfg.DTE && this.henvcfg.DTE)) {
     regOut.SDT := false.B
   }
   ```
   *(Consequently, toggling `menvcfg.DTE: 1→0→1` or `henvcfg.DTE: 1→0→1` alone preserves stored `VSstatus.reg.SDT = 1` in XiangShan RTL. Host `mstatus.regOut.SDT` is not masked by `menvcfg.DTE` at `MachineLevel.scala:658-662`, so this masked-feedback path is specific to guest `vsstatus.SDT`.)*
2. `NewCSR.scala:911,923,950` feeds this DTE-masked `vsstatus.regOut` into `mnretEvent.in.vsstatus`, `mretEvent.in.vsstatus`, and `dretEvent.in.vsstatus`, and `NewCSR.scala:695-704,715-719` + `CSREvents/CSREvent.scala:162-170` (`sink.addOtherUpdate(updateBundle.valid, source)` at line `166` on `adcc43ae`) connect their outputs directly into `VSstatus.reg.SDT`.
3. All three modules unconditionally assert `out.vsstatus.valid := valid` and route `in.vsstatus.SDT.asBool` (`0` whenever `!(menvcfg.DTE && henvcfg.DTE)`) back into `VSstatus.reg.SDT` on non-VU returns:
   - `CSREvents/MretEvent.scala:61,75`:
     ```scala
     out.vsstatus .valid := valid
     ...
     out.vsstatus.bits.SDT   := Mux(mretToVu, 0.U, in.vsstatus.SDT.asBool)
     ```
   - `CSREvents/MNretEvent.scala:65,74`:
     ```scala
     out.vsstatus .valid := valid
     ...
     out.vsstatus.bits.SDT       := Mux(mnretToVU, 0.U, in.vsstatus.SDT.asBool)
     ```
   - `CSREvents/DretEvent.scala:56,65` (`master:58,67`):
     ```scala
     out.vsstatus.valid        := valid
     ...
     out.vsstatus.bits.SDT       := Mux(out.privState.bits.isModeVU, 0.U, in.vsstatus.SDT.asBool)
     ```
4. Therefore, **any legal non-VU `mret`, `mnret`, or `dret` (returning to M, HS, U, or VS) executed while `!(menvcfg.DTE && henvcfg.DTE)` writes `0` back into `VSstatus.reg.SDT`**, wiping a previously stored `1` that a paired toggle-only sequence preserves. By contrast, `SretEvent.scala:117-118` already gates `outSDT.vsstatus.valid := valid && (sretToVU || sretInVS)` and drives `0.U` directly.

#### Specification Boundary & 6-Way Reference Comparison (Bit 24 `vsstatus.SDT` After Re-Enablement)

Under the RISC-V Privileged ISA:
- `MRET` (`src/priv/machine.adoc`, `#norm:vsstatus_sdt_clr_mret_sret`) and `MNRET` (`src/priv/machine.adoc`, `#norm:mstatus_mdt_clr_mnret`, `#norm:sstatus_sdt_clr_mnret`, `#norm:vsstatus_sdt_clr_mnret`) clear `vsstatus.SDT` only when the new privilege mode is `VU`. For `DRET`, this report cites RTL symmetry and Spike's `riscv/insns/dret.h` (which likewise writes `vsstatus` only when returning to `VU`).
- Under **CSR Field Modulation** (`src/priv/csrs.adoc`, `#norm:Zicsr_field_modulation`), when a write to `menvcfg.DTE` or `henvcfg.DTE` transitions `vsstatus.SDT` from read-only zero back to writable, the field takes an `UNSPECIFIED` legal value (`0` or `1`). **Accordingly, this report does not claim a strict ISA violation.** Instead, it reports an unintended non-VU guest-CSR write-enable defect that breaks XiangShan's own paired toggle-only retention and produces a **source-predicted `vsstatus.SDT` readback discrepancy against `OpenXiangShan/NEMU@b7302526` on Subtest A** (as well as Sail and Spike).

Entries below show **`vsstatus.SDT` (bit 24)** after DTE re-enablement, seeded with `vsstatus.SDT = 1` under `menvcfg.DTE = henvcfg.DTE = 1`:

| Test Case | XiangShan base (`015c647a`, source) | XiangShan patched (source) | `OpenXiangShan/NEMU` (`b7302526`, source) | Official `Spike 1.1.1-dev` (measured live) | `Sail` (`master`, source) | `QEMU` (`master`, source) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **Control 0**: `menvcfg.DTE: 1→0→1` *(toggle-only, **no `mret`**)* | `1` | `1` | `1` | `1` (`0x201000000`) | `1` | `0` *(cleared on `write_menvcfg`→`write_henvcfg`, not `mret`)* |
| **Subtest A**: `menvcfg.DTE: 1→0→1` + **M→M `mret`** | **`0`** | `1` | `1` | `1` (`0x201000000`) | `1` | `0` *(inherits Control 0's `henvcfg.DTE=0`/`SDT=0` clear in the sequential PoC; even from a fresh seed, `write_menvcfg`→`write_henvcfg` clears `SDT` before `mret`)* |
| **Subtest B**: `henvcfg.DTE: 1→0→1` + **M→M `mret`** | **`0`** | `1` | `0` *(cleared on `CSR_HENVCFG` write `priv.c:2472-2474`)* | `1` (`0x201000000`) | `1` | `0` *(re-seeded independently; cleared on `write_henvcfg`, not `mret`)* |

*(Note on per-instruction reference behavior: none of the audited models clears `vsstatus.SDT` on a non-VU return. Specifically: for **`MRET`**, Sail (`base_insts.sail:602-607`), Spike (`mret.h:19-20`), QEMU (`op_helper.c:418-420`), and NEMU (`priv.c:3767-3769`) clear `vsstatus.SDT` only on VU returns; for **`MNRET`**, Spike (`mnret.h:13-14`) and QEMU (`op_helper.c:564-566`) clear only on VU returns, while NEMU (`priv.c:3810`) assigns `vsstatus->sdt = (mnpp==MODE_U && mnpv==1 ? 0 : vsstatus->sdt)`, preserving stored `vsstatus.SDT` on non-VU returns (its VU-return clear depends on `CONFIG_RV_MNRET_PRESERVE_MNPV_MNPP`, tracked separately in `NEMU#1327`/`#1328`); for **`DRET`**, Spike (`dret.h:16-17`) clears `vsstatus.SDT` only on VU returns. On QEMU, `write_menvcfg` invokes `write_henvcfg` (`csr.c:3448,3609-3635`), clearing `henvcfg.DTE` and `vsstatus.SDT` during the `envcfg` write itself. For XiangShan + NEMU comparison, the `-DUSE_NEMU_TRAP` reproducer build runs **Control 0 + Subtest A** by default so patched XiangShan aligns cleanly with `NEMU@b7302526` without triggering NEMU's pre-existing `CSR_HENVCFG` write clear in Subtest B; pass `-DENABLE_SUBTEST_B` to include Subtest B.)*

### Expected behavior

Consistent with XiangShan's toggle-only retention of `VSstatus.reg.SDT` (Control 0), `SretEvent.scala:117-118`, `OpenXiangShan/NEMU` (Subtest A), `Sail`, and `Spike`, a non-VU `mret`, `mnret`, or `dret` should not assert `out.vsstatus.valid` or overwrite `VSstatus.reg.SDT`:
1. Gate `out.vsstatus.valid` with the VU-return predicate (`valid && mretToVu`, `valid && mnretToVU`, `valid && nextPrivState.isModeVU`).
2. Drive `out.vsstatus.bits.SDT := 0.U` directly (matching `SretEvent.scala:117-118`).
3. Remove the now-unused `in.vsstatus` input ports from `MretEventInput`, `MNretEventInput`, `DretEventInput`, and `NewCSR.scala:911,923,950`.

*(**Design note on VU returns while `DTE=0`**: With the patch below, a return to **VU** while `!(menvcfg.DTE && henvcfg.DTE)` still clears hidden `VSstatus.reg.SDT := 0.U`. This intentionally preserves XiangShan's existing VU-return policy and matches `SretEvent.scala:117-118`, QEMU `MRET`/`MNRET` (`op_helper.c:418-420,564-566`), and `OpenXiangShan/NEMU` `MRET` (`priv.c:3767-3769`, plus `MNRET` when `MNPV` is preserved per `NEMU#1327`/`#1328`), whereas `Sail` `MRET` (`base_insts.sail:602-607`) and `Spike` `MRET`/`MNRET`/`DRET` (`csrs.cc:653-656`) skip modifying stored `vsstatus.SDT` when effective `henvcfg.DTE == 0` even on VU returns.)*

### Environment

- Software
  - Operating system: `Linux 6.8.0-138-generic`
  - gcc version: `gcc (Ubuntu 12.3.0-1ubuntu1~22.04.3) 12.3.0`
  - riscv64 cross-compiler: `riscv64-unknown-elf-gcc (g04696df0963) 14.2.0`
  - spike version: `Spike RISC-V ISA Simulator 1.1.1-dev`
- Repo
  - XiangShan commit id: `015c647a026c519a437c7c20937458a62647c5a0` (`kunminghu-v3`, verified `2026-12-24`; identical unconditional `out.vsstatus.valid := valid` pattern also verified on `master@e1a63206ecbc` at `MretEvent.scala:63,77`, `MNretEvent.scala:67,76`, `DretEvent.scala:58,67`, `NewCSR.scala:859,871,898`; original Chisel compilation base was `kunminghu-v3@adcc43ae`)
  - XiangShan feature assumptions: RV64 with `H`, `Smdbltrp`, and `Ssdbltrp` enabled *(the `-DUSE_NEMU_TRAP` build additionally writes `mnstatus` `0x744`, assuming `Smrnmi`)*
  - NEMU commit id: `b7302526215e6a46fe847d07c31440d14da9ecd2` (`master`, source audit of `src/isa/riscv64/system/priv.c:826-834,1922-1928,2471-2475,2588-2597,3767-3769`)
  - SPIKE binary: `/usr/bin/spike` (`Spike RISC-V ISA Simulator 1.1.1-dev`, sha256 `e6f4f82a7e6887ea88a50c1c93eee39df8d2fe96248fb338b37465747aa24ebc`, `--isa=rv64gch_smdbltrp_ssdbltrp`, measured live below)
  - Other reference snapshots audited from source (`2026-12-08`): `riscv/sail-riscv` (`master`), `qemu/qemu` (`master`), `riscv-software-src/riscv-isa-sim` (`master`), `riscv/riscv-isa-manual` (`main`)
- Build & Run
  - Spike build & run (runs Control 0 + Subtest A + Subtest B):
    ```bash
    riscv64-unknown-elf-gcc -march=rv64gc_zicsr -mabi=lp64d -nostdlib -nostartfiles -T link.ld repro_xret_non_vu_dte0_vsstatus_sdt.S -o repro_xret_non_vu_dte0_vsstatus_sdt.elf
    spike --isa=rv64gch_smdbltrp_ssdbltrp --log-commits -l repro_xret_non_vu_dte0_vsstatus_sdt.elf
    ```
  - XiangShan / NEMU raw binary build (runs Control 0 + Subtest A; add `-DENABLE_SUBTEST_B` to include Subtest B for standalone `--no-diff` inspection):
    ```bash
    riscv64-unknown-elf-gcc -march=rv64gc_zicsr -mabi=lp64d -nostdlib -nostartfiles -T link.ld -DUSE_NEMU_TRAP repro_xret_non_vu_dte0_vsstatus_sdt.S -o repro_xret_non_vu_dte0_vsstatus_sdt_xs.elf
    riscv64-unknown-elf-objcopy -O binary repro_xret_non_vu_dte0_vsstatus_sdt_xs.elf repro_xret_non_vu_dte0_vsstatus_sdt_xs.bin
    ```

### To Reproduce

*(The bare-metal reproducer below exercises M→M `mret` / `MretEvent` directly so it runs without `_smrnmi` or Debug Mode harness dependencies on Spike; `MNretEvent.scala:65,74` and `DretEvent.scala:56,65` share the identical unconditional `out.vsstatus.valid := valid` wiring.)*

1. **Official `Spike 1.1.1-dev` (Measured live — verbatim excerpt below)**:
   - Sets `mie = 0`, `menvcfg.DTE = 1`, `henvcfg.DTE = 1`, seeds `vsstatus.SDT = 1` (`s0 = 0x0000000201000000`).
   - **Control 0** toggles `menvcfg.DTE: 1→0→1` with no `mret`: `s1 = 0x0000000201000000` (`SDT = 1`).
   - **Subtest A** toggles `menvcfg.DTE: 1→0→1` around a legal M→M `mret` (`MPV=0, MPIE=0` so `MIE` stays `0`): `s2 = 0x0000000201000000` (`SDT = 1`).
   - **Subtest B** re-asserts `menvcfg.DTE = henvcfg.DTE = 1`, re-seeds and checks `vsstatus.SDT = 1`, then toggles `henvcfg.DTE: 1→0→1` around a legal M→M `mret`: `s3 = 0x0000000201000000` (`SDT = 1`), exiting with `a0 = 0`, `tohost = 1` (exit status `0`).
2. **Source-Predicted Outcomes for Full-Core XiangShan & Standalone `NEMU@b7302526` (`-DUSE_NEMU_TRAP`, Control 0 + Subtest A; not locally executed)**:
   - **Unpatched XiangShan (`015c647a`)**: Predicted to pass Control 0 (`s1` bit 24 = `1`) and fail Subtest A (`s2` bit 24 = `0`, `a0 = 0x11`), disagreeing with `NEMU@b7302526` (`s1` bit 24 = `1`, `s2` bit 24 = `1`, `a0 = 0`) on the `csrr s2, vsstatus` readback. *(Note: under `emu --no-diff`, XiangShan's `xstrap` (`0x0005006b`) reports `trap.code = 0` regardless of `a0`, so inspect `s1`/`s2`/`a0` or run with difftest.)*
   - **Patched XiangShan (with patch below)**: Predicted to pass both Control 0 (`s1` bit 24 = `1`) and Subtest A (`s2` bit 24 = `1`, `a0 = 0`), matching `NEMU@b7302526` on both readbacks. *(If `-DENABLE_SUBTEST_B` is also enabled, patched XiangShan predicts `s3` bit 24 = `1` while `NEMU@b7302526` predicts `s3` bit 24 = `0` due to `priv.c:2472-2474`.)*

<details>
<summary>Official Spike <code>1.1.1-dev</code> Live Trace (verbatim lines 12–140 of <code>spike_xret_non_vu_dte0_golden_trace.log</code>, from <code>_start</code> through <code>tohost = 1</code>)</summary>

Key readbacks in the verbatim trace below: initial seed `s0` (`x8` at `0x80000028`), **Control 0** `s1` (`x9` at `0x8000003c`), **Subtest A** `s2` (`x18` at `0x80000074`, after M→M `mret` at `0x8000006c`), **Subtest B** `s3` (`x19` at `0x800000c4`, after M→M `mret` at `0x800000bc`), and PASS exit `a0 = 0` (`x10` at `0x800000e0`) / `tohost = 1` (`0x80000118`).

```text
core   0: 0x0000000080000000 (0x0010029b) addiw   t0, zero, 1
core   0: 3 0x0000000080000000 (0x0010029b) x5  0x0000000000000001
core   0: 0x0000000080000004 (0x02a29293) slli    t0, t0, 42
core   0: 3 0x0000000080000004 (0x02a29293) x5  0x0000040000000000
core   0: 0x0000000080000008 (0x3002b073) csrc    mstatus, t0
core   0: 3 0x0000000080000008 (0x3002b073) c768_mstatus 0x0000000a00000000
core   0: 0x000000008000000c (0x30401073) csrw    mie, zero
core   0: 3 0x000000008000000c (0x30401073) c772_mie 0x0000000000000000
core   0: 0x0000000080000010 (0x00100e9b) addiw   t4, zero, 1
core   0: 3 0x0000000080000010 (0x00100e9b) x29 0x0000000000000001
core   0: 0x0000000080000014 (0x03be9e93) slli    t4, t4, 59
core   0: 3 0x0000000080000014 (0x03be9e93) x29 0x0800000000000000
core   0: 0x0000000080000018 (0x30aea073) csrs    menvcfg, t4
core   0: 3 0x0000000080000018 (0x30aea073) c778_menvcfg 0x0800000000000000
core   0: 0x000000008000001c (0x60aea073) csrs    henvcfg, t4
core   0: 3 0x000000008000001c (0x60aea073) c1546_henvcfg 0x0800000000000000
core   0: 0x0000000080000020 (0x01000f37) lui     t5, 0x1000
core   0: 3 0x0000000080000020 (0x01000f37) x30 0x0000000001000000
core   0: 0x0000000080000024 (0x200f1073) csrw    vsstatus, t5
core   0: 3 0x0000000080000024 (0x200f1073) c512_vsstatus 0x0000000201000000
core   0: 0x0000000080000028 (0x20002473) csrr    s0, vsstatus
core   0: 3 0x0000000080000028 (0x20002473) x8  0x0000000201000000
core   0: 0x000000008000002c (0x01e472b3) and     t0, s0, t5
core   0: 3 0x000000008000002c (0x01e472b3) x5  0x0000000001000000
core   0: 0x0000000080000030 (0x0c028863) beqz    t0, pc + 208
core   0: 3 0x0000000080000030 (0x0c028863)
core   0: 0x0000000080000034 (0x30aeb073) csrc    menvcfg, t4
core   0: 3 0x0000000080000034 (0x30aeb073) c778_menvcfg 0x0000000000000000
core   0: 0x0000000080000038 (0x30aea073) csrs    menvcfg, t4
core   0: 3 0x0000000080000038 (0x30aea073) c778_menvcfg 0x0800000000000000
core   0: 0x000000008000003c (0x200024f3) csrr    s1, vsstatus
core   0: 3 0x000000008000003c (0x200024f3) x9  0x0000000201000000
core   0: 0x0000000080000040 (0x30aeb073) csrc    menvcfg, t4
core   0: 3 0x0000000080000040 (0x30aeb073) c778_menvcfg 0x0000000000000000
core   0: 0x0000000080000044 (0x0010029b) addiw   t0, zero, 1
core   0: 3 0x0000000080000044 (0x0010029b) x5  0x0000000000000001
core   0: 0x0000000080000048 (0x02729293) slli    t0, t0, 39
core   0: 3 0x0000000080000048 (0x02729293) x5  0x0000008000000000
core   0: 0x000000008000004c (0x0802e293) ori     t0, t0, 128
core   0: 3 0x000000008000004c (0x0802e293) x5  0x0000008000000080
core   0: 0x0000000080000050 (0x3002b073) csrc    mstatus, t0
core   0: 3 0x0000000080000050 (0x3002b073) c768_mstatus 0x0000000a00000000
core   0: 0x0000000080000054 (0x000022b7) lui     t0, 0x2
core   0: 3 0x0000000080000054 (0x000022b7) x5  0x0000000000002000
core   0: 0x0000000080000058 (0x8002829b) addiw   t0, t0, -2048
core   0: 3 0x0000000080000058 (0x8002829b) x5  0x0000000000001800
core   0: 0x000000008000005c (0x3002a073) csrs    mstatus, t0
core   0: 3 0x000000008000005c (0x3002a073) c768_mstatus 0x0000000a00001800
core   0: 0x0000000080000060 (0x00000297) auipc   t0, 0x0
core   0: 3 0x0000000080000060 (0x00000297) x5  0x0000000080000060
core   0: 0x0000000080000064 (0x01028293) addi    t0, t0, 16
core   0: 3 0x0000000080000064 (0x01028293) x5  0x0000000080000070
core   0: 0x0000000080000068 (0x34129073) csrw    mepc, t0
core   0: 3 0x0000000080000068 (0x34129073) c833_mepc 0x0000000080000070
core   0: 0x000000008000006c (0x30200073) mret
core   0: 3 0x000000008000006c (0x30200073) c768_mstatus 0x0000000a00000080
core   0: >>>>  after_mret_a
core   0: 0x0000000080000070 (0x30aea073) csrs    menvcfg, t4
core   0: 3 0x0000000080000070 (0x30aea073) c778_menvcfg 0x0800000000000000
core   0: 0x0000000080000074 (0x20002973) csrr    s2, vsstatus
core   0: 3 0x0000000080000074 (0x20002973) x18 0x0000000201000000
core   0: 0x0000000080000078 (0x30aea073) csrs    menvcfg, t4
core   0: 3 0x0000000080000078 (0x30aea073) c778_menvcfg 0x0800000000000000
core   0: 0x000000008000007c (0x60aea073) csrs    henvcfg, t4
core   0: 3 0x000000008000007c (0x60aea073) c1546_henvcfg 0x0800000000000000
core   0: 0x0000000080000080 (0x200f1073) csrw    vsstatus, t5
core   0: 3 0x0000000080000080 (0x200f1073) c512_vsstatus 0x0000000201000000
core   0: 0x0000000080000084 (0x20002373) csrr    t1, vsstatus
core   0: 3 0x0000000080000084 (0x20002373) x6  0x0000000201000000
core   0: 0x0000000080000088 (0x01e372b3) and     t0, t1, t5
core   0: 3 0x0000000080000088 (0x01e372b3) x5  0x0000000001000000
core   0: 0x000000008000008c (0x06028a63) beqz    t0, pc + 116
core   0: 3 0x000000008000008c (0x06028a63)
core   0: 0x0000000080000090 (0x60aeb073) csrc    henvcfg, t4
core   0: 3 0x0000000080000090 (0x60aeb073) c1546_henvcfg 0x0000000000000000
core   0: 0x0000000080000094 (0x0010029b) addiw   t0, zero, 1
core   0: 3 0x0000000080000094 (0x0010029b) x5  0x0000000000000001
core   0: 0x0000000080000098 (0x02729293) slli    t0, t0, 39
core   0: 3 0x0000000080000098 (0x02729293) x5  0x0000008000000000
core   0: 0x000000008000009c (0x0802e293) ori     t0, t0, 128
core   0: 3 0x000000008000009c (0x0802e293) x5  0x0000008000000080
core   0: 0x00000000800000a0 (0x3002b073) csrc    mstatus, t0
core   0: 3 0x00000000800000a0 (0x3002b073) c768_mstatus 0x0000000a00000000
core   0: 0x00000000800000a4 (0x000022b7) lui     t0, 0x2
core   0: 3 0x00000000800000a4 (0x000022b7) x5  0x0000000000002000
core   0: 0x00000000800000a8 (0x8002829b) addiw   t0, t0, -2048
core   0: 3 0x00000000800000a8 (0x8002829b) x5  0x0000000000001800
core   0: 0x00000000800000ac (0x3002a073) csrs    mstatus, t0
core   0: 3 0x00000000800000ac (0x3002a073) c768_mstatus 0x0000000a00001800
core   0: 0x00000000800000b0 (0x00000297) auipc   t0, 0x0
core   0: 3 0x00000000800000b0 (0x00000297) x5  0x00000000800000b0
core   0: 0x00000000800000b4 (0x01028293) addi    t0, t0, 16
core   0: 3 0x00000000800000b4 (0x01028293) x5  0x00000000800000c0
core   0: 0x00000000800000b8 (0x34129073) csrw    mepc, t0
core   0: 3 0x00000000800000b8 (0x34129073) c833_mepc 0x00000000800000c0
core   0: 0x00000000800000bc (0x30200073) mret
core   0: 3 0x00000000800000bc (0x30200073) c768_mstatus 0x0000000a00000080
core   0: >>>>  after_mret_b
core   0: 0x00000000800000c0 (0x60aea073) csrs    henvcfg, t4
core   0: 3 0x00000000800000c0 (0x60aea073) c1546_henvcfg 0x0800000000000000
core   0: 0x00000000800000c4 (0x200029f3) csrr    s3, vsstatus
core   0: 3 0x00000000800000c4 (0x200029f3) x19 0x0000000201000000
core   0: 0x00000000800000c8 (0x01e4f2b3) and     t0, s1, t5
core   0: 3 0x00000000800000c8 (0x01e4f2b3) x5  0x0000000001000000
core   0: 0x00000000800000cc (0x00028e63) beqz    t0, pc + 28
core   0: 3 0x00000000800000cc (0x00028e63)
core   0: 0x00000000800000d0 (0x01e972b3) and     t0, s2, t5
core   0: 3 0x00000000800000d0 (0x01e972b3) x5  0x0000000001000000
core   0: 0x00000000800000d4 (0x00028e63) beqz    t0, pc + 28
core   0: 3 0x00000000800000d4 (0x00028e63)
core   0: 0x00000000800000d8 (0x01e9f2b3) and     t0, s3, t5
core   0: 3 0x00000000800000d8 (0x01e9f2b3) x5  0x0000000001000000
core   0: 0x00000000800000dc (0x00028e63) beqz    t0, pc + 28
core   0: 3 0x00000000800000dc (0x00028e63)
core   0: 0x00000000800000e0 (0x00000513) li      a0, 0
core   0: 3 0x00000000800000e0 (0x00000513) x10 0x0000000000000000
core   0: 0x00000000800000e4 (0x0240006f) j       pc + 0x24
core   0: 3 0x00000000800000e4 (0x0240006f)
core   0: >>>>  exit_test
core   0: 0x0000000080000108 (0x00151313) slli    t1, a0, 1
core   0: 3 0x0000000080000108 (0x00151313) x6  0x0000000000000000
core   0: 0x000000008000010c (0x00136313) ori     t1, t1, 1
core   0: 3 0x000000008000010c (0x00136313) x6  0x0000000000000001
core   0: 0x0000000080000110 (0x00001297) auipc   t0, 0x1
core   0: 3 0x0000000080000110 (0x00001297) x5  0x0000000080001110
core   0: 0x0000000080000114 (0xef028293) addi    t0, t0, -272
core   0: 3 0x0000000080000114 (0xef028293) x5  0x0000000080001000
core   0: 0x0000000080000118 (0x0062b023) sd      t1, 0(t0)
core   0: 3 0x0000000080000118 (0x0062b023) mem 0x0000000080001000 0x0000000000000001
```

</details>

<details>
<summary>Standalone Bare-Metal RV64 Reproducer (<code>repro_xret_non_vu_dte0_vsstatus_sdt.S</code> + <code>link.ld</code>)</summary>

`repro_xret_non_vu_dte0_vsstatus_sdt.S`:
```asm
# Minimal standalone RV64 bare-metal reproducer for non-VU MRET while
# !(menvcfg.DTE && henvcfg.DTE) clobbering stored VSstatus.reg.SDT (1 -> 0).
# (Exercises MretEvent directly; MNretEvent.scala:65,74 and DretEvent.scala:56,65
# share the identical unconditional out.vsstatus.valid := valid wiring.)
#
# Structure:
#   Control 0 (paired toggle-only control):
#     menvcfg.DTE: 1 -> 0 -> 1 with NO intervening mret (stored henvcfg.DTE = 1).
#     Result in s1 (expect bit 24 = 1 on Spike, Sail, NEMU, unpatched XS, and patched XS).
#     Fail code: a0 = 0x10.
#
#   Subtest A (menvcfg.DTE: 1 -> 0 -> 1 WITH intervening legal M->M mret):
#     Result in s2 (bit 24):
#       - Official Spike 1.1.1-dev (measured live):   1 (0x0000000201000000)
#       - Sail master (source audit):                 1
#       - OpenXiangShan/NEMU b7302526 (source audit): 1
#       - Unpatched XiangShan 015c647a (source):      0 -> fails A (a0 = 0x11)
#       - Patched XiangShan (source):                 1 -> PASS (a0 = 0)
#       - QEMU master (source audit):                 0 (via write_menvcfg->write_henvcfg,
#                                                       already clears on Control 0 -> a0 = 0x10)
#
#   Subtest B (henvcfg.DTE: 1 -> 0 -> 1 WITH intervening legal M->M mret):
#     Enabled by default for Spike/standalone builds (!USE_NEMU_TRAP) or with
#     -DENABLE_SUBTEST_B; omitted from default -DUSE_NEMU_TRAP builds so XiangShan + NEMU
#     difftest tests Subtest A cleanly without hitting NEMU's pre-existing CSR_HENVCFG clear
#     (priv.c:2472-2474).
#     Result in s3 (bit 24):
#       - Official Spike 1.1.1-dev (measured live):   1 (0x0000000201000000) -> PASS (a0 = 0)
#       - Sail master / Patched XS (source):          1
#       - Unpatched XS / NEMU / QEMU (source):        0 (XS via mret; NEMU/QEMU via henvcfg write)
#
# Feature assumptions: RV64 + H + Smdbltrp + Ssdbltrp.
# The -DUSE_NEMU_TRAP variant additionally writes mnstatus (0x744), assuming Smrnmi.

.section .text.init
.globl _start
.option norvc

# Numeric CSR addresses for broad assembler compatibility:
#   0x200 = vsstatus (SDT = bit 24)
#   0x30a = menvcfg  (DTE = bit 59)
#   0x60a = henvcfg  (DTE = bit 59)
#   0x744 = mnstatus (NMIE = bit 3; reset 0 on XiangShan and NEMU XS config via CONFIG_NMIE_INIT)

_start:
#ifdef USE_NEMU_TRAP
    # Enable mnstatus.NMIE=1 so normal traps do not enter Smrnmi criticalError (assumes Smrnmi)
    csrsi   0x744, 8
#endif

    # Clear mstatus.MDT (bit 42) and disable maskable interrupts defensively (mie = 0)
    li      t0, (1 << 42)
    csrc    mstatus, t0
    csrw    mie, zero

    # Enable both menvcfg.DTE (bit 59) and henvcfg.DTE (bit 59)
    li      t4, (1 << 59)
    csrs    0x30a, t4               # menvcfg.DTE = 1
    csrs    0x60a, t4               # henvcfg.DTE = 1

    # Write vsstatus.SDT = 1 (bit 24) and confirm initial enabled readback
    li      t5, (1 << 24)
    csrw    0x200, t5
    csrr    s0, 0x200               # expect bit 24 = 1 (Spike: 0x0000000201000000)
    and     t0, s0, t5
    beqz    t0, fail_unexpected

    # ------------------------------------------------------------------
    # Control 0: toggle menvcfg.DTE 1 -> 0 -> 1 with NO intervening mret
    # ------------------------------------------------------------------
    csrc    0x30a, t4               # menvcfg.DTE = 0 (stored henvcfg.DTE remains 1)
    csrs    0x30a, t4               # re-enable menvcfg.DTE = 1 immediately
    csrr    s1, 0x200               # expect bit 24 = 1 (proves toggle alone retains SDT)

    # ------------------------------------------------------------------
    # Subtest A: toggle menvcfg.DTE 1 -> 0 -> 1 around a legal M->M mret
    # ------------------------------------------------------------------
    csrc    0x30a, t4               # menvcfg.DTE = 0 (effective henvcfg.DTE reads 0)

    # Clear MPV (bit 39) and MPIE (bit 7) so MIE stays 0 after mret; set MPP = M (3 << 11)
    li      t0, (1 << 39)
    ori     t0, t0, (1 << 7)
    csrc    mstatus, t0
    li      t0, (3 << 11)
    csrs    mstatus, t0
    la      t0, after_mret_a
    csrw    mepc, t0
    mret

after_mret_a:
    csrs    0x30a, t4               # re-enable menvcfg.DTE = 1
    csrr    s2, 0x200               # read vsstatus (expect bit 24 = 1; unpatched XS predicts 0)

#if !defined(USE_NEMU_TRAP) || defined(ENABLE_SUBTEST_B)
    # ------------------------------------------------------------------
    # Subtest B: toggle henvcfg.DTE 1 -> 0 -> 1 around a legal M->M mret
    # (Re-asserts both DTE enables and verifies seed so B is independent of A)
    # ------------------------------------------------------------------
    csrs    0x30a, t4               # ensure menvcfg.DTE = 1
    csrs    0x60a, t4               # ensure henvcfg.DTE = 1 (independent of Subtest A)
    csrw    0x200, t5               # re-seed vsstatus.SDT = 1
    csrr    t1, 0x200
    and     t0, t1, t5
    beqz    t0, fail_unexpected

    csrc    0x60a, t4               # henvcfg.DTE = 0 (menvcfg.DTE remains 1)

    li      t0, (1 << 39)
    ori     t0, t0, (1 << 7)        # clear MPV and MPIE so MIE stays 0 after mret
    csrc    mstatus, t0
    li      t0, (3 << 11)
    csrs    mstatus, t0
    la      t0, after_mret_b
    csrw    mepc, t0
    mret

after_mret_b:
    csrs    0x60a, t4               # re-enable henvcfg.DTE = 1
    csrr    s3, 0x200               # read vsstatus (expect bit 24 = 1 on Spike/Sail/patched XS)
#endif

    # Evaluate results in strict order: Control 0 -> Subtest A -> Subtest B (when enabled)
    and     t0, s1, t5
    beqz    t0, fail_control_toggle_only
    and     t0, s2, t5
    beqz    t0, fail_menvcfg_mret
#if !defined(USE_NEMU_TRAP) || defined(ENABLE_SUBTEST_B)
    and     t0, s3, t5
    beqz    t0, fail_henvcfg_mret
#endif
    li      a0, 0                   # PASS
    j       exit_test

fail_control_toggle_only:
    li      a0, 0x10                # Control 0 observed SDT=0 on menvcfg.DTE toggle alone (no mret)
    j       exit_test

fail_menvcfg_mret:
    li      a0, 0x11                # Subtest A observed SDT=0 after menvcfg.DTE toggle + non-VU mret
    j       exit_test

#if !defined(USE_NEMU_TRAP) || defined(ENABLE_SUBTEST_B)
fail_henvcfg_mret:
    li      a0, 0x12                # Subtest B observed SDT=0 after henvcfg.DTE toggle (XS: via mret; NEMU: via CSR_HENVCFG write)
    j       exit_test
#endif

fail_unexpected:
    li      a0, 0xFF
    j       exit_test

exit_test:
#ifdef USE_NEMU_TRAP
    # XiangShan / NEMU custom TRAP instruction (rs1=a0; note: under emu --no-diff,
    # XiangShan's xstrap reports trap.code=0 regardless of a0, so inspect s1/s2/a0 or run with difftest)
    .word   0x0005006b
1:  j       1b
#else
    # Standard Spike HTIF termination: tohost = (exit_code << 1) | 1 (1 = PASS)
    slli    t1, a0, 1
    ori     t1, t1, 1
    la      t0, tohost
    sd      t1, 0(t0)
1:  j       1b
#endif

.section .tohost,"aw",@progbits
.align 6
.globl tohost
tohost:   .dword 0
.globl fromhost
fromhost: .dword 0
```

`link.ld`:
```ld
OUTPUT_ARCH( "riscv" )
ENTRY( _start )

SECTIONS
{
  . = 0x80000000;
  .text : {
    *(.text.init)
    *(.text*)
  }
  . = ALIGN(0x1000);
  .tohost : {
    *(.tohost)
  }
  .data : {
    *(.data*)
  }
}
```

</details>

### Additional context

#### Suggested 4-File Fix Across All 3 Modules + Unused Input Cleanup

- **Patch verification**: Rebased cleanly onto live `kunminghu-v3@015c647a026c` (`patch -p1 --fuzz=0`, all 12 hunks passing cleanly after commit `33feeef630b0`'s removal of `out.dcsr.valid` in `DretEvent.scala`). Earlier compilation/lowering on `kunminghu-v3@adcc43ae` verified that all 4 patched Scala files compiled and lowered `NewCSR` to SystemVerilog cleanly with all 3 removed `in.vsstatus` inputs absent from the emitted modules (author-reported).
- **Standalone RTL behavioral sweep (author-reported, not attached inline)**: The 6-line `out.vsstatus.valid` / `out.vsstatus.bits.SDT` gating logic was previously checked on a pre-port-removal Verilator harness across 120 clocked `MRET/MNRET/DRET × target × DTE × stored-bit` return cases plus 40 no-return control rows (10 keeping both enables high, 30 toggling/disabling DTE). Full-core `./build/emu` execution remains to be run in CI/PR. *(Note: when extending the bare-metal reproducer for full-core runs, checking `csrr` of `henvcfg.DTE` after re-enabling `menvcfg.DTE` and adding a toggle-only `henvcfg.DTE` control before Subtest B further isolates the `mret` feedback path from `envcfg` write side effects.)*

```diff
diff --git a/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/DretEvent.scala b/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/DretEvent.scala
index 66cf099..2137849 100644
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/DretEvent.scala
+++ b/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/DretEvent.scala
@@ -21,7 +21,6 @@ class DretEventInput extends Bundle {
   val dcsr = Input(new DcsrBundle)
   val dpc = Input(new Epc)
   val mstatus = Input(new MstatusBundle)
-  val vsstatus = Input(new SstatusBundle)
   val satp = Input(new SatpBundle)
   val vsatp = Input(new SatpBundle)
   val hgatp = Input(new HgatpBundle)
@@ -53,7 +52,7 @@ class DretEventModule(implicit p: Parameters) extends Module with CSREventBase {
   out.debugMode.valid       := valid
   out.privState.valid       := valid
   out.mstatus.valid         := valid
-  out.vsstatus.valid        := valid
+  out.vsstatus.valid        := valid && nextPrivState.isModeVU
   out.debugIntrEnable.valid := valid
   out.targetPc.valid        := valid
 
@@ -62,7 +61,7 @@ class DretEventModule(implicit p: Parameters) extends Module with CSREventBase {
   out.mstatus.bits.MPRV       := Mux(!out.privState.bits.isModeM, 0.U, in.mstatus.MPRV.asUInt)
   out.mstatus.bits.MDT        := Mux(!out.privState.bits.isModeM, 0.U, in.mstatus.MDT.asBool)
   out.mstatus.bits.SDT        := Mux(out.privState.bits.isVirtual || out.privState.bits.isModeHU, 0.U, in.mstatus.SDT.asBool)
-  out.vsstatus.bits.SDT       := Mux(out.privState.bits.isModeVU, 0.U, in.vsstatus.SDT.asBool)
+  out.vsstatus.bits.SDT       := 0.U
   out.debugMode.bits          := false.B
   out.debugIntrEnable.bits    := true.B
   out.targetPc.bits.pc        := in.dpc.asUInt
diff --git a/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/MNretEvent.scala b/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/MNretEvent.scala
index c09aae0..5098f06 100644
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/MNretEvent.scala
+++ b/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/MNretEvent.scala
@@ -25,7 +25,6 @@ class MNretEventInput extends Bundle {
   val satp     = Input(new SatpBundle)
   val vsatp    = Input(new SatpBundle)
   val hgatp    = Input(new HgatpBundle)
-  val vsstatus = Input(new SstatusBundle)
 }
 
 class MNretEventModule(implicit p: Parameters) extends Module with CSREventBase {
@@ -62,7 +61,7 @@ class MNretEventModule(implicit p: Parameters) extends Module with CSREventBase
   out.privState.valid := valid
   out.mnstatus .valid := valid
   out.mstatus  .valid := valid
-  out.vsstatus .valid := valid
+  out.vsstatus .valid := valid && mnretToVU
   out.targetPc .valid := valid
 
   out.privState.bits          := outPrivState
@@ -71,7 +70,7 @@ class MNretEventModule(implicit p: Parameters) extends Module with CSREventBase
   // clear MDT when mnret to below M
   out.mstatus.bits.MDT        := Mux(mnretToM, in.mstatus.MDT.asBool, 0.U)
   out.mstatus.bits.SDT        := Mux(mnretToM || mnretToS, in.mstatus.SDT.asBool, 0.U)
-  out.vsstatus.bits.SDT       := Mux(mnretToVU, 0.U, in.vsstatus.SDT.asBool)
+  out.vsstatus.bits.SDT       := 0.U
   out.targetPc.bits.pc        := in.mnepc.asUInt
   out.targetPc.bits.raiseIPF  := instrAddrTransType.checkPageFault(in.mnepc.asUInt)
   out.targetPc.bits.raiseIAF  := instrAddrTransType.checkAccessFault(in.mnepc.asUInt)
diff --git a/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/MretEvent.scala b/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/MretEvent.scala
index 95920da..a7ff6e4 100644
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/MretEvent.scala
+++ b/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/MretEvent.scala
@@ -19,7 +19,6 @@ class MretEventOutput extends Bundle with EventUpdatePrivStateOutput with EventO
 
 class MretEventInput extends Bundle {
   val mstatus  = Input(new MstatusBundle)
-  val vsstatus = Input(new SstatusBundle)
   val mepc     = Input(new Epc())
   val satp     = Input(new SatpBundle)
   val vsatp    = Input(new SatpBundle)
@@ -58,7 +57,7 @@ class MretEventModule(implicit p: Parameters) extends Module with CSREventBase {
 
   out.privState.valid := valid
   out.mstatus  .valid := valid
-  out.vsstatus .valid := valid
+  out.vsstatus .valid := valid && mretToVu
   out.targetPc .valid := valid
 
   out.privState.bits          := outPrivState
@@ -72,7 +71,7 @@ class MretEventModule(implicit p: Parameters) extends Module with CSREventBase {
   // clear sstatus.SDT when return mode below M and HS
   out.mstatus.bits.SDT    := Mux(mretToM || mretToS, in.mstatus.SDT.asBool, 0.U)
   // clear vsstatus.SDT when return to VU
-  out.vsstatus.bits.SDT   := Mux(mretToVu, 0.U, in.vsstatus.SDT.asBool)
+  out.vsstatus.bits.SDT   := 0.U
 
   out.targetPc.bits.pc        := in.mepc.asUInt
   out.targetPc.bits.raiseIPF  := instrAddrTransType.checkPageFault(in.mepc.asUInt)
diff --git a/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala b/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
index 4f9df71..334c7eb 100644
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
+++ b/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
@@ -908,7 +908,6 @@ class NewCSR(implicit val p: Parameters) extends Module
   mnretEvent.in match {
     case in =>
       in.mstatus := mstatus.regOut
-      in.vsstatus := vsstatus.regOut
       in.mnepc   := mnepc.regOut
       in.mnstatus:= mnstatus.regOut
       in.satp := satp.regOut
@@ -920,7 +919,6 @@ class NewCSR(implicit val p: Parameters) extends Module
   mretEvent.in match {
     case in =>
       in.mstatus := mstatus.regOut
-      in.vsstatus := vsstatus.regOut
       in.mepc := mepc.regOut
       in.satp := satp.regOut
       in.vsatp := vsatp.regOut
@@ -947,7 +945,6 @@ class NewCSR(implicit val p: Parameters) extends Module
       in.dcsr := dcsr.regOut
       in.dpc  := dpc.regOut
       in.mstatus := mstatus.regOut
-      in.vsstatus := vsstatus.regOut
       in.satp := satp.regOut
       in.vsatp := vsatp.regOut
       in.hgatp := hgatp.regOut
```

#### Additional Notes

- **Also present on `master`**: Identical unconditional `out.vsstatus.valid := valid` wiring verified on live `master@e1a63206ecbc` (`MretEvent.scala:63,77`, `MNretEvent.scala:67,76`, `DretEvent.scala:58,67`, `VirtualSupervisorLevel.scala:43-45`, `NewCSR.scala:859,871,898`).
- **Related modules (`kunminghu-v3@015c647a`)**: `CSREvents/MretEvent.scala:22,61,75`, `CSREvents/MNretEvent.scala:28,65,74`, `CSREvents/DretEvent.scala:24,56,65`, `VirtualSupervisorLevel.scala:46-48`, `HypervisorLevel.scala:73-83`, `NewCSR.scala:695-704,715-719,911,923,950` (CODEOWNERS: `@huxuan0307`, `@Lemover`).
- **AI assistance disclosure** (per `CONTRIBUTING.md#ai-use`): Automated RTL/reference-model inspection and AI coding assistants assisted in auditing `MretEvent.scala`/`MNretEvent.scala`/`DretEvent.scala` against `Spike 1.1.1-dev`, `Sail master`, `QEMU master`, and `OpenXiangShan/NEMU@b7302526` and drafting/re-verifying this report; all code quotes, live Spike traces, and rebased patches were manually reviewed and verified before submission.
