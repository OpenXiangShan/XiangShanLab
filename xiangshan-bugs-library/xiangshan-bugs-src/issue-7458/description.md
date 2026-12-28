### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [ ] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v3

### Describe the bug

In `kunminghu-v3`, the RERI v1.0 bank (`0x38010000`, `BankInfo.N_ERR_RECS = 8`) exposes two uncache records (`Parameters.scala:609-610`, `RERIErrorAdapter.scala:79-80`):
- Record 6 (`0x380101c0`): `uncache-denied` (`ErrorRecordType.InterconnectOther = 0x0f`)
- Record 7 (`0x38010200`): `uncache-corrupt` (`ErrorRecordType.InterconnectDataError = 0x0e`)

Note: MMIO store errors are **not** dropped (they are still logged as `UEC` in Record 6 and can trigger `NMI_31`). However, there is a structural RTL/RERI mismatch that makes **Record 7 (`uncache-corrupt`) unreachable by any hardware bus transaction**, and misclassifies CHI write `DERR` into Record 6:

1. `Uncache.scala:484-490` only drives `io.reriError` for stores (`isStore(...)`, i.e., TileLink `PutFullData`/`PutPartialData` -> `AccessAck`), and gives `denied` priority over `corrupt`:
   ```scala
   io.reriError.valid := mem_grant.fire && isStore(entries(mem_grant.bits.source)) &&
     (mem_grant.bits.denied || mem_grant.bits.corrupt)
   io.reriError.bits.errorSource := Mux(mem_grant.bits.denied,
     ErrorSource.addressError, ErrorSource.dataError)
   ```
   So Record 7 (`ErrorSource.dataError`) requires `isStore && !mem_grant.bits.denied && mem_grant.bits.corrupt`.

2. On the CHI MMIO path, `XSCache/src/main/scala/coupledL2/MMIOBridge.scala:204-207, 280-281` folds both CHI `NDERR` and `DERR` on `Comp`/`CompDBIDResp` into `denied`, and forces `corrupt = false` on writes:
   ```scala
   when (rxrsp.bits.opcode === CompDBIDResp || rxrsp.bits.opcode === Comp) {
     denied := denied || rxrsp.bits.respErr === RespErrEncodings.NDERR || rxrsp.bits.respErr === RespErrEncodings.DERR
     // TODO: d_corrupt is reserved and must be 0 in TileLink
   }
   ...
   io.resp.bits.denied := denied
   io.resp.bits.corrupt := isRead && corrupt
   ```
   (Confirmed in generated `MMIOBridgeEntry.sv`: `assign io_resp_bits_corrupt = isRead & corrupt;`.)

3. Per TileLink 1.8.1 Spec §6.2 Table 15 (`AccessAck`), `d_corrupt` is reserved and must be `0` on store responses anyway.

As a result, `RERIErrorAdapter.sv` synthesizes all 4 CSR modules for Record 7 (`uncache-corrupt`), but its hardware write input (`io_hwWrite_7_valid`) can never assert under any spec-compliant TileLink or CHI transaction. When an MMIO store receives CHI `Comp` with `RespErr = DERR (2'b10)`, RERI logs it under Record 6 (`uncache-denied`, `ErrorCode = 0x0f`) while Record 7 stays `0`.

### Expected behavior

The RERI bank layout and `Uncache` / `MMIOBridge` error reporting should be consistent. Depending on the intended design, one of the following should hold:

1. If `uncache-corrupt` is intended to log uncache data corruption (e.g., uncacheable load `AccessAckData` with `d_corrupt = 1`, or CHI write `DERR`), wire the corresponding source into `io.reriError` with `ErrorSource.dataError` (without folding write `DERR` into `denied`).
2. If uncacheable loads intentionally bypass RERI (using synchronous `EX_HWE`) and TileLink `AccessAck` does not distinguish write `DERR` from `NDERR`, remove the unreachable Record 7 (`uncache-corrupt`) from `ErrorRecordInterfaceParam` (`Parameters.scala:610`) and `RERIErrorAdapter.scala:80` so `BankInfo.N_ERR_RECS` accurately reflects the implemented hardware error sources.

### Environment

- Software
  - Operating system: Ubuntu 24.04.5 LTS (x86_64)
  - gcc version: gcc (Ubuntu 13.3.0-6ubuntu2~24.04.2) 13.3.0
  - clang version: Ubuntu clang version 19.1.7
  - java version: java version "21.0.12" 2026-07-21 LTS
  - mill version: Mill Build Tool version 0.12.17
  - verilator version: Verilator 5.054 2026-11-01 rev v5.054
  - riscv64 toolchain: riscv64-linux-gnu-gcc (Ubuntu 13.3.0-6ubuntu2~24.04.2) 13.3.0
- Repo
  - XiangShan commit id: `015c647a026c519a437c7c20937458a62647c5a0` (`kunminghu-v3`, `DefaultConfig`; source verified unchanged on latest `kunminghu-v3` HEAD `869d375d11`)
  - XSCache submodule commit id: `5a6ef527d87d05c90dce44ca86815b1c29ee4dd7`
- Build & Run
  - Build command: `make -C difftest emu NOOP_HOME=$PWD DESIGN_DIR=$PWD NUM_CORES=1 RTL_SUFFIX=sv EMU_THREADS=2` (incremental Verilator rebuild after applying the 14-line external patch to generated `build/rtl/OpenNCB_1.sv`; `XSTop` untouched)
  - Run command: `./build/emu -i repro_uncache_corrupt_derr.bin --no-diff -C 25000`

### To Reproduce

Attached `reri_uncache_corrupt_repro.zip` containing a 14-line external patch on generated `build/rtl/OpenNCB_1.sv` (no changes to `XSTop`) and a bare-metal UART probe (`repro_uncache_corrupt_derr.S` / `.bin`).

1. Apply the external patch to generated `build/rtl/OpenNCB_1.sv` and rebuild `emu` (incremental Verilator rebuild without regenerating `build/rtl`):
   ```bash
   patch -p1 < openncb1_txrsp_derr_0x10000040.patch
   make -C difftest emu NOOP_HOME=$PWD DESIGN_DIR=$PWD NUM_CORES=1 RTL_SUFFIX=sv EMU_THREADS=2
   ```

2. Run with `--no-diff`:
   ```bash
   ./build/emu -i repro_uncache_corrupt_derr.bin --no-diff -C 25000
   ```

3. Observed UART output (on MMIO store to `0x10000040` receiving CHI `TXRSP Comp` with `RespErr = DERR (2'h2)`):
   ```text
   B=0100000000080000   # BankInfo (0x38010008): N_ERR_RECS = 8
   V=0000000000000081   # ValidSummary (0x38010010): SV=1, only Record 6 (bit 7) valid
   6=000000000f821009   # Record 6 uncache-denied Status (0x380101c8): V=1, UEC=1, Code=0x0f (InterconnectOther)
   A=0000000010000040   # Record 6 AddressInfo (0x380101d0)
   7=0000000000000000   # Record 7 uncache-corrupt Status (0x38010208): 0
   D=0000000000000000   # Record 7 AddressInfo (0x38010210): 0
   ```

[reri_uncache_corrupt_repro.zip](https://github.com/user-attachments/files/36843553/reri_uncache_corrupt_repro.zip)

### Additional context

Found during the same external `OpenNCB_1` CHI `DERR`/`NDERR` RAS audit as #7429 and #7430 (extending from the fetch path to the MMIO store -> `MMIOBridge` -> `Uncache` -> RERI -> `NMI_31` path). For reference, the `TXRSP NDERR -> RERI Rec 6 (uncache-denied) -> UEC -> NMI_31 -> SRDP/SINV -> mnret` path itself works end-to-end in our testing.

Our take on the two options:
- Because TileLink `AccessAck` forbids `d_corrupt = 1` on store responses (as noted in `MMIOBridge.scala:206`), Record 7 (`uncache-corrupt`) cannot be reached from stores without extending the internal TL bus.
- If the intent is to keep uncache RERI logging consistent with `icache`/`dcache` (which log synchronous `EX_HWE` errors to RERI for firmware/OS diagnosis), letting uncacheable loads (`AccessAckData` with `corrupt = 1 && !denied`) drive `io.reriError` -> `uncache-corrupt` looks like the cleanest way to give Record 7 a real, TileLink-compliant producer.
- Otherwise, if uncache RERI is intentionally restricted to asynchronous store errors only, removing Record 7 (`uncache-corrupt`) from `Parameters.scala:610` and `RERIErrorAdapter.scala:80` avoids synthesizing an unreachable record and keeps `BankInfo.N_ERR_RECS` accurate.
