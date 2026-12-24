# #6182 带程序复现交付包（reproduced）

本包为 OpenXiangShan/XiangShan issue #6182「Stale interrupt taken after `mstatus.MIE`/`sstatus.SIE`/`vsstatus.SIE` is cleared」的标准化复现产物，包含构造的最小自检程序四件套、精确匹配 RTL EMU 运行记录、波形分析、RISC-V 规范分析与可校验摘要。完整运行报告见 `report/run_report.md`。

## 结论

- 判定：`verdict=reproduced`，`reproduced=true`，`is_rtl_bug=true`，`deliver=true`，`program_reproduced=true`。
- 核心 bug：InterruptFilter 将受当前 `mstatus.MIE` 门控的挂起中断向量锁存进 `intrVecReg`，再经 `DelayN(5)` 延迟输出；`mstatus.MIE` 被 `csrci` 清零后没有 flush/kill 路径清除延迟链中的请求，而 `Rob.intrEnable` 直接信任延迟后的 `intrBitSetReg`、不重新检查实时 `mstatus.MIE`，导致 M-mode 在 `MIE=0` 全局关中断期间仍接收 supervisor timer interrupt。
- 复现结果：在精确匹配的 RTL EMU（commit `2acbf327cf7fb514593acc00d4c41117ec499e08`，`DefaultConfig`，1 core，trace VCD）上，8 次尝试全部在 `csrci mstatus,8` 清除 MIE 后接收中断，输出 `ATTEMPTS=0000000000000008 TRAPS=0000000000000008 STALE=0000000000000008 MCAUSE=8000000000000005 MSTATUS=0000040A00001800 MEPC=000000008000006C` 与 `RESULT: STALE_INTERRUPT_TAKEN`，随后正常到达 `HIT GOOD TRAP at pc = 0x800001b4`（instrCnt=2,360，cycleCnt=17,837，IPC=0.132309）。
- 波形一致性：`consistent`（confidence `high`），行为一致性检查 C1-C7 全部通过；规范判定：`violation`（RISC-V Privileged Architecture v20260120）。
- 架构影响：软件清除 `mstatus.MIE` 关闭 M-mode 中断后仍可能被过期中断 trap，破坏关中断临界区与中断使能语义。

## 目录结构

```text
issue-6182/
├── README.md
├── SHA256SUMS
├── manifest.json
├── case/
│   ├── issue.json
│   ├── attachments/original_input/        # issue 原始输入（description.md、metadata.json 等）
│   └── programs/
│       ├── programs.json
│       ├── bin/repro_stale_intr_mie_clear.bin
│       ├── elf/repro_stale_intr_mie_clear.elf
│       ├── disasm/repro_stale_intr_mie_clear.disasm
│       └── src/{repro_stale_intr_mie_clear.s,link.ld,build.sh}
├── artifacts/
│   └── emulator/
│       ├── emu-2acbf327cf7fb514593acc00d4c41117ec499e08
│       ├── build.log
│       └── local_index.json
├── run/
│   ├── result.json
│   ├── version.json
│   ├── runs/repro_stale_intr_mie_clear.bin-selfcheck/{command.json,environment.json,emu.log,result.json}
│   ├── wave/                               # 派生关键窗口、事件文本与 wave_manifest.json
│   └── wave_full/                          # 完整波形仅用于分析，已清理，不进入交付包
├── report/
│   ├── run_report.md
│   ├── spec_analysis.json
│   ├── spec_analysis_report.md
│   ├── wave_analysis.json
│   └── wave_analysis_report.md
├── environment/{versions.json,dependencies.json}
└── validation/{integrity.json,portability.json,reproduce.json}
```

- 程序四件套与 SHA256 记录在 `case/programs/programs.json` 及 `run/result.json:programs`。
- `run/wave/` 包含派生关键窗口 `run/wave/repro_stale_intr_mie_clear.bin-selfcheck_window.vcd`、事件文本 `run/wave/text/repro_stale_intr_mie_clear.bin-selfcheck_events.txt` 与 `run/wave/wave_manifest.json`。
- 完整波形 `run/wave_full/repro_stale_intr_mie_clear.bin-selfcheck.vcd` 已在分析/报告完成后清理，不随交付包分发；元数据保留在 `run/result.json`、`run/runs/.../result.json`、`run/wave/wave_manifest.json` 与 `report/wave_analysis.json`。

## 快速校验

在包根目录执行：

```bash
sha256sum -c SHA256SUMS
```

- `SHA256SUMS` 覆盖除自身与 `validation/integrity.json` 等元数据生成项外的交付文件，用于校验文件完整性。
- 严格结构/语义校验可由项目工具执行：`validate_repro.py --strict <package-dir>`；对交付副本可运行 `finalize_repro.py --check <deliver-dir>`。
- JSON 与报告对应关系：`run/result.json` 记录最终判定、运行、程序与波形摘要；`run/version.json` 记录 RTL/EMU 核查；`report/run_report.md` 为完整复现报告；`report/wave_analysis.json` 与 `report/wave_analysis_report.md` 为波形一致性报告；`report/spec_analysis.json` 与 `report/spec_analysis_report.md` 为规范分析。

## 快速复跑

在包根目录中直接运行包内 EMU 与 BIN（需 trace-enabled EMU，运行后会在 `run/wave_full/` 生成完整 VCD）：

```bash
artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08 \
  -i case/programs/bin/repro_stale_intr_mie_clear.bin \
  --no-diff --ram-size=256MB -I 100000 -C 60000 \
  --dump-wave-full \
  --wave-path=run/wave_full/repro_stale_intr_mie_clear.bin-selfcheck.vcd
```

- 预期终止与关键输出：`ATTEMPTS=0000000000000008 TRAPS=0000000000000008 STALE=0000000000000008 MCAUSE=8000000000000005 MSTATUS=0000040A00001800 MEPC=000000008000006C`、`RESULT: STALE_INTERRUPT_TAKEN`，并以 `HIT GOOD TRAP at pc = 0x800001b4` 结束，退出码 0。
- 若只需快速检查程序逻辑，也可从包内源码重建：`bash case/programs/src/build.sh <output-dir>`；重建 BIN/ELF 与包内文件逐字节一致。
- 复跑后如需更新派生波形与报告，请使用 xs-repro 提供的 `wave_analyze.py` 并清理 `run/wave_full/`；完整波形不得加入交付包或 `SHA256SUMS`。
- `case/programs/programs.json` 的 `selfcheck` 字段给出 UART 自检期望/禁止正则与 good-trap 期望；本次记录运行使用 `--no-diff` selfcheck 模式。

## 证据与判定

- **运行证据**：`run/runs/repro_stale_intr_mie_clear.bin-selfcheck/emu.log`、`run/runs/repro_stale_intr_mie_clear.bin-selfcheck/result.json`（`outcome=good_trap`、`exit_code=0`、`duration_seconds=260.987`、`selfcheck.matches_expected=true`）。
- **EMU 核查**：`artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08`，SHA256 `646257d6364c4ea9ddc7386f4a2e69bb7087eb3d6af1d0df62bc78f47c5ba6fb`，已知 284,704,056 字节；`artifacts/emulator/build.log` 显示 `config=DefaultConfig threads=0 trace=1 difftest=1 chisel=1`、`--num-cores 1 --with-chiseldb --enable-difftest`、`[CommitIDModule] SHA=2acbf327cf, dirty=0`、`make complete` 且 `rc=0`。`run/result.json:emulator` 与 `run/version.json` 记录匹配三元组与证据。
- **RTL 机制**：`InterruptFilter.scala` L463-467/L469-479 按当前 MIE/SIE 门控，L544-550 锁存 `intrVecReg`，L556 `DelayN(...,5)`，L563-564 驱动 `interruptVec.valid`，使能清零时无 flush/kill；`Rob.scala` L576-577 `intrBitSetReg=RegNext(io.csr.intrBitSet)`、`intrEnable=intrBitSetReg&&!hasWaitForward&&deqPtrEntry.interrupt_safe&&!deqHasFlushed`，未复查实时 MIE。
- **程序判定**：8 次尝试设置 `mie=0x20`、`mip=0x20`，经 `csrsi mstatus,8` 与紧邻 `csrci mstatus,8` 后，trap 入口 `mstatus=0x0000040A00001800` 的 `MPIE=0` 证明 trap 前 MIE=0，`mepc=0x8000006c` 为 `csrci`（`0x80000068`）的下一条指令；handler 统计到 STALE=8，输出 `RESULT: STALE_INTERRUPT_TAKEN`。
- **波形一致性**：`report/wave_analysis.json` 的 `bug_consistency.verdict=consistent`、`confidence=high`；详见 `report/wave_analysis_report.md`。C5 trap 快照（cycle 8480，mcause=0x8000000000000005，mepc=0x8000006c）、C6 波形 CSR 值与报告实际行为一致、C7 波形 UART 输出匹配运行日志 `RESULT: STALE_INTERRUPT_TAKEN`。
- **完整报告**：`report/run_report.md`（含触发条件合取式、可直接运行产物、EMU 与参考模型、运行结果、RTL 分析、RISC-V 规范分析、波形分析、AI 语义复核、程序重建验证与结论）。

## RISC-V 规范分析

依据 `/xs-riscv-manual` 核验的最新正式版《The RISC-V Instruction Set Manual, Volume II: Privileged Architecture》**v20260120 Official Release**（https://docs.riscv.org/reference/isa/v20260120/ ，PDF https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf ），总体判定 **violation**，置信度 high：

- **§3.1.6.1 Privilege and Global Interrupt-Enable Stack in mstatus register**（手册第 32 页 / PDF 第 39 页）：“When a hart is executing in privilege mode x, interrupts are globally enabled when xIE=1 and globally disabled when xIE=0. ...” 要求 M-mode 在 `mstatus.MIE=0` 时全局禁用 M-mode 中断；实测 MIE=0 后仍进入 supervisor timer interrupt trap，构成违反。
- **§3.1.6.1**（手册第 32 页 / PDF 第 39 页）：“When a trap is taken from privilege mode y into privilege mode x, xPIE is set to the value of xIE; xIE is set to 0; and xPP is set to y.” 实测 trap 入口 `mstatus.MPIE=0` 证明 trap 前 MIE 已为 0，`mepc=0x8000006c` 紧随 `csrci mstatus,8`。
- **§15.6.2 Trap Entry**（手册第 181 页 / PDF 第 188 页）：进入 M-mode trap 时硬件写入 `mstatus` 的 `MPIE`/`MIE` 以及 `mepc`、`mcause` 等 CSR；handler 读到的 `mcause=0x8000000000000005`、`mstatus=0x0000040A00001800`、`mepc=0x8000006c` 为硬件 trap 入口状态证据。
- 详细分析、原文引用、未验证项与参考链接见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析

- 使用 `wavekit` 运行 `wave_analyze.py` 分析完整 VCD，生成派生关键窗口、事件文本、清单与报告，并清理完整波形。
- 完整波形记录：路径 `run/wave_full/repro_stale_intr_mie_clear.bin-selfcheck.vcd`，3,572,385,151 字节，SHA256 `5003fd804e21d2e1780829b239e43c44dc6894620ad946ff6cb2da47b6d76f63`，`complete=true`、`truncated=false`、`delivery_included=false`；分析完成后已删除并记录 `purged=true`、`purged_at=2026-12-24T04:53:35+08:00`、`purge_reason=analysis_and_report_complete`。
- 派生关键窗口：`run/wave/repro_stale_intr_mie_clear.bin-selfcheck_window.vcd`，167,959 字节，SHA256 `5d782578d3ddfb3a093574a8267856caa13c93df9452459d023be4e4ba884015`，覆盖 cycle 8325-10251（time 16650-20502），包含 ROB commit PC、CSR（mcause/mepc/mstatus 等）与 UART 输出等选定信号；事件文本为 `run/wave/text/repro_stale_intr_mie_clear.bin-selfcheck_events.txt`。
- 一致性结论：`report/wave_analysis_report.md` 与 `report/wave_analysis.json` 记录 `bug_consistency.verdict=consistent`、`confidence=high`，C1-C7 全部 pass；`run/wave/wave_manifest.json` 记录捕获/窗口/清理元数据。交付包包含 `run/wave/` 与报告，不包含 `run/wave_full/`。

## 已知限制与未验证项

- **构造程序**：issue #6182 未提供可运行程序或附件（`source_files`/`archive_files` 为空），`repro_stale_intr_mie_clear.s` 是依据 issue 静态分析描述构造的最小自检程序，非原始 issue 附件；但其 BIN/ELF 可从源码逐字节重建。
- **提交与配置推断**：issue 元数据 `rtl_commit` 为空；RTL commit `2acbf327cf7fb514593acc00d4c41117ec499e08` 与 `DefaultConfig`/`NUM_CORES=1` 由 issue 日期（2026-07-02）、分支 `master (kunminghu-v2)`、静态分析行号位置以及共享索引中该 commit 的精确匹配已验证 EMU 推断并记录在 `run/version.json` 与 `run/result.json`。
- **触发初始化**：在 EXT_SSTC 配置下 `menvcfg.STCE` 复位为 1，`MipModule` 使 `mip.STIP` 只读；程序显式 `csrw menvcfg,zero` 后才能通过 `csrw mip,0x20` 置位 STIP。该步骤是触发 pending 的必要初始化，不改变架构判定。
- **范围限制**：仅实际触发 issue 标题中的 M-mode `mstatus.MIE` 场景；`sstatus.SIE`/`vsstatus.SIE` 相关路径未分别构造复现；未运行完整 RISC-V 合规套件。
- **参考模型**：使用 `--no-diff` selfcheck 模式，无 NEMU/Spike 外部参考轨迹；判定依赖程序 UART 自检与平台 good-trap 终止。issue 评论抓取 `fetch_comments.py` 因 GitHub API 超时失败，元数据 `has_comments=false`，未使用评论内容。
- **完整波形**：3.57 GB 完整 VCD 仅用于分析，已按策略清理且不进入交付包、`manifest.json` 或 `SHA256SUMS`；仅保留派生窗口、事件文本、清单及 SHA256/字节数元数据。
- **隔离复跑**：由 `finalize_repro.py` 在 `/dev/shm` 包副本中验证 `SHA256SUMS` 并复跑，结果记录于 `validation/reproduce.json`。

## 文件来源

- Issue 原始输入：`case/attachments/original_input/{description.md,metadata.json,source/}`（来自 kmhv2/issue-6182 输入目录，只读拷贝）。
- 复现程序：`case/programs/src/repro_stale_intr_mie_clear.s` 为本次构造；`bin/elf/disasm` 由 `case/programs/src/build.sh` 与 `link.ld` 使用 `riscv64-unknown-elf-gcc (xPack GNU RISC-V Embedded GCC x86_64) 15.2.0` 生成。
- EMU 与构建记录：`artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08` 与 `artifacts/emulator/build.log` 拷贝自项目共享已验证 EMU；`artifacts/emulator/local_index.json` 记录包内来源；共享索引与构建目录未被修改。
- 运行与波形：由项目 `tools/run_emu/run_emu.py` 调用 trace-enabled EMU 采集完整 VCD，再由 `scripts/wave_analyze.py` 使用 `wavekit` 分析、生成 `report/wave_analysis_report.md` 与 `run/wave/` 派生文件；`scripts/purge_full_waves.py` 清理完整波形。
- 规范分析：基于经 `/xs-riscv-manual` 核验的 RISC-V Privileged Architecture v20260120 正式版条文，写入 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- 元数据与完整性：`manifest.json`、`SHA256SUMS`、`environment/versions.json`、`environment/dependencies.json`、`validation/{integrity,portability,reproduce}.json` 由 `scripts/build_delivery_package.py` 与 `scripts/finalize_repro.py` / `scripts/isolated_rerun.py` 生成/刷新。`SHA256SUMS` 可用于完整性校验，详细证据见 `report/run_report.md` 与 `report/wave_analysis_report.md`。
