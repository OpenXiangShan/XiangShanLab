# #7212 [BUG] LSU: cross-page PMA -> Svpbmt NC misaligned load/store reports 4 KiB page-aligned tail address in xtval on AddrMisaligned — 交付说明

## 结论

- Issue：#7212（`open`，labels 含 `module: memory`、`version: kunminghu-v2`、`version: kunminghu-v3`）。
- 判定：`verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`program_reproduced=true`。
- 根因：跨页 PMA→PBMT=NC 非对齐 load/store 拆分后，head 无异常、4 KiB 对齐 NC tail 触发 Address-misaligned（cause 4/6）；LoadUnit/StoreUnit 在 S3 拼接时仅在 head 有异常时选择 head.fullva，否则错误选择 tail 的 `in.fullva=0x2000`，写入 `exceptionInfo.vaddr`/`mtval`，导致 cause 4/6 的 `mtval` 报告页对齐尾页地址而非指令有效非对齐 VA（`0x1ffd`/`0x1fff`）。
- 运行：精确匹配 EMU `artifacts/emulator/emu-47611becf66bebe8e48856b1accb5993ba71ff23`（commit `47611becf66bebe8e48856b1accb5993ba71ff23`、config `DefaultConfig`、1 core、trace VCD）上运行构造程序 `case/programs/bin/repro_misaligned_pbmt.bin`，`good_trap`、exit 0、`instrCnt=1885`、`cycleCnt=19831`。
- 结果：C1–C4 实际 `(4/6,0x2000)` 对比预期 `(4/6,0x1ffd/0x1fff)` 命中 issue；C5–C8 对照均与 issue 一致（C5 `0x2ffd`、C6/C7 page-fault `0x4000`、C8 0 trap 且 `s1=0xdeadbeefcafebabe`）。
- 规范：`violation`（high），RISC-V Privileged Architecture v20260120 §3.1.16 / §12.1.9，详见 `report/spec_analysis_report.md`。
- 波形：`bug_consistency=consistent`（high），详见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

## 目录结构

```text
issue-7212/
├── README.md
├── manifest.json
├── SHA256SUMS
├── artifacts/
│   └── emulator/                         # 精确匹配的 trace-enabled EMU 与构建证据
├── case/
│   ├── issue.json                        # issue 元数据、期望/实际与配置记录
│   ├── attachments/issue-7212/           # 只读复制的 issue 文件与 gist 原始文件
│   └── programs/
│       ├── programs.json                 # 四件套哈希、build/rebuild 与自检定义
│       ├── bin/repro_misaligned_pbmt.bin
│       ├── elf/repro_misaligned_pbmt.elf
│       ├── disasm/repro_misaligned_pbmt.disasm
│       └── src/
│           ├── repro_misaligned_pbmt.s
│           ├── link.ld
│           └── build.sh
├── run/
│   ├── result.json                       # 总结果、程序摘要、wave 摘要与 tombstone
│   ├── version.json
│   ├── runs/repro-misaligned-pbmt-selfcheck/
│   │   ├── command.json
│   │   ├── environment.json
│   │   ├── emu.log
│   │   └── result.json
│   ├── wave/                             # 交付的关键窗口派生波形与事件文本
│   │   ├── repro-misaligned-pbmt-selfcheck_window.vcd
│   │   ├── text/repro-misaligned-pbmt-selfcheck_events.txt
│   │   └── wave_manifest.json
│   └── wave_full/                        # 仅分析期存在；完成后清理，仅保留元数据
├── report/
│   ├── run_report.md
│   ├── wave_analysis_report.md
│   ├── wave_analysis.json
│   ├── spec_analysis_report.md
│   ├── spec_analysis.json
│   └── repro_lesson.md
├── environment/
└── validation/
```

## 快速校验

- 校验关键 JSON：
  - `run/result.json`：`verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`programs` 四项 SHA256 与 `case/programs/programs.json` 一致。
  - `run/runs/repro-misaligned-pbmt-selfcheck/result.json`：`outcome=good_trap`、`exit_code=0`、`wave.complete=true`、完整波形 tombstone 字段齐全。
  - `report/wave_analysis.json`：`bug_consistency.verdict=consistent`、`checks` C1–C7 均为 `pass`、`full_waveforms`/`window_waveforms` 与 `run/wave/wave_manifest.json` 哈希一致。
  - `report/spec_analysis.json`：`manual.edition=v20260120`、`overall_verdict=violation`。
- 校验文件完整性：`SHA256SUMS`（不包含 `run/wave_full/**`）可用 `sha256sum -c SHA256SUMS` 检查；`manifest.json` 记录包结构与哈希。
- 交付包不包含 `run/wave_full/**`；完整波形元数据仅保留在 JSON tombstone 中。

## 快速复跑

在包根目录，使用包内精确匹配 EMU 执行（命令与 `run/runs/repro-misaligned-pbmt-selfcheck/command.json` 一致）：

```bash
artifacts/emulator/emu-47611becf66bebe8e48856b1accb5993ba71ff23 \
  -i case/programs/bin/repro_misaligned_pbmt.bin \
  --no-diff -C 30000 \
  --dump-wave-full \
  --wave-path=run/wave_full/repro-misaligned-pbmt-selfcheck.vcd
```

预期 UART 输出含 `E 000` 并 `HIT GOOD TRAP`；C1–C4 打印 `(04/06, 00002000)` 即复现缺陷，C5 为 `04 00002ffd`，C6/C7 为 `0d/0f 00004000`，C8 `s1=deadbeefcafebabe`。完整运行/判定见 `report/run_report.md`；规范分析见 `report/spec_analysis_report.md`；波形分析见 `report/wave_analysis_report.md`。

程序可重建：`case/programs/src/build.sh <输出目录>` 会从 `case/programs/src/repro_misaligned_pbmt.s` 与 `link.ld` 生成 BIN/ELF/disasm，重建 BIN 与包内 BIN 逐字节一致。

## 证据与判定

- Issue 描述、期望/实际表与 RTL 引用：`case/attachments/issue-7212/description.md`、`case/issue.json`。
- 程序与重建：`case/programs/programs.json`；四件套 SHA256：
  - BIN `2ed04841a0e17e1ade45e0401157cda6594b54cc172093e3a04b45721bea62c9`
  - ELF `7282f57dc40d1bf042ca566bcdb7f79ebfd75a8ebe659e45d435e3fa9e378a79`
  - disasm `474c1760e7c359ce900ef56f2e896be3494e2c01e1dad6d5e6337ae423661d12`
  - src `d0d5fc76deff258fd8b53538e53548ea93164bc830878c454311f9b4317ba043`
- 运行证据：`run/runs/repro-misaligned-pbmt-selfcheck/emu.log`（行 35291 marker、35294 GOOD TRAP、35295 counts 与 UART 输出）、`result.json`、`command.json`、`environment.json`。
- EMU 证据：`artifacts/emulator/build.log`、`metadata.json`、`local_index.json`、`commit.txt`、`emu.sha256`、`submodules.txt`；commit/config/cores 精确匹配，build exit 0。
- RTL 机制：XiangShan commit `47611becf66bebe8e48856b1accb5993ba71ff23`，仓库相对路径 `src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala`（L947-958、L1431/1449/1456-1459、L1587、L1703、L1886-1896）与 `src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala`（L639-657、L762-769、L796、L834、L850-860）；详细对照见 `report/run_report.md`。
- C8 `s2=0` 与初始内存值不同，但 issue/gist 未断言 `s2`；仅作诊断记录，未纳入缺陷判定（详见 `report/run_report.md` 与 `report/wave_analysis_report.md`）。

## RISC-V 规范分析

- 已完成（非空报告）：`report/spec_analysis_report.md`、`report/spec_analysis.json`。
- 手册核验：官方最新正式版 v20260120（`latest_verified`），Volume II §3.1.15 Machine Cause (mcause)（印刷页 50 / PDF 页 57）、§3.1.16 Machine Trap Value (mtval)（印刷页 52 / PDF 页 59）、§12.1.9 Supervisor Trap Value (stval)（印刷页 121 / PDF 页 128），来源 <https://docs.riscv.org/reference/isa/>。
- 判定：`overall_verdict=violation`（high）。Address-misaligned load/store（cause 4/6）非零 `mtval` 必须为 faulting virtual address；实际报告 `0x2000` 而非 `0x1ffd/0x1fff`。cause 编码与 C6/C7 page-fault 部分地址 `0x4000` 合规。未直接实测委派 S/VS 模式 `stval/vstval` 等限制已在报告中列明。

## 波形分析

- 已完成：`report/wave_analysis_report.md`、`report/wave_analysis.json`；`bug_consistency.verdict=consistent`、置信度 `high`，C1–C7 检查均 `pass`。
- 分析工具：wavekit 0.8.3，时钟 `TOP.clock`，上升沿采样；自动分析读取有限 PC/CSR/UART 信号，深层追踪读取 LoadUnit/StoreUnit S0–S3 显式信号（完整列表见 `report/wave_analysis.json:covered.signals`）。
- 文件：
  - 完整波形记录：`run/wave_full/repro-misaligned-pbmt-selfcheck.vcd`（2,882,067,968 bytes，SHA256 `0814f4abb3196f54f0d02c9123717aa2d19ba021d4041badc3f2376efdbc7329`，`complete=true`，`delivery_included=false`；分析后已清理，仅保留 tombstone 元数据，不进入交付）
  - 关键窗口波形：`run/wave/repro-misaligned-pbmt-selfcheck_window.vcd`（cycles `8258..9838`，503,796 bytes，SHA256 `80e3b58ae8132f72d236d130591bfcfdd9db6492ec7b63255e7826f0e2689fc0`）
  - 事件文本：`run/wave/text/repro-misaligned-pbmt-selfcheck_events.txt`
  - 波形清单：`run/wave/wave_manifest.json`
- 关键波形结论：C1–C4 角色 head 无异常、NC tail 在 S3 触发 cause 4/6，`exceptionFullva`/`exceptionInfo.vaddr=0x2000` 并提交 `mtval=0x2000`；C2/C4 StoreUnit `stout_toRob.debugInfo.vaddr` 仍为 head 地址；C5 head 异常时选择 `0x2ffd`；C6/C7 page-fault 选择部分地址 `0x4000`；C8 无额外 trap。详见 `report/wave_analysis_report.md`。

## 已知限制与未验证项

- 本包程序由 gist 源码构造（issue 无原始可执行附件），不是 issue 附件原始 BIN；gist API 超时，文件由 raw URL 逐一下载，无 gist 元数据清单。程序保留 8 个 case 并新增 UART/`E 000` 自检退出。
- C8 诊断输出 `s2=0` 与初始 PA 写入值不同，issue/gist 未断言 `s2`，原因未调查，不作为缺陷或失败依据。
- 仅测试 Sv39、PMA→PBMT=NC 跨页 load/store；未直接测试委派 S/VS 的 `stval/vstval`、Sv48/Sv57、AMO/向量非对齐、PMP access-fault 组合、其他 PBMT 组合。
- 波形深层追踪仅使用 VCD 中导出的显式信号；通用 S1–S4 管道没有导出所有 ready，无法严格统计全局 bubble；未导出专用 FSM/state 寄存器，报告未推测未导出状态。内部 `uop_pc` 与架构 `mepc` 存在 +2 偏移，仅作观察说明，不作为缺陷。
- 完整波形不随交付包分发；`run/wave/` 是选定信号的派生窗口，不是完整 VCD 的二进制截断。

## 文件来源

- Issue 输入文件：`case/attachments/issue-7212/description.md`、`metadata.json`、`source/`（从 issue 目录只读复制）。
- Gist 原始文件：`case/attachments/issue-7212/gist/{repro_misaligned_pbmt.S,link.ld,tb_misaligned_pbmt.sv,mk_lsu_fix.py,xstop_runs.log,fix.diff}`（raw URL 下载）。
- 复现程序：`case/programs/src/repro_misaligned_pbmt.s`、`link.ld`、`build.sh` 与 BIN/ELF/disasm；由 gist `repro_misaligned_pbmt.S` 构造并加入 UART/自检退出。
- EMU 与构建证据：`artifacts/emulator/`（共享只读精确匹配 EMU 复制/记录；未修改共享目录）。
- 运行与波形：`run/runs/repro-misaligned-pbmt-selfcheck/`、`run/wave/`、`run/wave_full/`（分析期完整波形，已清理并保留元数据）。
- 报告与结构化数据：`report/run_report.md`、`report/wave_analysis_report.md`、`report/wave_analysis.json`、`report/spec_analysis_report.md`、`report/spec_analysis.json`、`report/repro_lesson.md`。
- 手册来源：RISC-V International 官方文档 <https://docs.riscv.org/reference/isa/>（v20260120 Privileged Architecture PDF）。
