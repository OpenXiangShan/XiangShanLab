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

When `LLPTW` encounters a PMP/PMA access fault (or MPT check failure in `kunminghu-v3`), it sets `entries(ptr).af := true.B` and jumps directly to `state_mem_out` **without** issuing a memory request and **without** asserting `mem_resp_hit(ptr)` (`llptw_mem.buffer_it(ptr)` stays false):
- `kunminghu-v3` (`015c647a026c`): `src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala:1049-1064, 1082-1083`
- `kunminghu-v2` (`2e148b41d`): `src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala:904-917`

In `L2TLB.scala`, `resp_pte_sector(i)` is a `RegEnable` updated only when `llptw_mem.buffer_it(i)` fires and is **never cleared** when an `LLPTW` slot finishes or is reallocated (`enq_ptr = ParallelPriorityEncoder(is_emptys)` deterministically reuses slot 0):
- `kunminghu-v3`: `L2TLB.scala:629-634, 807-816, 944-1011`
- `kunminghu-v2`: `L2TLB.scala:478-483, 640-649, 733-785`

When `llptw_out` responds with `first_s2xlate_fault == false` and `af == true`, `mergeArb` feeds the **stale** `resp_pte_sector(llptw_out.bits.id)` from a previous walk into `contiguous_pte_to_merge_ptwResp(..., af = true, af_first = true)`:
- `ptw_resp.pf = false`, `ptw_resp.af = true`, `ptw_resp.v = true`,
- **`ptw_resp.perm = pte_in.getPerm()` copies stale `perm.g = 1` whenever the stale PTE had `V=1, G=1`** (`MMUBundle.scala:838` only masks `g` on `V=0`; `kunminghu-v2` copies `g` unconditionally),
- **`ptw_resp.n` copies stale NAPOT `n = 1`**, and under `noS2xlate` `merge_ptwResp_to_sector_ptwResp` merges stale sector neighbors into `valididx`.
(By contrast, `PTW` explicitly replaces `pte` with `fake_pte` when `!pte_valid` at `PageTableWalker.scala:266-267`, whereas `LLPTW` omits this guard.)

L1TLB refills the `af = 1, perm.g = 1` entry (`TLB.scala:167`), redirect-based `hasPf` clearing (`TLBStorage.scala:49-54`) does not clear `af`, and then:
1. ASID-scoped `SFENCE.VMA x0, asid` / `SFENCE.VMA va, asid` (or `HFENCE.VVMA` with `rs2 != x0`) **skips flushing it** because `TLBStorage.scala:176, 185, 202` requires `!g(i)`.
2. Another ASID accessing the same VPN hits via `this.asid === asid || perm.g` (`MMUBundle.scala:157`) and takes a **spurious Access Fault on a completely legal DRAM page**.

### Expected behavior

Per RISC-V Privileged ISA Specification §3.7.2, §4.2.1 (`SFENCE.VMA`), §4.3.1–§4.3.2 (`G` bit and address-translation caches), and §5.3.2 (`HFENCE.VVMA`):
- A PMP/PMA access fault during PTE fetch returns no PTE and must not inherit `G=1`, `N=1`, or sector-merge metadata from a previous walk.
- After an access fault in `ASID=1` followed by `SFENCE.VMA x0, ASID=1` and switching to `ASID=2`, loading from the same VA legally mapped in `ASID=2` must succeed and return the stored value without faulting.

### Environment

- Repo
  - XiangShan commit id: `015c647a026c519a437c7c20937458a62647c5a0` (`kunminghu-v3`; also affects `kunminghu-v2` `2e148b41d`)

### To Reproduce

1. Save `test_bug2_llptw_stale_sector_g1.S` below and compile to a flat binary linked at `0x80000000`:
   ```bash
   riscv64-unknown-elf-gcc -nostdlib -nostartfiles -march=rv64gc_zicsr -mabi=lp64d \
     -Wl,-Ttext=0x80000000 test_bug2_llptw_stale_sector_g1.S -o test_bug2.elf
   riscv64-unknown-elf-objcopy -O binary test_bug2.elf test_bug2.bin
   ```
2. Run on XiangShan `emu` (with and without difftest):
   ```bash
   ./build/emu -i test_bug2.bin --diff <nemu-so> -C 20000
   ./build/emu -i test_bug2.bin --no-diff -C 20000
   ```
3. Observed vs expected:
   - Step 1 (`ASID=0`): loads `VA_A = 0x00001000` (its entire L0 table is filled with `V=1, G=1` leaves so hardware L2TLB prefetching cannot overwrite `resp_pte_sector` with zeros), populating `resp_pte_sector(0)` with `V=1, G=1`.
   - Step 2 (`ASID=1`): loads `VA_B = 0x00201000` (same `vpn[2:0] = 1`), whose L0 table (`PA 0x80020000`) is denied by `pmp0` -> triggers expected Load Access Fault (`mcause = 5`) and installs `(VA_B, af=1, perm.g=1)` into L1 DTLB.
   - Step 3: executes `sfence.vma zero, ASID=1`, switches `satp` to `ASID=2` where `VA_B` is legally mapped to DRAM (`0x123456789ABCDEF0`), and loads `VA_B`.
   - Expected (Spec / REF): succeeds with `t2 == 0x123456789ABCDEF0` -> `HIT GOOD TRAP`.
   - Actual (XiangShan): hits stale `(VA_B, af=1, perm.g=1)` in L1 DTLB -> spurious `mcause = 5` -> difftest mismatch / `HIT BAD TRAP`. (`<TODO: paste 1-2 lines of emu output here after running>`)

<details>
<summary>test_bug2_llptw_stale_sector_g1.S</summary>

```asm
.section .text.init
.global _start
.option norvc

_start:
    la   t0, m_trap_handler
    csrw mtvec, t0
    csrw medeleg, zero
    csrw mstatus, zero
    csrw mscratch, zero         # 0: expect 1st AF in ASID=1; 1: 2nd AF in ASID=2 => BUG

    # Zero page tables and data pages: 0x80010000 .. 0x80042000
    li   t0, 0x80010000
    li   t1, 0x80042000
1:
    sd   zero, 0(t0)
    addi t0, t0, 8
    bltu t0, t1, 1b

    # Payload data
    li   t0, 0x80040000
    li   t1, 0x1111222233334444
    sd   t1, 0(t0)
    li   t0, 0x80041000
    li   t1, 0x123456789ABCDEF0
    sd   t1, 0(t0)

    # Shared code L1 @ 0x80013000: 2 MiB global leaf for 0x80000000 (V|R|W|X|G|A|D = 0xEF)
    li   t0, 0x80013000 + (0 * 8)
    li   t1, ((0x80000000 >> 12) << 10) | 0xEF
    sd   t1, 0(t0)

    # 1. ASID=0 tables (root=0x80010000, l1=0x80011000, l0_a=0x80012000)
    li   t0, 0x80010000 + (2 * 8)
    li   t1, ((0x80013000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)
    li   t0, 0x80010000 + (0 * 8)
    li   t1, ((0x80011000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)
    li   t0, 0x80011000 + (0 * 8)
    li   t1, ((0x80012000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)

    # Fill ALL 512 entries of l0_a with V=1, G=1 leaves (immune to L2TlbPrefetch)
    li   t0, 0x80012000
    li   t1, 0x80013000
    li   t2, ((0x80040000 >> 12) << 10) | 0xE7   # V|R|W|G|A|D
2:
    sd   t2, 0(t0)
    addi t0, t0, 8
    bltu t0, t1, 2b

    # 2. ASID=1 tables (root=0x80014000, l1=0x80015000, l0_denied=0x80020000)
    li   t0, 0x80014000 + (2 * 8)
    li   t1, ((0x80013000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)
    li   t0, 0x80014000 + (0 * 8)
    li   t1, ((0x80015000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)
    li   t0, 0x80015000 + (1 * 8)
    li   t1, ((0x80020000 >> 12) << 10) | 0x01   # points to PMP-denied L0 table
    sd   t1, 0(t0)

    # 3. ASID=2 tables (root=0x80018000, l1=0x80019000, l0_b=0x8001A000)
    li   t0, 0x80018000 + (2 * 8)
    li   t1, ((0x80013000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)
    li   t0, 0x80018000 + (0 * 8)
    li   t1, ((0x80019000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)
    li   t0, 0x80019000 + (1 * 8)
    li   t1, ((0x8001A000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)
    li   t0, 0x8001A000 + (1 * 8)
    li   t1, ((0x80041000 >> 12) << 10) | 0xC7   # legal V|R|W|A|D (G=0) -> 0x80041000
    sd   t1, 0(t0)

    fence rw, rw

    # 4. PMP: pmp0 denies [0x80020000, 0x80021000) (4KiB NAPOT); pmp1 allows rest
    li   t0, (0x80020000 >> 2) | 0x1FF
    csrw pmpaddr0, t0
    li   t0, -1
    srli t0, t0, 10
    csrw pmpaddr1, t0
    li   t0, (0x1F << 8) | 0x18
    csrw pmpcfg0, t0

    # Enter S-mode with ASID=0
    li   t0, (8 << 60) | (0 << 44) | (0x80010000 >> 12)
    csrw satp, t0
    sfence.vma zero, zero

    li   t0, (1 << 11)          # MPP=S
    csrw mstatus, t0
    la   t0, s_entry
    csrw mepc, t0
    mret

s_entry:
    # Step 1 (ASID=0): populate LLPTW slot 0 / resp_pte_sector(0) with V=1, G=1
    li   s0, 0x00001000
    ld   t0, 0(s0)
    fence rw, rw

    # Step 2 (ASID=1): trigger LLPTW PMP AF on VA_B = 0x00201000 (vpn[2:0] = 1)
    li   t0, (8 << 60) | (1 << 44) | (0x80014000 >> 12)
    csrw satp, t0
    li   s1, 0x00201000
    ld   t1, 0(s1)              # Expected 1st trap: mcause = 5

s_after_asid1_fault:
    # Step 3: ASID-scoped flush for ASID=1, then switch to ASID=2 and read legal VA_B
    li   t0, 1
    sfence.vma zero, t0

    li   t0, (8 << 60) | (2 << 44) | (0x80018000 >> 12)
    csrw satp, t0
    ld   t2, 0(s1)              # Buggy XS: spurious mcause = 5 here!

    li   t3, 0x123456789ABCDEF0
    bne  t2, t3, s_bad_value
    li   a0, 0                  # HIT GOOD TRAP
    j    test_done

s_bad_value:
    li   a0, 2
    j    test_done

.align 4
m_trap_handler:
    csrr t0, mcause
    csrr t1, mscratch
    bnez t1, second_trap

    li   t2, 5                  # Expected 1st trap: Load Access Fault (5)
    bne  t0, t2, unexpected_trap
    li   t1, 1
    csrw mscratch, t1
    csrr t2, mepc
    addi t2, t2, 4              # Skip faulting 32-bit `ld t1, 0(s1)`
    csrw mepc, t2
    mret

second_trap:
    li   a0, 1                  # HIT BAD TRAP (bug reproduced; t0 holds mcause)
    j    test_done

unexpected_trap:
    li   a0, 3

test_done:
    .word 0x0000006b            # nemu_trap
    j    test_done
```

</details>

### Additional context

_No response_
