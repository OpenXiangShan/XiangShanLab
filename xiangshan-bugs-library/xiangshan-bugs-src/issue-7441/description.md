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

In `DefaultConfig(1)`, `XSTop` instantiates an 8-record RISC-V RAS Error-Record Register Interface (`TLRERIErrorAdapter` / `ErrorRecordInterface`) at MMIO `0x3801_0000..0x3801_0FFF` (`SoC.scala:76`, `L2Top.scala:71`, `Parameters.scala:595`).

Per the ratified RISC-V RERI v1.0 specification (Table 3 & §2.4.1), the 2-bit signaling fields `control_i.UECS` (`[7:6]`), `control_i.UEDS` (`[5:4]`), and `control_i.CES` (`[3:2]`) encode the configured **signaling priority level**:
- `00`: Signaling disabled
- `01`: Low-priority RAS signal
- `10`: High-priority RAS signal
- `11`: Platform-specific

Although `ErrorRecordInfo` (`src/main/scala/device/reri/ErrorRecord.scala:273-286`) emits each enabled notification's 2-bit `level` on `uecNotification`, `uedNotification`, and `ceNotification` (and the control registers accept and retain both `01` and `10` per `Bundle.scala:154` / `RERIControl_dcachedataModule.sv:88`), **`RERIErrorAdapter` (`src/main/scala/device/reri/RERIErrorAdapter.scala:88-91`, confirmed in `build/rtl/RERIErrorAdapter.sv:103-108`) completely discards `level`** (so CIRCT dead-code-eliminates `io_*Notification_bits_level` from the elaborated netlist) and routes exclusively by error class:

```scala
  io.nmi := reri.io.uecNotification.valid
  io.extern_interrupt := reri.io.uedNotification.valid || reri.io.ceNotification.valid
```

Because `io.nmi` feeds `nmi_31` (`MemBlock.scala:1297`, RNMI `mncause = 0x8000_0000_0000_001f`) and `io.extern_interrupt` feeds PLIC (`Top.scala:201`, IRQ 65 -> `PLIC_PENDING[2]` bit 1):
1. **Low-priority `UECS = 01` (`control_0 = 0x41`) erroneously fires high-priority unmaskable RNMI (`mncause = 0x8000_0000_0000_001f`)**, even when `mstatus.MIE = 0`.
2. **High-priority `UEDS = 10` (`control_0 = 0x21`) erroneously fails to assert NMI** and instead asserts only maskable PLIC pending bit 65 (`0x00000002_00000000`).
3. **High-priority `CES = 10` with `CECE = 0` (`control_0 = 0x09`) erroneously fails to assert NMI** and instead asserts only maskable PLIC pending bit 65 (`0x00000002_00000000`).

#### Observed Full-Core `./build/emu` Bare-Metal `.S` Output (Verbatim from `poc/reproduced.log`)

```text
emu compiled at Dec 25 2026, 00:51:29
[INFO] init for constantin: loaded from init.
Using simulated 1048576B flash
Core  0's Commit SHA is: 015c647a02, dirty: 0
Using simulated 8386560MB RAM
The image is poc/build/poc.bin
WIN=0x000020b4:00002834
C0_UECS00=00800009
W1_UECS01_NMI=800000000000001f 00000041
W2_UEDS10_PLIC=0000000200000000 00000021
W3_CES10_PLIC=0000000200000000 00000009
ARCH_BUG07_CONFIRMED=true
BUG_REPRODUCED=true
Core 0: HIT GOOD TRAP at pc = 0x80000268
Core-0 instrCnt = 2,960, cycleCnt = 25,025, IPC = 0.118282
```

- `C0_UECS00=00800009` (Control): EID expiry sets `status_0.V=1, UEC=1` with `UECS=00` -> `0` RNMI, `0` PLIC pending.
- `W1_UECS01_NMI=800000000000001f 00000041`: `UECS=01` (low priority, confirmed by `control_0` readback `0x41`) fires unmaskable RNMI `mncause = 0x8000_0000_0000_001f` with `mstatus.MIE = 0`.
- `W2_UEDS10_PLIC=0000000200000000 00000021`: `UEDS=10` (high priority, readback `0x21`) fires `0` RNMIs and asserts PLIC pending bit 65 (`0x2 << 32`).
- `W3_CES10_PLIC=0000000200000000 00000009`: `CES=10` (high priority, readback `0x09`) fires `0` RNMIs and asserts PLIC pending bit 65 (`0x2 << 32`).


### Expected behavior

Per RERI v1.0 Table 3 & §2.4.1, `RERIErrorAdapter` must aggregate notifications across all 8 records by their programmed 2-bit **priority level** rather than error class alone:

| Configured signal | Required sink | Observed sink (bug) |
|---|---|---|
| `UECS = 00` / `UEDS = 00` / `CES = 00` | None (disabled) | None (OK) |
| `UEC` with `UECS = 01` | Low-priority sink (PLIC) | High-priority RNMI (`nmi_31`) |
| `UED` with `UEDS = 10` | High-priority sink (RNMI) | Low-priority PLIC (IRQ 65) |
| `CE` with `CES = 10`, `CECE = 0` | High-priority sink (RNMI) | Low-priority PLIC (IRQ 65) |

### Environment

- **Repository**: `OpenXiangShan/XiangShan`
- **Branch**: `kunminghu-v3`
- **XiangShan HEAD**: `015c647a026c519a437c7c20937458a62647c5a0` (`dirty: 0`)
- **Config Reachability**: `DefaultConfig(1)` → `XSTop` → `XSTile` → `L2Top` → `TLRERIErrorAdapter` → 8-record `ErrorRecordInterface` (MMIO `0x3801_0000..0x3801_0FFF`, PLIC `0x3c00_0000`)

### To Reproduce

Files under `poc/` [poc.zip](https://github.com/user-attachments/files/36839338/poc.zip):
1. `poc/poc.S`: Standalone bare-metal RISC-V assembly test exercising `CTRL-0` (`UECS=00`), `WIT-1` (`UECS=01`), `WIT-2` (`UEDS=10`), and `WIT-3` (`CES=10`) via RERI record 0 EID injection (`0x3801_0040`/`0x3801_0048`), observing `mncause` (`0x742`) and PLIC pending (`0x3c00_1000..0x3c00_100c`).
2. `poc/link.ld`: Bare-metal linker script placing `_start` at `0x80000000`.
3. `poc/run_poc.sh`: Self-contained build + run + verification script invoking `./build/emu --no-diff` (exits `0` iff all 4 cases match and `BUG_REPRODUCED=true` + `HIT GOOD TRAP` are observed).
4. `poc/reproduced.log`: Verbatim observed output from this machine.

Commands:

```bash
./run_poc.sh
```

### Additional context

#### Recommended RTL Fix

In `src/main/scala/device/reri/ErrorRecord.scala:353` and `src/main/scala/device/reri/RERIErrorAdapter.scala:88-91`, aggregate per-record notifications by their 2-bit `level` across all 8 records rather than selecting one notification per error class: OR all valid notifications with `level === 0b01` into the low-priority sink (`io.extern_interrupt`) and all valid notifications with `level === 0b10` into the high-priority sink (`io.nmi`), while defining or legalizing `0b11` per platform policy and keeping `0b00` disabled.
