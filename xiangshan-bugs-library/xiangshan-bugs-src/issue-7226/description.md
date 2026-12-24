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

A single `ld` can raise a breakpoint even when its PC fails the first condition of a two-slot `mcontrol6` chain. Slot 0 checks the instruction address and has `chain=1`. Slot 1 checks the load address and has `chain=0`. After programming both slots from reset, MemBlock can still see `chain=0` for slot 0 and treat slot 1 as an independent trigger.

This follows up on [#6625](https://github.com/OpenXiangShan/XiangShan/issues/6625), which identified the same update path and reported a missing breakpoint. The test below checks a **spurious breakpoint**. The configured execute address is never executed during the test, so the first condition always fails.

### Expected behavior

The load should complete normally. The [RISC-V Debug Specification, `mcontrol6`](https://github.com/riscv/riscv-debug-spec/blob/main/xml/hwbp_registers.xml#L686-L687) requires a single instruction to match every trigger in a chain before the chain can fire. Both slots have `type=6`. With [chaining enabled](https://github.com/riscv/riscv-debug-spec/blob/main/xml/hwbp_registers.xml#L892-L901), matching only the load address is insufficient.


### Environment

-

### To Reproduce

1. Start from reset in M-mode outside Debug Mode. Install an M-mode trap handler that records `mcause` and `mepc`. Set `mstatus.MIE=1` and `mie=0`. Leave other triggers disabled and context filters cleared.
2. Choose a readable, eight-byte-aligned `cell` and an unused instruction address `PC_other`. Set `a0` to `&cell`. Keep the test load at a fixed address `PC_ld` different from `PC_other`.
3. Select each slot with `tselect` and write `tdata2` followed by `tdata1` using the table below. Allow the updates to settle. Read back both slots and confirm that slot 0 retains `chain=1` and that both slots retain the requested address and enable fields.

| `tselect` | `tdata2` | `tdata1` (RV64) | Fields |
| --- | --- | --- | --- |
| 0 | `PC_other` | `0x6000000000000844` | `type=6, M=1, execute=1, chain=1` |
| 1 | `&cell` | `0x6000000000000041` | `type=6, M=1, load=1, chain=0, action=0` |

4. Execute `ld t0, 0(a0)` at `PC_ld`. Check whether the handler records `mcause=3` and `mepc=PC_ld` even though `PC_ld != PC_other`.
5. For a positive control, repeat from reset with only slot 0's `tdata2` changed to `PC_ld`. This time the same load matches both conditions and should raise a breakpoint.


### Additional context

On the first write to slot 0, neither its reset value nor its new execute-only configuration selects a memory access. `memTriggerUpdate` stays low for that slot. MemBlock therefore keeps its reset value of `tdata(0).chain=0`. Programming the load trigger updates only slot 1.

For the test load, MemBlock sees `hitVec(0)=0`, `hitVec(1)=1` and both local chain bits clear. In `TriggerCheckCanFire`, `!chainVec(0)` satisfies both the chain and timing checks for slot 1. The resulting `canFireVec(1)=1` predicts a breakpoint in both runs.

A useful regression check is to repeat the two runs after programming slot 0 as a load trigger before overwriting it with the execute trigger. The previous load configuration requests a MemBlock update on overwrite. This leaves the local chain bit set while the execute-only slot has its memory match disabled. The positive control can then miss. The final CSR values are identical across the two programming histories and should produce identical results.
