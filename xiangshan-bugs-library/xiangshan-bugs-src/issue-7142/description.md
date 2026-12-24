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

> **Disclosure Type:** Public upstream functional / AMBA AXI4 protocol compliance bug (**not a security CVE**).
> **Branch / Commit Verification Status:**
> - **Verified in generated RTL & Verilator wrapper:** commit `316946d28732dafe50a66d35785dc221d0d7a15d` (`make verilog CONFIG=TLMinimalConfig`, which uses `RELEASE_ARGS` including `--reset-gen` at `Makefile:201,225,236`; `Top.scala:246,250-255,299,455-466`, `SoC.scala:281-284`, `SimTop.scala:98-99`).
> - **Static source-only observation (`kunminghu-v2`, not verified in generated RTL):** commit `015cc225bb165353b4deab0673ba0fbfe4643587` (`Top.scala:319,323-328,372,613-617`, `SoC.scala:331-334`, `SimTop.scala:43-44`; note that the non-CHI minimal configuration class on `kunminghu-v2` is named `MinimalConfig` [`Configs.scala:63-70`, where `EnableCHI` defaults to `false`], whereas `KunminghuV2MinimalConfig` enables `WithCHI`).
> - **Static source-only note (`kunminghu-v3`, not verified in generated RTL):** PR #6122 (`e522fe48`, merged 2026-09-16, *feat: integrate ZhuJiang single-core topology*, following earlier TL cleanup PR #5992 at `46fdc552`) deleted the historical `socMisc` selection and DMA hookup in `XSTopImp`, while `kunminghu-v3` HEAD (`3c75c53c90d86bcff671db46bfe981d3d2845c6f`) still exposes optional `imsic_axi4` / `imsic_axi4s` (`Top.scala:401-414`) and `XSNoCTop`'s 3-cycle `soc_reset_sync` `imsic_axi4` / `imsic_{m,s}_tl` sibling paths (`XSNoCTop.scala:88,396-408,496`, `imsic_axi_top.scala:73`), which maintainers may wish to inspect under `UseXSNoCTop` / `kunminghu-v3`.

## 1. Summary

In TileLink `XSTop` configurations where `socMisc` is instantiated — verified in RTL generated from commit `316946d28732dafe50a66d35785dc221d0d7a15d` (`CONFIG=TLMinimalConfig`, with `--reset-gen`), with static source correspondence on `kunminghu-v2` commit `015cc225bb165353b4deab0673ba0fbfe4643587` (where the non-CHI minimal config class is named `MinimalConfig`), while `kunminghu-v3` removed `XSTopImp`'s historical `socMisc` DMA hookup in PR #6122 (`e522fe48`, verified absent at `3c75c53c90d86bcff671db46bfe981d3d2845c6f`) — the external AXI4 DMA slave port (`dma_ar*`, `dma_aw*`, `dma_w*`) asserts **`dma_arready = 1`, `dma_awready = 1`, and `dma_wready = 1`** after external `io_reset` deasserts (`0`) while `SoCMisc` is still held in internal reset by `ResetGen`. Because `XSTop` exports no synchronized SoC reset output for external DMA managers, this report assumes a standard integration premise in which the external DMA manager derives `ARESETn = !io_reset` on `io_clock` (an integrator who externally delays DMA reset release past `XSTop`'s internal `ResetGen` tail avoids this window).

The internal reset-skew duration depends on whether `--reset-gen` is enabled during elaboration:
- In Scala (`src/main/scala/xiangshan/Parameters.scala:520` and `src/main/scala/top/ArgParser.scala:117` on `316946d2`; static source-only check: `Parameters.scala:560` and `ArgParser.scala:135-137` on `kunminghu-v2` `015cc225`), `DebugOptions.ResetGen` defaults to `false`, leaving a source-derived **3-cycle** `reset_sync` tail when `--reset-gen` is omitted.
- However, the upstream `Makefile` default `verilog` target (`Makefile:201,225,236` on `316946d2`, where `.DEFAULT_GOAL = verilog` passes `TOPMAIN_ARGS += $(RELEASE_ARGS)` unless `PLDM=1` or `FPGA=1`) includes `--reset-gen` in `RELEASE_ARGS`, enabling the second 3-stage `ResetGen` (`reset_sync_resetSync` → `resetGen`) and producing the **6-cycle** cascaded `ResetGen` tail modeled in `poc/tb_dma_reset_skew.sv`.

Under **AMBA AXI4 (Arm IHI 0022E/H)**, §A3.1.2 (*Reset*) allows subordinate `READY` to be HIGH during reset while requiring manager `VALID` and subordinate `BVALID`/`RVALID` to be LOW during reset, and §A3.2.1 (*Handshake*) specifies that a transfer occurs on any rising clock edge where `VALID` and `READY` are both HIGH (with `VALID` required to remain asserted until accepted). Consequently, once external `ARESETn = !io_reset` deasserts, a compliant DMA manager may assert `ARVALID`/`AWVALID`/`WVALID` on a subsequent rising edge and treats a sampled `VALID && READY` edge as an accepted transfer. During the internal reset tail, `XSTop` accepts those rising-edge transfers on **AR, AW, and W** while the reset-clamped receiver FIFOs inside `SoCMisc` clamp their pointers and occupancy bits to `0`, leaving the queues empty once internal reset releases so the accepted requests are never forwarded downstream. By contrast, `XSTop`'s AXI4 master ports (`memory`, `peripheral`) do not drop outgoing requests during cold reset because their `AWVALID`/`WVALID`/`ARVALID` outputs remain LOW while `SoCMisc.reset` is asserted; only the `dma` slave port accepts incoming manager requests during the reset tail.

This defect is hidden in XiangShan's default testbench because `SimTop.scala` permanently ties `l_soc.module.dma.get` to zero (`SimTop.scala:98-99` on `316946d2`; static source-only check: `SimTop.scala:43-44` on `kunminghu-v2` `015cc225`).

---

## 2. Exact Chisel & Generated RTL Root Cause

**Root Cause Classification:** This is **unisolated reset-domain skew at the `XSTop` boundary (`Top.scala`)**, not a Chisel `Queue` bug. Chisel `Queue` assumes its enqueue and dequeue interfaces share a single reset domain (so asserting `io_enq_ready = ~full` while reset clamps `maybe_full = 0` is standard single-domain behavior). `XSTop` breaks that invariant by cascading `ResetGen` between `io.reset` and `misc.module.reset` without exporting a synchronized `soc_reset_out` or gating `dma`.

### 2.1 Cascaded Internal Reset Tail Without External DMA Reset Output
- `src/main/scala/top/Top.scala` on `316946d2` (static source-only `kunminghu-v2` `015cc225` lines in parentheses):
  - **L299 (`L372`):** `val reset_sync = withClockAndReset(io.clock, io.reset) { ResetGen() }` (3-cycle reset tail, always active).
  - **L455–466 (`L613–617`):**
    ```scala
    withClockAndReset(io.clock, reset_sync) {
      val resetChain = Seq(Seq(misc.module) ++ l3cacheOpt.map(_.module))
      ResetGen(resetChain, reset_sync, !debugOpts.ResetGen) // +3-cycle tail when --reset-gen is passed (6 cycles total)
    }
    ```
- Generated `XSTop.sv` (`316946d2`, `make verilog CONFIG=TLMinimalConfig` via CIRCT `firtool 1.135.0`, which passes `--reset-gen` via `RELEASE_ARGS` at `Makefile:201,225,236`; `XSTop.sv:341–343, 1056–1087`): `SoCMisc.reset` is driven by `_resetGen_o_reset`, which stays `1` for 6 rising clock edges after external `io_reset` deasserts to `0` (source-derived: 3 rising clock edges if `--reset-gen` is omitted).

### 2.2 Unmasked `dma_{ar,aw,w}ready = 1` Across Reset Domains
- `src/main/scala/top/Top.scala` **L246, L250–255** on `316946d2` (static source-only `kunminghu-v2` `015cc225`: **L319, L323–328**) wires `dma` directly to `SoCMisc`:
  ```scala
  val dma = socMisc.map(m => IO(Flipped(new VerilogAXI4Record(m.dma.elts.head.params))))
  ...
  socMisc match {
    case Some(m) =>
      m.dma.elements.head._2 <> dma.get.viewAs[AXI4Bundle]
      dontTouch(dma.get)
    case None =>
  }
  ```
- `src/main/scala/system/SoC.scala` **L281–284** on `316946d2` (static source-only `kunminghu-v2` `015cc225`: **L331–334**) routes `l3FrontendAXI4Node` through combinational `AXI4IdIndexer(1)` into two cascaded `AXI4Buffer()` stages (`axi4buf_8` and `axi4buf_7`, with `axi4buf_8` directly receiving `AXI4IdIndexer(1)`).
- In the CIRCT-generated `TLMinimalConfig` (`316946d2`) modules `AXI4Buffer_7.sv` → `Queue2_AXI4BundleAR_7.sv:81-98,144` (and identically `Queue2_AXI4BundleAW_7.sv:81-98,144` and `Queue2_AXI4BundleW.sv:67-84,120`; numeric module suffixes are CIRCT-generated and may vary across configs/versions):
  ```systemverilog
  wire full   = ptr_match & maybe_full;
  wire do_enq = ~full & io_enq_valid;       // standard single-domain Queue (not gated by ~reset)
  always @(posedge clock or posedge reset) begin
    if (reset) begin
      enq_ptr_value <= 1'h0;
      deq_ptr_value <= 1'h0;
      maybe_full    <= 1'h0;                // forces full == 0 => io_enq_ready == 1
    end else begin ... end
  end
  assign io_enq_ready = ~full;              // exposed as dma_{ar,aw,w}ready = 1 during ResetGen tail
  ```
- When an external DMA manager completes a rising-edge handshake during the internal reset tail, `do_enq == 1` writes the beat into `ram_ext`, while `if (reset)` clamps `enq_ptr_value`, `deq_ptr_value`, and `maybe_full` to `0`. Once `_resetGen_o_reset` deasserts, the queue reports `empty == 1` (`io_deq_valid == 0`), discarding the accepted AR/AW/W request.

*(Static source-only note on `kunminghu-v3` `3c75c53c`, not verified in generated RTL: although PR #6122 [`e522fe48`] removed the historical `socMisc` DMA hookup from `XSTopImp`, maintainers may wish to inspect the optional `imsic_axi4` / `imsic_axi4s` ports at `Top.scala:401-414` and `XSNoCTop`'s 3-cycle `soc_reset_sync` `imsic_axi4` / `imsic_{m,s}_tl` sibling paths at `XSNoCTop.scala:88,396-408,496` and `imsic_axi_top.scala:73`.)*


### Expected behavior

Under the standard `ARESETn = !io_reset` integration premise, `XSTop` should either:
1. Hold `dma_{ar,aw,w}ready = 0` (and mask internal `valid`) throughout the internal `SoCMisc.reset` (`ResetGen`) tail so incoming AXI4 DMA requests are cleanly backpressured until `SoCMisc` exits reset and then captured intact, or
2. Export a synchronized `soc_reset_out` driven by `misc.module.reset` so external DMA managers remain in reset until `SoCMisc` exits reset.

No rising-edge `VALID && READY` handshake accepted after external `io_reset` deassertion should be silently dropped.

### Environment

- XiangShan branch: `kunminghu-v3` (verified RTL at `316946d2`); static source correspondence on `kunminghu-v2` (`015cc225`); historical `socMisc` DMA removed in `kunminghu-v3` PR #6122 (`e522fe48`, verified absent at `3c75c53c`)
- XiangShan commit id: `316946d28732dafe50a66d35785dc221d0d7a15d`
- XiangShan config: `TLMinimalConfig` (`make verilog CONFIG=TLMinimalConfig`, `RELEASE_ARGS` includes `--reset-gen`; CIRCT `firtool 1.135.0`; Verilator `5.008`; note `kunminghu-v2` names the non-CHI minimal config `MinimalConfig`)
- NEMU commit id: N/A (standalone Verilator RTL reproduction)
- SPIKE commit id: N/A


### To Reproduce

## 3. Standalone Verilator Reproduction (Request-Channel Wrapper)

### 3.1 Files Included in This Package

All files below are included in the attached `xiangshan_github_issue_package.tar.gz` reproduction archive:

1. `ISSUE_XIANGSHAN_DMA_RESET_SKEW.md`: This issue report and patch walkthrough.
2. `MANIFEST.sha256`: SHA-256 checksum manifest covering all 7 non-manifest files in the package.
3. `fix_top_scala_dma_reset_gate.patch`: Proposed 5-channel `Top.scala` patch (`AW/W/AR/B/R`, verified to apply cleanly via `git apply --check` to `316946d2`).
4. `poc/tb_dma_reset_skew.sv`: Minimal request-channel wrapper instantiating unmodified upstream `ResetGen.sv` (cascaded 2× as in `XSTop.sv:1056-1087`) and unmodified upstream `AXI4Buffer_7.sv` (compiling all 11 `TLMinimalConfig` generated SV modules: `ResetGen.sv`, `AXI4Buffer_7.sv`, `Queue2_AXI4Bundle{AR_7,AW_7,W,B_7,R_57}.sv`, and `ram_2x{87,289,16,273}.sv` at `316946d2`).
5. `poc/sim_main.cpp`: Verilator test driver issuing three AXI4 request-channel transfers—one 32-byte-aligned AR read (`0x80001240`) and one 32-byte-aligned AW+W write (`0x80005680`, `AxSIZE = 5` / 256-bit bus, `WSTRB = 0xffffffff`, `WLAST = 1`, `wdata[63:0] = 0xcafebabedeadbeef`)—starting cycle 5 after clearing `io_reset = 0` before low-phase evaluation on cycle 4 (verifying sampled rising-edge AXI4 handshake behavior after external reset deassertion rather than strict async reset-edge waveform timing), with 22-cycle observation (`cyc 0..21`), dynamic `soc_rst_tail_cycles == 6` measurement/assertion, zero-reset-tail-handshake, strictly post-acceptance sequential delivery (`delivered_cyc > accepted_cyc`), exact-once delivery, and full 256-bit payload/strobe/last self-checks.
6. `poc/reproduce.sh`: One-command build and verification script recording SHA-256 digests for all 11 compiled upstream SV modules (with optional `--strict-hashes` verification against the pinned `316946d2` `TLMinimalConfig` digests), running both `APPLY_FIX=0` (`unfixed_wrapper`) and `APPLY_FIX=1` (`gated_ar_aw_w_wrapper`), staging outputs into a temporary build directory (printing staged logs to `stderr` on failure), and publishing verified logs into `out/` by default (or per-file into `logs/` with `--refresh-logs`, which requires re-sealing `MANIFEST.sha256` if repackaging).
7. `logs/result_bug.log`: Reference simulation log for `APPLY_FIX=0` (`unfixed_wrapper`).
8. `logs/result_fix.log`: Reference simulation log for `APPLY_FIX=1` (`gated_ar_aw_w_wrapper`).

**Prerequisites & Clean-Checkout Reproduction Steps:**
- **Tools required in `PATH` (reproduction):** `verilator`, `make`, a C++ compiler (`g++` or `clang++`), and `sha256sum` (or `shasum`).
- **Tools required by upstream XiangShan RTL generation (`Makefile:261,303`):** Java (JDK) and Mill (upstream `.mill-version` pins `0.12.15`), plus submodule initialization via `make init`.
- **Step 1 — Initialize submodules and generate XiangShan RTL at `316946d2`** (a clean Git checkout does not contain initialized submodules or `build/rtl/`; `make verilog CONFIG=TLMinimalConfig` uses `RELEASE_ARGS` including `--reset-gen` at `Makefile:201,225,236`; the pinned reference SHA-256 digests were generated with CIRCT `firtool 1.135.0`, and all 11 compiled SV modules — `ResetGen.sv`, `AXI4Buffer_7.sv`, `Queue2_AXI4Bundle{AR_7,AW_7,W,B_7,R_57}.sv`, and `ram_2x{87,289,16,273}.sv` — use CIRCT-generated filenames for `TLMinimalConfig` at `316946d2` whose numeric suffixes or hashes may differ on other configs or `firtool` versions):
  ```bash
  git clone https://github.com/OpenXiangShan/XiangShan.git
  cd XiangShan
  git checkout 316946d28732dafe50a66d35785dc221d0d7a15d
  make init
  make verilog CONFIG=TLMinimalConfig
  ```
- **Step 2 — Extract, verify package checksums, and run the standalone Verilator reproduction** (pass `--strict-hashes` to assert all 11 compiled SV files match the pinned `316946d2` / `firtool 1.135.0` `TLMinimalConfig` digests; omit `--strict-hashes` when running against freshly generated builds from another `firtool` version):
  ```bash
  tar -xzf xiangshan_github_issue_package.tar.gz && cd xiangshan
  sha256sum -c MANIFEST.sha256
  XS_RTL_DIR=/path/to/XiangShan/build/rtl bash poc/reproduce.sh --strict-hashes
  ```

### 3.2 Unmodified Request-Channel Wrapper (`APPLY_FIX=0`, `unfixed_wrapper`, `logs/result_bug.log`)

Verbatim excerpt from `logs/result_bug.log` (metadata header, test banner, cycles 4–10 around reset deassertion and handshake, and final summary/verdict; full `cyc=0..21` trace is in `logs/result_bug.log`):

```text
# verilator: Verilator 5.008 2023-03-04 rev v5.008
# sha256 ResetGen.sv: c71a353539487c92a36733a8fbde89217d745468a4c33bf0ddfc9acac8279dbc
# sha256 AXI4Buffer_7.sv: 9825f6188960a6030ed19783389d5f77250638760f48424ce6aef7bd1878c3df
# sha256 Queue2_AXI4BundleAR_7.sv: 22f883ac70260fce274acb496376642babb9a4fd6098ee0f9b96d3919eb1dc7a
# sha256 Queue2_AXI4BundleAW_7.sv: fd57d6c4f250db03b56f9f5dcfa3c8492c9a5c081413b8c3d657e080e6e6486f
# sha256 Queue2_AXI4BundleW.sv: f124935bd8f0286bee3704fa0fe993f62842d2d227c91a5a110eb28ca9139a79
# sha256 Queue2_AXI4BundleB_7.sv: 7cb6a6ad0372b209ab33511954b420977fe93657e49f9878350f96ae63d1bde4
# sha256 Queue2_AXI4BundleR_57.sv: 8e6290949870663128a2f5ed26ad412782068678fa81576fec59fb4ae13bb4b0
# sha256 ram_2x87.sv: 86923f8c5b8de27b922b9822074a880b2e56900d1d1526d15157b69f47e0f14d
# sha256 ram_2x289.sv: b3e3f35e0201a3d37faab64779915c7e5e2fed4b900e5d5f84b3760106bb898d
# sha256 ram_2x16.sv: 4ff3a71cb417dbaefeeec6e3b16b9ffd3931cd4cd3330e97f605325ede773d98
# sha256 ram_2x273.sv: a7317a3c0ba4d224acf85af85c8fbc1caf778672c1a2a82c9b950baa42eb0c4b
=== XiangShan XSTop DMA AXI4 Reset-Skew Test [unfixed_wrapper] ===
cyc= 4 | io_rst=0 sync_rst=1 soc_rst=1 | in_valid(AR,AW,W)=000 in_ready=111 hs=000 | out_valid(AR,AW,W)=000 | ar_q(ptr=0,maybe_full=0)
cyc= 5 | io_rst=0 sync_rst=1 soc_rst=1 | in_valid(AR,AW,W)=111 in_ready=111 hs=111 | out_valid(AR,AW,W)=000 | ar_q(ptr=0,maybe_full=0)
cyc= 6 | io_rst=0 sync_rst=1 soc_rst=1 | in_valid(AR,AW,W)=000 in_ready=111 hs=000 | out_valid(AR,AW,W)=000 | ar_q(ptr=0,maybe_full=0)
cyc= 7 | io_rst=0 sync_rst=0 soc_rst=1 | in_valid(AR,AW,W)=000 in_ready=111 hs=000 | out_valid(AR,AW,W)=000 | ar_q(ptr=0,maybe_full=0)
cyc= 8 | io_rst=0 sync_rst=0 soc_rst=1 | in_valid(AR,AW,W)=000 in_ready=111 hs=000 | out_valid(AR,AW,W)=000 | ar_q(ptr=0,maybe_full=0)
cyc= 9 | io_rst=0 sync_rst=0 soc_rst=1 | in_valid(AR,AW,W)=000 in_ready=111 hs=000 | out_valid(AR,AW,W)=000 | ar_q(ptr=0,maybe_full=0)
cyc=10 | io_rst=0 sync_rst=0 soc_rst=0 | in_valid(AR,AW,W)=000 in_ready=111 hs=000 | out_valid(AR,AW,W)=000 | ar_q(ptr=0,maybe_full=0)

SUMMARY [unfixed_wrapper]:
  AR: accepted_cyc=5 delivered_cyc=-1 deliv_cnt=0 addr=0x0
  AW: accepted_cyc=5 delivered_cyc=-1 deliv_cnt=0 addr=0x0
  W : accepted_cyc=5 delivered_cyc=-1 deliv_cnt=0 data_lo64=0x0000000000000000 wstrb=0x00000000 wlast=0
  soc_rst_tail_cycles=6
  reset_tail_handshakes=3
VERDICT [unfixed_wrapper]: BUG_REPRODUCED (3/3 request-channel handshakes [1 read + 1 write] accepted during 6-cycle ResetGen tail; 0 deliveries observed through cycle 21)
```

**Observed simulation result vs. RTL explanation:**
- *Simulation window (`cyc 0..21`):* Across the measured 6-cycle internal reset tail (`soc_rst_tail_cycles=6`, cycles 4–9), at cycle 5 (`soc_rst=1`) all three request-channel transfers (1 read AR + 1 write AW/W) handshake (`hs=111`, `reset_tail_handshakes=3`), and **0 deliveries are observed through cycle 21** (`deliv_cnt=0`, `ar_q(ptr=0,maybe_full=0)`).
- *RTL queue-state behavior:* Because `if (reset)` in `Queue2_AXI4Bundle{AR_7,AW_7,W}.sv` clamps `enq_ptr_value`, `deq_ptr_value`, and `maybe_full` to `0` while `_resetGen_o_reset == 1`, once `soc_rst` deasserts at cycle 10 each queue reports `empty == 1` (`io_deq_valid == 0`) with no retained pointer or occupancy state for the accepted beats.

### 3.3 Request-Channel Boundary Reset Gate Wrapper (`APPLY_FIX=1`, `gated_ar_aw_w_wrapper`, `logs/result_fix.log`)

Verbatim excerpt from `logs/result_fix.log` (test banner, cycles 4–11 spanning the 6-cycle `ResetGen` tail through delivery, and final summary/verdict; full `cyc=0..21` trace and identical metadata header are in `logs/result_fix.log`):

```text
=== XiangShan XSTop DMA AXI4 Reset-Skew Test [gated_ar_aw_w_wrapper] ===
cyc= 4 | io_rst=0 sync_rst=1 soc_rst=1 | in_valid(AR,AW,W)=000 in_ready=000 hs=000 | out_valid(AR,AW,W)=000 | ar_q(ptr=0,maybe_full=0)
cyc= 5 | io_rst=0 sync_rst=1 soc_rst=1 | in_valid(AR,AW,W)=111 in_ready=000 hs=000 | out_valid(AR,AW,W)=000 | ar_q(ptr=0,maybe_full=0)
cyc= 6 | io_rst=0 sync_rst=1 soc_rst=1 | in_valid(AR,AW,W)=111 in_ready=000 hs=000 | out_valid(AR,AW,W)=000 | ar_q(ptr=0,maybe_full=0)
cyc= 7 | io_rst=0 sync_rst=0 soc_rst=1 | in_valid(AR,AW,W)=111 in_ready=000 hs=000 | out_valid(AR,AW,W)=000 | ar_q(ptr=0,maybe_full=0)
cyc= 8 | io_rst=0 sync_rst=0 soc_rst=1 | in_valid(AR,AW,W)=111 in_ready=000 hs=000 | out_valid(AR,AW,W)=000 | ar_q(ptr=0,maybe_full=0)
cyc= 9 | io_rst=0 sync_rst=0 soc_rst=1 | in_valid(AR,AW,W)=111 in_ready=000 hs=000 | out_valid(AR,AW,W)=000 | ar_q(ptr=0,maybe_full=0)
cyc=10 | io_rst=0 sync_rst=0 soc_rst=0 | in_valid(AR,AW,W)=111 in_ready=111 hs=111 | out_valid(AR,AW,W)=000 | ar_q(ptr=0,maybe_full=0)
cyc=11 | io_rst=0 sync_rst=0 soc_rst=0 | in_valid(AR,AW,W)=000 in_ready=111 hs=000 | out_valid(AR,AW,W)=111 | ar_q(ptr=1,maybe_full=1)

SUMMARY [gated_ar_aw_w_wrapper]:
  AR: accepted_cyc=10 delivered_cyc=11 deliv_cnt=1 addr=0x80001240
  AW: accepted_cyc=10 delivered_cyc=11 deliv_cnt=1 addr=0x80005680
  W : accepted_cyc=10 delivered_cyc=11 deliv_cnt=1 data_lo64=0xcafebabedeadbeef wstrb=0xffffffff wlast=1
  soc_rst_tail_cycles=6
  reset_tail_handshakes=0
VERDICT [gated_ar_aw_w_wrapper]: FIX_VERIFIED (3/3 request-channel transfers [1 read + 1 write] backpressured through 6-cycle ResetGen tail & delivered intact)
```

Key trace observations: `in_ready=000` spans all 6 reset-tail cycles `cyc=4..9` (`soc_rst_tail_cycles=6`, `reset_tail_handshakes=0`), actively backpressuring the asserted request channels (`in_valid=111`) over `cyc=5..9`; at cycle 10 (`soc_rst=0`), all three transfers handshake cleanly (`hs=111`); and at cycle 11 (`delivered_cyc > accepted_cyc`), all three beats are delivered intact (`deliv_cnt=1`, matching 32-byte-aligned addresses, 256-bit write data, `wstrb=0xffffffff`, and `wlast=1`).

### 3.4 Corroborating Observation on Unmodified Full `XSTop`

An unmodified full `XSTop` Verilator simulation (`316946d2`, `CONFIG=TLMinimalConfig`, with `--reset-gen`) reproduces the identical mechanism on `dma_ar*`: an AR beat handshaked on the final cycle of the 6-cycle `SoCMisc.reset` tail writes into `axi4buf_8`'s `ram_ext` while queue pointers and occupancy remain clamped at `0` (resulting in queue head `valid = 0` after `SoCMisc.reset` releases), whereas a subsequent AR issued after `SoCMisc.reset` deasserts captures cleanly and presents valid queue head data on the next cycle. This standalone package ships the minimal wrapper (`poc/tb_dma_reset_skew.sv`) so the failure and request-channel gate can be rebuilt and verified in seconds without compiling the entire `XSTop` hierarchy.

---

## 5. Attached Reproduction Archive

- **Archive:** `xiangshan_github_issue_package.tar.gz`
- **SHA-256:** `086de3e940ddcf14f548b61d6628a7e7b184e7a4f96d1f99d3c448c3216fa4d6`


[xiangshan_github_issue_package.tar.gz](https://github.com/user-attachments/files/35940649/xiangshan_github_issue_package.tar.gz)


### Additional context

## 4. Proposed Fix (`src/main/scala/top/Top.scala`)

`fix_top_scala_dma_reset_gate.patch` **moves** (deletes and relocates, rather than only inserting) the `socMisc` DMA wiring from `Top.scala:250–255` to after the `withClockAndReset` / `ResetGen(...)` block at `Top.scala:455–466` (where `ResetGen(resetChain, reset_sync, !debugOpts.ResetGen)` assigns `misc.module.reset` at `Top.scala:458–459`, while `Top.scala:460–465` reset `core_with_l2`, on `316946d2`; static source-only equivalent on `kunminghu-v2` `015cc225` moves `Top.scala:323–328` to after `ResetGen(...)` at `Top.scala:613–617`) and gates all 5 AXI4 DMA channels (`AW/W/AR/B/R`) with `!m.module.reset.asBool`. This covers both the 3-cycle `reset_sync` tail (when `--reset-gen` is omitted, `DebugOptions.ResetGen = false`) and the 6-cycle cascaded `ResetGen` tail (produced by the default `Makefile` `verilog` target via `RELEASE_ARGS` including `--reset-gen`, `Makefile:201,225,236`), and is intended by design to preserve five-channel AXI4 handshake behavior across the reset boundary (with AR/AW/W request gating verified in the Verilator wrapper in §3.3 and B/R gating source-reviewed only):

```scala
// Move the socMisc match block from Top.scala:250-255 to after the
// withClockAndReset(io.clock, reset_sync) / ResetGen(...) block (Top.scala:455-466):
socMisc match {
  case Some(m) =>
    val dmaIn      = dma.get.viewAs[AXI4Bundle]
    val dmaOut     = m.dma.elements.head._2
    val socInReset = m.module.reset.asBool
    dmaOut <> dmaIn
    // Backpressure external AXI4 DMA managers while SoCMisc is held in internal ResetGen tail
    dmaIn.aw.ready  := dmaOut.aw.ready && !socInReset
    dmaOut.aw.valid := dmaIn.aw.valid  && !socInReset
    dmaIn.w.ready   := dmaOut.w.ready  && !socInReset
    dmaOut.w.valid  := dmaIn.w.valid   && !socInReset
    dmaIn.ar.ready  := dmaOut.ar.ready && !socInReset
    dmaOut.ar.valid := dmaIn.ar.valid  && !socInReset
    // Keep slave response channels quiet during internal reset
    dmaIn.b.valid   := dmaOut.b.valid  && !socInReset
    dmaOut.b.ready  := dmaIn.b.ready   && !socInReset
    dmaIn.r.valid   := dmaOut.r.valid  && !socInReset
    dmaOut.r.ready  := dmaIn.r.ready   && !socInReset
    dontTouch(dma.get)
  case None =>
}
```

**Patch scope, reset assumptions & verification status:**
- `fix_top_scala_dma_reset_gate.patch` is source-reviewed and verified to apply cleanly (`git apply --check`) to `316946d2` without local `mill` elaboration.
- The standalone Verilator wrapper (`poc/tb_dma_reset_skew.sv`, `APPLY_FIX=1`, variant `gated_ar_aw_w_wrapper`) exercises **AR/AW/W request-channel boundary gating only**: it ties `.auto_in_b_ready(1'b1)` and `.auto_in_r_ready(1'b1)` HIGH, ties downstream `.auto_out_b_valid(1'b0)` and `.auto_out_r_valid(1'b0)` LOW, and leaves `auto_in_{b,r}_valid` unconnected/unobserved.
- **Shared-reset assumption & B/R qualification caveat:** The proposed 5-channel `Top.scala` patch assumes a **shared cold/system reset** (`io_reset` resets both the external DMA manager and `XSTop`), and B/R response-channel gating has **not** been elaborated or simulated locally. Before merging a full 5-channel PR, maintainers should elaborate with `mill`, inspect the emitted `XSTop.sv`, and qualify independent channels (staggered AW/W, bursts, multiple IDs) as well as **warm or independent local-reset behavior** (where combinational gating on `dmaIn.{b,r}.valid` could withdraw an already-asserted, stalled `BVALID`/`RVALID` if `SoCMisc` resets independently while an external peer remains live, violating AMBA AXI4 §A3.2.1's `VALID` persistence rule).

**Proposed 1-flop alternative (unelaborated, unlinted design option; intended if CDC/DFT lint flags `AsyncReset`-as-data):**
Replace `val socInReset = m.module.reset.asBool` with a 1-bit synchronous register in `m.module.reset`'s own domain:
```scala
val socInReset = withClockAndReset(io.clock, m.module.reset) {
  val inReset = RegInit(true.B)
  inReset := false.B
  inReset
}
```
This unelaborated, unlinted design option avoids treating `AsyncReset` as combinational data (e.g., for SpyGlass / CDC / DFT lint flows); its projected +1-cycle backpressure latency (**4 cycles with `--reset-gen` off, 7 cycles with `--reset-gen` on**) follows from the single 1-bit `RegInit(true.B)` flop.

**Other architectural alternatives:**
1. Export a synchronized `io.soc_reset_out` driven by `misc.module.reset` so external SoC interconnects keep DMA managers in reset until `SoCMisc` exits reset; or
2. Insert an `AXI4ResetGate` wrapper right at `l3FrontendAXI4Node` in `src/main/scala/system/SoC.scala`.
