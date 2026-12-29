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

When Bitmap Check (`mbmc.BME = 1, mbmc.CMODE = 0`) is enabled, XiangShan caches per-page bitmap check results in **two** hardware structures:
1. `BitmapCache` (`BitmapCheck.scala:425`, 128-bit `bcv`), which explicitly clears `bcv := 0.U` when `csr.mbmc.BCLEAR === 1.U`:
   - `kunminghu-v3` (`b16357d26a84`): `src/main/scala/xiangshan/cache/mmu/BitmapCheck.scala:407, 518-519`
   - `kunminghu-v2` (`b9764a813920`): `src/main/scala/xiangshan/cache/mmu/BitmapCheck.scala:413, 521-522`
2. `PtwCache.l0BitmapReg` (`64 sets × 4 ways × 8 PTEs = 2,048 bits`), which records whether each cached L0 4 KiB leaf PTE has passed bitmap checking:
   - `kunminghu-v3`: `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:212, 551-554, 623-625, 1022`
   - `kunminghu-v2`: `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:212, 570-573, 643-645, 1032`

```scala
// PageTableCache.scala:551-554 (kunminghu-v3)
hit := Mux(bitmapEnable && (s2x_info =/= allStage || ishptw), ParallelOR(hitVec) && l0bitmapreg(hitWay)(pte_index) === 1.U, ParallelOR(hitVec))
when (bitmapEnable && (s2x_info =/= allStage || ishptw) && ParallelOR(hitVec) && l0bitmapreg(hitWay)(pte_index) === 0.U) {
  jmp_bitmap_check := true.B
}
```

Whenever `l0bitmapreg(hitWay)(pte_index) === 1.U`, an `L0` hit returns directly as a clean hit (`af = 0`) and **completely skips `BitmapCheck` and `BitmapCache`**.

However, **`PageTableCache.scala` never reads `mbmc.BCLEAR` and never clears `l0BitmapReg` when `mbmc.BCLEAR === 1.U`** — `l0BitmapReg` is only cleared per `(set, way)` upon a subsequent `l0Refill` (`PageTableCache.scala:1022`). Writing `mbmc` also only asserts `flushPipe` (`NewCSR.scala:1005`), not `isMmuFlush` (`Bundle.scala:547-550`), and does not invalidate `l0v`. (In addition, `BitmapCache`'s in-flight pipeline stages `stageDelay`/`stageResp` and `vVec_delay`/`hitVec` at `BitmapCheck.scala:443-476` are only flushed by `isMmuFlush`, not by `BCLEAR`.)

This creates a deterministic, race-free coherence bug whenever M-mode updates a physical page's bitmap bit from `0` (allowed) to `1` (disallowed, expecting Access Fault) and pulses `mbmc.BCLEAR = 1`:
1. **Case A (single VA across L1TLBs)**: S-mode first executes `ld VA_0` (`VA_0 -> PA_0`, `bitmap[PA_0] = 0`), populating `dtlb_ld` and setting `l0BitmapReg = 1` in `PtwCache.l0` while `dtlb_st` (and `itlb`) remain cold. M-mode then sets `bitmap[PA_0] = 1` and pulses `mbmc.BCLEAR = 1`. A subsequent S-mode `sd VA_0` (or instruction fetch from `VA_0`) misses `dtlb_st` (`itlb`), hits `PtwCache.l0` with stale `l0BitmapReg == 1`, skips `BitmapCheck` and the freshly cleared `BitmapCache`, and completes the write/fetch with **no Access Fault**.
2. **Case B (aliased VAs with targeted `SFENCE.VMA VA_0, x0`)**: Two virtual pages `VA_0` (L0 set 0) and `VA_1` (L0 set 1) both map to `PA_0` and are warmed into `PtwCache.l0` (`l0BitmapReg = 1`). M-mode sets `bitmap[PA_0] = 1`, pulses `mbmc.BCLEAR = 1`, and executes `SFENCE.VMA VA_0, x0`. Although L1TLB explicitly over-fences all VAs when `bitmap_enable = 1` (`TLBStorage.scala:168` on `kunminghu-v3`; `TLBStorage.scala:249` on `kunminghu-v2`), evicting both `VA_0` and `VA_1`, `PtwCache` only invalidates `VA_0`'s set (`PageTableCache.scala:1138`), leaving `VA_1` valid with stale `l0BitmapReg = 1`. A subsequent `ld VA_1` misses `dtlb_ld`, hits `PtwCache.l0`, and succeeds without raising Load Access Fault (`mcause = 5`).
3. **Case C (G-stage `onlyStage2` resident in `PtwCache.l0`)**: M-mode pulsing `mbmc.BCLEAR = 1` + host `SFENCE.VMA x0, x0` does not clear `l0h == onlyStage2` entries or `l0BitmapReg`, leaving stale bitmap-pass bits active for guest stage-2 lookups.

### Expected behavior

Per `MachineLevel.scala:571` (`BCLEAR`: *"Request clearing of bitmap state."*) and `BitmapCheck.scala:407, 518`:
- Pulsing `mbmc.BCLEAR = 1` must invalidate **all** cached bitmap check results, including `PtwCache.l0BitmapReg` (and in-flight `BitmapCache`/`bitmap_wakeup` state), not only `BitmapCache.bcv`.
- After updating `bitmap[PA_0]` from `0` to `1` and pulsing `mbmc.BCLEAR = 1`, any L1TLB miss (`sd VA_0` in Case A, `ld VA_1` in Case B) must miss `l0BitmapReg`, re-query the updated bitmap in memory, and raise Store/Load Access Fault (`mcause = 7 / 5`).

### Environment

- Repo
  - XiangShan commit id: `b16357d26a84653693ac83de5ba4e061e71f192e` (`kunminghu-v3`; also affects `kunminghu-v2` `b9764a813920`)

### To Reproduce


1. Save `test_bug2_l0bitmapreg_bclear.S` below and compile to a flat binary linked at `0x80000000`:
   ```bash
   riscv64-unknown-elf-gcc -nostdlib -nostartfiles -march=rv64gc_zicsr -mabi=lp64d \
     -Wl,-Ttext=0x80000000 test_bug2_l0bitmapreg_bclear.S -o test_bug2.elf
   riscv64-unknown-elf-objcopy -O binary test_bug2.elf test_bug2.bin
   ```
2. Run on XiangShan `emu` (`DefaultConfig`, where `HasBitmapCheck = true`):
   ```bash
   ./build/emu -i test_bug2.bin --no-diff -C 50000
   ```
3. What the test does:
   - Configures `mbmc (0xBC2)` with `BITMAP_BASE = 0x80100000`, `BME = 1`, `CMODE = 0` (`0x80100004`), and maps `VA_0 = 0x40000000` (L0 set 0) and `VA_1 = 0x40008000` (L0 set 1) to `PA_0 = 0x80040000`, plus control `VA_CTRL = 0x40010000 -> PA_CTRL = 0x80041000`.
   - Step 1 (S-mode, `bitmap[PA_0] = 0`): loads `VA_0` and `VA_1` (`ld` only) to warm `PtwCache.l0` sets 0 & 1 with `l0BitmapReg = 1` while leaving `dtlb_st` empty.
   - Step 2 (M-mode): sets bitmap bits for `PA_0` (bit 0) and `PA_CTRL` (bit 1) at `0x80110008` to `1`, executes `fence rw, rw`, and pulses `mbmc.BCLEAR = 1` (`csrs 0xBC2, 2`).
   - Step 3 (Control check): `ld VA_CTRL` raises `mcause = 5` (confirming `mbmc` and bitmap layout work as intended).
   - Step 4 (Case A): `sd` to `VA_0` misses `dtlb_st`, hits `PtwCache.l0` with stale `l0BitmapReg = 1`, and completes with **no Store Access Fault (`mcause = 7` expected)**!
   - Step 5 (Case B): M-mode executes `sfence.vma VA_0, x0` (evicting both `VA_0` and `VA_1` from L1TLB), returns to S-mode, and `ld VA_1` misses `dtlb_ld`, hits `PtwCache.l0` set 1 with stale `l0BitmapReg = 1`, and completes with **no Load Access Fault (`mcause = 5` expected)**!

<details>
<summary>test_bug2_l0bitmapreg_bclear.S</summary>

```asm
.section .text.init
.global _start
.option norvc

# Custom CSR mbmc = 0xBC2: BMA[63:6], KEYIDEN[3], BME[2], BCLEAR[1], CMODE[0]

_start:
    la   t0, m_trap_handler
    csrw mtvec, t0
    csrw medeleg, zero
    csrw mstatus, zero
    csrw mscratch, zero         # state: 0=init, 1=expect ecall1, 2=expect ctrl AF, 3=expect CaseA SAF, 4=expect ecall2, 5=expect CaseB LAF

    # Zero page tables & data: 0x80010000 .. 0x80042000
    li   t0, 0x80010000
    li   t1, 0x80042000
1:
    sd   zero, 0(t0)
    addi t0, t0, 8
    bltu t0, t1, 1b

    # Zero bitmap table: 0x80100000 .. 0x80120000 (covers PA 0x0 .. 0x8FFFFFFF)
    li   t0, 0x80100000
    li   t1, 0x80120000
2:
    sd   zero, 0(t0)
    addi t0, t0, 8
    bltu t0, t1, 2b

    # Payload data @ PA_0 = 0x80040000, PA_CTRL = 0x80041000
    li   t0, 0x80040000
    li   t1, 0xCAFEBABE12345678
    sd   t1, 0(t0)
    li   t0, 0x80041000
    li   t1, 0x5555666677778888
    sd   t1, 0(t0)

    # Sv39 root @ 0x80010000
    # root[2] -> l1_code @ 0x80011000; l1_code[0] = 2MiB leaf 0x80000000 (0xEF)
    li   t0, 0x80010000 + (2 * 8)
    li   t1, ((0x80011000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)
    li   t0, 0x80011000 + (0 * 8)
    li   t1, ((0x80000000 >> 12) << 10) | 0xEF
    sd   t1, 0(t0)

    # root[1] -> l1_data @ 0x80012000 -> l0_data @ 0x80013000
    li   t0, 0x80010000 + (1 * 8)
    li   t1, ((0x80012000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)
    li   t0, 0x80012000 + (0 * 8)
    li   t1, ((0x80013000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)
    # VA_0 = 0x40000000 (L0 set 0, idx 0) -> PA_0 = 0x80040000 (V|R|W|X|A|D = 0xCF)
    li   t0, 0x80013000 + (0 * 8)
    li   t1, ((0x80040000 >> 12) << 10) | 0xCF
    sd   t1, 0(t0)
    # VA_1 = 0x40008000 (L0 set 1, idx 0) -> PA_0 = 0x80040000 (V|R|W|X|A|D = 0xCF)
    li   t0, 0x80013000 + (8 * 8)
    li   t1, ((0x80040000 >> 12) << 10) | 0xCF
    sd   t1, 0(t0)
    # VA_CTRL = 0x40010000 (L0 set 2, idx 0) -> PA_CTRL = 0x80041000 (V|R|W|A|D = 0xC7)
    li   t0, 0x80013000 + (16 * 8)
    li   t1, ((0x80041000 >> 12) << 10) | 0xC7
    sd   t1, 0(t0)

    fence rw, rw

    # PMP: allow all memory RWX so bitmap reads pass PMP
    li   t0, -1
    srli t0, t0, 10
    csrw pmpaddr0, t0
    li   t0, 0x1F
    csrw pmpcfg0, t0

    # Enable mbmc: BMA = 0x80100000 >> 6, BME = 1, CMODE = 0 (write atomically before lock)
    li   t0, 0x80100004
    csrw 0xBC2, t0

    # Enter S-mode with Sv39
    li   t0, (8 << 60) | (0 << 44) | (0x80010000 >> 12)
    csrw satp, t0
    sfence.vma zero, zero

    li   t0, 1
    csrw mscratch, t0           # state 1: expect ecall1
    li   t0, (1 << 11)          # MPP = S
    csrw mstatus, t0
    la   t0, s_entry
    csrw mepc, t0
    mret

s_entry:
    li   s0, 0x40000000         # VA_0
    li   s1, 0x40008000         # VA_1
    li   s2, 0x40010000         # VA_CTRL

    # Step 1: Warm PtwCache.l0 sets 0 & 1 via loads only (dtlb_st stays cold)
    ld   t0, 0(s0)
    ld   t1, 0(s1)
    fence rw, rw

    # Step 2: Ask M-mode to set bitmap[PA_0]=1, bitmap[PA_CTRL]=1, and pulse BCLEAR=1
    ecall

    # Step 3 (Control): cold VA_CTRL MUST raise Load Access Fault (mcause = 5)
    ld   t2, 0(s2)

s_after_ctrl:
    # Step 4 (Case A): sd VA_0 misses dtlb_st, expected Store Access Fault (mcause = 7)
    li   t3, 0xDEADBEEF99999999
    sd   t3, 0(s0)              # Buggy XS: no fault! hits stale l0BitmapReg=1 in PtwCache.l0
    li   a0, 11                 # HIT BAD TRAP: Case A reproduced (sd VA_0 did not fault)
    j    test_done

s_after_caseA:
    # Step 5: Ask M-mode to run targeted `sfence.vma VA_0, x0` (evicts L1TLB VA_0 & VA_1)
    ecall

    # Case B: ld VA_1 misses dtlb_ld, expected Load Access Fault (mcause = 5)
    ld   t4, 0(s1)              # Buggy XS: no fault! hits stale l0BitmapReg=1 in PtwCache.l0 set 1
    li   a0, 12                 # HIT BAD TRAP: Case B reproduced (ld VA_1 did not fault)
    j    test_done

s_after_caseB:
    li   a0, 0                  # HIT GOOD TRAP: both Case A and Case B properly faulted
    j    test_done

.align 4
m_trap_handler:
    csrr t0, mcause
    csrr t1, mscratch

    li   t2, 1
    beq  t1, t2, handle_ecall1
    li   t2, 2
    beq  t1, t2, handle_ctrl_af
    li   t2, 3
    beq  t1, t2, handle_caseA_saf
    li   t2, 4
    beq  t1, t2, handle_ecall2
    li   t2, 5
    beq  t1, t2, handle_caseB_laf
    j    unexpected_trap

handle_ecall1:
    li   t2, 9                  # Supervisor ecall
    bne  t0, t2, unexpected_trap
    # PA_0 = 0x80040000 -> ppn=0x80040 -> word offset (0x80040>>6)<<3 = 0x10008, bit 0
    # PA_CTRL = 0x80041000 -> ppn=0x80041 -> word offset 0x10008, bit 1
    li   t3, 0x80110008
    li   t4, 3                  # set bits 0 and 1
    sd   t4, 0(t3)
    fence rw, rw
    li   t4, 2                  # BCLEAR = bit 1
    csrs 0xBC2, t4
    li   t2, 2
    csrw mscratch, t2           # next: expect ctrl LAF
    csrr t3, mepc
    addi t3, t3, 4
    csrw mepc, t3
    mret

handle_ctrl_af:
    li   t2, 5                  # Expected Load Access Fault on VA_CTRL
    bne  t0, t2, unexpected_trap
    li   t2, 3
    csrw mscratch, t2           # next: expect Case A SAF
    la   t3, s_after_ctrl
    csrw mepc, t3
    mret

handle_caseA_saf:
    li   t2, 7                  # Expected Store Access Fault on VA_0
    bne  t0, t2, unexpected_trap
    li   t2, 4
    csrw mscratch, t2           # next: expect ecall2
    la   t3, s_after_caseA
    csrw mepc, t3
    mret

handle_ecall2:
    li   t2, 9
    bne  t0, t2, unexpected_trap
    li   t3, 0x40000000         # VA_0
    sfence.vma t3, zero         # L1TLB over-fences VA_0 & VA_1; PtwCache keeps VA_1 set 1
    li   t2, 5
    csrw mscratch, t2           # next: expect Case B LAF
    csrr t3, mepc
    addi t3, t3, 4
    csrw mepc, t3
    mret

handle_caseB_laf:
    li   t2, 5                  # Expected Load Access Fault on VA_1
    bne  t0, t2, unexpected_trap
    la   t3, s_after_caseB
    csrw mepc, t3
    mret

unexpected_trap:
    li   a0, 99

test_done:
    .word 0x0000006b            # nemu_trap
    j    test_done
```

</details>

### Additional context

_No response_
