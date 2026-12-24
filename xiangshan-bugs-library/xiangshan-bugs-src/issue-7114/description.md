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

Hello, hope you are doing well! I have observed some buggy behavior in XiangShan.

Reproduced in simulation at XiangShan `0485f906d` (kunminghu-v3 tip of 2026-12-02, which pins ChiselAIA `c8be865e`),
MinimalConfig, whole-tile Verilator simulation, with the same results as at `f85a1f71d`, where it was first found.
kunminghu-v2 (`3624cdcaa`) pins ChiselAIA `b24aa023`, and ChiselAIA master is `f500e62b`; the three code sites below are
unchanged (same lines) in both. The simulation was not run on kunminghu-v2.

In the IMSIC interrupt file (`ChiselAIA/src/main/scala/IMSIC.scala`) three statements assign the same register
`eips(i)`, and Chisel's last-connect rule makes them a priority chain instead of a merge:

```scala
when(wen && waddr === a && !illegal_priv && !illegal_op) {   // :49-50   CSR write through *ireg (map at :264-267)
  r := w(MaskData(r, wdata, wmask))
}
when(fromCSR.seteipnum.valid) {                              // :292-294 an MSI sets its pending bit
  eips(index) := eips(index) | UIntToOH(offset)
}
when(fromCSR.claim) {                                        // :326-330 claim through *topei
  eips(index) := eips(index) & ~UIntToOH(offset)
}
```

The MSI update is computed from the old value of the whole 64-bit word and overrides the CSR write. `seteipnum.valid`
is held for two cycles per MSI (`IMSIC.scala:413-415`) and the CSR write is a one-cycle pulse
(`NewCSR.scala:1608-1618`). So a `csrs`, `csrc` or `csrw` to `mireg` with `miselect` = 0x80..0xBE has no effect when
an MSI for any identity in the same 64-bit `eip` word is latched in that cycle; the identities do not have to be the
same. A lost `csrs` is a software-raised interrupt that never becomes pending; a lost `csrc` leaves pending an
interrupt that software has just cleared.

The RISC-V Advanced Interrupt Architecture specification states (IMSIC chapter, note on claiming through `*topei`):

> "If it is necessary first to read a `*topei` CSR and then subsequently claim the interrupt as a separate step, the claim can be safely done by clearing the pending bit in the `eip` array via `*siselect` and `*sireg`, instead of writing to `*topei`."

so a write to `eip` through `*ireg` has to take effect whenever it is made.

The two test programs (machine mode) set `miselect` = 0x80, then do `csrs mireg, 0x80` (`f1_set`) or `csrc mireg, 0x80`
with bit 7 set before (`f1_clr`), while the testbench raises an MSI for identity 9 k cycles after an anchor (k = 8..22):

| Test | Expected `eip0` | Observed `eip0` |
|---|---|---|
| `f1_set`, k = 15, 16 (MSI latched in the cycle of the CSR write) | 0x280 | **0x200** |
| `f1_clr`, k = 15, 16 (MSI latched in the cycle of the CSR write) | 0x200 | **0x280** |
| `f1_set`, k = 8..14 and 17..22 (control) | 0x280 | 0x280 |
| `f1_clr`, k = 8..14 and 17..22 (control) | 0x200 | 0x200 |

The control rows are the same programs on the same simulator; only the MSI arrival time differs. Only `mireg` with
`csrs` and `csrc` on `eip0` was simulated; `csrw`, `sireg`, `vsireg` and the other `eip` words go through the same
statements, so we expect the same there from reading the source. The window is two cycles per MSI.

Waveform of the interrupt file's inputs and `eips_0` for `f1_set` with k = 15 (write lost) and k = 12 (control), from the
same testbench built with `--trace-fst` at `f85a1f71d` (`evidence/waveform.png` in the zip):

<img width="1600" height="946" alt="waveform" src="https://github.com/user-attachments/assets/7dc6a167-56d6-4781-8a10-36d7531b5740" />

### Expected behavior

A CSR write to `eip` and the arrival of an MSI for another identity act on different bits, so both must take effect:
`eip0` = 0x280 after `f1_set` and 0x200 after `f1_clr` for every k. A possible fix (untested) is to compute one next
value per `eip` word: the CSR-written value (or the old value), OR the MSI bit, then clear the claimed bit.

### Environment

- Hardware
  - CPU: x86_64, 256 threads
  - Memory (GB): 1133
- Software
  - Operating system: Red Hat Enterprise Linux 8.10
  - gcc version: gcc (GCC) 8.5.0 20210514 (Red Hat 8.5.0-29); programs assembled with riscv64-unknown-elf-gcc 15.1.0
  - Verilator 5.044
- Repo
  - XiangShan commit id: `0485f906d9441563db81a77dd4cfcefdedcd3636` (kunminghu-v3); first found at
    `f85a1f71da8c1522035744c71e2cb266bfed1a7d`
  - ChiselAIA commit id: `c8be865e4fa60d40831ff29e0a30d4269f5ff5b9` (pinned by both XiangShan commits above)
- Build & Run
  - `MinimalConfig` (256 interrupt identities, 9 interrupt files); generated RTL not edited. The top is a small local
    wrapper of the unmodified `XSTile` with the L2 removed and a simple memory responder. It needs two wiring edits in
    the no-L2 branches of `XSTile.scala` / `L2Top.scala` (`harness/tile_no_l2_wiring.diff`); neither touches the CSR
    or IMSIC path.
  - RTL: CHIRRTL from mill, then firtool 1.149.0 (the version XiangShan's build fetches) with `--preserve-values=named`,
    so that the testbench can read `mscratch` and force the tile's `msiInfo` wires (`gen_rtl.sh`).
  - Run: Verilator `--binary` testbench that loads the program image and drives the tile's `msiInfo` input.

### To Reproduce

The zip contains the two programs (`f1_set.S`, `f1_clr.S`) with their images, the wrapper sources (`harness/`),
`gen_rtl.sh`, the testbench `xi_tb_msi.sv`, `build.sh`, `run.sh`, and in `evidence/` the logs of the run below and the
waveform above. The difftest emulator cannot be used: its `SimTop` ties the IMSIC AXI ports to 0
(`src/test/scala/top/SimTop.scala:102-109`), so there is no NEMU comparison. Any top that can deliver an MSI to the
IMSIC while the hart executes should do.

1. Check out kunminghu-v3 `0485f906d`, `make init`, copy `harness/XSTileTop.scala` and `harness/Configs.scala` to
   `src/main/scala/tiletop/`, and `git apply harness/tile_no_l2_wiring.diff`.
2. `sh gen_rtl.sh <XiangShan checkout> <output directory>` generates the RTL (about 10 minutes; `FIRTOOL=<path>` if
   firtool is not in `~/.cache/llvm-firtool`).
3. `sh build.sh <output directory>/sv` builds `obj_dir/simv` (Verilator, about 15 minutes with `JOBS=48`).
4. `sh run.sh obj_dir/simv` runs both programs for k = 8..22 (under a minute). Output at `0485f906d` (most PASS lines left
   out here; the full output is in `evidence/tip_0485f906d/`):

```
f1_set  k=14  eip0=0x280  read back by the program=0x280  (expected 0x280)  MSI latched in the cycle of the CSR write: no   PASS
f1_set  k=15  eip0=0x200  read back by the program=0x200  (expected 0x280)  MSI latched in the cycle of the CSR write: yes  FAIL (write lost)
f1_set  k=16  eip0=0x200  read back by the program=0x200  (expected 0x280)  MSI latched in the cycle of the CSR write: yes  FAIL (write lost)
...
f1_clr  k=15  eip0=0x280  read back by the program=0x280  (expected 0x200)  MSI latched in the cycle of the CSR write: yes  FAIL (write lost)
f1_clr  k=16  eip0=0x280  read back by the program=0x280  (expected 0x200)  MSI latched in the cycle of the CSR write: yes  FAIL (write lost)
...
RESULT: BUG REPRODUCED (CSR write lost in 4 runs; the other 26 runs of the same programs give the expected value)
```

The `eip0` value in the four FAIL lines shows the bug: bit 7, written by the program, keeps its old value.

### Additional context

- The code is in OpenXiangShan/ChiselAIA, `src/main/scala/IMSIC.scala`.
- ChiselAIA #34 "[fix]:Interrupt loss" (closed): added the two-cycle hold of `seteipnum.valid` for a claim against an
  MSI. The same hold makes the window here two cycles.
- ChiselAIA #54 / XiangShan #6933 (identity 0 sets bit 0 of `eip0`): a different defect, already fixed.
- We did not find a report of a CSR write to `eip` being lost against an MSI.

This report was written with AI assistance (Claude Opus 5.5 in Claude Code; the bug was found with an LLM-assisted formal
verification flow). The results above were checked in simulation.

Thank you for taking a look.
