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

In `CoupledL2`'s CHI RN-F, `TXREQ` backpressure stalls snoop responses even when `TXRSP` and `TXDAT` are idle and ready. This `TXRSP/TXDAT -> TXREQ` reverse dependency violates AMBA 5 CHI §2.10.1. In `TestTopZhuJiang`, the Home Node waits on those stalled responses and stops accepting requests, closing a deadlock loop until `RXSNP_Verification_Assert.sv:110` fires.

#### Root cause

1. **`TXREQ` blocks admission at `15/16` occupancy.** With stage 2 idle (`s2ReturnCredit == 0`), the reserved pipeline credit raises `inflightCnt` to `16` with 15 queued entries, asserting `TXREQ.io.toReqArb.blockMSHRReqEntrance`.
2. **`RequestArb` gates all MSHR channels together.** Both `TXREQ.blockMSHRReqEntrance` and `GrantBuffer.blockMSHRReqEntrance` force `RequestArb.io.mshrTask.ready` low for every MSHR task, blocking the reserved snoop MSHR (`M15`) from issuing `TXRSP` (`SnpResp`, `SnpRespFwded`) or `TXDAT` (`SnpRespData`, `CompData` DCT).
3. **`MSHRCtl` shares one arbiter across all destinations.** All `mainpipe` tasks share one round-robin arbiter (`fastArb` on `kunminghu-v2`, `twoLevelArb` on `kunminghu-v3`), so a blocked `TXREQ` or `GrantBuffer` (`txChannel == 0`) task can head-of-line block a pending `TXRSP`/`TXDAT` task before selection.

```scala
// TXREQ.scala:57-69 (kunminghu-v2) / 58-70 (kunminghu-v3)
val s2ReturnCredit = pipeStatus_s2.valid && !(pipeStatus_s2.bits.mshrTask && pipeStatus_s2.bits.toTXREQ)
val inflightCnt = PopCount(Cat(pipeStatus_s2_s5.map(s => s.valid && s.bits.mshrTask && s.bits.toTXREQ))) +
  1.U - s2ReturnCredit.asUInt + queueCnt
io.toReqArb.blockMSHRReqEntrance := inflightCnt >= mshrsAll.U

// GrantBuffer.scala:326 (kunminghu-v2 & kunminghu-v3)
io.toReqArb.blockMSHRReqEntrance := noSpaceForMSHRReq || noSpaceWaitSinkEForMSHRReq || noSpaceForMSHRPft.getOrElse(false.B)

// RequestArb.scala:114-118 (kunminghu-v2, with isDefined guards) / 116-119 (kunminghu-v3)
io.mshrTask.ready := !io.fromGrantBuffer.blockMSHRReqEntrance && !s1_needs_replRead && !(mshr_task_s1.valid && !s2_ready) &&
  !io.fromTXDAT.blockMSHRReqEntrance && !io.fromTXRSP.blockMSHRReqEntrance && !io.fromTXREQ.blockMSHRReqEntrance

// MSHRCtl.scala:180-181 (kunminghu-v2: fastArb) / 179-185 (kunminghu-v3: twoLevelArb)
val mshrTaskArb = twoLevelArb(mshrs.map(_.io.tasks.mainpipe), mshrTask, Some("mshr_task"))
io.mshrTask <> mshrTask
```

#### Wait cycle in `TestTopZhuJiang` (`DualCoreNocConfig`, 100-cycle DDR)

With `N = 15` Slice 1 misses, `RXSNP_Verification_Assert.sv:110` fires at cycle `33,151`; with `N = 14`, all requests complete at cycle `5,755`:

1. **Core 0 Slice 1 stalls `M15`.** Core 0 holds dirty `X0..X14`. At `5,149`, `TXREQ` reaches `15/16` and asserts `blockMSHRReqEntrance`. Core 1 requests `X0`, causing `SnpUniqueFwd`; Core 0 L1 returns `ProbeAckData` at `5,155`. At `5,156`, `M15` requests `MainPipe` (`io_tasks_mainpipe_valid = 1`) to send `SnpRespFwded`/`CompData` while external `TXRSP` and `TXDAT` are idle and ready (`valid = 0, ready = 1`), but `RequestArb` holds `io_mshrTask_ready = 0`.
2. **HF0 stops accepting requests.** In `DongJiang` (`HF0`), `X0..X13` occupy all `14/14` usable REQ ways of `PosSet(1,0)` waiting on Core 0's responses. `X14` sets `frontends_1.reqTaskBuf.hasLockReg = 1`, filling `reqTaskBuf[1]` to `16/16` (`frontends_1.io_rxReq.ready = 0`).
3. **Ring ejection stalls.** `HF0.lan_0_pipe_0` stalls on `dirBank = 1`, filling `ring_stop_hnf_0_id_0x0.reqChannelTap.eject_buf_1` to `5/5` (`io_enq_ready = 0`).
4. **Core 0 cannot drain `TXREQ`.** All `11/11` stops on `XiJiang` `rings(1)` fill (`ring1_flits_11 = 11`), holding `CC0 reqChannelTap.taps_1.io_inject.ready = 0`. `TXREQ` stays at `15/16`, leaving `X1` stalled at `RXSNP` for `28,001` cycles until `RXSNP_Verification_Assert.sv:110` fires.

### Expected behavior

`TXRSP` and `TXDAT` snoop responses should proceed independently of `TXREQ` or `GrantBuffer` backpressure (AMBA 5 CHI §2.10.1). `TestTopZhuJiang` should drain at `N = 15`, and standalone `TL2CHICoupledL2` should return `SnpResp` while `TXREQ` credits are withheld.


### Environment

- **`TestTopZhuJiang` (`kunminghu-v3`):** `XiangShan` @ `0028c75b86`, `XSCache` @ `823359466494eb56dce7d8ce1496d9f58c0c1da3`, `ZhuJiang` @ `dfcf69662f7682bbc36410b5763cc285956534c8` (all four cited RTL files are identical on `kunminghu-v3` HEAD `32c5de5b56` / `XSCache` `master` `cfd98335ca`).
- **Topology:** `TestTopZhuJiang(numCores = 2, numULAgents = 0, banks = 4)`, 4-bank 128 KiB L2 (`pfCtrlFromCore = 0`, `dataCheck = None`, `enablePoison = false`). Main run uses `DualCoreNocConfig.copy(djParamsOpt = None)` (`nrPoS = 128`, 14 usable ways/set, `nrReqBuf = 32`, 16 MB LLC, 11-node ring); compact run uses default `TestTopZhuJiangConfig.dualCore`.
- **Clients:** Each synthetic TileLink client has 64 source IDs, holds reset 100 cycles, keeps B/D ready, sends immediate `GrantAck`, and runs under upstream Rocket-Chip `TLMonitor` (`TestTopZhuJiang.scala:114`). Clients 0 and 1 have 39 and 59 requests outstanding at cycle `5,184` (matching `MissQueue` D/E handshakes rather than a 16-entry L1D miss queue; a separate two-core EMU run with a 16-entry L1D showed a transient `M15` stall that cleared when `TXREQ` dropped from 15 to 14).
- **Standalone `TL2CHICoupledL2` (`kunminghu-v2`):** `XiangShan` @ `b9764a813920b83b3e93794ea1b592835b3adad9`, `coupledL2` @ `88c39b9e3e4a6bc2c725013216c4da96fb89f3ec` (cited lines match `CoupledL2` `kunminghu-v2` `a16664e960` and `master` `5d321a4723`), `KunminghuV2Config`.
- **Toolchain:** Verilator `5.052`, `clang++ 21.1.8`, `layers-TestTop-Verification-Assert.sv` required and enabled by `build.sh`.

### To Reproduce

[coupledl2-txreq-blockmshr-snoop-deadlock.zip](https://github.com/user-attachments/files/36992471/coupledl2-txreq-blockmshr-snoop-deadlock.zip)

1. Extract `coupledl2-txreq-blockmshr-snoop-deadlock.zip` (`build.sh` verifies `SHA256SUMS` automatically):

```bash
unzip coupledl2-txreq-blockmshr-snoop-deadlock.zip -d repro
```

2. Copy `repro/TestTopZhuJiang_DualCore4BankProdDJ.scala` to `XSCache/src/test/scala/`, add `TestTopZhuJiang.scala` and `TestTopZhuJiang_DualCore4BankProdDJ.scala` to `XSCache.sources` in `build.mill`, and elaborate from the `kunminghu-v3` root:

```bash
mill -i XSCache.runMain zhujiang.TestTopZhuJiang_DualCore4BankProdDJ \
  -td build/zj_dualcore_4bank_proddj --target systemverilog --split-verilog
```

3. From `repro`, build `sim_prod` and run the `N = 15` trigger and `N = 14` control:

```bash
bash build.sh --target prod --rtl-dir /path/to/build/zj_dualcore_4bank_proddj
./sim_prod --n-misses 15 --ddr-latency 100
./sim_prod --n-misses 14 --ddr-latency 100 --expect-pass
```

`N = 15` fires `RXSNP_Verification_Assert.sv:110` on `X1` (`0x000010000048 << 3 = 0x80000240`) at cycle `33,151`:

```text
[33151] %Error: RXSNP_Verification_Assert.sv:110: Assertion failed: stallCnt full! maybe there is a deadlock! addr => 0x000010000048 req_opcode => 23 txn_id => 65
```

| Variant (`L = 100` cycles / 40 ns) | Result |
|---|---|
| `--n-misses 15` | **Deadlock:** `RXSNP_Verification_Assert.sv:110` at cycle `33,151` (`exit 1`) |
| `--n-misses 14 --expect-pass` | **Pass:** `53 + 95` requests drain at cycle `5,755`, `15/15` snoop grants (`exit 0`) |
| `--n-misses 15 --nosnoop --expect-pass` | **Pass:** `40 + 60` requests drain at cycle `9,784` (`exit 0`) |

With `--ddr-scale 1`, `L = 120` and `L = 150` trigger the same assertion at cycles `33,211` and `33,301`.

**Additional checks in `repro/README.md`:**
- **`sim_track1` (compact `djParamsOpt`):** `RXSNP_Verification_Assert.sv:110` across DDR latencies `1..150` cycles (e.g., cycle `33,997` at `L = 100`), plus a 14-miss + 1 dirty-eviction `i2_txreq` trigger at cycle `33,937`.
- **`sim_chi` (standalone `kunminghu-v2` `TL2CHICoupledL2`):** `N = 15` stalls `10,500` cycles (`0` `TXRSP`/`TXDAT` flits); one `tx_req_lcrdv` pulse drains `ReadUnique` at `+2` and releases `SnpResp(0x101)` at `+7`; `N = 14` responds in `+13`.
- **`TLMonitor` liveness:** `--inject-bad-mask-core 0|1` triggers `TLMonitor_21_Verification_Assert.sv:717` on both ports.


### Additional context

_No response_
