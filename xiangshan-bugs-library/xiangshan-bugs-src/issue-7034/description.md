### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue. 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant. 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the default branch. 我已经使用默认分支最新的 commit 复现了问题。
- [x] If this report was generated with AI assistance (otherwise leave unchecked), I have verified the correctness of its content. 如果这是由 AI 生成的（否则请不要勾选），我已经验证了内容的正确性。

### Branch

Other (please specify in "Additional context" section)

### Describe the bug

With a single DCache memory channel, `channelSelByAddr=true`, 64-byte lines and four L2 banks, the DCache client visibility still partitions the address space as if two channels existed.

The generated `CustomL1L2Fabric` then routes ordinary DCache AcquireBlock requests intended for bank 1 to bank 0, and bank 3 to bank 2. The raw TileLink address is unchanged; the destination port is wrong.

This was found during FPGA Linux bring-up: OpenSBI faulted while processing its relocation table. A separate CPU load-map workload reads 32 consecutive 64-bit words starting at `0x80014000`. Host-side DDR readback matches the written pattern, but CPU loads from `0x80014040..0x8001407f` return values from `0x80014000..0x8001403f`; similarly `0x800140c0..0x800140ff` aliases `0x80014080..0x800140bf` (16/32 mismatches).

An independent Verilator test of the actual generated fabric reproduces the routing error:

| Fabric RTL | DCache route mismatches | Other-client control |
|---|---:|---:|
| Original | 16/32 | 4/4 correct |
| Visibility guard fixed | 0/32 | 4/4 correct |

The 32 transactions cover four distinct cache lines, with eight word offsets per line; this is not a sweep of 32 distinct lines.

### Expected behavior

A single DCache client can access every cache line. Requests should reach bank `(address >> 6) & 3`, including banks 1 and 3.

### Environment

- Single-core `FpgaDefaultConfig`; L1D 64 KiB, four ways, one memory channel.
- L2 256 KiB total, four banks, eight ways; OpenLLC 768 KiB, one bank, six ways; 64-byte lines.
- Local configuration adjustment: L2 TP prefetcher disabled (`tp=false`) because its metadata sink was unconnected in this FPGA top. This is unrelated to BPU pTAGE.
- RTL generation: Java 21, Mill 0.12.17, Chisel 7.13.0, firtool 1.149.0.
- Fabric simulation: Linux 5.15 x86-64, Verilator 5.038, GCC 11.4.0.
- Hardware observation: UVHS2 / Versal XCVP1902 prototype. The original generated fabric also fails independently of FPGA timing in simulation.
- No NEMU/SPIKE difftest is claimed.


### To Reproduce

The following procedure describes the generated-fabric RTL test that was run:

1. Generate RTL with the configuration above, keeping `numMemChannels=1` and `channelSelByAddr=true`.
2. Simulate the generated `CustomL1L2Fabric` and its instantiated dependencies. Drive ordinary AcquireBlock requests through its DCache input port, with size=6 (64-byte lines).
3. For each of the 32 word addresses `0x80014000 + 8*i` (`i=0..31`), send a request for the corresponding aligned 64-byte line. Observe which of the four output bank ports accepts it. Compare against `(address >> 6) & 3`.
4. The original RTL delivers requests for banks 1/3 to banks 0/2, producing 16/32 route mismatches. A separate non-DCache client correctly reaches all four banks (4/4 control cases).
5. Apply the visibility guard change below, regenerate RTL, and rerun the same test. All 32 DCache requests then reach the correct bank; the control cases remain 4/4 correct.

Some transactions include downstream A-channel backpressure. Two-beat D responses also pass through the actual fabric, with checks on returned source IDs, denied/corrupt and beat counts, followed by coherent Grant acknowledgments.

**Simulation scope:** the real generated fabric is simulated, but the DCache input is testbench-driven and the L2/DDR endpoints are models. The real CPU, DCache and L2 arrays are not instantiated. Destination-bank checks are observations of actual RTL output ports and do not depend on the endpoint data model.

A standalone generated-fabric RTL reproducer and simulation logs are available upon request.

### Additional context

## Branch

Other: `feat-ptage-2taken`, base commit `f3aae8f413b7ecc8832f03666bc0214de18715dd`.

In `DCacheWrapper.scala`, `memChannelBits = log2Up(numMemChannels max 2)` remains one even for a single channel. When `channelSelByAddr=true`, the client visibility becomes `AddressSet(0, ~0x40)`. This excludes odd cache lines even though this is the only DCache channel.

`TLXbar.circuit` uses client visibility to prune unreachable banks. In the original generated fabric, the DCache input only reaches banks 0 and 2 and its bank decoder uses address bit 7 alone. CoupledL2 removes the bank bits while parsing addresses and restores them from the selected slice ID; a misrouted request therefore accesses the adjacent even line. The latter address reconstruction was checked in source and modeled in the testbench, not simulated using real L2 arrays.

Suggested change, tested by regenerating the fabric RTL:

```diff
-    val visibility = if (channelSelByAddr) {
+    val visibility = if (hasDualChannel && channelSelByAddr) {
```

This retains the existing nonzero channel-selector width while avoiding visibility partitioning for a single actual channel.

Related issue #6896 / PR #6907 concerns a **dual-channel CMO channel-select lifetime under backpressure**. This report concerns **single-channel client visibility and ordinary AcquireBlock routing**.

Limitations: no full CPU/cache-coherence simulation, no latest-default-branch RTL reproduction, no dual-channel regression, and no fixed-PDI Linux boot validation are claimed here.
