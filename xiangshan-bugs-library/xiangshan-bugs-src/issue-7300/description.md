## Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything relevant.
- [x] I have reproduced the issue using the latest commit on the target branch.
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the [AI use requirements](https://github.com/OpenXiangShan/XiangShan/blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.
- [x] (Optional) I plan to submit a PR to address this issue.

## Branch

`kunminghu-v2`

## Describe the bug

On `kunminghu-v2` HEAD (`f2145ad6dd8cd2568711123c28ea5859ef1a60f6`), L1 DCache `MainPipe` records TileLink poison from a `GrantData(denied=0, corrupt=1, param=toT)` into `extra_meta.error` (`MainPipe.scala:442,595,914`), but drops that poison bit when the line is later written back on a Probe hit or Replacement eviction:

1. **Missing poison propagation on `io.wb.bits.corrupt`** (`src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala:1003`):
   ```scala
   io.wb.bits.hasData := writeback_data && !s3_tag_error_wb
   io.wb.bits.dirty := s3_coh === ClientStates.Dirty
   io.wb.bits.data := s3_data.asUInt
   io.wb.bits.corrupt := s3_tag_error_wb || s3_data_error_wb
   ```
   Because refill writes fresh valid L1 DataArray ECC bits when installing the line, a later read does not trigger `readline_error_delayed` (`s3_data_error_wb = 0`). `io.wb.bits.corrupt` is therefore driven to `0` while `report_to_beu` stays `0` (as expected for an L2-originated error).
2. **Replacement victim poison is not read** (`MainPipe.scala:359-365` vs `:385-387`):
   `s1_extra_meta` is muxed only by `s1_tag_ecc_match_way`, which is zero on a miss replacement; while `s1_repl_tag`, `s1_repl_coh`, and `s1_repl_pf` read via `s1_repl_way_en`, victim `extra_meta.error` is not read or pipelined to S2/S3.
3. **Full-core `KunminghuV2Config` impact**:
   - `KunminghuV2Config` enables inclusive L2 (`tl2chi`), `enableDataECC`, and `enablePoison`. An L2 uncorrectable data ECC sends `GrantData(denied=0, corrupt=1)`, which `MissQueue.scala:691,923` forwards into `refill_info.error.tl_corrupt` and `MainPipe` stores into `extra_meta.error`.
   - `WritebackQueue.scala:232,240,249,257,268-270` forwards `req.corrupt = 0` directly onto TileLink Channel C `ProbeAckData` / `ReleaseData`.
   - In `coupledL2` (`tl2chi/MainPipe.scala:580`: `dataErr = Mux(wen_c, req_s3.corrupt, meta_s3.dataErr)`, and `tl2chi/MSHR.scala:1116-1118`: `meta.dataErr := c_resp.bits.corrupt`), L2 overwrites rather than ORs its stored `meta.dataErr` with L1's `corrupt = 0`, silently clearing the data error flag.

Note: `kunminghu-v3` already handles poison writeback on both Probe and Replacement paths (PR #6821), so this issue only affects `kunminghu-v2`.

## Expected behavior

Per TileLink 1.8.0 (§4.5, Tables 3.7/8.9/8.11/8.14), a resident line marked poisoned (`extra_meta.error`) written back via `ProbeAckData` or `ReleaseData` should carry `corrupt = 1` (and send data even when `alwaysReleaseData = false` so Channel C can carry `corrupt`), while keeping `report_to_beu = 0` so L2 poison is not reported as a local L1 SRAM ECC fault.

## Environment

- Software
  - Operating system: Ubuntu 24.04.3 LTS
  - gcc version: gcc (Ubuntu 13.3.0-6ubuntu2~24.04.2) 13.3.0
  - java version: openjdk version "21.0.13.1"
  - mill version: 0.12.3
  - verilator version: Verilator 5.052 2026-09-05 rev v5.052
- Repo
  - XiangShan commit id: `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` (`coupledL2` submodule `88c39b9e3e4a6bc2c725013216c4da96fb89f3ec`)
- Build & Run
  - Build command: `make sim-verilog NO_XSDEV_IMAGE=1 CONFIG=KunminghuV2Config`
  - Run command: `./run.sh <XiangShan>/build/rtl before` (standalone Verilator testbench compiling `MainPipe.sv`, `Arbiter4_MainPipeReq.sv`, `AMOALU.sv`)

## To Reproduce

Reproducer package (`issue-7300-repro.zip`, containing `tb_mainpipe_poison_wash.cpp`, `run.sh`, `README.md`) will be attached below.

Run `./run.sh <XiangShan>/build/rtl before` against `MainPipe.sv` generated from `KunminghuV2Config` (using `coupledL2`-accurate `probe_need_data=0`):

| Test case | Observed on unpatched `f2145ad6d` |
| --- | --- |
| 1. Probe(`toN`, `probe_need_data=0`) hitting Dirty line installed with `GrantData(denied=0, corrupt=1, toT)` | cyc 16: `hasData=1, dirty=1, param=TtoN, voluntary=0`, **`corrupt=0`** (poison dropped), `report_to_beu=0` |
| 2. Miss refill (`0x4040`) replacing way 1 poisoned Dirty victim (`0x40`) | cyc 3: `voluntary=1, addr=0x40, way_en=0x2`, **`corrupt=0`** (victim poison unread), `report_to_beu=0` |
| 3. Positive control: Dirty line with local SRAM ECC `readline_error_delayed=1` | cyc 3: `corrupt=1, report_to_beu=1` |
| 4. Negative control: clean Dirty line | cyc 3: `corrupt=0, report_to_beu=0` |

## Additional context

Proposed fix:
- Read victim-way `s1_repl_extra_meta.error` in S1 via `s1_repl_way_en`, pipeline `s2_repl_flag_error` into S2, and stage both `s3_flag_error_wb` and `s3_repl_flag_error_wb` with `s2_fire_to_s3`.
- Compute `writeback_poison = Mux(s3_need_replacement, s3_repl_flag_error_wb.asUInt.orR, s3_flag_error_wb.asUInt.orR)`, force `writeback_data` when `writeback_poison && s3_coh.state =/= ClientStates.Nothing`, and set `io.wb.bits.corrupt := s3_tag_error_wb || io.wb.bits.hasData && (s3_data_error_wb || writeback_poison)`.
- A verified patch targeting `kunminghu-v2` (tested before/after on regenerated `KunminghuV2Config` `MainPipe.sv` with all 4 cases above passing) is ready; I can submit a PR once maintainers confirm.
[issue-7300-repro.zip](https://github.com/user-attachments/files/36551155/issue-7300-repro.zip)
