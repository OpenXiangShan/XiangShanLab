[xiangshan_bug_reproduce.zip](https://github.com/user-attachments/files/36310725/xiangshan_bug_reproduce.zip)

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

Hi,

I have identified an issue with the commit accounting between the ROB and RAB when high-density ROB compression is enabled. When members of a compressed ROB entry are dispatched across multiple cycles, the destination count (`realDestSize`) used by the commit logic can be outdated. Consequently, the ROB communicates a smaller commit count to the RAB than the number of entries allocated by the committing instructions. This causes the RAB to retain unprocessed register mappings even after their corresponding instructions have committed.

I have observed the following consequences in simulation:
- Committed register values are lost during trap recovery, with all eight register mismatches confirmed by NEMU DiffTest.
- Committed register values are also lost during branch misprediction recovery.
- Loss of a return-address mapping causes incorrect control flow and an instruction access fault.
- Repeated accounting errors cause RAB occupancy to reach 337/352 entries, after which the processor stops making progress despite the ROB being empty. A pending timer interrupt is also not serviced.

The issue was reproduced in both M-mode and U-mode using the unmodified RTL and `DefaultConfig`.

### Expected behavior

When a ROB entry commits, all RAB allocations associated with its committing members should be accounted for in the commit count communicated to the RAB. The corresponding register mappings should subsequently be transferred to the Architectural Rename Table (ART), and their RAB entries should be reclaimed. Recovery operations should preserve the effects of all committed instructions, regardless of whether snapshot or rebuild recovery is used.

### Environment

- Branch: `kunminghu-v3`
- Commit: `dde6d7c99e3ae8eb03349b02d345090bc9079923`
- Configuration: `DefaultConfig`
- Number of cores: 1
- Simulator: Synopsys VCS Y-2026.03-SP2
- Reference model: NEMU
- Host OS: Rocky Linux 8.10
- Chisel: 7.13.0
- Scala: 2.13.17
- RISC-V GCC: 16.1.0

High-density ROB compression was enabled by default. No modifications made to the processor RTL.

### To Reproduce

The issue was reproduced using bare-metal RISC-V assembly workloads that exercise compressed ROB entries under partial dispatch.

The experiments examine the following:
1. Preservation of committed register values during trap recovery.
2. Processor progress following repeated RAB accounting errors.
3. Interrupt handling after loss of processor progress.
4. Preservation of committed register values during branch misprediction recovery.

The zip folder to reproduce the bug is as attached. [xiangshan_bug_reproduce.zip](https://github.com/user-attachments/files/36310725/xiangshan_bug_reproduce.zip)

### Additional context

My understanding is that the issue arises from the synchronisation of `realDestSize` between the main ROB and its commit-side copy.

The relevant parts of the implementation are:

- [[Rob.scala:1447–1457](https://github.com/OpenXiangShan/XiangShan/blob/dde6d7c99e3ae8eb03349b02d345090bc9079923/src/main/scala/xiangshan/backend/rob/Rob.scala#L1447-L1457)](https://github.com/OpenXiangShan/XiangShan/blob/dde6d7c99e3ae8eb03349b02d345090bc9079923/src/main/scala/xiangshan/backend/rob/Rob.scala#L1447-L1457): Updates to `realDestSize` in the main ROB.
- [[Rob.scala:1528–1545](https://github.com/OpenXiangShan/XiangShan/blob/dde6d7c99e3ae8eb03349b02d345090bc9079923/src/main/scala/xiangshan/backend/rob/Rob.scala#L1528-L1545)](https://github.com/OpenXiangShan/XiangShan/blob/dde6d7c99e3ae8eb03349b02d345090bc9079923/src/main/scala/xiangshan/backend/rob/Rob.scala#L1528-L1545): Updates to the commit-side metadata.
- [[Rob.scala:388–401](https://github.com/OpenXiangShan/XiangShan/blob/dde6d7c99e3ae8eb03349b02d345090bc9079923/src/main/scala/xiangshan/backend/rob/Rob.scala#L388-L401)](https://github.com/OpenXiangShan/XiangShan/blob/dde6d7c99e3ae8eb03349b02d345090bc9079923/src/main/scala/xiangshan/backend/rob/Rob.scala#L388-L401): Computation and communication of the RAB commit count.
- [[Rab.scala:95–105](https://github.com/OpenXiangShan/XiangShan/blob/dde6d7c99e3ae8eb03349b02d345090bc9079923/src/main/scala/xiangshan/backend/rob/Rab.scala#L95-L105)](https://github.com/OpenXiangShan/XiangShan/blob/dde6d7c99e3ae8eb03349b02d345090bc9079923/src/main/scala/xiangshan/backend/rob/Rab.scala#L95-L105): Accounting for pending RAB commit obligations.

The main ROB and its commit-side copy do not necessarily account for additional RAB allocations in the same cycle. Consequently, even after all members of a compressed ROB entry have dispatched, the commit-side destination count can remain outdated. The readiness of a ROB entry for commitment does not appear to guarantee the correctness of this destination count. Since the RAB processes mappings in FIFO order, subsequent correctly accounted commitments do not eliminate the accounting deficit. This explains both the accumulation of unreclaimed RAB entries and the incomplete architectural rename state used during rebuild recovery. The accounting error itself does not require incorrect speculation, although branch misprediction recovery can expose its architectural consequences.

AI disclosure: OpenAI ChatGPT (GPT-6.2) was used to assist in drafting and organising this report based on the RTL investigation and experimental results.
