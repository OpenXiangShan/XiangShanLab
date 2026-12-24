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

A 32-bit instruction that starts at offset `0xffe` of a page fetched through the instruction-uncache path cannot be completed in one response. `InstrUncacheEntry` returns only its low halfword (the high halfword is replaced with zeros), sets `needResend`, and `Ifu` is expected to re-fetch the second halfword at the start of the next page and concatenate the two halves.

`Ifu` computes the `+ 2` re-fetch target for `uncacheNeedResend`, but it also decodes the zero-extended halfword as if it were a complete instruction and forwards the resulting branch attribute to `Ftq`:

- [`InstrUncacheEntry.scala#L126-L137`](https://github.com/OpenXiangShan/XiangShan/blob/3c75c53c90d86bcff671db46bfe981d3d2845c6f/src/main/scala/xiangshan/frontend/instruncache/InstrUncacheEntry.scala#L126-L137): when `reqReg.addr(2,1) == 2'b11`, `shiftedBusData` is `Cat(0.U(16.W), io.mmioGrant.bits.data(63, 48))`, so `respDataReg` holds the low halfword with the upper 16 bits zeroed.
- [`InstrUncacheEntry.scala#L106`](https://github.com/OpenXiangShan/XiangShan/blob/3c75c53c90d86bcff671db46bfe981d3d2845c6f/src/main/scala/xiangshan/frontend/instruncache/InstrUncacheEntry.scala#L106): `needResend` is set for that case (`crossPageBoundary && !respCorruptReg && !isRVC(respDataReg.asUInt)`).
- [`Ifu.scala#L490-L495`](https://github.com/OpenXiangShan/XiangShan/blob/3c75c53c90d86bcff671db46bfe981d3d2845c6f/src/main/scala/xiangshan/frontend/ifu/Ifu.scala#L490-L495): when `s2_prevEndIsHalfRviInfo.valid == 0`, `s2_uncacheData` is that zero-extended halfword.
- [`Ifu.scala#L656-L661`](https://github.com/OpenXiangShan/XiangShan/blob/3c75c53c90d86bcff671db46bfe981d3d2845c6f/src/main/scala/xiangshan/frontend/ifu/Ifu.scala#L656-L661) and [`#L706`](https://github.com/OpenXiangShan/XiangShan/blob/3c75c53c90d86bcff671db46bfe981d3d2845c6f/src/main/scala/xiangshan/frontend/ifu/Ifu.scala#L706): `uncacheTarget` gates on `uncacheNeedResend` (`startVAddr + 2.U`), whereas inside `when(s2_useUncacheFetch)` `uncacheFlushWb.bits.attribute := brAttribute` (`brAttribute = BranchAttribute.decode(inst)` at [`#L676-L677`](https://github.com/OpenXiangShan/XiangShan/blob/3c75c53c90d86bcff671db46bfe981d3d2845c6f/src/main/scala/xiangshan/frontend/ifu/Ifu.scala#L676-L677)) is not gated by `uncacheNeedResend`.

`BranchAttribute.decode` reads `rs` from `inst(19, 15)` ([`Bundles.scala#L124`](https://github.com/OpenXiangShan/XiangShan/blob/3c75c53c90d86bcff671db46bfe981d3d2845c6f/src/main/scala/xiangshan/frontend/bpu/Bundles.scala#L124)). For a zero-extended halfword, bits `[19:16]` are `0`, so `rs` becomes `{4'b0, inst[15]}`, i.e. `x0` or `x1`. For `JALR` with an odd `rs1` (any of `x1, x3, …, x31`) and `rd != x1`, `hasPop` is set ([`Bundles.scala#L131-L132`](https://github.com/OpenXiangShan/XiangShan/blob/3c75c53c90d86bcff671db46bfe981d3d2845c6f/src/main/scala/xiangshan/frontend/bpu/Bundles.scala#L131-L132)), yielding `BranchAttribute.Return`. `Ftq` then picks the return-stack top as the redirect target:

- [`IfuRedirectReceiver.scala#L36`](https://github.com/OpenXiangShan/XiangShan/blob/3c75c53c90d86bcff671db46bfe981d3d2845c6f/src/main/scala/xiangshan/frontend/ftq/IfuRedirectReceiver.scala#L36): `Mux(wbRedirect.bits.attribute.isReturn, specTopAddr, wbRedirect.bits.target)`.

So the `0x...(n+1)000` re-fetch target is replaced by the speculative RAS top. The second halfword is fetched from the wrong address and concatenated with the first half, so the backend executes a different instruction. In the full-core reproducer `jalr t1, 4(a1)` at `0x40000ffe` (`0x00458367`) is committed as `0x00008367` (`jalr t1, 0(ra)`) and jumps through `ra`.

#### Full-core `XSTop` observation

`repro_bug3.S` maps `0x40000000..0x40000fff` as a 4 KiB leaf with `PBMT=NC` and `0x40001000..0x40001fff` as a 4 KiB leaf with `PBMT=PMA`, places `0x00458367` (`jalr t1, 4(a1)`, `rs1 = a1` odd, `rd = t1`) at `0x40000ffe`, and pre-loads the RAS so the RAS-redirected target is deterministic. `a1 = 0x4000100c`, so the correct target is `0x40001010`.

| Variant | `Spike` | `XSTop` (`3c75c53c90`) (`xs_nc`) | Committed instruction at `0x40000ffe` |
|---|---|---|---|
| `repro_bug3` (`PBMT=NC`, odd `rs1`) | `PASS` (`rc=0`) | `FAIL`, `tohost=0x3` | `0x00008367` (`jalr t1, 0(ra)`), jumped to `ra` |
| `ctrl_pma` (`PBMT=PMA`, odd `rs1`) | `PASS` (`rc=0`) | `PASS`, `tohost=0x1` | correct |
| `ctrl_even_rs1` (`PBMT=NC`, `rs1 = a2`) | `PASS` (`rc=0`) | `PASS`, `tohost=0x1` | correct |

`ctrl_pma` shows that the mismatch requires the uncached fetch path, and `ctrl_even_rs1` shows that the misdecode depends on `inst[15]`.

### Expected behavior

`jalr t1, 4(a1)` at `0x40000ffe` should jump to `0x40001010` and write `t1 = 0x40001002`, on both `Spike` and `XSTop`. The re-fetch redirect target for a `needResend` response must be `0x...(n+1)000` and must not be influenced by a branch attribute decoded from an incomplete halfword.

### Environment

- Software: Ubuntu 22.04.5 LTS, gcc 11.4.0, OpenJDK 21, Verilator 5, `riscv64-unknown-elf-gcc` 10.2.0, Spike 1.1.1-dev
- Repo: `3c75c53c90d86bcff671db46bfe981d3d2845c6f` (`kunminghu-v3`, `DefaultConfig`, 1 core)
- Simulation setup (not `emu`/`difftest`/`TestHarness`):
  - Full-core run uses our own Verilator C++ AXI4 testbench around `XSTop` (topdown DPI stubbed, read-only commit/AXI monitors, and an unused DCache SRAM flip hook left disabled).
  - Module-level fix verification elaborates `Ifu` + `InstrCompact` + `PredChecker` + `IfuUncacheUnit` + `IBuffer` directly from `3c75c53c90d8` and drives their ports in Verilator.

### To Reproduce

Reproducer files (`repro_bug3.S`, `repro_bug3_ctrl_pma.S`, `repro_bug3_ctrl_even_rs1.S`, `repro.ld`, `xstop_3c75c53c90.log`, and `ifu-uncache-resend-attr-fix.patch`): https://gist.github.com/fireceW/df8955dd2c84940a0bc59cc8e354f407

Build the bare-metal test program:

```sh
riscv64-unknown-elf-gcc -march=rv64gc -mabi=lp64d -mno-relax -Wl,--no-relax \
  -nostdlib -nostartfiles -static -T repro.ld repro_bug3.S -o repro_bug3.elf
riscv64-unknown-elf-objcopy -O binary repro_bug3.elf repro_bug3.bin
```

Reference runs (custom testbench loads the binary and polls `tohost` at `0x8000f000`):

```sh
./xs_nc +bin=repro_bug3.bin +tohost=8000f000 +max_cycles=2000000
# Core  0's Commit SHA is: 3c75c53c90, dirty: 0
# TOHOST c=9211 value=0x3 (via committed store addr=8000f000 mask=ff)
# RESULT FAIL tohost=0x3 fail_code=1 cycles=9212 commits=54

./xs_nc +bin=repro_bug3_ctrl_pma.bin +tohost=8000f000 +max_cycles=2000000
# RESULT PASS tohost=0x1 fail_code=0 cycles=9145 commits=55

./xs_nc +bin=repro_bug3_ctrl_even_rs1.bin +tohost=8000f000 +max_cycles=2000000
# RESULT PASS tohost=0x1 fail_code=0 cycles=9211 commits=55

spike --isa=rv64gc_svpbmt --priv=msu -m0x80000000:0x400000 repro_bug3.elf
# exit status 0
```

With `+commit_trace`, the failing `XSTop` run at `3c75c53c90` shows:

```text
COMMIT c=9101 pc=0000000040000ffc instr=00000013
COMMIT c=9184 pc=0000000040000ffe instr=00008367
COMMIT c=9196 pc=00000000800000a0 instr=00300f13
TOHOST c=9211 value=0x3
```

`0x800000a0` is `bad_ra_landing` (the pre-loaded `ra`), which writes `3` to `tohost`.

### Additional context

- Minimal change verified in the standalone `Ifu` harness at `3c75c53c90d8` (ignore the half-instruction branch attribute while a `needResend` re-fetch is pending):

```diff
diff --git a/src/main/scala/xiangshan/frontend/ifu/Ifu.scala b/src/main/scala/xiangshan/frontend/ifu/Ifu.scala
--- a/src/main/scala/xiangshan/frontend/ifu/Ifu.scala
+++ b/src/main/scala/xiangshan/frontend/ifu/Ifu.scala
@@ -703,7 +703,7 @@ class Ifu(implicit p: Parameters) extends IfuModule
     io.toIBuffer.bits.enqEnable := Cat(0.U(FetchBlockInstNum.W), UIntToOH(s2_alignShiftNum))
 
     uncacheFlushWb.bits.isRVC     := uncacheIsRvc
-    uncacheFlushWb.bits.attribute := brAttribute
+    uncacheFlushWb.bits.attribute := Mux(uncacheNeedResend, BranchAttribute.None, brAttribute)
   }
```
