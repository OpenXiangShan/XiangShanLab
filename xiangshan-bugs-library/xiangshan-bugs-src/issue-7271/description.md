### Before you start

- [x] I have read the [RISC-V ISA Manual](https://github.com/riscv/riscv-isa-manual) and [XiangShan Documents](https://docs.xiangshan.cc/zh-cn/latest), and I believe this is a XiangShan RTL issue.
- [x] I have searched previous issues and PRs and did not find anything relevant.
- [x] I have reproduced the issue using the latest commit on the target branch.
- [x] (Optional) I used AI to help prepare this report.
- [x] (Required if AI assistance was used) I have read the [AI use requirements](../blob/kunminghu-v3/CONTRIBUTING.md#ai-use), manually reviewed the AI-assisted content, and verified its accuracy.
- [ ] (Optional) I plan to submit a PR to address this issue.

### Branch

kunminghu-v2

### Describe the bug

When the speculative queue in the return address stack (RAS) is nearly full, an S3 corrective push still writes to the queue and updates the top-of-stack cache, but neither pointer advances.

Each push onto the speculative stack should increment both the top-of-stack pointer (the read pointer) and the write pointer by one. The waveform below shows that the register write for a push normally occurs one cycle after the pointers advance. However, neither pointer advances in the cycle before the write to `spec31`.

<img width="3294" height="723" alt="image" src="https://github.com/user-attachments/assets/044a3f7f-cb17-49fe-85b8-9a6f40ba49ed" />

### Expected behavior

When the stack overflow flag is set, the RAS should stop pushing entries onto the speculative stack. Alternatively, if the push to `spec31` is allowed, both the read and write pointers should advance before the write.

### Environment

- Hardware
  - Memory (GB): 1081.55 GB (1007.27 GiB), swap 8 GiB
  - Storage: 900G total, 614G used, 287G available (NFS)

- Software
  - Operating system: Ubuntu 24.04.3 LTS, x86_64
  - Kernel: Linux 7.0.0-42-generic
  - gcc version: 13.3.0
  - clang version: Ubuntu clang 19.1.1 (installed, not used)
  - java version: OpenJDK 21.0.13.1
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

The root of the attached archive contains the following files.

- `TO_REPRODUCE_zh-CN.md` provides reproduction steps in Chinese, test cases, expected and actual results, and descriptions of the source files and binaries.
- `TO_REPRODUCE.md` contains the original reproduction instructions in English.
- `README.md` contains an updated index of the documentation.

[RAS_issue1_reproducer.zip](https://github.com/user-attachments/files/36488096/RAS_issue1_reproducer.zip)

### Additional context

_No response_
