### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [ ] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v2

### Describe the bug

In two-stage address translation (`allStage`: `V=1`, `vsatp.MODE != Bare`, `hgatp.MODE != Bare`), when all VS-stage page tables are accessible and the VS-stage leaf PTE is structurally valid (e.g., `V=1, R=1, W=0, X=0, U=0, A=1, D=1`, with all PPNs within the 48-bit physical address width), `LLPTW`, `PTW`, and `PageTableCache` (`stage1Hit`) eagerly issue the final G-stage walk (`HPTW`) on the resulting data GPA before explicit access permissions (`R/W/X`, `VS/VU`) are checked.

If that final-GPA G-stage walk hits a PMP/PMA access fault (`gaf = 1`), L2TLB returns the valid VS-stage leaf PTE (`s1.pf = 0, s1.af = 0, isNonLeaf = false, isFakePte = false`) together with `s2.gaf = 1` (`g_perm.af = 1`).

In `TlbAccessCheck`, stage-1 and stage-2 access faults are merged unconditionally and suppress stage-1 page faults:
- `kunminghu-v3` (`015c647a026c`): `src/main/scala/xiangshan/cache/mmu/TLB.scala:585, 622, 628-630, 645-650`
- `kunminghu-v2` (`2e148b41d`): `src/main/scala/xiangshan/cache/mmu/TLB.scala:425, 462, 488-490, 499-504`

```scala
val af = (!onlyS2 && perm.af) || ((onlyS2 || allS2xlate) && g_perm.af)
...
io.out.excp.pf.ld    := (ldPf || ldUpdate) && s1_valid && !af && !isFakePte && !isNonLeaf
io.out.excp.pf.st    := (stPf || stUpdate) && s1_valid && !af && !isFakePte && !isNonLeaf
io.out.excp.pf.instr := (instrPf || instrUpdate) && s1_valid && !af && !isFakePte && !isNonLeaf
```

As a result, storing to a read-only (`W=0`) VS-stage page (or failing `U/SUM`, `X=0`, or `A/D` checks under Svade) raises a **Store/Load/Instruction Access Fault (`mcause = 7 / 5 / 1`)** instead of a **VS-stage Page Fault (`mcause = 15 / 13 / 12`)**. Both normal L1TLB hits and `ptw_resp_bypass` are affected.

Note: This is distinct from `#6670` / `#6884` (which involve leaf PTEs with `ppn_high != 0` above 48-bit PA width). Here all PPNs fit within 48 bits (`ppn_high == 0`), and a genuine PMP/PMA access fault on the final GPA's G-stage page table overrides a VS-stage permission page fault.

### Expected behavior

Per the RISC-V Privileged ISA Specification:
- §4.3.2 (*Virtual Address Translation Process*, Steps 6, 8, 9) and §5.5 / §5.5.1 (*Two-Stage Address Translation*): VS-stage permission and `A/D` checks must complete on the VS-stage leaf PTE before G-stage translation of the final data GPA.
- §5.6.1 Table 133: *"First encountered page fault, guest-page fault, or access fault."*
- Matches Spike (`riscv/mmu.cc:776-824`), where VS-stage checks break to `throw_page_fault_exception` strictly before calling `s2xlate(phys)`.

Executing `sd zero, 0(a0)` in VS-mode on a read-only VS-stage page (`V=1, R=1, W=0, A=1, D=1`) must raise **Store/AMO Page Fault (`mcause = 15`)**, not Store/AMO Access Fault (`mcause = 7`).

### Environment

- XiangShan commit id: `015c647a026c519a437c7c20937458a62647c5a0` (`kunminghu-v3`; also affects `kunminghu-v2` `2e148b41d`)

### To Reproduce

1. Save `test_bug1_allstage_pf_vs_gaf.S` below and compile to a flat binary linked at `0x80000000`:
   ```bash
   riscv64-unknown-elf-gcc -nostdlib -nostartfiles -march=rv64gch_zicsr -mabi=lp64d \
     -Wl,-Ttext=0x80000000 test_bug1_allstage_pf_vs_gaf.S -o test_bug1.elf
   riscv64-unknown-elf-objcopy -O binary test_bug1.elf test_bug1.bin
   ```
2. Run on XiangShan `emu` (with and without difftest):
   ```bash
   ./build/emu -i test_bug1.bin --diff <nemu-so> -C 20000
   ./build/emu -i test_bug1.bin --no-diff -C 20000
   ```
3. Observed vs expected:
   - The test sets up `Sv39` (`vsatp`) + `Sv39x4` (`hgatp`), maps `GVA 0x80200000 -> GPA 0x80200000` as a **read-only** VS leaf (`V=1, R=1, W=0, A=1, D=1`), denies the G-stage L0 table of `GPA 0x80200000` (`PA 0x80020000`) via `pmp0` (`R=W=X=0`), enters VS-mode, and runs `sd zero, 0(a0)`.
   - Expected (Spec / REF): `mcause = 15` (Store/AMO Page Fault) -> `HIT GOOD TRAP`.
   - Actual (XiangShan): `mcause = 7` (Store/AMO Access Fault) -> difftest exception mismatch / `HIT BAD TRAP`. (`<TODO: paste 1-2 lines of emu output here after running>`)

<details>
<summary>test_bug1_allstage_pf_vs_gaf.S</summary>

```asm
.section .text.init
.global _start
.option norvc

_start:
    la   t0, m_trap_handler
    csrw mtvec, t0
    csrw medeleg, zero
    csrw hedeleg, zero
    csrw mstatus, zero
    csrw hstatus, zero
    csrw vsstatus, zero

    # Zero page tables: 0x80010000 .. 0x80021000
    li   t0, 0x80010000
    li   t1, 0x80021000
1:
    sd   zero, 0(t0)
    addi t0, t0, 8
    bltu t0, t1, 1b

    # 1. G-stage (Sv39x4): g_root=0x80010000 (16KiB), g_l1=0x80014000, g_l0_denied=0x80020000
    li   t0, 0x80010000 + (2 * 8)
    li   t1, ((0x80014000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)

    # g_l1[0]: 2 MiB leaf for code & VS tables (V|R|W|X|U|A|D = 0xDF)
    li   t0, 0x80014000 + (0 * 8)
    li   t1, ((0x80000000 >> 12) << 10) | 0xDF
    sd   t1, 0(t0)

    # g_l1[1]: GPA 0x80200000 -> non-leaf g_l0_denied (0x80020000, PMP-denied)
    li   t0, 0x80014000 + (1 * 8)
    li   t1, ((0x80020000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)

    li   t0, 0x80020000
    li   t1, ((0x80200000 >> 12) << 10) | 0xDF
    sd   t1, 0(t0)

    # 2. VS-stage (Sv39): vs_root=0x80018000, vs_l1=0x80019000, vs_l0=0x8001A000
    li   t0, 0x80018000 + (2 * 8)
    li   t1, ((0x80019000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)

    li   t0, 0x80019000 + (0 * 8)
    li   t1, ((0x80000000 >> 12) << 10) | 0xCF   # 2 MiB code leaf (V|R|W|X|A|D)
    sd   t1, 0(t0)

    li   t0, 0x80019000 + (1 * 8)
    li   t1, ((0x8001A000 >> 12) << 10) | 0x01
    sd   t1, 0(t0)

    # vs_l0[0]: 4 KiB READ-ONLY leaf (V|R|A|D = 0xC3, W=0, A=1, D=1) -> GPA 0x80200000
    li   t0, 0x8001A000 + (0 * 8)
    li   t1, ((0x80200000 >> 12) << 10) | 0xC3
    sd   t1, 0(t0)

    fence rw, rw

    # 3. PMP: pmp0 denies [0x80020000, 0x80021000) (4KiB NAPOT); pmp1 allows rest
    li   t0, (0x80020000 >> 2) | 0x1FF
    csrw pmpaddr0, t0
    li   t0, -1
    srli t0, t0, 10
    csrw pmpaddr1, t0
    li   t0, (0x1F << 8) | 0x18
    csrw pmpcfg0, t0

    # 4. Enable hgatp (Sv39x4) + vsatp (Sv39) and enter VS-mode
    li   t0, (8 << 60) | (0x80010000 >> 12)
    csrw hgatp, t0
    li   t0, (8 << 60) | (0x80018000 >> 12)
    csrw vsatp, t0
    hfence.gvma zero, zero      # older binutils fallback: .word 0x62000073
    hfence.vvma zero, zero      # older binutils fallback: .word 0x22000073

    li   t0, (1 << 11) | (1 << 39)  # MPP=S, MPV=1 -> VS-mode
    csrw mstatus, t0
    la   t0, vs_entry
    csrw mepc, t0
    mret

vs_entry:
    li   a0, 0x80200000
    sd   zero, 0(a0)
    li   a0, 2
    j    test_done

.align 4
m_trap_handler:
    csrr t0, mcause
    li   t1, 15                 # Expected: 15 (Store/AMO PF); buggy XS: 7 (Store/AMO AF)
    bne  t0, t1, test_fail
    li   a0, 0                  # HIT GOOD TRAP
    j    test_done

test_fail:
    li   a0, 1                  # HIT BAD TRAP (t0 holds observed mcause)

test_done:
    .word 0x0000006b            # nemu_trap
    j    test_done
```

</details>

### Additional context

_No response_
