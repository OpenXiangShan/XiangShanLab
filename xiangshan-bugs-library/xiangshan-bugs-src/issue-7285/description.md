### Before start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.<br> 我已经阅读过 [RISC-V 指令集手册](https://github.com/riscv/riscv-isa-manual) 和 [香山文档](https://docs.xiangshan.cc/zh-cn/latest)，确认这应该是香山 RTL 的问题。
- [x] I have searched previous issues and PRs and did not find anything relevant.<br> 我已经搜索过之前的 issue 和 PR，并没有找到相关的。
- [x] I have reproduced the issue using the latest commit on the target branch.<br> 我已经使用目标分支最新的 commit 复现了问题。
- [x] (Optional) I used AI to help prepare this report.<br> （可选）我在编写本报告时使用了 AI 辅助。
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.<br> （使用 AI 辅助时必选）我已阅读 [AI 使用要求](../blob/kunminghu-v3/CONTRIBUTING.zh-cn.md#ai-使用)，并人工复核报告中经 AI 辅助形成的内容，确认其准确性。
- [ ] (Optional) I plan to submit a PR to address this issue.<br> （可选）我计划提交 PR 解决此问题。

### Branch

kunminghu-v2

### Describe the bug

When the Return Address Stack (RAS) processes a delayed Redirect push, it may incorrectly select a stale return address from an inactive S3 pipeline stage instead of the return address associated with the Redirect.

Although the correct Redirect return address is calculated and registered, the write-data selection logic can be affected by an unqualified s3_missed_push signal, even when io_s3_fire is deasserted. Consequently, the RAS writes an incorrect return address into the speculative queue.
<img width="3213" height="620" alt="image" src="https://github.com/user-attachments/assets/a5da2b1e-9e05-4a55-a657-e9144813b040" />

### Expected behavior

The RAS must preserve the association between a Redirect push and its return address throughout the delayed write.

When redirectPushValid initiates the delayed write, the RAS must use the saved Redirect return address, snapshot, and write location, even after the Redirect input is deasserted. An inactive S3 stage (io_s3_fire = 0) must not influence this write through its retained payload or raw s3_missed_push signal.

After the write bypass is released, the cached stack top and subsequent return prediction must reflect the correct Redirect return address. Both RVI and RVC cases must produce the same correct results regardless of whether the inactive S3 payload retains a Call prediction.

### Environment

- Hardware
  - Memory (GB): 1081.55 GB (1007.27 GiB), swap 8 GiB
  - Storage: 900G total, 614G used, 287G available (NFS)

- Software
  - Operating system: Ubuntu 24.04.3 LTS, x86_64
  - Kernel: Linux 7.0.0-42-generic
  - gcc version: 13.3.0
  - clang version: Ubuntu clang 19.1.1 (installed, not used)
  - java version: OpenJDK [21.0.13.1](http://21.0.13.1/)
  - mill version: 0.12.3
  - verilator version: 5.052 (installed, not used)
  - Simulator used: Synopsys VCS Q-2020.03-SP2_Full64
  - Waveform tool: Verdi/FSDB R-2020.12-SP1
  - Test framework: Python 3.12, pytest, Toffee, Picker/VPI

- Repo
  - XiangShan commit id (tested SEEIP fork):
    4bd2c339cdc307ca60d78c661af5faa13a079e85
  - Baseline XiangShan commit id:
    b9e4a70610e89e8cd751d1d3df77b67422ef6598
  - Configuration: DefaultConfig, Kunminghu-v2 Frontend/RAS

- Build & Run
  - Build command (repository build entry):
    make frontend-vcs FRONTEND_BUILD_JOBS=8
  - Existing VCS build was reused for reproduction.
  - Generated RTL uses --remove-assert.
  - Run commands: see attached environment.md.
  - Workload: directed Python RAS module-interface tests;

### To Reproduce

The root of RAS_issue2_reproducer.zip contains the following documentation.
- TO_REPRODUCE_zh-CN.md provides reproduction steps in Chinese, test cases, expected and actual results, and descriptions of the source files and binary waveform evidence.
- TO_REPRODUCE.md contains the original reproduction instructions in English.
- README.md provides an overview of the archive and an updated documentation index.
The archive also includes test source code, historical test results, and waveforms. The workload uses Python to drive the RAS interface, so no RISC-V executable binary is included.
[RAS_issue2_reproducer.zip](https://github.com/user-attachments/files/36525967/RAS_issue2_reproducer.zip)

### Additional context

_No response_
