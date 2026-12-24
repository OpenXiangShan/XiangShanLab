### Before start
- [x] I have read the RISC-V ISA Manual and XiangShan Documents, and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything relevant.
- [x] I have reproduced the issue using the latest commit on the target branch.
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the AI use requirements, manually reviewed the AI-assisted content, and verified its accuracy.
- [x] (Optional) I plan to submit a PR to address this issue.

### Branch
`kunminghu-v3` (also verified identically on `kunminghu-v2`)

### Describe the bug
Under the RISC-V `Ssdbltrp` specification, when `menvcfg.DTE == 0` or `henvcfg.DTE == 0`, `vsstatus.SDT` is **read-only zero** (writes to `vsstatus.SDT` must be ignored and reads return `0`), and `vsstatus` must never simultaneously hold `SDT == 1` and `SIE == 1`.

In `src/main/scala/xiangshan/backend/fu/NewCSR/VirtualSupervisorLevel.scala` (`VSstatusModule`, lines 40–50), `!dteEnable` (`!(menvcfg.DTE && henvcfg.DTE)`) only masks the **combinational read output** `regOut.SDT := false.B` and gates `writeSDT := 0.U`, while leaving `CSRModule`'s underlying storage register `reg.SDT` writable via `w.wen`:

```scala
// VirtualSupervisorLevel.scala:40-50
val writeSDT = Wire(Bool())
writeSDT := Mux(this.menvcfg.DTE && this.henvcfg.DTE, w.wdataFields.SDT.asBool, 0.U)
when (!(this.menvcfg.DTE && this.henvcfg.DTE)) {
  regOut.SDT := false.B
}
// SDT and SIE is the same as mstatus
when (writeSDT && w.wen ) {
  reg.SIE := false.B
}
```

Consequently, when `menvcfg.DTE == 0` or `henvcfg.DTE == 0`, executing `csrw vsstatus, (1 << 24) | (1 << 1)` (`SDT=1 | SIE=1`) sets `writeSDT = 0`, so `reg.SIE` latches `1` **and** `reg.SDT` simultaneously latches `1`. As soon as `menvcfg.DTE = 1` and `henvcfg.DTE = 1` are enabled, `vsstatus` exposes **`0x00000000_01000002` (`SDT = 1` AND `SIE = 1` simultaneously)** — both on `csrr vsstatus` in M/HS-mode and on `csrr sstatus` inside live **VS-mode (`V=1`)**. (Note: `OpenXiangShan/NEMU#1235` previously fixed the corresponding NEMU model behavior, while `VSstatusModule` RTL still latches `reg.SDT` when `DTE=0`.)

### Expected behavior
Writes to `vsstatus.SDT` while `!(menvcfg.DTE && henvcfg.DTE)` must not modify `reg.SDT`, and `vsstatus` must read `0x00000000_00000002` (`SDT = 0, SIE = 1`) after enabling `DTE = 1`, matching the `Ssdbltrp` spec and Spike.

### Environment
- **OS**: Linux x86_64
- **Verilator**: 5.054
- **XiangShan commits verified**:
  - `kunminghu-v3`: `3c75c53c90d86bcff671db46bfe981d3d2845c6f`
  - `kunminghu-v2`: `015cc225bb165353b4deab0673ba0fbfe4643587`
- **Reference**: Spike (`--isa=rv64imafdcvh_..._ssdbltrp`)

### To Reproduce
```asm
    li   s1, 0x01000002        # SDT (bit 24) | SIE (bit 1)
    li   s2, (1 << 59)         # DTE (bit 59) in menvcfg / henvcfg

    # R0: menvcfg.DTE=1, henvcfg.DTE=0 -> csrw vsstatus, (SDT|SIE) -> henvcfg.DTE=1
    csrw vsstatus, zero
    csrw menvcfg, s2
    csrw henvcfg, zero
    csrw vsstatus, s1          # DTE=0: vsstatus.SDT is read-only zero
    csrw henvcfg, s2           # enable henvcfg.DTE=1
    csrr t0, vsstatus
    and  t0, t0, s1            # Spike: 0x00000002 | XiangShan emu: 0x01000002 (SDT=1 && SIE=1!)
```

| Subtest | Scenario | Spike | XiangShan `emu` |
| :--- | :--- | :--- | :--- |
| `R0` | `menvcfg.DTE=1, henvcfg.DTE=0` -> `csrw vsstatus, SDT\|SIE` -> `henvcfg.DTE=1` | `0x0000000000000002` (`SDT=0, SIE=1`) | **`0x0000000001000002` (`SDT=1, SIE=1`)** |
| `R1` | Live VS-mode (`V=1`, `hstatus.SPV=1; sret`) `csrr sstatus` after `R0` | `0x0000000000000002` (`SDT=0, SIE=1`) | **`0x0000000001000002` (`SDT=1, SIE=1`)** |
| `R2` | `menvcfg.DTE=0, henvcfg.DTE=0` -> `csrw vsstatus, SDT\|SIE` -> `DTE=1` | `0x0000000000000002` (`SDT=0, SIE=1`) | **`0x0000000001000002` (`SDT=1, SIE=1`)** |

### Additional context
Note on interaction with #6381 / #7017: The core bug above (`when (!dteEnable) { when (w.wen) { reg.SDT := reg.SDT } }`) is independent of whether `writeSDT` under `!dteEnable` uses `reg.SDT.asBool` (current `MstatusModule` `MachineLevel.scala:644` behavior) or `false.B` (proposed in #7017 for `sstatus`). I will open companion PRs for `kunminghu-v3` and `kunminghu-v2` and am happy to align the `writeSDT` fallback with whichever semantics maintainers finalize in #7017.
