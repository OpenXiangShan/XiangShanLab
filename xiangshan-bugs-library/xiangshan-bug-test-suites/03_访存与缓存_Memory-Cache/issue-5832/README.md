# #5832 [BUG] `vl8re64.v` truncates upper 64-bit data in whole-register loads — 交付说明

本包为 XiangShan kmhv3 issue #5832 的标准复现交付包。包内所有命令与记录均使用包相对路径；原始 issue 附件与归档证据保留在 `case/` 下，未修改 issue 输入目录与共享 EMU 存储。

## 结论

- `verdict=reproduced`，`reproduced=true`，`program_reproduced=true`，`issue_validity=valid`，`semantic_verdict=matches_issue`。
- `is_rtl_bug=true`：程序在精确匹配的 RTL EMU 上实际运行，PC `0x00800002fa` 的 `vl8re64.v v8,(a0)` 报 `v8_high` 失配，`right=0x741d51bb851a03db`、`wrong=0x741d000000000000`，`outcome=diff_mismatch`、`exit_code=1`。
- 根因：StoreQueue 对跨 16 字节边界的未对齐存储拆分掩码构造错误。`src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala`（commit `1e64239649566a1217ea26efad20ace05771cb11`）第 1094 行 `unalignMask` 以全 false 向量右移构造恒为 0，且第 1097-1122 行端口 0 的 `if(i == 0)` 分支被后续 `if(i == 1)...else` 覆盖，使 `0x8fffffce` 的 8 字节零存储以错误掩码 `0xc03f` 额外清零 `0x8fffffc0..0x8fffffc5`，把 qword `0x741d51bb851a03db` 破坏为 `0x741d000000000000`；随后整寄存器加载从 `0x8fffffb8` 读入被截断的高 64 位。
- 波形一致性：`bug_consistency=consistent`（`high`），自动检查 C1-C4 pass、C5-C7 unknown，人工微架构复核 C8 pass；输出 `report/wave_analysis.json`、`report/wave_analysis_report.md` 与派生窗口 `run/wave/`。
- 规范判定：`violation`（`high`），依据 RISC-V Volume I v20260120 §31.7.9 整寄存器加载、§4.3 SD 存储宽度、Preface 小端布局与 §31.8 向量对齐约束。
- `deliver=true`：满足配置精确匹配、完整波形、波形一致、触发条件合取式一致、四件套程序与重建一致等门禁；隔离复跑与严格校验由收尾流程执行并记录于 `validation/`。

## 目录结构

```text
.
├── README.md
├── case/
│   ├── issue.json                  # issue 身份、commit/配置推断、评论与触发条件
│   ├── comments.{json,md}          # issue 评论
│   ├── attachments/                # 原始 issue 下载附件与 manifest
│   └── programs/
│       ├── programs.json           # 四件套、SHA256 与重建验证记录
│       ├── bin/program.bin
│       ├── elf/program.elf
│       ├── disasm/program.disasm
│       └── src/{program.s,program.ld,build.sh}
├── artifacts/
│   ├── emulator/                   # 精确匹配静态 EMU、build.log、来源与本地索引
│   └── references/ready-spike.so   # Spike 参考模型共享库
├── run/
│   ├── result.json                 # 复现判决、程序、运行与波形汇总
│   ├── version.json                # RTL commit/EMU/参考模型版本证据
│   ├── runs/program-spike/         # command/result/environment/emu.log
│   ├── wave/                       # 派生关键窗口 VCD、文本事件与 manifest（随包交付）
│   └── wave_full/                  # 完整波形仅在分析阶段存在，报告完成后清理
├── report/
│   ├── run_report.md               # 主报告（核心bug、触发条件合取式、运行与 RTL 分析）
│   ├── wave_analysis.{json,md}     # 波形分析与一致性判定
│   ├── spec_analysis.{json,md}     # RISC-V 规范分析
│   └── repro_lesson.md             # 复现经验总结
├── environment/                    # 收尾生成的环境快照
├── validation/                     # 严格校验、隔离复跑与完整性记录
├── manifest.json / SHA256SUMS      # 收尾生成的包清单与校验和
```

## 快速校验

在完成收尾后，从包根目录执行只读校验（`validate_repro.py` 与 `finalize_repro.py` 由项目工具目录提供）：

```bash
python3 tools/validate_repro/validate_repro.py --strict .
python3 scripts/finalize_repro.py --check .
```

严格校验检查必需文件、issue 身份、四件套与结果程序一致性、运行记录与日志、波形窗口与一致性、触发条件合取式、路径安全、交付副本一致性以及 `SHA256SUMS`。`run/wave_full/**` 永不进入交付副本、`manifest.json` 或 `SHA256SUMS`。

## 快速复跑

从包根目录可直接运行与记录一致的包内相对命令（会产生新的完整波形；如需节省空间请复跑后清理）：

```bash
artifacts/emulator/emu-1e64239649566a1217ea26efad20ace05771cb11 \
  -i case/programs/bin/program.bin \
  --diff artifacts/references/ready-spike.so \
  -I 100000 -C 60000 \
  --dump-wave-full \
  --wave-path=run/wave_full/program-spike.vcd
```

预期退出码为 `1`、`outcome=diff_mismatch`，日志出现 `v8_high different at pc = 0x00800002fa, right = 0x741d51bb851a03db, wrong = 0x741d000000000000` 与 `Core-0 instrCnt = 246, cycleCnt = 8,464, IPC = 0.029064`。`Core 0: ABORT at pc` 行来自中止路径的 trap event，其 pc 不稳定，不作为期望签名。重建程序四件套可执行 `bash case/programs/src/build.sh <output-dir>`，重建结果与保留的 BIN/ELF/disasm 逐字节一致。

## 证据与判定

- Issue 证据：`case/issue.json` 记录 issue 身份、`kunminghu-v3` 分支与 commit 来源、配置/核数推断来源、评论（Yan-Muzi 于 2026-04-21 确认已复现并将修复）以及 `trigger_conditions`。
- 运行证据：`run/runs/program-spike/{command,result,environment}.json` 与 `emu.log`。EMU 内嵌 `Core  0's Commit SHA is: 1e64239649, dirty: 0`，SHA256 `996f1d554500cb7a26adec9549ab9c2a8c99a56bea5e1c0e1053ddec1bec3073`；构建配置 `DefaultConfig`、`NUM_CORES=1`、`EMU_TRACE=1(vcd)`、`EMU_THREADS=0`、`WITH_DIFFTEST=1`、`WITH_CHISELDB=1`，`artifacts/emulator/build.log` 最终 rc=0，来源详见 `artifacts/emulator/build_provenance.json` 与 `run/version.json`。
- 程序证据：`case/programs/programs.json` 记录四件套 SHA256、原始 ELF 来源与可重复逐字节重建；`case/programs/src/build.sh` 使用 `-gdwarf-2 -march=rv64gcv_zfa_zca_zcd -mabi=lp64 -fno-pic -no-pie` 并复现归档 DWARF 源布局。
- 参考模型证据：`artifacts/references/ready-spike.so` 来自归档 `ready-to-run` 子模块，文件 SHA256 核对通过；内嵌 commit 未运行时验证，明确记录 `commit_verified=false`、`commit_source=user_supplied_unverified`。
- 判决证据：`run/result.json` 汇总 `verdict=reproduced`、`is_rtl_bug=true`、`deliver=true`、`deterministic_verdict=reproduced` 与详细理由；`report/run_report.md` 给出核心 bug 一句话、触发条件合取式、运行结果、AI 语义复核、RTL 根因与最小复现证据。

## RISC-V 规范分析

规范判定基于 `/xs-riscv-manual` 校验的官方正式版 v20260120（Volume I Unprivileged，https://docs.riscv.org/reference/isa/v20260120/ ），记录版本、章节、印刷页与 PDF 页：

- **F1（violation）** §31.7.9 Vector Load/Store Whole Register Instructions，印刷页 313-314，PDF 页 332-333：`vl8re64.v` 的 `evl=NFIELDS*VLEN/EEW=16`，忽略当前 `vtype/vl`、未掩码，按内存字节布局写入目的寄存器组；实测 `v8_high=0x741d000000000000` 而非期望 `0x741d51bb851a03db`。波形显示根因是前置 StoreQueue 存储拆分错误，而非 `vl8re64` 自身搬运逻辑。
- **F2（violation）** §4.3 Load and Store Instructions，印刷页 42-43，PDF 页 61-62：`SD` 存储 64 位值，`0x8fffffce` 的 `sd a1,16(sp)` 只应写 8 字节；Sbuffer 掩码 `0xc03f` 额外清零 `0x8fffffc0..0x8fffffc5`，违反存储宽度语义。
- **F3（compliant）** Preface，印刷页 11，PDF 页 30：基础 ISA 小端内存约定，与 §31.7.9 一起支持 `v8_low/v8_high` 数值解释。
- **F4（not_applicable）** §31.8 Vector Memory Alignment Constraints，印刷页 315，PDF 页 334：`vl8re64.v` 基址 `0x8fffffb8` 对 EEW=64 为 8 字节对齐，排除向量基址未对齐歧义。

详见 `report/spec_analysis.json`、`report/spec_analysis_report.md`。

## 波形分析

- 完整波形 `run/wave_full/program-spike.vcd` 由 trace-enabled EMU 采集，1,522,798,289 字节，SHA256 `5dc1d821f3fbde408596cc39f1cd7b16496384947ab9c24bbda73b459a915f3c`，`complete=true`；`wave_analyze.py` 使用 wavekit 0.8.3 解析后清理完整波形，仅保留路径、字节数、SHA256、`complete` 与 `purged`/`purged_at`/`purge_reason` 元数据。
- 交付窗口 `run/wave/program_window.vcd`（cycles `8273..8517`，time `16546..17034`，105,293 字节，SHA256 `eef3b35244f7ae35d868dc9dc9a7b273b00fa3741ea0182b1de37b6c2c26b4b8`）与 `run/wave/text/program_events.txt` 包含 PC 锚点（rename/dispatch/ROB）、Sbuffer 写请求/转发及 LoadUnit `vecldout` 信号。
- 关键证据：cycle 8460 Sbuffer 写 `0x8fffffc0` 与 `0x8fffffd0` 掩码均为 `0xc03f`；cycle 8483/8484 LoadUnit_1/0 在 `vaddr=0x8fffffc0` 读出 `0x741d000000000000`，与日志 `wrong` 一致；目标 PC `0x800002fa` 在 cycles 8423..8467 多次出现并对应 `vl8re64.v v8,(a0)`。
- 一致性：自动 C1-C4 pass、C5-C7 unknown，人工复核 C8（RTL 数据通路传播）pass，最终 `bug_consistency=consistent`（`high`）、无矛盾项。详见 `report/wave_analysis.json`、`report/wave_analysis_report.md`、`run/wave/wave_manifest.json`。

## 已知限制与未验证项

- issue 未显式给出 CONFIG 与 NUM_CORES；本包依据归档仓库/共享精确匹配 EMU 的构建日志记录推断 `DefaultConfig`、`NUM_CORES=1`，已在 `case/issue.json` 标明来源为 `inferred_default`。
- 原始 issue `diff.log` 来自 `dirty: 1` 构建，ABORT pc 为 `0xfffe1653366d752b`；本包复用 `dirty: 0` 共享预构建 EMU，实际 ABORT pc 为 `0xa1261b051ae`。两者的失配值、`instrCnt=246`、`cycleCnt=8,464`、`IPC=0.029064` 与指令计数一致；ABORT pc 属于中止路径不稳定 trap event，已不纳入期望签名/触发条件。
- `ready-spike.so` 只验证文件 SHA256（来自归档 `ready-to-run` 子模块），未从二进制内验证内嵌 commit，因此 `commit_verified=false`、`commit_source=user_supplied_unverified`。
- 未运行完整 RISC-V 架构合规测试套件；规范分析仅聚焦与 issue 直接相关的章节。
- 未在修复后 EMU 上复跑对照；修复提交 `d5e8c274682882b03348a73995497cfe7eb07922` 仅作 commit 历史旁证记录。
- 完整波形在分析与报告完成后清理；仅派生的 `run/wave/` 随包交付，不能从交付包重新完整逐周期回放 `run/wave_full/`，但可用包内相对命令重新生成完整波形。

## 文件来源

- Issue 输入：`case/attachments/metadata.json`、`case/attachments/description.md`、`case/attachments/bug-report.tar.gz` 与 `case/attachments/program-01.S`..`program-08.txt`，清单与哈希见 `case/attachments/manifest.json`；评论见 `case/comments.json` 与 `case/comments.md`。
- 程序：`case/programs/elf/program.elf` 与 `case/programs/src/program.s` 来自归档 `source/bug-report.tar.gz`；`case/programs/bin/program.bin`、`case/programs/disasm/program.disasm` 与保留 ELF 对应并通过 `bash case/programs/src/build.sh <output-dir>` 验证逐字节可重建。
- EMU：精确匹配共享预构建 EMU 从共享 `artifacts/legacy-build` 只读复制为 `artifacts/emulator/emu-1e64239649566a1217ea26efad20ace05771cb11`，`artifacts/emulator/build.log` 同源复制；共享目录与索引未被修改。来源与构建日志证据见 `artifacts/emulator/build_provenance.json`、`artifacts/emulator/local_index.json` 与 `run/version.json`。
- 参考模型：`artifacts/references/ready-spike.so` 来自归档 `source/bug-report.tar.gz` 的 `ready-to-run` 子模块（记录 commit `e745a730a26626ca2f3ab6ecb0d7ca8087b6f8b2`），SHA256 与归档文件一致。
- 本包报告、波形派生文件与元数据均由本次 xs-repro 流程基于上述证据生成；未修改 issue 输入目录、共享 EMU 索引与旧构建目录。
