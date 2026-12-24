### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything relevant.
- [x] I have reproduced the issue using the latest commit on the target branch.
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.
- [x] (Optional) I plan to submit a PR to address this issue.

### Branch

kunminghu-v3

### Describe the bug

A `vfmv.f.s` (Vmove, `CertainLatency(0)`) and an earlier Vfmac uop (`vfmin.vv`, `CertainLatency(3)`) can both complete on **VFEX0** in the same cycle. With stock `DefaultConfig` at the current `kunminghu-v3` HEAD (`c0b1d3f90c`), a 26-instruction bare-metal program hits the stock assertion:

```
Assertion failed at .../build/rtl/VFEX0.sv:1006.
Core-0 instrCnt = 21, cycleCnt = 8,338
Assertion failed: VFEX0 produced multiple Exu outputs in one cycle
```

The run with NEMU difftest (`--diff`) stops at the same assertion and cycle. A control program that differs in one instruction (see "To Reproduce") runs 21,693 instructions to the 30,000-cycle limit with no assertion and no difftest mismatch.

**Why the slots collide.** VFEX0 is `Seq(VialuCfg, VimacCfg, VmoveCfg, VfcvtCfg, VfmacCfg)` behind one Exu output ([Parameters.scala#L476-L479](https://github.com/OpenXiangShan/XiangShan/blob/c0b1d3f90c9db39dabc14435ce7d97f99124b7aa/src/main/scala/xiangshan/Parameters.scala#L476-L479)). The vector issue queue reserves write-back slots in a separate `WbFuBusyTable` per destination register file, and both the reservation and the conflict check are gated by the uop's write enable for that file:

- Reservation: `fpWbFuBusyTableIn` uses `deqWen = out.deq.map(_.bits.fpWen)` and `vpWbFuBusyTableIn` uses `_.bits.vpWen` ([VecIssueQueue.scala#L495-L508](https://github.com/OpenXiangShan/XiangShan/blob/c0b1d3f90c9db39dabc14435ce7d97f99124b7aa/src/main/scala/xiangshan/backend/vector/VecIssueQueue.scala#L495-L508)); a slot is reserved only when `deqPort.valid && deqWen(deqIdx) && !isNonFixedLatFu` ([L847](https://github.com/OpenXiangShan/XiangShan/blob/c0b1d3f90c9db39dabc14435ce7d97f99124b7aa/src/main/scala/xiangshan/backend/vector/VecIssueQueue.scala#L847)).
- Check: an entry checks the FP table only when `entry.payload.fpWen`, and the VP table only when `entry.payload.vpWen` ([WbFuBusyTable.scala#L294-L299](https://github.com/OpenXiangShan/XiangShan/blob/c0b1d3f90c9db39dabc14435ce7d97f99124b7aa/src/main/scala/xiangshan/backend/vector/WbFuBusyTable.scala#L294-L299)).

`vfmin.vv` writes only the vector RF, so it reserves cycle t+3 only in the VP table. `vfmv.f.s` writes only the FP RF, so when it issues at t+3 with latency 0 it checks only the FP table, finds it free, and both uops leave VFEX0 in the same cycle. The Exu then merges the two outputs with `Mux1H` ([Exu.scala#L203-L212](https://github.com/OpenXiangShan/XiangShan/blob/c0b1d3f90c9db39dabc14435ce7d97f99124b7aa/src/main/scala/xiangshan/backend/vector/Exu.scala#L203-L212)), which ORs their fields when two selects are high.

**Effect (waveform).** I traced this on an instrumented build of an earlier commit (`18657f51`, `NoRobCompressionConfig`) where simulation continued past the assertion. At the collision cycle:

| | robIdx | pc | pdest | wen |
|---|---|---|---|---|
| Vfmac `vfmin.vv v11` | 26 | 0x80000050 | 58 | vecWen |
| Vmove `vfmv.f.s fa0` | 29 | 0x8000005c | 32 | fpWen |
| merged `out.uop` | 31 (26\|29) | | 58 (58\|32) | toFpRf.wen=1, toVpRf.wen=1 |

So the FP result (1.0) is written to preg 58 instead of 32, `fa0`'s preg is never written, and the write-back is reported for robIdx 31, so ROB entries 26 and 29 never receive theirs. The ROB then hangs at `headPC=0x80000050` ("No instruction of core 0 commits for 15000 cycles" under difftest). The HEAD `DefaultConfig` runs above abort at the assertion before that point. I can attach the full emu logs and the VCD window.

### Expected behavior

Two uops that share VFEX0's single output port should never be scheduled to write back in the same cycle, whichever register files they write. The program should execute in order. `vfmv.f.s fa0, v1` should set `fa0` = 1.0 ("The vfmv.f.s instruction copies a single SEW-wide element from index 0 of the source vector register to a destination scalar floating-point register", RISC-V unprivileged spec, Floating-Point Scalar Move Instructions). `vfmin.vv` should write `v11`, and execution should reach the final `j done` loop with no assertion or hang.

### Environment

- Hardware
  - Memory (GB): 251
  - Storage (GB): 597 (449 free)
- Software
  - Operating system: Rocky Linux 9.8 (Blue Onyx)
  - gcc version: gcc (GCC) 14.3.0
  - clang version: clang version 22.1.8
  - java version: openjdk version "17.0.6" 2023-01-17
  - mill version: 0.12.17 (`.mill-version`)
  - verilator version: Verilator 5.052 2026-09-05 rev v5.052
  - riscv toolchain: riscv64-unknown-elf-gcc (GCC) 13.2.0
- Repo
  - XiangShan commit id: `c0b1d3f90c9db39dabc14435ce7d97f99124b7aa` (dirty: 0)
  - difftest: `892856b5222782e722052648949732f5102e7f5c`
  - NEMU (ready-to-run `riscv64-nemu-interpreter-so`): ready-to-run `86874aec87c2528a17bb45de431bed7d4e9ab9ce` (`nemu-ci-workloads-20250913-19-g86874ae`)
- Build & Run
  - Build command: `make sim-verilog CONFIG=DefaultConfig JVM_XMX=40G -j64 && make -C difftest emu NUM_CORES=1 RTL_SUFFIX=sv OBJCACHE= OPT_FAST="-O3" -j64`
  - Run command: `./build/verilator-compile/emu --no-diff -C 30000 -i vfex0_collision.bin` and `./build/verilator-compile/emu -C 30000 -i vfex0_collision.bin --diff ready-to-run/riscv64-nemu-interpreter-so`

### To Reproduce

1. Build the emu as above (`DefaultConfig`).
2. Assemble the program below:
   ```
   riscv64-unknown-elf-gcc -march=rv64gcv -mabi=lp64d -nostdlib -Ttext=0x80000000 vfex0_collision.S -o vfex0_collision.elf
   riscv64-unknown-elf-objcopy -O binary vfex0_collision.elf vfex0_collision.bin
   ```
3. Run either command above. Result: `Assertion failed: VFEX0 produced multiple Exu outputs in one cycle` at cycleCnt 8,338, instrCnt 21.

**Control:** replace the `vfmv.f.s fa0, v1` line with `vfcvt.f.x.v v14, v13` (a vector-RF writer). This gives no assertion and runs to the 30,000-cycle limit (instrCnt 21,693) in both modes. The program ends in a `j done` loop, so hitting the cycle limit is the expected result there.

`vfex0_collision.S`:

```asm
# VFEX0 write-back collision: vfmin.vv (Vfmac) and vfmv.f.s (VMove)
# complete in the same cycle on VFEX0.
# Build: riscv64-unknown-elf-gcc -march=rv64gcv -mabi=lp64d -nostdlib \
#          -Ttext=0x80000000 vfex0_collision.S -o vfex0_collision.elf
#        riscv64-unknown-elf-objcopy -O binary vfex0_collision.elf vfex0_collision.bin
.option norelax
.option norvc
.section .text
.globl _start
_start:
  li   t0, 0x6000          # mstatus.FS = Dirty
  csrs mstatus, t0
  li   t0, 0x600           # mstatus.VS = Dirty
  csrs mstatus, t0
  la   a0, buf
  la   a1, out
  vsetvli t0, x0, e64, m1, tu, mu
  vl1re8.v v1, (a0)
  vl1re8.v v2, (a0)
  vl1re8.v v3, (a0)
  vl1re8.v v4, (a0)
  vfadd.vv  v5, v1, v2
  vfsub.vv  v6, v1, v2
  vfmul.vv  v7, v1, v2
  vfdiv.vv  v8, v1, v2
  vfmacc.vv v5, v1, v2
  vfsqrt.v  v9, v1
  vfsgnj.vv v10, v1, v2
  vfmin.vv  v11, v1, v2    # Vfmac, writes the vector RF
  vfmax.vv  v12, v1, v2
  vfcvt.x.f.v v13, v5
  vfmv.f.s  fa0, v1        # VMove, writes the FP RF
  vse64.v   v13, (a1)
done:
  j    done
  .balign 16
buf:
  .dword 0x3ff0000000000000  # 1.0
  .dword 0x4000000000000000  # 2.0
  .dword 0x3fe0000000000000  # 0.5
  .dword 0x4010000000000000  # 4.0
  .balign 16
out:
  .space 64
```

<details><summary>vfex0_collision.bin (208 bytes, sha256 1a1cd0c8823e7ab9b924339c27480c2bcfd916088894266508816c83356971ea), xxd</summary>

```
00000000: b7620000 73a00230 93020060 73a00230  .b..s..0...`s..0
00000010: 17050000 13050506 97050000 93858507  ................
00000020: d7728001 87008502 07018502 87018502  .r..............
00000030: 07028502 d7121102 5713110a d7131192  ........W.......
00000040: 57141182 d79220b2 d714104e 57151122  W..... ....NW.."
00000050: d7151112 5716111a d796504a 57151042  ....W.....PJW..B
00000060: a7f60502 6f000000 13000000 13000000  ....o...........
00000070: 00000000 0000f03f 00000000 00000040  .......?.......@
00000080: 00000000 0000e03f 00000000 00001040  .......?.......@
00000090: 00000000 00000000 00000000 00000000  ................
000000a0: 00000000 00000000 00000000 00000000  ................
000000b0: 00000000 00000000 00000000 00000000  ................
000000c0: 00000000 00000000 00000000 00000000  ................
```
Rebuild with `xxd -r`.
</details>

### Additional context

**Found by:** differential testing of generated programs against Spike, then minimized by hand.

**Related, but different:**
- #6647 / #6649: the same per-RF reservation gap in the scalar FP issue queue (an FP op on FEX0 that writes `x0`). It was fixed in `FltIssueQueue` by reserving on any valid deq: `deqWen = out.deq.map(x => x.valid), // TODO, merge FuBusyTable` ([FltIssueQueue.scala#L512](https://github.com/OpenXiangShan/XiangShan/blob/c0b1d3f90c9db39dabc14435ce7d97f99124b7aa/src/main/scala/xiangshan/backend/float/FltIssueQueue.scala#L512)). `VecIssueQueue` still gates every table on that table's wen.
- #6643: `vfmv.f.s` commits a wrong FP value because the FP write is dropped. There is no collision assertion and no hang there, so it looks like a different path.
- PR #6172: a private FP write-back port for VFEX0. It addresses contention between VFEX0 and other Exus on a shared FP port, not two FUs inside VFEX0 completing together.
- #6879: scalar fdiv/fsqrt busy-table tracking.

**Possible direction:** for an Exu with a single output (VFEX0 and any similar multi-FU vector Exu), reserve the slot in every busy table its FUs write on any valid fixed-latency deq, as `FltIssueQueue` L512 does. The alternative is to have the check consult all of the Exu's tables regardless of the entry's own wen.
