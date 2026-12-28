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

When `WITH_IOMMU=1` is enabled in XiangShan simulation (`CONFIG=DefaultConfig WITH_IOMMU=1`), two interacting integration defects occur in `IommuLazy` (`src/test/scala/top/Iommu.scala`) and `SimMMIO` (`src/test/scala/top/SimMMIO.scala`):

1. **Sub-defect (a) — AXI5 `AWATOP = 0x13` (AtomicStore SET) dropped to plain `AXI4RAM` overwrites**:
   - `OpenIOMMU` advertises hardware atomic PTE A/D updates (`AMO_HWAD`, bit 24) and atomic MRIF updates (`AMO_MRIF`, bit 21; `MSI_MRIF`, bit 23) in `iommu_tw_apb.sv:47` (`iommu_caps = 64'h1f8_c7e68610`), and emits AMBA AXI5 `AWATOP = 6'h13` (`6'b010011`, AtomicStore Little-Endian Bit SET / bitwise OR) for:
     - **Hardware Stage-1 / Stage-2 PTE A and A|D bit updates (`SADE=1` / `GADE=1`)**: `iommu_atd_ptw.sv:2237, 2307` and `iommu_atd_msi.sv:240` construct a 1-byte `WSTRB` write carrying `0x40` (`A`) or `0xC0` (`A|D`), emitted on `ds_ace5_awatop = 6'h13` (`iommu_atd_ds.sv:312`).
     - **MRIF pending-interrupt bit updates**: `iommu_acd_bus_handler_mrif_agent.sv:413, 530` constructs a 4-byte `WSTRB` write carrying a single-bit mask (`32'b1 << col[4:0]`) with `axatop = 6'b010011` (`0x13`).
   - Rocket-chip's `AXI4BundleA` (`rocket-chip/src/main/scala/amba/axi4/Bundles.scala:14`) has **no `AWATOP` signal**. `IommuLazy` (`src/test/scala/top/Iommu.scala:351-365, 405-419`) maps `iommu_mst` and `iommu_ds` onto standard AXI4 without propagating `AWATOP`, and `AXI4RAM` (`src/main/scala/device/AXI4RAM.scala:55-61`) executes a plain byte-masked overwrite `(data & mask) | (old & ~mask)`.
   - Consequently, a valid Sv39 leaf PTE whose low byte is `0x17` (`V=1, R=1, W=1, X=0, U=1, G=0, A=0, D=0`) is **overwritten** to `0x40` (on Load) or `0xC0` (on Store) instead of bitwise-ORed to `0x57` / `0xD7`, wiping `V/R/W/U` and corrupting live page tables in DRAM.

2. **Sub-defect (b) — `SimMMIO.scala:164` wires `iommu.dsMasterNode` downstream of `ChiselIOPMP`**:
   - `SimMMIO.scala:160, 163-164` routes `iommu.masterNode` through `iopmp.slaveNodes(0) -> iopmp.masterNodes(0) -> deviceMemXbar`, whereas `iommu.dsMasterNode` connects directly into `deviceMemXbar` **bypassing `ChiselIOPMP`**.
   - Even when `ChiselIOPMP` (`0x4010_0000`) is armed to **deny all reads and writes** across DRAM `[0x8000_0000, 0x83ff_ffff]` — and actively blocks `iommu.masterNode` DMA transactions (`ERRINFO = 0x13`, `ERREQADDR = 0x8012_0000`) — `iommu.dsMasterNode` continues reading DDT/PTEs, writing hardware PTE A-bit updates (`0x8010_3018`), and writing 32-byte Fault Queue records (`0x8012_3000`) directly inside the IOPMP-denied DRAM region.

#### Observed Full-Core Emulator Output (Verbatim from `poc/reproduced.log`)

```text
[1/3] Compiling bare-metal RISC-V PoC (poc.S -> build/poc.bin)...
[2/3] Running full-core XiangShan WITH_IOMMU=1 emulator (tight FST window 10500..13000)...
emu-iommu-fst compiled at Dec 25 2026, 01:33:29
[INFO] init for constantin: loaded from init.
[BUG-21] caps=0x000001f8c7e68610 pteA=0x20044040 pteAD=0x200444c0 dst1=0x1122334455667788
[IOPMP] blocked err=0x00000013@0x80120000 dst2=0xdeadbeefdeadbeef
[BYPASS] ds_pte3=0x20048040 fq(t/cause/iova)=0x00000001/0x0000000d/0x00006000
BUG_REPRODUCED=true
Using simulated 1048576B flash
dump wave to .../poc/build/poc.fst...
Core  0's Commit SHA is: 015c647a02, dirty: 0
Using simulated 8386560MB RAM
The image is .../poc/build/poc.bin
Core 0: HIT GOOD TRAP at pc = 0x800004d6
Core-0 instrCnt = 2,908, cycleCnt = 30,980, IPC = 0.093867
Seed=0 Guest cycle spent: 30,986 (this will be different from cycleCnt if emu loads a snapshot)
Host time spent: 349,117ms

[3/3] Verifying architectural DRAM result & live FST waveform...
[FST-MON BUG-21] Live AXI5/AXI4 transactions on TOP.SimTop.cpu.l_simMMIO.iommu.bb:
  [cyc=10952] DS_AW : pa=0x0080103008 awatop=0x13
  [cyc=11024] DS_AW : pa=0x0080103010 awatop=0x13
  [cyc=12160] DS_AW : pa=0x0080103018 awatop=0x13
  [cyc=12760] DS_AW : pa=0x0080123000 awatop=0x00
  [cyc=10968] MST_AR: pa=0x0080110000
  [cyc=12176] MST_AR: pa=0x0080120000
  ds_awatop_0x13_load_pte_0x80103008  = true
  ds_awatop_0x13_store_pte_0x80103010 = true
  ds_bypass_iopmp_pte3_0x80103018     = true
  ds_bypass_iopmp_fq_0x80123000       = true
  mst_ar_hit_iopmp_0x80120000         = true
FST_VERIFIED=true
predicate_result = awatop_dropped_pte_corrupted_and_ds_bypasses_iopmp_e2e_reproduced
BUG_REPRODUCED=true
```

*(Preserved module-level Verilator 5.054 unit trace under `poc/rtl_unit/reproduced.log` additionally verifies the 4-byte MRIF atomic pending-bit overwrite on `iommu_mst`: `0x00000005 | 0x00000008 -> 0x00000008` instead of `0x0000000d`.)*


### Expected behavior

Per the **RISC-V IOMMU Specification v1.0** (`AMO_HWAD` hardware A/D updates), the **RISC-V AIA Specification** (MRIF atomic pending-bit SET), the **RISC-V IOPMP Specification**, and the **AMBA AXI5 Protocol Specification** (`AWATOP = 6'b010011` AtomicStore SET):

```text
Expected invariants:
  Sub-defect (a):
    - Load PTE A-bit SET  : 0x20044017 | 0x40 == 0x20044057 (V/R/W/U preserved; NOT 0x20044040)
    - Store PTE A|D SET   : 0x20044417 | 0xc0 == 0x200444d7 (V/R/W/U preserved; NOT 0x200444c0)
    - MRIF pending-bit SET: 0x00000005 | 0x00000008 == 0x0000000d (sibling bits preserved)
    - Or, if AXI5 atomics are unsupported by the memory path, AMO_HWAD/AMO_MRIF must NOT be advertised
      and unsupported AWATOP != 0 writes must be rejected instead of acknowledged as destructive overwrites.
  Sub-defect (b):
    - IOMMU internal structure accesses on dsMasterNode must be governed by an explicit IOPMP policy
      (routed through an IOPMP ingress with a dedicated RRID rather than wired past IOPMP).
```

### Environment

- **Repository**: `OpenXiangShan/XiangShan` (`kunminghu-v3` @ `015c647a026c519a437c7c20937458a62647c5a0`)
- **Submodule**: `OpenIOMMU` @ `a4d645a374f42b23809e89c5fc8114df8f136a16`
- **Config Reachability**: `CONFIG=DefaultConfig WITH_IOMMU=1` (`EnableIommuKey` → `XiangShanSim` → `SimMMIO` → `IommuLazy` / `IopmpLazy` → `deviceMemXbar` → `AXI4RAM`)

### To Reproduce

Full-core end-to-end PoC files under `poc/` [poc.zip](https://github.com/user-attachments/files/36892958/poc.zip):
1. `poc/poc.S` & `poc/link.ld`: Self-contained bare-metal RISC-V M-mode program (`_start` at `0x8000_0000`) verifying both sub-defects live on `OpenIOMMU` (`0x4020_0000`), `ChiselIOPMP` (`0x4010_0000`), and `AXI4DMAC` (`0x4000_3000`).
2. `poc/monitor_bug21.py`: `pywellen` FST waveform monitor confirming live `iommu_ds_awatop = 0x13` writes on `PT_L0[1..3]` (`0x8010_3008`, `0x8010_3010`, `0x8010_3018`), `dsMasterNode` Fault Queue write (`0x8012_3000`) past `ChiselIOPMP`, and `iommu_mst_araddr = 0x8012_0000` hitting `ChiselIOPMP`.
3. `poc/run_poc.sh`: Self-contained compile + full-core `emu-iommu-fst` run + DRAM & FST verification script (exits `0` iff `BUG_REPRODUCED=true` and `FST_VERIFIED=true`).
4. `poc/rtl_unit/`: Preserved module-level Verilator 5.054 unit testbench (`tb_iommu_awatop_top.sv`, `tb_iommu_awatop.cpp`, `run_poc.sh`, `reproduced.log`) including MRIF atomic verification and static topology checks.

Commands:

```bash
./run_poc.sh
```


### Additional context

#### Exact RTL Source Locations & Verbatim Excerpts

- `OpenIOMMU/rtl_atd/atd_tw/iommu_tw_apb.sv:47`:
```systemverilog
    localparam [63:0]   iommu_caps  = 64'h1f8_c7e68610;
```
- `OpenIOMMU/rtl_atd/atd_ds/iommu_atd_ds.sv:311-312, 336`:
```systemverilog
assign msi_awbus = {msi_awcache,msi_awsize,msi_awatop,msi_awaddr,msi_awlen};
assign ptw_awbus = {4'hf,3'd0,6'h13,ptw_awaddr,ptw_awlen};
...
assign ds_ace5_awatop = ds_ace5_awbus[69:64];
```
- `src/test/scala/top/Iommu.scala:351-365, 405-419`:
```scala
    // IOMMU translated AXI master -> IOPMP.
    master.aw.valid := bb.io.iommu_mst.awvalid
    master.aw.bits.id := bb.io.iommu_mst.awid
    master.aw.bits.addr := bb.io.iommu_mst.awaddr
    ... // awatop omitted

    // IOMMU downstream/page-table-walk AXI master -> memory crossbar.
    ds.aw.valid := bb.io.iommu_ds.awvalid
    ds.aw.bits.id := bb.io.iommu_ds.awid
    ds.aw.bits.addr := bb.io.iommu_ds.awaddr(47, 0)
    ... // awatop omitted
```
- `src/test/scala/top/SimMMIO.scala:157-165`:
```scala
  val iommu = Option.when(enableIommu)(LazyModule(new IommuLazy))
  if (enableIommu) {
    iommu.get.slaveNode := AXI4IdIndexer(iommu.get.slaveIdBits) := dmac.masterNode
    iopmp.slaveNodes(0) := iommu.get.masterNode
  } else {
    iopmp.slaveNodes(0) := dmac.masterNode
  }
  deviceMemXbar := iopmp.masterNodes(0)
  iommu.foreach(i => deviceMemXbar := i.dsMasterNode)
```

#### Recommended RTL Fix

1. Propagate AXI5 `AWATOP` end-to-end through an atomic-capable interconnect and memory backend executing true atomic bitwise `SET` in one ordering domain with CPU writes.
2. Until full AXI5 atomic support is available in the simulation memory path, clear `AMO_HWAD` (bit 24) and `AMO_MRIF` (bit 21) in `iommu_caps`, disable MRIF atomic write issuance into AXI4-only interconnects, and return a bus error for any unsupported `AWATOP != 0` transaction instead of acknowledging a destructive overwrite.
3. Define an explicit IOPMP policy for `dsMasterNode`; if IOMMU internal structure walks and queues must be checked by IOPMP, route `dsMasterNode` through an IOPMP ingress with a dedicated RRID.
