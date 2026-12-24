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
According to the RISC-V Debug Specification (`Sdtrig`, Section 5.7.13 `mcontrol6`), address triggers (`select = 0`) compare the **full `XLEN`-bit (64-bit) virtual address** against the **full `XLEN`-bit `tdata2` CSR**.

Across both `kunminghu-v2` and `kunminghu-v3`, two related width-truncation bugs corrupt `mcontrol6` execute, scalar load/store, CBO, and 128-bit vector unit-stride / segment triggers whenever bits `[63:50]` are non-zero (including all canonical negative Sv39/Sv48 kernel virtual addresses `0xffffffff_80000000+` / `0xffff8000_00000000+` and `tdata2 >= 2^50`):

1. **50-bit (`VAddrBits`) truncation in `TriggerCmp`, `TriggerCmpConsecutive`, `FrontendTrigger`, `BaseTriggerIO`, and `DcacheLineBitsEq`**:
   - `TriggerCmp` (`Trigger.scala:239-242`) slices `data(VAddrBits - 1, 0)` and `tdata(VAddrBits - 1, 0)`, and `TriggerCmpConsecutive` (`Trigger.scala:263-267`) slices `pcVec(0)(VAddrBits - 1, highPos)` and `tdata(VAddrBits - 1, highPos)`.
   - `FrontendTrigger` receives a 50-bit unguarded `Pc` (`Ifu.scala:524-526` in `v3`, `PreDecode.scala:459` in `v2`) without extending it via `instrAddrTransType`.
   - `BaseTriggerIO.fromLoadStore.vaddr` (`Debug.scala:229` in `v3`, `Debug.scala:204` in `v2`) is `UInt(VAddrBits.W)` (`50.W`) instead of `UInt(XLEN.W)` (`64.W`). Notably, on `kunminghu-v2`, `MMUBundle.scala:612` (`TlbResp.triggerVa = Output(UInt(XLEN.W))`) already computes a 64-bit pointer-masked address for memory triggers, but wiring it into 50-bit `fromLoadStore.vaddr` silently discards bits `[63:50]` (and the `isFrmMisAlignBuf` mux in `LoadUnit.scala:1158` / `StoreUnit.scala:349` selects 50-bit `vaddr` instead of 64-bit `fullva`).
   - `MemTrigger.DcacheLineBitsEq` (`Debug.scala:334-344`) likewise slices `vaddr(VAddrBits - 1, ...)` and `tdata.tdata2(VAddrBits - 1, 0)`.
   - **Consequences**:
     - Non-canonical `tdata2 = 0x00ffffff_80001000` (`EQ`) spuriously fires (`mcause = 3`) on canonical Sv39 kernel VA `0xffffffff_80001000` across Fetch, Load, Store, and CBO triggers.
     - Unsigned `GE` (`match = 2`) and `LT` (`match = 3`) with `tdata2 >= 2^50` (e.g. `tdata2 = 1ULL << 50`, whose low 50 bits are `0`) invert: `LT` on `0x80001000` fails to fire (`0x80001000 < 0` is false), while `GE` on `0x80001000` spuriously fires (`0x80001000 >= 0` is true).

2. **Asymmetrical `46.W === 60.W` zero-extended comparison in `MemTrigger.highBitsEq` / `VSegmentTrigger.highBitsEq`**:
   - In `Debug.scala` (`MemTrigger.highBitsEq` and `VSegmentTrigger.highBitsEq`):
     ```scala
     (vaddr >> lowBitWidth) === (tdata.tdata2 >> lowBitWidth)
     ```
   - Because `vaddr` is `50.W` while `tdata.tdata2` is `64.W` (`lowBitWidth = 4`), Chisel zero-extends `(vaddr >> 4)` from `46.W` to `60.W` in the emitted SystemVerilog (`MemTrigger.sv:44` / `MemTrigger_3.sv:62`):
     ```verilog
     wire [59:0] _GEN = {14'h0, tdataVec_io_fromLoadStore_vaddr[49:4]};
     ... _GEN == tdataVec_io_fromCsrTrigger_tdataVec_0_tdata2[63:4]
     ```
   - For **every canonical negative Sv39/Sv48 kernel virtual address** (e.g. `0xffffffff_80002040`, where `tdata2[63:50] = 14'h3fff`), `{14'h0, vaddr[49:4]}` has top 14 bits `0` while `tdata2[63:4]` has top 14 bits `14'h3fff` — causing **100% (`64/64`) false-negative watchpoint misses** whenever `isVectorUnitStride == 1` (`LoadUnit.scala:1159` / `StoreUnit.scala:350` on `kunminghu-v2`, and `NewLoadUnit.scala:635` / `NewStoreUnit.scala:356` once `accessType.instrType` is wired on `kunminghu-v3`).

### Expected behavior
All `mcontrol6` address comparisons (`TriggerCmp`, `TriggerCmpConsecutive`, `DcacheLineBitsEq`, and `highBitsEq`) must compare full 64-bit (`XLEN`) virtual addresses against 64-bit `tdata2`, firing on all canonical negative kernel VA vector unit-stride/segment watchpoints and never aliasing or inverting `EQ`/`GE`/`LT` on bits `[63:50]`.

### Environment
- **OS**: Linux x86_64
- **Verilator**: 5.054
- **XiangShan commits verified**:
  - `kunminghu-v3`: `3c75c53c90d86bcff671db46bfe981d3d2845c6f`
  - `kunminghu-v2`: `015cc225bb165353b4deab0673ba0fbfe4643587`

### To Reproduce
1. **50-bit `GE`/`LT` inversion on `xiangshan/emu` vs Spike**: Program `mcontrol6` with `match = 3` (`LT`), `s = 1`, `load = 1`, `tdata2 = (1ULL << 50)` (`0x00040000_00000000`), and execute `ld` at `0x80001000`: Spike raises `mcause = 3` (`0x80001000 < 2^50`), whereas XiangShan `emu` does not fire (low 50 bits of `tdata2` truncate to `0`). Conversely, `match = 2` (`GE`) spuriously fires on `0x80001000`.
2. **Negative kernel VA vector watchpoint miss (`highBitsEq`)**: Configure `mcontrol6` (`EQ`, `load/store=1`) with canonical Sv39 kernel VA `tdata2 = 0xffffffff_80002040` and execute a 128-bit vector unit-stride load/store at `0xffffffff_80002040`: `MemTrigger.highBitsEq` compares `{14'h0, vaddr[49:4]} == tdata2[63:4]` and misses (`0/64` hits across Sv39/Sv48 negative kernel VAs).

### Additional context
Note on coordination with open PRs #7044 and #7003: PR #7044 addresses pointer-masking (#6972) on `kunminghu-v3` while retaining 50-bit truncation `fullva(VAddrBits - 1, 0)`, and PR #7003 adjusts misaligned sub-access EA on `kunminghu-v2` `LoadUnit` only. Widening `BaseTriggerIO.fromLoadStore.vaddr` and `TriggerCmp`/`highBitsEq` to `XLEN` is orthogonal and composes cleanly with both PRs. I am submitting companion PRs for `kunminghu-v3` and `kunminghu-v2`.

