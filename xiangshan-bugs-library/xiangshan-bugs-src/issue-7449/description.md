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

Under H-extension two-stage virtual address translation (`V = 1`, `allStage`: `vsatp.MODE = Sv39/Sv48`, `hgatp.MODE = Sv39x4/Sv48x4`), `TlbAccessCheck` (`src/main/scala/xiangshan/cache/mmu/TLB.scala:585-645`, instantiated in L1 TLBs including the store DTLB `TLB_2.sv`) allows a **final G-stage access fault** (`g_perm.af = 1`) to suppress an **earlier VS-stage leaf permission page fault** (`pf.st` / `pf.ld` / `pf.instr`):

1. **Structurally valid VS leaf proceeds to final G-stage walk (`PageTableWalker.scala:628-633, 1111-1116`, `MMUBundle.scala:83-86`)**:
   - `PTW` and `LLPTW` check only structural VS-stage validity (`V=1`, non-reserved encoding, leaf PTE) without checking dynamic access permissions (`R`/`W`/`X`/`U`/`A`/`D`). Therefore, a structurally valid read-only VS leaf (`V=1, U=1, R=1, W=0, A=1, D=1`, `perm.pf=0, perm.af=0`) proceeds to the final G-stage translation (`HPTW`) of the resulting GPA.
   - If that final G-stage walk encounters an access fault (e.g., G-stage L0 PTE fetch fails PMP checking, or outputs a PPN above `PAddrBits`), `HPTW` returns `gaf = 1` and `MMUBundle.scala:86` installs `g_perm.af = true.B` into the TLB entry.

2. **`TlbAccessCheck` masks VS leaf page faults with `g_perm.af` (`TLB.scala:585, 622, 627-629, 641-645`)**:
   - `TlbAccessCheck` computes:
     ```scala
     val af = (!onlyS2 && perm.af) || ((onlyS2 || allS2xlate) && g_perm.af)
     ...
     io.out.excp.pf.st := (stPf || stUpdate) && s1_valid && !af && !isFakePte && !isNonLeaf
     io.out.excp.af.st := (af && TlbCmd.isWrite(cmd) && fault_valid) || ...
     ```
   - On a VU-mode (`V=1, PRV=U`) store (`sd`) to the read-only VS leaf (`W = 0` -> `stPf = 1`) when `g_perm.af = 1`, `af = 1` forces `excp.pf.st = 0`, `excp.gpf.st = 0`, and `excp.af.st = 1`.
   - `NewStoreUnit.scala:346-351` therefore raises **Store/AMO Access Fault (`mcause = 7`)** instead of **Store/AMO Page Fault (`mcause = 15`)**, misclassifying a guest-delegatable page fault as a hypervisor/machine-level access fault.

Verbatim observed output from running the bare-metal RISC-V PoC (`poc/poc.S`) on the full-core XiangShan emulator (`./build/emu --no-diff -C 100000`, `DefaultConfig(1)`):

```text
=== BUG-15 E2E: Final G-Stage AF Overrides VS-Stage Leaf PF ===
[CTRL RO VS, G OK]     mcause=0xf mtval=0x10008000 mtval2=0x0
[WIT  RO VS, G PMP AF] mcause=0x7 mtval=0x10000000 mtval2=0x0
predicate_result = gstage_af_overrides_vs_leaf_pf_e2e_reproduced
BUG_REPRODUCED=true
Core  0's Commit SHA is: 015c647a02, dirty: 0
Using simulated 8386560MB RAM
The image is ./poc/build/poc.bin
Core 0: HIT GOOD TRAP at pc = 0x80000398
Core-0 instrCnt = 3,219, cycleCnt = 28,508, IPC = 0.112916
```

### Expected behavior

Per the RISC-V Privileged Specification (Two-Stage Address Translation algorithm and Synchronous Exception Priority), VS-stage leaf permission checks are performed **before** the final G-stage translation of the resulting GPA, and the **first encountered translation fault** must be reported (note: G-stage faults during earlier implicit fetches of VS-stage PTEs occur prior to reaching a valid VS leaf and retain priority):

```text
Expected behavior on VU-mode `sd` to structurally valid RO VS leaf (V=U=R=A=D=1, W=0, perm.pf=0, perm.af=0) with final G-stage PMP AF (g_perm.af=1):
  - Control (VA=0x10008000, final G-stage OK):     mcause == 15 (0xf, Store/AMO Page Fault), mtval == 0x10008000
  - Witness (VA=0x10000000, final G-stage PMP AF): mcause == 15 (0xf, Store/AMO Page Fault), mtval == 0x10000000
    (must NOT trap with mcause == 7 Store/AMO Access Fault)
```

### Environment

- Repository: `OpenXiangShan/XiangShan`
- Branch: `kunminghu-v3`
- Commit (`HEAD`): `015c647a026c519a437c7c20937458a62647c5a0`
- Emulator Configuration: `top.DefaultConfig` (`NUM_CORES=1`) -> `XSCoreParameters(HasHExtension=true, softTLB=false, softPTW=false)` -> `L2TLBImp` (`PTW`, `LLPTW`, `HPTW`) -> `dtlb_st_tlb_st` (`TLB_2.sv`) -> `TlbAccessCheck.sv`

### To Reproduce

All PoC files are self-contained under `poc/` [poc.zip](https://github.com/user-attachments/files/36839914/poc.zip):

1. `poc/poc.S` — Bare-metal RISC-V assembly test setting up `hgatp = Sv39x4` and `vsatp = Sv39`, mapping two identical read-only VS leaves (`V=1, U=1, R=1, W=0, A=1, D=1`): `VA_ctrl = 0x10008000` (PMP-permitted final G-stage L0 table) and `VA_witness = 0x10000000` (PMP-denied final G-stage L0 table via `pmpaddr0..2`/`pmpcfg0`), entering VU-mode (`mstatus.MPV=1, MPP=0`), executing `sd` to each VA, and reporting `mcause`/`mtval`/`mtval2` over UARTLite (`0x40600000`).
2. `poc/link.ld` — Linker script placing `_start` at `0x80000000`.
3. `poc/run_poc.sh` — One-shot script compiling `poc.S` -> `build/poc.bin`, running `./build/emu --no-diff -C 100000`, saving `poc/reproduced.log`, and exiting `0` iff control raises `mcause=15` and witness erroneously raises `mcause=7`.
4. `poc/reproduced.log` — Verbatim full-core output captured on this machine.
5. `poc/rtl_unit/` — Preserved module-level Verilator 5.054 RTL harness directly driving `TLB_2.sv` (`TlbAccessCheck.sv`) as supporting unit-level evidence.

Run:

```bash
./run_poc.sh
```

Verbatim observed full-core output (`poc/reproduced.log`):

```text
=== BUG-15 E2E: Final G-Stage AF Overrides VS-Stage Leaf PF ===
[CTRL RO VS, G OK]     mcause=0xf mtval=0x10008000 mtval2=0x0
[WIT  RO VS, G PMP AF] mcause=0x7 mtval=0x10000000 mtval2=0x0
predicate_result = gstage_af_overrides_vs_leaf_pf_e2e_reproduced
BUG_REPRODUCED=true
Core 0: HIT GOOD TRAP at pc = 0x80000398
Core-0 instrCnt = 3,219, cycleCnt = 28,508, IPC = 0.112916
```

### Additional context

#### Exact RTL Locations & Excerpts

1. `src/main/scala/xiangshan/cache/mmu/TLB.scala:585, 622-645`:
```scala
  val af = (!onlyS2 && perm.af) || ((onlyS2 || allS2xlate) && g_perm.af)
  ...
  val hasPf = (ldPf || ldUpdate || stPf || stUpdate || instrPf || instrUpdate) && s1_valid && !af && !isFakePte && !isNonLeaf
  ...
  io.out.excp.pf.ld := (ldPf || ldUpdate) && s1_valid && !af && !isFakePte && !isNonLeaf
  io.out.excp.pf.st := (stPf || stUpdate) && s1_valid && !af && !isFakePte && !isNonLeaf
  io.out.excp.pf.instr := (instrPf || instrUpdate) && s1_valid && !af && !isFakePte && !isNonLeaf
  ...
  io.out.excp.af.ld := (af && TlbCmd.isRead(cmd) && fault_valid) || ...
  io.out.excp.af.st := (af && TlbCmd.isWrite(cmd) && fault_valid) || ...
  io.out.excp.af.instr := (af && TlbCmd.isExec(cmd) && fault_valid) || ...
```

2. `src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala:628-633, 1111-1116` & `MMUBundle.scala:83-86`:
```scala
  // PageTableWalker.scala:1111-1115 (LLPTW proceeds to final HPTW on structurally valid VS leaf)
  val vsStagePf = ptes(index).isPf(0.U, s1Pbmte) || !ptes(index).isLeaf()
  val gStagePf = ptes(index).isStage1Gpf(io.csr.hgatp.mode) && !vsStagePf
  state(i) := Mux(entries(i).req_info.s2xlate === allStage && !(vsStagePf || gStagePf),
                  state_last_hptw_req, ...)

  // MMUBundle.scala:83-86
  def applyS2(item: HptwResp) = {
    this.pf := item.gpf
    this.af := item.gaf
```

#### Recommended RTL Fix

Compute `rawAf` after the VS leaf permission predicates in `TlbAccessCheck` (`TLB.scala:585`) and mask a final G-stage `g_perm.af` whenever a structurally valid VS leaf already requires a VS-stage page fault (preserving priority of access faults from earlier implicit G-stage walks, `onlyStage2`, and permitted VS leaves):

```scala
val rawAf = (!onlyS2 && perm.af) ||
  ((onlyS2 || allS2xlate) && g_perm.af)

val vsLeaf = perm.v.get && !perm.pf && !perm.af && (perm.r || perm.x)
val vsLeafPf = allS2xlate && s1_valid && vsLeaf &&
  (ldPf || ldUpdate || stPf || stUpdate || instrPf || instrUpdate)
val af = rawAf && !vsLeafPf
```
