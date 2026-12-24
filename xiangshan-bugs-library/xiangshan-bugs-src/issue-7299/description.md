## Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything relevant.
- [x] I have reproduced the issue using the latest commit on the target branch.
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the [AI use requirements](https://github.com/OpenXiangShan/XiangShan/blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.
- [x] (Optional) I plan to submit a PR to address this issue.

## Branch

`kunminghu-v3`

## Describe the bug

In `src/main/scala/device/AXI4DMAC.scala` (`SimTop` / `SimMMIO` simulation DMA device mapped at `0x40003000` in `DefaultConfig`), `masterBundle.aw.bits.addr` and `masterBundle.ar.bits.addr` are driven directly from the MMIO-writable registers `dstAddrReg` and `srcAddrReg`:

```scala
// src/main/scala/device/AXI4DMAC.scala:95-115
masterBundle.ar.valid := (state_axi === State_axi.sAr)
masterBundle.ar.bits.addr := srcAddrReg(47,0)
...
masterBundle.aw.valid := (state_axi === State_axi.sAw)
masterBundle.aw.bits.addr := dstAddrReg(47,0)
```

`RegMap.generate` (`utility/src/main/scala/utility/RegMap.scala:29-30`) updates `dstAddrReg` / `srcAddrReg` on `in.w.fire` even while an AXI master request is in flight. When `AWVALID && !AWREADY` (for example under memory or IOPMP backpressure), a core MMIO write to `dstAddrReg` (`0x40003008`) changes `AWADDR` during the stall before the handshake completes. Downstream `AXI4RAM` latches the updated address on `AW` fire and writes the DMA payload to the new destination while leaving the original destination untouched.

`ARADDR` has the same issue with `srcAddrReg` (`0x40003000`). (`len`, `size`, `burst`, and `id` are constants and are unaffected.)

This reproduces directly on an unmodified `DefaultConfig` `emu` from bare metal. Note that `AXI4DMAC` is in `SimMMIO` (simulation peripheral for IOPMP/IOMMU/DMA testing), not inside `XSTop`, and does not exist on `kunminghu-v2`.

## Expected behavior

Per AMBA AXI4 (ARM IHI 0022), once `AWVALID` (or `ARVALID`) is asserted, `AWADDR` (or `ARADDR`) must stay stable until `READY` completes the handshake. A subsequent MMIO write to `dstAddrReg` / `srcAddrReg` during a stalled beat must not change the in-flight transaction; it should only take effect on the next transaction.

In the minimal bare-metal test below, the original destination `0x80000a40` should receive the source data `0xA1`, and the later-written destination `0x80000a00` should keep its initial value `0x5A`.

## Environment

- Software
  - Operating system: Ubuntu 24.04.3 LTS
  - gcc version: gcc (Ubuntu 13.3.0-6ubuntu2~24.04.2) 13.3.0
  - java version: openjdk version "21.0.13.1"
  - mill version: 0.12.17
  - verilator version: Verilator 5.052 2026-09-05 rev v5.052
- Repo
  - XiangShan commit id: `03e7d62e9596882d9937e88454f0f40fabbcb8a9` (reproduced on `7b0dd7002da9ef82ba792fe0a901344a46e78a84`; `src/main/scala/device/AXI4DMAC.scala` is unchanged)
- Build & Run
  - Build command: `make emu NO_XSDEV_IMAGE=1 CONFIG=DefaultConfig EMU_TRACE=1 EMU_THREADS=8`
  - Run command: `./build/emu --no-diff --ram-size=128MB --max-cycles=3000000 --image=probe.bin`

## To Reproduce

Reproducer package (`issue-7299-repro.zip`, containing `probe.c`, `start.S`, `link.ld`, `Makefile`, `run.sh`, `README.md`) will be attached below.

Build with `riscv64-unknown-elf-gcc` (`make clean all`), which places `dst_new=0x80000a00` (`0x5A`), `dst_old=0x80000a40` (`0x5A`), `src_a=0x80000a80` (`0xA1`), `src_b=0x80000ac0` (`0xB2`), and follow-up `dst_c=0x80000c40` / `src_c=0x80000c00` (`0xC3`).

Steps:
1. Program `AXI4DMAC` (`0x40003000`: `SRC=+0x00`, `DST=+0x08`, `CFG=+0x10`) for a 32-byte transfer from `0x80000a80` to `0x80000a40` while generating memory-port backpressure so `AWVALID=1 && AWREADY=0`.
2. During the AW stall, write `DST=0x80000a00`.
3. After `done=1` and `CBO.INVAL`, read back both destinations and run a follow-up DMA to `dst_c=0x80000c40`.

Observed on unmodified `kunminghu-v3 @ 7b0dd7002` `DefaultConfig` `emu`:
- Core stdout: `done=1`, **`old class=S` (`0x5A...`)**, **`new class=A` (`0xA1...`)** (data was written to `dst_new` instead of `dst_old`).
- Waveform (`TOP.SimTop.cpu.l_simMMIO.dmac`):

| emu cycle | event (unpatched `7b0dd7002`) |
| ---: | --- |
| 27204 | `AWVALID=1`, `AWREADY=0`, `AWADDR=0x80000a40` |
| 27335 | MMIO writes `dstAddrReg=0x80000a00` → **`AWADDR` changes to `0x80000a00` while `AWVALID=1, AWREADY=0`** |
| 29172 | `AWVALID && AWREADY` handshakes with updated `AWADDR=0x80000a00` |
| 29173 | `AWVALID` deasserts |

## Additional context

Proposed fix:
- Hold the sampled address whenever the channel was stalled on the previous cycle (`stalledPrev = RegNext(valid && !ready, false.B)`): on the cycle `VALID` rises (`!stalledPrev`), forward the live register (zero extra latency) and latch it into `*AddrHold`; for the rest of the stall — including the `READY` handshake cycle — drive `*AddrHold`.
- A verified patch applying this hold to both AW and AR (tested before/after on full `DefaultConfig` `emu`) is ready; I can submit a PR once maintainers confirm.

[issue-7299-repro.zip](https://github.com/user-attachments/files/36551134/issue-7299-repro.zip)
