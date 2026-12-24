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

The aBTB can lose a pending write when two requests update different physical ways of the same bank and set while prediction reads prevent the write buffer from draining. The issue occurs even when the buffer is not full.

The generic WriteBuffer checks buffer hits using setIdx and tag, without considering wayIdx. On a miss, it prioritizes reusing an existing slot with the same setIdx, even if that slot contains an outstanding write. The aBTB stores only one way’s update per request and does not enable multi-way merging. Consequently, the second request can replace the first pending request:
- Different tags: the second request misses, then overwrites the same-set slot.
- Identical tags: the second request hits and replaces the buffered request, including its destination way.
Expected behavior: Both independent updates remain pending until they are written to their respective SRAM ways.

Observed behavior: Only the second update is written. In the normal aBTB training reproduction, the target for PC 0x2000 remains 0x4000 instead of changing to 0x4800, while the update for PC 0x2200 completes successfully. These are byte addresses. At most one of the four buffer slots is dirty.

<img width="2393" height="687" alt="4f1ce9dd-57aa-4bc2-97b2-578dbcc1da5d" src="https://github.com/user-attachments/assets/da88c75c-35dc-4f34-930b-5306897c0163" />

### Expected behavior

When two accepted aBTB write requests target different physical ways of the same bank and set, the write buffer must retain both pending updates while prediction reads block SRAM writes. This must hold whether their tags are identical or different.

When SRAM writes become available, both updates must be written to their respective ways. A request for one way must not overwrite an outstanding request for another way merely because their set indices or tags match.

For the reproduced case, both target corrections must complete: PC 0x2000 must predict target 0x4800, and PC 0x2200 must predict target 0x6800 after the writes drain. All addresses are byte addresses.

### Environment

- Hardware
  - Memory (GB): 1.0 TiB RAM; 8.0 GiB swap
  - Storage (GB): 900 GiB total; 288 GiB available
- Software
  - Operating system: Ubuntu 24.04.3 LTS, x86_64
  - gcc version: 13.3.0
  - clang version: 19.1.1
  - java version: OpenJDK 21.0.13.1
  - mill version: 0.12.17
  - verilator version: Verilator 5.052, revision v5.052
- Repo
  - XiangShan commit id: `8b59bf5c49698d46e96f325e03c8dc158fd67013`

### To Reproduce

### To Reproduce

1. Extract the attachment and verify its contents:

   ```bash
   tar -xzf ABTB-001-reproducer.tar.gz
   cd ABTB-001-reproducer
   sha256sum -c SHA256SUMS
   ```

2. Run the smallest same-tag reproducer:

   ```bash
   env -u LD_LIBRARY_PATH -u LD_PRELOAD python3 run_repro.py --case bank-same-tag-blocked
   ```

   Two requests update the same bank, set, and tag, but different ways.
   Prediction reads temporarily prevent buffered writes from reaching SRAM.

   Expected: Both updates are preserved and eventually written to their
   respective ways.

   Actual: The second request overwrites the first pending request.
   Only way 1 is written, while way 0 remains invalid.

3. Run all included cases:

   ```bash
   env -u LD_LIBRARY_PATH -u LD_PRELOAD python3 run_repro.py
   ```

   The affected RTL produces 3 passing control cases and 3 failing
   read-blocked cases. Exit code 1 indicates the detected functional
   mismatches.

The attachment includes source code, prebuilt simulation binaries, RTL,
waveforms, and rebuilding instructions. These results were verified using
both the supplied binaries and models rebuilt from the included sources.

[ABTB-001-reproducer.tar.gz](https://github.com/user-attachments/files/36794437/ABTB-001-reproducer.tar.gz)

### Additional context

_No response_
