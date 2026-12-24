# #7025 [Bug] Kunminghu-v2: vector-store exception propagates to a later scalar FSD after ROB tag reuse, silently dropping the store — 交付说明

## 结论

- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`program_reproduced=true`；`deliver=true`
- RTL commit：`1fd6f257469ba99a00004595c92a3e5d482e9619`；CONFIG：`KunminghuV2Config`；NUM_CORES：`1`
- 参考模型：`selfcheck`（程序内哨兵/期望值自检，`--no-diff`，无外部参考模型差异比较）
- EMU：`artifacts/emulator/emu-1fd6f257469ba99a00004595c92a3e5d482e9619-KunminghuV2Config`（295,657,344 bytes，SHA256 `8a1e9e10d79aa45270c852d5d6f9777ac1b9f83169599edd07fda40d634b19e0`，trace-enabled VCD）
- 核心 bug：`StoreQueue.scala:1203-1205` 在第二出队端口仅凭完整 ROB tag 相等将相邻向量 flow 的 `hasException` 继承给 trap 入口标量 FSD，`StoreQueue.scala:1250` 的 `toSbufferVecValid`/`vecValid` 被置 0，标量 FSD 不写 Sbuffer 而被静默丢弃；后续 FENCE 后的检查 load 读到旧哨兵 `0x8877665544332211`，违反 RV64 FSD 存储语义与 RVWMO Load Value Axiom。
- 交付状态：通过全部自动门禁并交付到包目录。

## 目录结构

- `case/`：`issue.json`（原始 issue 元数据、commit 候选、配置与 28 条触发条件）；`programs/`（四件套 `bin/elf/disasm/src`、`programs.json`、`src/build.sh`、`src/build_elf.py`）；`attachments/`（issue 原始附件与来源记录）。
- `artifacts/`：`emulator/` 包含精确匹配的 trace-enabled EMU 二进制、`build.log`、`commit.txt`、`emu.sha256`、`local_index.json`；由于采用 `selfcheck`，无外部参考库。
- `run/`：`version.json`、`result.json`；`runs/SQ6976D01-selfcheck/` 与 `runs/SQ6976D01_repro-selfcheck/` 保存 `command.json`、`environment.json`、`emu.log`、`result.json`；`wave/` 保存交付关键窗口 `*_window.vcd`、`text/*_events.txt` 与 `wave_manifest.json`。完整波形 `run/wave_full/` 仅在 workplace 分析期间存在，分析完成后清理并保留元数据，不随交付包分发。
- `report/`：`run_report.md`、`spec_analysis_report.md`、`spec_analysis.json`、`wave_analysis_report.md`、`wave_analysis.json`、`repro_lesson.md`。
- `environment/`：`versions.json`（运行记录与当前主机版本）、`dependencies.json`（包内二进制、ldd、工具链与外部路径记录）。
- `validation/`：`integrity.json`（manifest/SHA256SUMS 校验）、`portability.json`（包内路径与绝对路径扫描）、`reproduce.json`（隔离 `/dev/shm` 包副本复跑记录）。

## 快速校验

```bash
# 在包根目录执行
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

说明：`SHA256SUMS`、`manifest.json` 由打包脚本生成；`run/wave_full/**` 不进入清单或校验和。完整判定见 `report/run_report.md`（运行报告）与 `run/result.json`。

## 快速复跑

在当前包根目录中执行（仅使用包内相对路径）：

```bash
artifacts/emulator/emu-1fd6f257469ba99a00004595c92a3e5d482e9619-KunminghuV2Config \
  -i case/programs/elf/SQ6976D01_repro.elf \
  --no-diff -I 4000 -C 50000 \
  --dump-wave-full --wave-path=run/wave_full/SQ6976D01_repro-selfcheck.vcd \
  --seed=1
```

- 期望输出签名：
  - 日志中出现 `Core  0's Commit SHA is: 1fd6f25746, dirty: 0`
  - 最终出现 `Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x80002578`
  - `instrCnt = 4,000, cycleCnt = 9,245`
  - 自检正则 `Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x80002578` 命中，outcome 为 `limit`；程序以失败循环 PC `0x80002578`（成功循环为 `0x80002534`）作为判据，无 UART `RESULT` 行。
- 原始附件程序的对照命令相同，将输入换为 `case/programs/elf/SQ6976D01.elf` 与对应波形路径；其到达成功循环 `0x80002538`（`instrCnt = 4,001`、`cycleCnt = 15,146`），说明原始 ELF 在此独立执行配置下未形成双出队 ROB tag 误配对。
- 周期/超时边界：EMU 使用 `-I 4000 -C 50000 --seed=1`；运行记录中变体超时 300 s 内实测 23.477 s、原始对照 900 s 内实测 37.841 s；有效复跑须留足时间并确保持久化完整波形路径可写。

## 证据与判定

- 运行记录：`run/runs/SQ6976D01_repro-selfcheck/emu.log`（模型 `selfcheck`，`exit_code=0`，`outcome=limit`，`timed_out=false`，时长 23.477 s）；对照 `run/runs/SQ6976D01-selfcheck/emu.log`（`exit_code=0`，`outcome=limit`，时长 37.841 s）。
- 关键日志证据（变体）：
  - L27914：`Core  0's Commit SHA is: 1fd6f25746, dirty: 0`
  - L27922：`Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x80002578`
  - L27923：`Core-0 instrCnt = 4,000, cycleCnt = 9,245, IPC = 0.432666`
- 自检断言：期望正则 `Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x80002578` 命中；outcome `limit` 与期望一致（`selfcheck.matches_expected=true`）；原始 ELF 对照落在成功循环 `0x80002538`。
- RTL 缺陷链：`StoreQueue.scala:1203-1205`（第二出队端口仅凭完整 ROB tag 相等继承相邻向量 flow 的 `hasException`）与 `StoreQueue.scala:1208/1250`（`vecHasExceptionFlagValid`、`toSbufferVecValid`/`vecValid`）导致标量 FSD 被抑制；上游修复 commit `86dbad9bf4306449ae9069baff3c58a47af0b8e4`（`fix(StoreQueue): isolate vector exceptions across instructions (#7061)`，`Fixes #7025`）。
- 最小变体：`case/programs/src/SQ6976D01_repro.s` 在 `0x80000198` 将 `addi t0,t0,512` 改为 `addi t0,t0,464`，在 `0x800001d0` 插入 `0083b423 sd s0,8(t2)`（写未使用的 `0x80040008`，仅偏移 StoreQueue 槽位对齐）、`0x800001d4` 插入 `02c0006f j 0x80000200`；不改变故障向量、PMP 故障页、trap 入口 FSD 与检查目标 `0x80040000`。
- 完整报告：`report/run_report.md`；结构化结果：`run/result.json`、`run/version.json`；程序清单：`case/programs/programs.json`。

## RISC-V 规范分析

已通过 `/xs-riscv-manual` 核验最新正式版（active edition `v20260120`，status up to date，来源 `https://docs.riscv.org/reference/isa/`），详见 `report/spec_analysis_report.md` 与结构化结果 `report/spec_analysis.json`。

- 规范判定：`violation`（confidence `high`）
- 主要依据：
  - RISC-V Unprivileged ISA v20260120 §22.3 Double-Precision Load and Store Instructions（印刷页 122 / PDF 页 141）：FSD 将双精度浮点寄存器值写入内存且不修改传输位；`sp=0x80040000` 自然对齐且 `ft0=0x123456789abcdef0` 时必须写入该 64 位值。
  - RISC-V Unprivileged ISA v20260120 §18.1.4.1 Load Value Axiom（印刷页 89 / PDF 页 108）：load 必须看到全局内存序中最新写入该字节的 store 值；本单 hart 程序在 FSD 与检查 load 之间无其他写入 `0x80040000` 的 store，且中间有 FENCE rw,rw，检查 load 必须返回 `0x123456789abcdef0`，而不是旧哨兵 `0x8877665544332211`。

## 波形分析

- 完整波形在分析期间生成于 `run/wave_full/SQ6976D01-selfcheck.vcd`（3,158,359,503 bytes，SHA256 `0453107f2571f7d45a6158d77b962de3c12eee7edb8da2f1e4a3c31cee06a717`，`complete=true`）与 `run/wave_full/SQ6976D01_repro-selfcheck.vcd`（1,904,559,986 bytes，SHA256 `55601a7b6dbbe1c226e3c10d41c7b956721b88429413747c9707c7428f4ddc6c`，`complete=true`），使用 **wavekit**（`VcdReader`）按 `TOP.clock` 上升沿采样解析并查询完整 VCD；分析完成后已清理原始完整波形并保留路径、字节数、SHA256、`complete` 与 `purged` 元数据；原始完整波形不进入交付包、`manifest.json` 或 `SHA256SUMS`。
- 交付关键窗口与事件摘录位于 `run/wave/`：
  - `run/wave/SQ6976D01-selfcheck_window.vcd`（cycles 4752..5288，37,371 bytes，SHA256 `b44129a3b975aea6d7dcf44a0d1126b72e7d0d4e41d04db41352615109f4bc0f`）
  - `run/wave/SQ6976D01_repro-selfcheck_window.vcd`（cycles 4770..5306，37,567 bytes，SHA256 `7d38daf4674762b6a31ae9863d237925443403ef2d9862be7a6ff847fce237eb`）
  - `run/wave/text/SQ6976D01-selfcheck_events.txt`（6,546 bytes，SHA256 `e2a8e87195edc085b214f026acead30d9117f3e0d6a5e04a512291fbcc277907`）
  - `run/wave/text/SQ6976D01_repro-selfcheck_events.txt`（6,553 bytes，SHA256 `4b89ae60cba4e2928e80272433182fe5e6efffaf60584f4e13673a8d2ac86ee2`）
  - 波形清单见 `run/wave/wave_manifest.json`。
- 分析报告：`report/wave_analysis_report.md`；结构化结果：`report/wave_analysis.json`；波形一致性判定：`consistent`（confidence `high`）。
- 关键因果（人工补查完整波形）：目标 faulting 指令 PC `0x80000228`（`0bd3e427 vsse32.v v8,(t2),t4`）在 ROB commit 信号中命中；trap CSR 在变体 run cycle 4964/5006 观测到 `scause=0x7`、`sepc=0x80000228`、`stval=0x80300000`（对照 run cycle 4946/4988 同样观测到 `scause=0x7`、`sepc=0x80000228`）；变体 run cycle 5015 双出队槽位 34（向量末 flow，地址 `0x803003c0`，`isVec=1`，`hasException=1`，`robIdx=94`）与槽位 35（trap 入口 FSD，地址 `0x80040000`，`isVec=0`，`hasException=0`，`robIdx=94`）发生 ROB tag 误配对，FSD 条目 `vecValid=0`、`toSbufferVecValid=0`，Sbuffer 无写入，`0x80040000` 保留旧哨兵并在 `0x80000404` 比较失败跳转 `0x80002578`。自动检查 C1-C6 均 `pass`，C7 UART 复核为 `unknown`（程序无 `RESULT` 行）。

## 已知限制与未验证项

- 独立环境复现：`validation/reproduce.json` 记录收尾流程在隔离 `/dev/shm` 包副本上的 SHA256SUMS 校验、环境清理与完整波形强制复跑结果。
- 配置与周期：仅验证 `KunminghuV2Config`、1 core、`-I 4000 -C 50000 --seed=1` 的单次运行；更长周期、其他核数/配置未验证。
- 参考模型：采用 `selfcheck`（`--no-diff` 程序内哨兵/期望值自检），未使用 NEMU/Spike 或其他参考模型差分；未做 fixed RTL 实际运行对照，仅通过上游修复 commit 源码对照确认修复方向。
- 程序：原始附件 ELF 在匹配 EMU 的独立上游命令下到达成功循环 `0x80002538`，未复现失败；`SQ6976D01_repro` 为依据原始反汇编构造的最小变体（`kind=built`、`origin=constructed/case/programs/src/SQ6976D01_repro.s`），仅偏移 StoreQueue 槽位对齐并保持 issue 架构触发条件；`S`/`V` 与 PMP 配置由程序自举设置。
- 未覆盖的波形范围：自动脚本只追踪有限 PC/CSR/UART 信号；人工补查读取了 StoreQueue 入队/出队槽位与异常标志，未对所有前端、译码、发射、LSQ、向量状态及 Sbuffer 内部信号做完整握手分析；UART `RESULT` 一致性子检查为 `unknown`。
- 规范分析未验证项：未追踪 issue 原始 CHI harness 参数（描述注明不是上游 emu 命令行声明）；issue 描述引用的手册 revision `6ee57d8997021aaa8025e208164763fe12e03c19` 未直接使用，按 `/xs-riscv-manual` 核验最新正式版 `v20260120` 判定。

## 文件来源

- 原始 issue 材料：来自 issue 输入的 `description.md`、`metadata.json`、`comments`（`has_comments=false`，无评论文件）与附件 `kunminghu-v2-SQ6976D01-reproducer-20261121.zip`（含预编译 `SQ6976D01.elf`、`run.log`、被动观测 FST），整理为 `case/issue.json`、`case/attachments/`。
- 程序：`case/programs/elf/SQ6976D01.elf` 与附件逐字节一致，`case/programs/src/SQ6976D01.s`、`case/programs/bin/SQ6976D01.bin`、`case/programs/disasm/SQ6976D01.disasm` 依反汇编重建并可逐字节复现；`case/programs/src/SQ6976D01_repro.s` 为最小复现变体源码，`case/programs/elf/SQ6976D01_repro.elf`、`bin/SQ6976D01_repro.bin`、`disasm/SQ6976D01_repro.disasm` 由 `case/programs/src/build.sh` 重建；`programs.json` 记录四件套 SHA256、来源与重建校验说明。
- 生成元数据：`manifest.json`、`SHA256SUMS`、`run/version.json`、`run/result.json`、`run/runs/` 记录、`run/wave/wave_manifest.json`、`report/*.json`、`environment/*.json`、`validation/*.json` 由 xs-repro 工具链依据实际运行与校验结果生成；EMU 包内副本与 `artifacts/emulator/build.log`、`commit.txt`、`emu.sha256`、`local_index.json` 来自匹配构建证据。
