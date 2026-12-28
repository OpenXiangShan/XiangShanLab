### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [x] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v3

### Describe the bug

Under `top.CVMConfig(1)` (`CVMCompile`: `HasMEMencryption=true, KeyIDBits=5, MemencPipes=4, HasDelayNoencryption=false`, MMIO base `0x3803_0000`), `device.AXI4MemEncrypt` (`src/main/scala/device/MemEncrypt.scala`) exhibits three confirmed RTL defects *(note: a fourth issue in the same file concerning `mode=0` key-disablement duplicates `#6369`/PR `#6412` and is explicitly excluded from this report)*:

1. **1-Bit Random Key Collection Shift Defect + Deterministic SoC Counter (`MemEncrypt.scala:719`, `SoC.scala:542`)**:
   - `MemEncryptCSR` collects 128 bits into `random_vec_data` using:
     `random_vec_data := Cat(random_vec_data(127, 1), io.randomio.random_data)`
     instead of `Cat(random_vec_data(126, 0), io.randomio.random_data)`.
   - Bits `127:1` never shift and remain permanently stuck at their reset value (`0`), leaving only bit `0` able to toggle across all 128 samples. Furthermore, `SoC.scala:542` drives `random_data` from a deterministic 3-bit counter (`cnt(0)`), so every `mode = 2` hardware random key generation collapses deterministically to `0x00000000_00000000_00000000_00000001`.
   - **Full-core architectural consequence**: Encrypting DRAM under `KeyID = 1` with `mode = 2` produces ciphertext (`0x34a017913f748078` for `0xcafebabe12345678`; `0x838de5bc0f68fcf4` for `0xdeadbeef55aa1234` on a second independent 128-sample generation), yet re-keying `KeyID = 1` with the explicit software `mode = 1` key `0x0000...0001` decrypts **both** generations back to their exact plaintexts (`0xcafebabe12345678` and `0xdeadbeef55aa1234`).
2. **Unguarded Idle Tweak Round-Key Overwrite & Unlatched `keyID`/`mode`/`tweak_flage` Race During 32-Round Expansion (`MemEncrypt.scala:691-696, 878-905`)**:
   - **Subclaim 3A (Idle Tweak Overwrite — `MemEncrypt.scala:899`)**: `when(io.keyextend_req.bits.tweak_flage) { reg_tweak_round_keys(reg_count_round) := data_after_round(31, 0) }` has **no `current === keyExpansion` guard**. While `KeyExtender` is completely idle (`current == 0`, `reg_count_round == 0`, `CSR[0].key_expansion_idle == 1`), issuing a CSR control write with `tweak_flage = 1` and `key_init_req = 0` immediately overwrites `reg_tweak_round_keys(0)` (`0xff9361c3 -> 0xd9b399f6`), silently corrupting subsequent encrypted DRAM readbacks (`0xfeedface87654321 -> 0x2607b480f368b63a`).
   - **Subclaim 3B (Mid-Expansion `keyID`/`mode` Hijack — `MemEncrypt.scala:691, 886-905`)**: `KeyExtender` latches `reg_user_key`, but reads `io.keyextend_req.bits.{keyid, enc_mode, tweak_flage}` live from `MemEncryptCSR` throughout all 32 expansion cycles while CSR writes remain enabled. Any overlapping CSR write arriving within the 32-cycle expansion window (e.g., from a second hart in multi-core `CVMConfig(n >= 2)` or a concurrent APB master; note that single-core `CVMConfig(1)` strict `PMA=IO` store serialization has a 59-cycle round-trip) redirects all remaining round-key writes into a different `KeyTable` slot (enabling that unrelated KeyID and leaving the original KeyID's upper round keys stale/unwritten), as reproduced directly in `poc/rtl_unit/`.
3. **Single-Beat (`len = 0`) Full-Strobe Encrypted Write AXI4 Deadlock (`MemEncrypt.scala:1111`, `MemEncryptUtil.scala:783`)**:
   - For an encrypted single-beat (`awlen == 0`) write with full `wstrb` (`0xFFFFFFFF`), `AXI4WriteMachine` sets `s1_w_cacheable = true.B` and does not trigger a partial-write read-modify-write, so `uncache_en` remains `false.B`.
   - `MemEncrypt.scala:1111` gates `AW` with `waddr_q.io.deq.bits.len =/= 0.U || write_machine.io.uncache_en`, holding `out.aw.valid` permanently low. `WriteChanelArbiter` (`MemEncryptUtil.scala:783`) cannot advance `out.w` without `AW` firing, permanently deadlocking the encrypted AXI4 write channel.
   - On full-core `CVMConfig(1)`, uncached `PBMT=IO` 8-byte encrypted stores (`strb = 0x000000ff`) directly exercise `waddr_q.deq` with `len = 0` and only escape the gate because `write_machine.io_uncache_en` asserts after partial-strobe RMW (`poc/reproduced.log`). Any 256-bit single-beat (`len = 0, wstrb = 0xffffffff`) AXI4 master (e.g., DMA / `WriteNoSnpFull(size=5)`) triggers the permanent deadlock verified in `poc/rtl_unit/`.

#### Observed Full-Core `CVMConfig(1)` (`emu-cvm-fst`) Output (Verbatim from `poc/reproduced.log`)

```text
emu-cvm-fst compiled at Dec 25 2026, 02:11:52
[INFO] init for constantin: loaded from init.
WIN=00002851:00003308
S1A=34a017913f748078 cafebabe12345678
S1B=838de5bc0f68fcf4 deadbeef55aa1234
S3A=feedface87654321 2607b480f368b63a ARCH_OK
Using simulated 1048576B flash
dump wave to ./poc/build/poc.fst...
Core  0's Commit SHA is: 015c647a02, dirty: 0
Using simulated 8386560MB RAM
The image is ./poc/build/poc.bin
Core 0: HIT GOOD TRAP at pc = 0x800004d6
Core-0 instrCnt = 9,154, cycleCnt = 31,939, IPC = 0.286609

=== [FST MONITOR] CVMConfig AXI4MemEncrypt Live Full-Core Trace ===

[SUBCLAIM-1] 128-bit Random Key Shift Collapse & Deterministic Counter (MemEncrypt.scala:719, SoC.scala:542):
  mode=2 Gen#1 handshake @ cyc= 10942: key_id=1 random_cnt=128 key=0x00000000000000000000000000000001 bits[127:1]=0x0000000000000000000000000000000
  mode=2 Gen#2 handshake @ cyc= 11677: key_id=1 random_cnt=128 key=0x00000000000000000000000000000001 bits[127:1]=0x0000000000000000000000000000000
  128-sample refill window cyc=10943..11198: samples=128 (zeros=64, ones=64), end random_vec_data=0x00000000000000000000000000000001, bits[127:1] ever_nonzero=False

[SUBCLAIM-3A] Unguarded Idle Tweak Round-Key Write (MemEncrypt.scala:899):
  Legitimate tweak expansion @ cyc= 10621: reg_tweak_round_keys_0=0xff9361c3 (current=1)
  IDLE overwrite witness     @ cyc= 12909: reg_tweak_round_keys_0 0xff9361c3 -> 0xd9b399f6 (current=0 IDLE, reg_count_round=0, tweak_flage=1, key_init_req=0)  <-- BUG!

[SUBCLAIM-4 BUS WITNESS] len=0 Encrypted Writes Gated on write_machine.uncache_en (MemEncrypt.scala:1111):
  waddr_q.deq FIRE @ cyc= 11077: addr=0x000080020000 len=0 uncache_en=1 (escaped deadlock only via partial-strobe RMW)
  waddr_q.deq FIRE @ cyc= 11814: addr=0x000080020020 len=0 uncache_en=1 (escaped deadlock only via partial-strobe RMW)
  waddr_q.deq FIRE @ cyc= 12620: addr=0x000080020040 len=0 uncache_en=1 (escaped deadlock only via partial-strobe RMW)

=== VERIFICATION SUMMARY (Full-Core CVMConfig emu-cvm-fst FST) ===
subclaim1_1bit_random_shift_stuck        = true (bits[127:1]==0 across all 128 samples; key=0x1)
subclaim1_deterministic_counter_repeat   = true (2 consecutive mode=2 keys identical: 0x1 == 0x1)
subclaim3a_idle_tweak_rk0_overwritten    = true (0xff9361c3 -> 0xd9b399f6 while IDLE)
subclaim4_len0_gate_witnessed_on_rmw     = true (3 len=0 writes required uncache_en=1; full-strobe deadlock in poc/rtl_unit/)
predicate_result = memencrypt_cvm_e2e_defects_reproduced
BUG_REPRODUCED=true
[run_poc.sh] PASS: BUG-23 reproduced end-to-end on full-core CVMConfig emu-cvm-fst.
```

#### Complementing Module-Level `AXI4MemEncrypt` Output (`poc/rtl_unit/reproduced.log` for Subclaims 3B & 4)

```text
[SUBCLAIM-3B] Unlatched keyID Race During 32-Round Expansion (MemEncrypt.scala:691):
  Started key expansion for keyID=1; at round=10 wrote CSR keyID=2 (key_init_req=0)
  keyTable[1]: encdec_mode=1 rk[0]=0x9ae41677 rk[31]=0x00000000 (before=0x00000000 -> UNWRITTEN/STALE!)
  keyTable[2]: encdec_mode=1 (before=0!) rk[0]=0x00000000 rk[31]=0x58b99cf3 (before=0x00000000 -> HIJACKED!)

[SUBCLAIM-4] Single-Beat (len=0) Full-Strobe Encrypted Write Deadlock (MemEncrypt.scala:1111):
  Control (len=1, 2-beat, keyID=3, full wstrb=0xffffffff): out_aw_fires=1 out_w_fires=2 (PASS)
  Trigger (len=0, 1-beat, keyID=3, full wstrb=0xffffffff): in_aw_acc=1 in_w_acc=1
  After 80 cycles with downstream ready=1:
    waddr_q.deq.valid = 1 (head entry stuck!)
    write_machine.uncache_en = 0 (never asserted for full-strobe write!)
    out_ar_fires=0 out_aw_fires=0 out_w_fires=0 (PERMANENT AXI4 WRITE DEADLOCK!)
```

### Expected behavior

1. **128-Bit Random Key Collection**: Shifting in 128 bits must shift `random_vec_data(126, 0)` left by 1 bit per valid sample so all 128 bits populate, sourced from a validated hardware entropy source (or `mode = 2` rejected until one is connected). Re-keying with fixed constant `0x0000...0001` must not decrypt `mode = 2` ciphertext.
2. **Atomic Key Expansion & Guarded Tweak Updates**: All control fields (`key`, `keyid`, `enc_mode`, `tweak_flage`) must be latched at `io.keyextend_req.fire`; CSR writes while busy must not redirect in-flight round-key writes, and `reg_tweak_round_keys` writes must be gated by `current === keyExpansion` so idle CSR writes with `key_init_req = 0` never corrupt `reg_tweak_round_keys(0)` or DRAM readback data.
3. **Liveness on Single-Beat Writes**: Single-beat (`len = 0`) full-strobe encrypted writes must release `AW` and forward the encrypted `W` beat without waiting on a non-existent partial-write read-modify-write.

```text
Expected invariants:
  SUBCLAIM-1  : random_vec_data shifts bits [126:0] -> [127:1]; consecutive mode=2 keys have full 128-bit entropy
  SUBCLAIM-3A : reg_tweak_round_keys[0] unchanged when KeyExtender is IDLE and key_init_req == 0; DRAM readback == PT2
  SUBCLAIM-3B : keyTable[1].rk[0..31] all populated; keyTable[2].encdec_mode remains 0 during mid-expansion CSR write
  SUBCLAIM-4  : len=0 full-strobe write emits out_aw_fires == 1 && out_w_fires == 1 without stalling on uncache_en
```

### Environment

- **Repository**: `OpenXiangShan/XiangShan`
- **Branch**: `kunminghu-v3`
- **HEAD**: `015c647a026c519a437c7c20937458a62647c5a0`
- **Config Reachability**: `top.CVMConfig(1)` -> `CVMCompile(HasMEMencryption=true, KeyIDBits=5, MemencPipes=4, HasDelayNoencryption=false)` -> `XSTop` -> `MemMisc` -> `AXI4MemEncrypt` (`0x3803_0000`)

### To Reproduce

Full-core bare-metal `.S` E2E PoC (`poc/` [poc.zip](https://github.com/user-attachments/files/36893441/poc.zip)):
1. `poc/poc.S` — Self-contained bare-metal RISC-V assembly program (`_start` at `0x80000000`): enables `mbmc.KEYIDEN=1, CMODE=1`, `menvcfg.PBMTE=1`, and Sv39 with uncached `PBMT=IO` aliases for `KeyID=0/1/2` DRAM; verifies two consecutive `mode=2` hardware random key generations both collapse to `0x0000...0001` via DRAM encryption/re-key decryption, and verifies idle `tweak_flage=1, key_init_req=0` corrupts `KeyID=2` DRAM decryption.
2. `poc/link.ld` — Linker script placing `_start` at `0x80000000`.
3. `poc/monitor_bug23.py` — `pywellen` FST waveform checker inspecting `TOP.SimTop.cpu.l_soc.nocMisc.axi4memencrpty.{memencrypt_csr,key_extender,waddr_q,write_machine}`.
4. `poc/run_poc.sh` — One-command compile, tight-window FST capture (`-b 10200 -e 13200`), architectural + FST verification, and temp waveform cleanup script (`exit 0` iff `BUG_REPRODUCED=true`).
5. `poc/reproduced.log` — Verbatim log captured on unmodified full-core `emu-cvm-fst`.
6. `poc/rtl_unit/` — Preserved module-level Verilator 5.054 harness on freshly elaborated `CVMConfig(1)` `AXI4MemEncrypt` (additionally reproducing Subclaim 3B mid-expansion hijack & Subclaim 4 `len=0` full-strobe deadlock).

Run full-core E2E PoC:

```bash
./run_poc.sh
```


### Additional context

#### Exact RTL Source Locations & Verbatim Excerpts

- `src/main/scala/device/MemEncrypt.scala:718-720`:
```scala
  when(io.randomio.random_req && io.randomio.random_val) {
    random_vec_data := Cat(random_vec_data(127,1), io.randomio.random_data)
  }
```
- `src/main/scala/system/SoC.scala:542-546`:
```scala
    if (HasMEMencryption) {
      val cnt = Counter(true.B, 8)._1
      axi4memencrpty.get.module.io.random_val := axi4memencrpty.get.module.io.random_req && cnt(2).asBool
      axi4memencrpty.get.module.io.random_data := cnt(0).asBool
    }
```
- `src/main/scala/device/MemEncrypt.scala:690-696, 886-905`:
```scala
  when(io.en && io.wmode && wmask_legal && (io.addr(11,3) === 0.U)) {
    key_id := io.wdata(4,0)
    mode := io.wdata(6,5)
    tweak_flage := io.wdata(7)
    key_init_req := io.wdata(63).asBool
  }
...
  val keyTable = Module(new KeyTable())
    keyTable.io.write_req.keyid := io.keyextend_req.bits.keyid
    keyTable.io.write_req.enc_mode := io.keyextend_req.bits.enc_mode
...
  when(io.keyextend_req.bits.tweak_flage) {
    reg_tweak_round_keys(reg_count_round) := data_after_round(31, 0)
    keyTable.io.write_req.keyid_valid := false.B
  }.otherwise {
    keyTable.io.write_req.keyid_valid := current
  }
```
- `src/main/scala/device/MemEncrypt.scala:1111-1113` & `src/main/scala/device/MemEncryptUtil.scala:782-795`:
```scala
      write_arb.io.in1.aw.valid := waddr_q.io.deq.valid && (waddr_q.io.deq.bits.len =/=0.U || write_machine.io.uncache_en)
      waddr_q.io.deq.ready := write_arb.io.in1.aw.ready && (waddr_q.io.deq.bits.len =/=0.U || write_machine.io.uncache_en)
```
```scala
  io.in1.w.ready := (aw_queue.io.enq.fire || !reg_idle) &&  used_w_choice && io.out.w.ready
  io.out.w.valid := (aw_queue.io.enq.fire || !reg_idle) && Mux(used_w_choice, io.in1.w.valid, io.in0.w.valid)
```

#### Recommended RTL Fix

1. Fix `MemEncrypt.scala:719` to `Cat(random_vec_data(126, 0), io.randomio.random_data)` and integrate a validated hardware entropy source (or reject `mode = 2` until one exists).
2. Snapshot the complete request (`key`, `keyid`, `enc_mode`, `tweak_flage`) on `io.keyextend_req.fire`, drive all 32 round writes strictly from the latched registers, reject/ignore CSR updates while `current === keyExpansion`, and gate `reg_tweak_round_keys` writes on `current === keyExpansion`.
3. For `len == 0` full-strobe encrypted writes, assert `uncache_en` (or release `waddr_q.deq`) once the full-strobe `W` beat is captured in `AXI4WriteMachine`, reserving the read-modify-write wait strictly for partial strobes.
