### Before start

- [x] I have read the RISC-V ISA Manual and XiangShan Documents, and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything relevant.
- [x] I have reproduced the issue using the latest commit on the default branch.
- [x] If this report was generated with AI assistance, I have verified the correctness of its content.

### Branch

kunminghu-v3

### Describe the bug

Two-stage translation (vsatp Sv39, hgatp Sv39x4); the G-stage leaf for the data page has no W. In VS-mode, a straight run of `sw a6, 61(sp)` (bytes `0x...3d`–`0x...40`, crossing a 16-byte boundary) should take one store guest-page fault per store. With 1–10 stores, it does. With 11 or more, the core stops committing at the first store: no trap, nothing commits for the rest of the run (60,000 cycles).

Probes on the store DTLB and the two STA issue queues show a livelock (N = 16, first store is ROB 23, ROB head = 23 the whole time):

- A split store uses its store pipeline for two cycles: the head in S0, then the unaligned tail injected into S0 the next cycle. The tail has priority over the issue queue ([NewStoreUnit.scala L63-L81](https://github.com/OpenXiangShan/XiangShan/blob/3b3f15c9/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala#L63-L81), [L209](https://github.com/OpenXiangShan/XiangShan/blob/3b3f15c9/src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala#L209)), so a store issued into a tail cycle is rejected and goes back to the issue queue.
- The issue queue does pick ROB 23 and ROB 24 by age, every 4 cycles, but each time they arrive in a tail cycle and are rejected. ROB 25–28 arrive in the free cycles. Over 3,200 cycles, ROB 23 reached the DTLB once (at the start), ROB 24 never, ROB 25–28 about 790 times each.
- ROB 25–28 get `miss = 1` with a G-stage fault every time. The DTLB lets only the request at `robPendingPtr` fetch the GPA; others replay ([TLB.scala L160-L161](https://github.com/OpenXiangShan/XiangShan/blob/3b3f15c9/src/main/scala/xiangshan/cache/mmu/TLB.scala#L160-L161), [L240-L254](https://github.com/OpenXiangShan/XiangShan/blob/3b3f15c9/src/main/scala/xiangshan/cache/mmu/TLB.scala#L240-L254)). `need_gpa` stays 0 for the whole run. So the younger stores never finish, the pattern never changes, and the ROB head never gets its GPA.

Excerpt from the STA0 issue queue and the store DTLB (an issue-queue pick reaches the DTLB 3 cycles later):

```
c=8840 IQ select ROB 23
c=8842 IQ select ROB 24
c=8843 DTLB REQ va=..80040 ROB 28 (tail)   -> ROB 23 rejected
c=8843 IQ select ROB 25
c=8844 IQ select ROB 23
c=8845 DTLB REQ va=..80040 ROB 26 (tail)   -> ROB 24 rejected
c=8846 DTLB REQ va=..8003d ROB 25 (head)   miss=1 gpf=1, need_gpa=0
c=8847 DTLB REQ va=..80040 ROB 25 (tail)   -> ROB 23 rejected
```

Variations (16 accesses each):

| Change | Result |
|---|---|
| aligned `sw a6, 60(sp)` | 16 faults, OK |
| misaligned inside 16 B, `sw a6, 57(sp)` | 16 faults, OK |
| `sd a6, 59(sp)`, `sh a6, 63(sp)` | hang |
| `lw a7, 61(sp)` (no fault) | OK |
| G-stage leaf with W | OK |
| G-stage entry invalid (2 MiB, V = 0) instead of no W | hang |
| VS-stage fault instead (VS leaf without W, G with W) | 16 faults, OK |
| vsatp Bare (G-stage only) | 16 faults, OK |
| M-mode with MPRV = 1, MPV = 1, MPP = S | hang |
| a 20-iteration delay loop in front of the stores | 16 faults, OK (N = 32 also OK) |

Interrupts do not break the hang. The CLINT machine timer is armed before the `mret` (mie.MTIE = 1; M-level interrupts are taken from VS-mode regardless of mstatus.MIE). With N = 4 and a 20000-iteration delay loop, the interrupt is taken at cycle 12686. With N = 16 and no delay loop, it is never taken and nothing commits up to cycle 60000.

### Expected behavior

Each store raises a store/AMO guest-page fault (mcause 23); the test ends with 16 faults (Spike: 16).

### Environment

- Intel Xeon Platinum 8163, Ubuntu 22.04.5, gcc 11.4.0, OpenJDK 21, Verilator 5; test program built with riscv64-unknown-elf-gcc 10.2.0
- XiangShan commit: `120f25407b`, DefaultConfig, 1 core. The files involved are unchanged at the current HEAD `3b3f15c9`.
- Not emu/difftest: our own Verilator testbench around `XSTop`. The build stubs the topdown DPI and adds simulation monitors and an inert ECC-injection hook to the generated RTL. The DTLB/issue-queue probes are read-only `bind` modules.

### To Reproduce

`gpf_xline_hang.S` is bare metal. M-mode sets up the page tables above, `mret`s to VS-mode, and the guest runs `NSTORES` copies of `sw a6, 61(sp)` and then `ecall`. The M-mode handler counts each mcause-23 trap, skips the store, and returns to VS-mode. tohost = (faults << 1) | 1. Options: `-DGL1=1` (invalid G-stage entry), `-DTIMER=n` (arm the machine timer), `-DDELAY=n` (delay loop before the stores).

```
riscv64-unknown-elf-gcc -march=rv64gc -mabi=lp64d -nostdlib -nostartfiles -static -T link.ld -DNSTORES=16 gpf_xline_hang.S -o n16.elf
spike --isa=rv64imafdch_zicsr_zifencei_zba_zbb_zbc_zbs_zicond_zcb_zicclsm_svnapot_svpbmt_smrnmi_smdbltrp --priv=msu -m0x80000000:0x400000 n16.elf
```

| NSTORES | Spike faults | XiangShan |
|---|---|---|
| 1, 4, 8, 9, 10 | N | N faults |
| 11, 12, 13, 14, 15, 16, 32, 64 | N | hang, no commit after the `mret` |

Files (test program, linker script, probe modules): https://gist.github.com/ttkxclr/36e1087ce0033c71359a698246bdd368

### Additional context

This report was prepared with AI assistance (Claude Opus 5.5).
