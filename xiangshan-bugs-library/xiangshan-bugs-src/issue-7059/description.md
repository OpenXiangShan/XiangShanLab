[trigger-misalign-repro.zip](https://github.com/user-attachments/files/35402650/trigger-misalign-repro.zip)

### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue. 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant. 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the default branch. 我已经使用默认分支最新的 commit 复现了问题。
- [x] If this report was generated with AI assistance (otherwise leave unchecked), I have verified the correctness of its content. 如果这是由 AI 生成的（否则请不要勾选），我已经验证了内容的正确性。

### Branch

kunminghu-v2

### Describe the bug

On `kunminghu-v2` at [`5c94a1cc`](https://github.com/OpenXiangShan/XiangShan/commit/5c94a1cc1074dfcde70c24bc5af746c9e7623d8b), both scalar misaligned stores and misaligned vector segment loads can raise an `mcontrol6` breakpoint for an address below every byte accessed by the instruction.

Both tests use `EA = buf+13` and `tdata2 = buf+8` (`EA-5`), an address outside the accessed byte set:

| Path | Access | Expected | Observed on v2 |
|---|---|---|---|
| Scalar store | `sd` at `EA`, accessing `[EA, EA+8)` | No breakpoint | `mcause=3`, `mepc=0x80000188` (the `sd` PC), `mtval=tdata2=0x800003b8` |
| Vector segment load | `vlseg2e32.v` with `vl=1, EEW=32, LMUL=1, nf=2, vstart=0`, accessing 4 bytes at `EA` and 4 bytes at `EA+4` | No breakpoint | `mcause=3`, `mepc=0x80000198` (the `vlseg2e32.v` PC), `mtval=tdata2=0x800003c8` |

For each path, a trigger at the real `EA` fires normally, an aligned-access control fires normally, and disabling the trigger suppresses the breakpoint while preserving correct memory data.

The same scalar-store binary does **not** produce the false hit on `kunminghu-v3` at [`120f25407`](https://github.com/OpenXiangShan/XiangShan/commit/120f25407b34454154b8ef8a5605784ceac908b0). This version contrast is limited to the scalar-store case; the v3 vector path was not tested.

This issue was found during our internal verification process.

### Expected behavior

Neither instruction accesses `buf+8`, so a trigger at that address should not fire. A trigger at the lowest accessed address `EA = buf+13` should fire.

For `mcontrol6.select=0`, the debug specification defines the lowest accessed address as a compare value and recommends additional compare values for other accessed addresses. *Combined Accesses* describes vector accesses as individual SEW-sized accesses:

- [`hwbp_registers.xml`, mcontrol6 `select`](https://github.com/riscv/riscv-debug-spec/blob/40e5c35/xml/hwbp_registers.xml#L799-L809)
- [`Sdtrig.adoc`, *Combined Accesses*](https://github.com/riscv/riscv-debug-spec/blob/40e5c35/Sdtrig.adoc#L238-L246)

### Environment

- Hardware
  - CPU: AMD EPYC 7H12, 256 logical CPUs
  - Memory: 1007 GiB
  - Storage: 879 GB root filesystem
- Software
  - OS: Ubuntu 24.04.3 LTS
  - Host gcc: 13.3.0; clang: 19.1.1 (RVV workload assembly)
  - Java: OpenJDK 21.0.13.1
  - Verilator: 5.052
  - mill: 0.12.3 for v2; 0.12.17 for v3
- Repo
  - XiangShan v2 commit: `5c94a1cc1074dfcde70c24bc5af746c9e7623d8b`
  - XiangShan v3 comparison commit: `120f25407b34454154b8ef8a5605784ceac908b0`
  - EMU SHA-256: v2 `9d6dbb2001bfd623d718c4d8682f9258e72d32b11d371e7e46514ab6a9ca4443`; v3 `c53616ab4d4f9a54e3029e073e9fffe1fac56fee8bc2ef82dc3fca66a8224446`
  - NEMU/Spike: not used; runs use `--no-diff`
- Build & Run
  - v2 EMU: `make emu NO_XSDEV_IMAGE=1 CONFIG=KunminghuV2Config EMU_TRACE=1 EMU_THREADS=8 -j$(nproc)`
  - v3 EMU: `make emu NO_XSDEV_IMAGE=1 CONFIG=DefaultConfig EMU_TRACE=1 EMU_THREADS=8 -j$(nproc)`
  - Run: `./emu --no-diff --ram-size=128MB --max-cycles=1000000 --image=<workload>.bin`

### To Reproduce

Download `trigger-misalign-repro.zip`, which contains self-contained `.S` sources, prebuilt `.bin` images, the linker script, build instructions, and disassembly. No C runtime, difftest model, or external scratch memory is required. Run the two images directly:

```bash
./emu --no-diff --ram-size=128MB --max-cycles=1000000 \
  --image=store_misalign_trigger.bin

./emu --no-diff --ram-size=128MB --max-cycles=1000000 \
  --image=vector_misalign_trigger.bin
```

The store program arms `mcontrol6` with `tdata1=0x6000000000000042` and the vector program uses `0x6000000000000041`; both select address/EQ matching and breakpoint action in M-mode with `mstatus.MIE=1`. Their trap handlers print `FALSE_HIT_COUNT`, `mcause`, `mepc`, `mtval`, and `tdata2`. The specification-conforming count is zero. The archive README also describes the EA positive control and disabled negative control.

The tested image SHA-256 values are `6f0341b5ec512f455cdbfa6b0e4d18988fbd6c687e20027fe828beba282ee005` for the scalar store and `3e994078c82053dbcc3ce2170f026c3f89c91b267abbef74bff4c939b61c6a9e` for the vector load.
