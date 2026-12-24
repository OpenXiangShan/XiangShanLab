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

In `kunminghu-v3`, when a page table walk encounters a `V=1` PTE that triggers a page fault (for example, a misaligned superpage, a non-leaf PTE at level 0, or an invalid `R=0, W=1` permission encoding), the faulting response is refilled into L1 `TLBFA` (and L2 `PageTableCache`) while preserving its `G=1` attribute:

1. **Global bit is not masked on faulting PTEs:**
   - `src/main/scala/xiangshan/cache/mmu/MMUBundle.scala:840-850` (`PteBundle.getPerm()`):
     ```scala
     pm.g := perm.g && perm.v
     ```
     Only `perm.v` is checked; a `V=1` faulting PTE still propagates `g = 1`.
   - `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:1009, 1048`:
     `l0g` and `spg` similarly use `pte.perm.g && pte.perm.v` without checking whether the PTE is faulting.
2. **Lookup and ASID-scoped invalidation honor `perm.g` regardless of `perm.pf`:**
   - `src/main/scala/xiangshan/cache/mmu/MMUBundle.scala:155-157`: L1 lookup matches ASID via `this.asid === asid || perm.g`.
   - `src/main/scala/xiangshan/cache/mmu/TLBStorage.scala:122-146`: ASID-scoped `SFENCE.VMA` (`rs2 != x0`) skips entries with `g(i) == 1`.

**Impact:**
An entry that records a page fault (`perm.pf = 1`) ends up marked global (`perm.g = 1`) in L1 `TLBFA` and L2 `PageTableCache`, with no subsequent refresh/clear mechanism on `kunminghu-v3`. This leads to repeated spurious page faults in both same-ASID and cross-ASID scenarios:

1. **Same-ASID persistence after ASID-scoped `SFENCE.VMA`:** After `ASID 1` faults on a `V=1, G=1` faulting PTE, repairing the PTE to a valid entry and issuing an ASID-scoped `SFENCE.VMA` (`rs2 != x0`, e.g. `SFENCE.VMA x0, asid1`) fails to evict the cached fault entry because `g = 1`. Retrying the load keeps triggering the same page fault until a global `SFENCE.VMA` (`rs2 = x0`) is executed or the entry is evicted.
2. **Cross-ASID fault poisoning:** Switching `satp` to an unrelated `ASID 2` whose own page table maps the same VA as a valid, non-global (`G=0`) page still hits the cached `G=1, PF=1` entry and repeatedly raises a spurious page fault (with no way for an `ASID 2`-scoped `SFENCE.VMA` to clear it). For a misaligned 2 MiB superpage (`level = 1`), a single faulting entry poisons the entire 2 MiB VA range across other ASIDs.

*(Note: `kunminghu-v2` shares the same underlying `G`-bit propagation logic, though it is masked by default because `smblockctl[32]` (`PF_REFRESH_ENABLE=1`) clears faulting entries from L1 TLB on redirect; disabling `PF_REFRESH_ENABLE` exposes the same behavior on `kunminghu-v2`. In `kunminghu-v3`, `TLBStorage.scala` does not use `pfClear`/`PF_REFRESH_ENABLE`, so the issue occurs directly under `DefaultConfig` without touching any custom CSR.)*

**Minimal observed behavior (`kunminghu-v3 @ 9a65d57ba`, `DefaultConfig`, Sv39, S-mode, zero custom CSR accesses):**
1. Under `ASID 1`, a load accesses a VA backed by a misaligned 2 MiB superpage PTE (`level = 1`, `V=1, R=1, A=1, W=0, X=0, G=1, PPN[0] = 1`) and takes the expected Load Page Fault (`mcause = 13`).
   - Waveform shows L2 `PageTableCache` setting `spv = 1, spg = 1` (`sp_v = 0`) and L1 `TLBFA` refilling `v = 1, perm_g = 1, perm_pf = 1, level = 1, asid = 1`.
2. Next, in either follow-up scenario:
   - **Same-ASID repair + `SFENCE.VMA x0, asid1`**: `ASID 1` replaces the faulting PTE with a valid 4 KiB leaf (`G=0`) and executes `SFENCE.VMA x0, asid1`; retrying the load still hits the retained `G=1, PF=1` entry and raises `mcause = 13` repeatedly until `SFENCE.VMA x0, x0` is executed.
   - **ASID switch without `SFENCE.VMA`**: switching `satp` to `ASID 2` (whose own page table maps the same VA to a valid `G=0` 4 KiB page) hits the cached L1 entry (`hit = 1, perm_pf = 1`) and spuriously raises `mcause = 13` repeatedly until `SFENCE.VMA x0, x0` clears L1/L2, after which the load succeeds.
3. **Controls**:
   - Changing only `G=1 → G=0` on the faulting PTE eliminates the spurious fault in both scenarios.
   - Running the exact same ELF on **Spike** succeeds cleanly on all second loads for both `G=0` and `G=1`.

The same behavior reproduces identically for level-0 non-leaf PTEs (`V=1, R=W=X=0, G=1`) and `V=1, R=0, W=1, G=1` PTEs.

### Expected behavior

A faulting `V=1` PTE should not be retained as a global entry that survives ASID-scoped invalidation or affects other ASIDs: both retrying after repairing the PTE + `SFENCE.VMA x0, asid1` (same ASID) and accessing a valid, non-global mapping under `ASID 2` (after an ASID switch) should succeed without faulting, matching Spike.

### Environment

- Hardware
  - Memory (GB): 1.0 TiB
- Software
  - Operating system: Ubuntu 24.04.3 LTS
  - gcc version: gcc (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0
  - java version: openjdk version "21.0.13.1" 2026-11-17
  - verilator version: Verilator 5.052 2026-09-05 rev v5.052
- Repo
  - XiangShan commit id: `9a65d57ba2a7b3dab3152485bdfb28a62542f54b` (`kunminghu-v3`; checked against current branch head `6c932c4217ab66b61f4581152bafdb4c3715c265`, no MMU changes since)
  - SPIKE commit id: `02b1dc182164bb73b19b050676dd89f0834f8b2e`
- Build & Run
  - Build command: `make emu CONFIG=DefaultConfig EMU_THREADS=8 EMU_TRACE=1`
  - Run command: `./build/emu --no-diff --ram-size=128MB --max-cycles=4000000 --image=v3_repro/probe.bin`

### To Reproduce

Using the attached standalone reproducer archive [xs_fault_pte_global_repro.zip](https://github.com/user-attachments/files/36176387/xs_fault_pte_global_repro.zip):

1. Unzip `xs_fault_pte_global_repro.zip`.
2. Run the prebuilt `kunminghu-v3` binary directly on XiangShan EMU (or rebuild via `cd v3_repro && ./build.sh`):
   ```bash
   ./build/emu --no-diff --ram-size=128MB --max-cycles=4000000 --image=v3_repro/probe.bin
   ```
   All six `G=1` cases (3 faulting PTE types × cross-ASID / ASID-scoped `SFENCE.VMA`) hit spurious `mcause=13` on the second load and only recover after `SFENCE.VMA x0, x0`, whereas all six `G=0` controls succeed directly.
3. Run the exact same `v3_repro/probe.elf` on Spike:
   ```bash
   spike --pc=0x80000000 --isa=rv64imah_zicntr_zihpm --priv=msu \
     -m0x40600000:0x1000,0x80000000:0x1000000 \
     -l --log=spike.log --instructions=3000000 v3_repro/probe.elf
   ```
   Spike takes the 12 expected initial faults and completes all subsequent loads cleanly for both `G=0` and `G=1`.

### Additional context

- The attached reproducer archive ([xs_fault_pte_global_repro.zip](https://github.com/user-attachments/files/36176387/xs_fault_pte_global_repro.zip)) includes:
  - **`v3_repro/`** (`kunminghu-v3 @ 9a65d57ba`, `DefaultConfig`, zero custom CSRs): standalone source, build script, prebuilt `.bin`/`.elf`, EMU logs, Spike reference summary, CSR/SFENCE disassembly audit, and C-case waveform signal notes/selected events.
  - **`v2_repro/`** (`kunminghu-v2 @ be04022a013780b1c6d81b6dfff0cc9804aa7dd2`, `DefaultConfig`): standalone reproducer comparing `smblockctl[32]` (`PF_REFRESH_ENABLE`) = `0` vs default `1`, together with EMU logs and L1 TLB waveform signal notes.
- AI assistance disclosure: AI agents were used to assist with RTL analysis, reproducer preparation, and report drafting; all RTL references, simulation runs, Spike comparisons, and waveform checks were manually reviewed and verified.
