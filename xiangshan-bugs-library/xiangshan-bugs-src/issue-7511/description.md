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

In `NewCSR.scala`, the translation-context change pulses sent to the MMU only check whether `ASID` (or `VMID`) changed, ignoring changes to `MODE` or `PPN` under the same `ASID`/`VMID`:
- `kunminghu-v3` (`b16357d26a84`): `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:1653-1655`
- `kunminghu-v2` (`b9764a813920`): `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:1459-1461`

```scala
io.tlb.satpASIDChanged  := GatedValidRegNext(satp.w.wen  && satp .regOut.ASID =/=  satp.w.wdataFields.ASID)
io.tlb.vsatpASIDChanged := GatedValidRegNext(vsatp.w.wen && vsatp.regOut.ASID =/= vsatp.w.wdataFields.ASID)
io.tlb.hgatpVMIDChanged := GatedValidRegNext(hgatp.w.wen && hgatp.regOut.VMID =/= hgatp.w.wdataFields.VMID)
```

These pulses directly drive `tlb.satp.changed`, `tlb.vsatp.changed`, and `tlb.hgatp.changed` (`src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala:285-293` on `kunminghu-v3`; `CSR.scala:272-280` on `kunminghu-v2`), which in turn feed `TlbCsrBundle.isMmuFlush` (`src/main/scala/xiangshan/Bundle.scala:547-550`):

```scala
def isMmuFlush(sfence: SfenceBundle): Bool = {
  sfence.valid || satp.changed || vsatp.changed || hgatp.changed ||
    priv.virtChanged || (if (HasMptCheck) mmpt.changed else false.B)
}
```

Although writing `satp`/`vsatp`/`hgatp` asserts backend `flushPipe` (`NewCSR.scala:1005, 1053`), it does **not** assert `isMmuFlush` when `ASID`/`VMID` is unchanged. Consequently, in-flight or queued translation requests in `PTWFilter`, `L2TlbMissQueue`, `PtwCache`, `PTW`, `LLPTW`, and `HPTW` are **not cancelled**.

Consider a legal `Sv39 → Bare → Sv39` sequence under the same `ASID = 0` with unmodified page tables:
1. While `satp = {MODE=Sv39, ASID=0, PPN=PT_ROOT}`, a speculative or queued DTLB miss for a cold `VA_T` enters `PTWFilter` → `L2TlbMissQueue`.
2. S-mode executes `csrw satp, zero` (`MODE=Bare, ASID=0, PPN=0`). Because `ASID` remains `0`, `satpASIDChanged == 0` and `isMmuFlush == 0`, so `VA_T` stays live in `L2TlbMissQueue` / `PTWFilter`.
3. `VA_T` enters `PTW` (`PageTableWalker.scala:365-383` on `kunminghu-v3`; `PageTableWalker.scala:348-365` on `kunminghu-v2`). Since `current_mode` is `Bare (0) != Sv48`, `PTW` enters the `.otherwise` branch, sets `level := 2.U` (1 GiB), `af_level := 2.U`, and samples `ppn := current_satp.ppn` (`0.U`).
4. `PTW` computes `l2addr := MakeAddr(0.U, getVpnn(VA_T, 2))` (`PA 0x0 + VPN[26:18]*8`, `PageTableWalker.scala:208-215`), which fails PMP/PMA checking (`accessFault = true` at `af_level = 2`).
5. Because `isMmuFlush == 0`, `PTW` returns a **1 GiB (`level = 2`), `af = 1`, `asid = 0`, `s2xlate = noS2xlate`** response to `PTWFilter`, which refills `dtlb_ld`. Redirect-based `hasPf` clearing (`TLBStorage.scala:49-54`) only clears `pf`, not `af`, so the 1 GiB `af = 1` entry remains resident in `dtlb_ld`.
6. S-mode restores the original unmodified `satp = {MODE=Sv39, ASID=0, PPN=PT_ROOT}` (no `SFENCE.VMA` required when page tables were never modified). A subsequent demand load to any legal page `VA_VALID` inside the same 1 GiB range hits the stale 1 GiB `af = 1` entry and raises a **spurious Load Access Fault (`mcause = 5`)**.

The exact same missing-flush condition affects `vsatp` (same-ASID `MODE`/`PPN` changes, e.g. `Sv39 → Bare → Sv39` or `Sv48 ↔ Sv39`) and `hgatp` (same-VMID `MODE`/`PPN` changes).

### Expected behavior

Per the RISC-V Privileged ISA Specification (§4.1.11 `satp`, §4.2.1 `SFENCE.VMA`, §4.3.2):
- Switching `satp` from `Sv39` to `Bare` (`satp = 0`) and back to the same unmodified `Sv39` page table (without modifying any PTEs) does not require `SFENCE.VMA`.
- The processor must not perform page-table walks against `satp.PPN = 0` while in `Bare` mode or install fault entries produced under `Bare` into the L1TLB.
- After restoring `satp`, loading from a legally mapped page `VA_VALID` must succeed and return its DRAM value without faulting.

### Environment

- Repo
  - XiangShan commit id: `b16357d26a84653693ac83de5ba4e061e71f192e` (`kunminghu-v3`; also affects `kunminghu-v2` `b9764a813920`)

### To Reproduce

1. Save `test_bug1_satp_same_asid_mode_flush.S` below and compile to a flat binary linked at `0x80000000`:
   ```bash
   riscv64-unknown-elf-gcc -nostdlib -nostartfiles -march=rv64gc_zicsr -mabi=lp64d \
     -Wl,-Ttext=0x80000000 test_bug1_satp_same_asid_mode_flush.S -o test_bug1.elf
   riscv64-unknown-elf-objcopy -O binary test_bug1.elf test_bug1.bin
   ```
2. Run on XiangShan `emu` (`DefaultConfig`):
   ```bash
   ./build/emu -i test_bug1.bin --no-diff -C 50000
   ```
3. What the test does:
   - Maps `0x80000000` (code, 2 MiB leaf), `VA_BLOCKER = 0x00000000` (2 MiB leaf), and `VA_T = 0x40000000`, `VA_VALID = 0x40001000` (4 KiB leaves -> `0x80040000` / `0x80041000`, storing `0x1122334455667788`) in a single unmodified Sv39 page table (`ASID = 0`).
   - Configures `pmp0` to deny `[0x0, 0x1000)` and `pmp1` to allow all remaining memory (making any walk against `satp.PPN = 0` raise PMP `accessFault`).
   - Trains a conditional branch to fall through to speculative loads, then mispredicts onto cold `VA_BLOCKER` + `VA_T` right before jumping to `csrw satp, zero` (`Bare`, `ASID = 0`).
   - Waits for the un-flushed walk to settle, restores the identical `Sv39` `satp` (no `sfence.vma`), and loads `VA_VALID = 0x40001000`.
   - Expected (Spec): `ld` succeeds with `0x1122334455667788` -> `a0 = 0` (`HIT GOOD TRAP`).
   - Buggy RTL: hits stale 1 GiB `af = 1` entry in `dtlb_ld` -> spurious `mcause = 5` -> `a0 = 1` (`HIT BAD TRAP`).

<details>
<summary>test_bug1_satp_same_asid_mode_flush.S</summary>

```asm
.section .text.init
.global _start
.option norvc

_start:
    la   t0, m_trap_handler
    csrw mtvec, t0
    csrw medeleg, zero
    csrw mstatus, zero

    # Zero page tables and data pages: 0x80010000 .. 0x80042000
    li   t0, 0x80010000
    li   t1, 0x80042000
1:
    sd   zero, 0(t0)
    addi t0, t0, 8
    bltu t0, t1, 1b

    # Payload data
    li   t0, 0x80040000
    li   t1, 0xAAAABBBBCCCCDDDD
    sd   t1, 0(t0)
    li   t0, 0x80041000
    li   t1, 0x1122334455667788
    sd   t1, 0(t0)

    # Sv39 root @ 0x80010000
    # root[2] (0x80000000 1GiB) -> l1_code @ 0x80011000
    li   t0, 0x80010000 + (2 * 8)
    li   t1, ((0x80011000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)
    # l1_code[0] -> 2MiB leaf for 0x80000000 (V|R|W|X|G|A|D = 0xEF)
    li   t0, 0x80011000 + (0 * 8)
    li   t1, ((0x80000000 >> 12) << 10) | 0xEF
    sd   t1, 0(t0)

    # root[1] (0x40000000 1GiB) -> l1_target @ 0x80012000 -> l0_target @ 0x80013000
    li   t0, 0x80010000 + (1 * 8)
    li   t1, ((0x80012000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)
    li   t0, 0x80012000 + (0 * 8)
    li   t1, ((0x80013000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)
    # VA_T = 0x40000000 -> 0x80040000 (V|R|W|A|D = 0xC7)
    li   t0, 0x80013000 + (0 * 8)
    li   t1, ((0x80040000 >> 12) << 10) | 0xC7
    sd   t1, 0(t0)
    # VA_VALID = 0x40001000 -> 0x80041000 (V|R|W|A|D = 0xC7)
    li   t0, 0x80013000 + (1 * 8)
    li   t1, ((0x80041000 >> 12) << 10) | 0xC7
    sd   t1, 0(t0)

    # root[0] (0x00000000 1GiB) -> l1_blocker @ 0x80014000 (2MiB leaf -> 0x80040000)
    li   t0, 0x80010000 + (0 * 8)
    li   t1, ((0x80014000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)
    li   t0, 0x80014000 + (0 * 8)
    li   t1, ((0x80040000 >> 12) << 10) | 0xC7
    sd   t1, 0(t0)

    fence rw, rw

    # PMP: pmp0 denies [0x0, 0x1000) (4KiB NAPOT); pmp1 allows rest
    li   t0, 0x1FF
    csrw pmpaddr0, t0
    li   t0, -1
    srli t0, t0, 10
    csrw pmpaddr1, t0
    li   t0, (0x1F << 8) | 0x18
    csrw pmpcfg0, t0

    # Enter S-mode with Sv39, ASID = 0
    li   s2, (8 << 60) | (0 << 44) | (0x80010000 >> 12)
    csrw satp, s2
    sfence.vma zero, zero

    li   t0, (1 << 11)          # MPP = S
    csrw mstatus, t0
    la   t0, s_entry
    csrw mepc, t0
    mret

s_entry:
    li   s3, 0x40001000         # VA_VALID (never touched before restore)
    li   s4, 0x80000000         # warm addr during branch training
    li   s5, 0x80000000         # warm addr during branch training
    li   s6, 32                 # 32 iterations: 0..30 not-taken, 31 taken (mispredicted)
    li   s7, 0

train_loop:
    addi s7, s7, 1
    li   t0, 0
    bne  s7, s6, 2f
    # Final iteration: switch pointers to cold VA_BLOCKER & VA_T, delay branch resolution
    li   s5, 0x00000000         # VA_BLOCKER (occupies PTW)
    li   s4, 0x40000000         # VA_T (queued in L2TlbMissQueue)
    li   t1, 1000003
    li   t2, 7
    divu t1, t1, t2
    divu t1, t1, t2
    divu t1, t1, t2
    divu t1, t1, t2
    sltu t0, zero, t1           # t0 = 1 (taken -> jumps to skip_spec)
2:
    bnez t0, skip_spec
    ld   t5, 0(s5)              # Speculatively issued on final mispredicted iteration
    ld   t6, 0(s4)              # Queues VA_T walk right before redirect
    j    train_loop

skip_spec:
    # Switch Sv39 -> Bare with SAME ASID = 0 (satpASIDChanged == 0 -> no isMmuFlush!)
    csrw satp, zero

    # Wait for un-flushed VA_T walk to hit PMP AF on PA 0x0+8 and refill 1GiB af=1 entry
    li   t0, 80
3:
    addi t0, t0, -1
    bnez t0, 3b

    # Restore exact same Sv39 satp (same ASID = 0, unmodified page tables, no SFENCE.VMA needed)
    csrw satp, s2

    # Demand load to VA_VALID in same 1GiB range
    ld   t2, 0(s3)              # Buggy XS: spurious Load Access Fault (mcause = 5)
    li   t3, 0x1122334455667788
    bne  t2, t3, s_bad_value
    li   a0, 0                  # HIT GOOD TRAP
    j    test_done

s_bad_value:
    li   a0, 2
    j    test_done

.align 4
m_trap_handler:
    csrr t0, mcause
    li   a0, 1                  # HIT BAD TRAP (bug reproduced; t0 = mcause, mtval = VA_VALID)

test_done:
    .word 0x0000006b            # nemu_trap
    j    test_done
```

</details>

### Additional context

_No response_
