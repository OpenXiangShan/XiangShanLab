# #5847 StoreQueue: cross16BDeqReg 被后继普通存储提前清零导致跨 16 字节存储 deqPtr 多推进 — 交付说明

## 结论

- 复现判定：`reproduced`（`reproduced=true`，`program_reproduced=true`，`semantic_verdict=matches_issue`，`issue_validity=valid`）。
- 缺陷性质：`is_rtl_bug=true`，`deliver=true`。真实运行时 RTL 缺陷：XiangShan kmhv3 StoreQueue（`NewStoreQueue.scala`）用全局单个寄存器 `cross16BDeqReg` 记录跨 16 字节存储的拆分出队状态；当该跨 16 字节存储拆分出的两个 Sbuffer 写请求在同一周期完成、且同一周期有后继普通存储经写端口 0 写入 Sbuffer 时，`cross16BDeqReg` 在下一周期被提前清零，`sbufferFireNum` 走普通两端口路径（=3），`io_sqDeqCnt=PopCount(...)` 计为 2 次出队信用，使 `deqPtr` 比 `rdataPtr` 多推进 1，触发 `Why deqPtr > rdataPtr? something error!` 与 `NewStoreQueue.sv:14958` / `LogUtils.scala:132` 断言并中止仿真。
- 波形一致性：`consistent`（置信度 `high`，含人工复核 C8/W5）；触发条件合取式与 `case/issue.json:trigger_conditions` 严格一致；严格校验与 `/dev/shm` 隔离复跑由 `scripts/finalize_repro.py` 执行。

## 目录结构

```text
issue-5847/
├── README.md
├── case/
│   ├── issue.json                  # issue 元数据、commit、trigger_conditions
│   ├── programs/
│   │   ├── programs.json           # 四件套路径、SHA256 与重建记录
│   │   ├── bin/cross16b_off44.bin
│   │   ├── elf/cross16b_off44.elf
│   │   ├── disasm/cross16b_off44.disasm
│   │   ├── src/{cross16b_off44.s,link.ld,build.sh}
│   │   ├── bin/cross16b_off60.bin
│   │   ├── elf/cross16b_off60.elf
│   │   ├── disasm/cross16b_off60.disasm
│   │   └── src/cross16b_off60.s
│   ├── attachments/                # description.md、metadata.json、归档 zip 与日志
│   └── comments.{json,md}
├── artifacts/
│   └── emulator/                   # 精确匹配预构建 EMU、build.log、provenance、local_index
├── run/
│   ├── result.json                 # 汇总判定、EMU、runs、wave
│   ├── version.json                # commit / EMU 来源记录
│   ├── runs/cross16b_off44-selfcheck/  # command.json、emu.log、result.json
│   ├── runs/cross16b_off60-selfcheck/
│   └── wave/                       # 派生关键窗口 VCD、事件文本、wave_manifest.json
├── report/
│   ├── run_report.md               # 复现报告
│   ├── wave_analysis.json          # 波形一致性分析
│   ├── wave_analysis_report.md     # 波形分析报告
│   └── repro_lesson.md             # 复现经验摘要
├── environment/                    # 环境记录（由 finalize 生成）
└── validation/                     # 打包与严格校验产物（由 finalize 生成）
```

完整波形 `run/wave_full/*.vcd` 仅用于分析，分析/报告完成后清理并保留元数据，不进入交付包、`manifest.json` 或 `SHA256SUMS`。

## 快速校验

```bash
python3 tools/validate_repro/validate_repro.py --strict .
python3 scripts/finalize_repro.py --check .
```

在项目根目录下，可对交付目录执行 `scripts/finalize_repro.py --check 2026_issue/2026_issue_deliver/kmhv3/issue-5847`。

## 快速复跑

在包根目录执行（与 `run/runs/cross16b_off44-selfcheck/command.json` 一致，包内相对路径）：

```bash
artifacts/emulator/emu-7a3e976da3c3a13fa612cea352b4a18750a50ce8-MinimalConfig \
  -i case/programs/bin/cross16b_off44.bin \
  --no-diff -C 50000 \
  --dump-wave-full --wave-path=run/wave_full/cross16b_off44-selfcheck.vcd
```

预期结果：exit code 1，`outcome=assertion`；日志包含 `Core  0's Commit SHA is: 7a3e976da3, dirty: 0`、`Assertion failed at .../NewStoreQueue.sv:14958.`、`Core 0: ABORT at pc = 0x80001032`、`Core-0 instrCnt = 127, cycleCnt = 1,520, IPC = 0.083553`、`Seed=0 Guest cycle spent: 1,524`、`time= 1523 ...storeQueue: Why deqPtr > rdataPtr? something error!` 与 `Assertion failed at LogUtils.scala:132`。

补充程序 `case/programs/bin/cross16b_off60.bin` 使用同一 EMU 与参数（将 stem 与波形路径改为 `cross16b_off60-selfcheck`），预期 ABORT pc `0x8000107a`、`instrCnt=285`、`cycleCnt=1685`、`Guest cycle spent: 1689`、`time= 1688`。

重建程序四件套（隔离输出目录执行，不改动保留文件）：

```bash
bash case/programs/src/build.sh <output-dir>
```

重建 BIN/ELF/disasm 与保留文件逐字节一致（两个 stem 均一致），详见 `case/programs/programs.json`。

## 证据与判定

- EMU：`artifacts/emulator/emu-7a3e976da3c3a13fa612cea352b4a18750a50ce8-MinimalConfig`（SHA256 `0d4cdfcf84d45bac981a6532d5d7b9960e0a44e2df60dd7553c7172683c3a829`），commit `7a3e976da3`、`MinimalConfig`、`NUM_CORES=1`、trace=vcd、difftest=1、chiseldb=1，构建日志最终 rc=0，命中共享 `artifacts/legacy-build` 精确预构建并只读复制。
- 参考模型：`selfcheck`（issue 命令显式 `--no-diff`，未使用 NEMU/Spike 参考模型）。
- 运行：`run/runs/cross16b_off44-selfcheck/emu.log`、`result.json` 与 `run/runs/cross16b_off60-selfcheck/emu.log`、`result.json`；均为 `outcome=assertion`、`exit_code=1`、`timed_out=false`，耗时约 3.138 秒与 3.431 秒。断言行号 `NewStoreQueue.sv:14958`、ABORT pc `0x80001032`/`0x8000107a`、`instrCnt=127`/`285`、`cycleCnt=1520`/`1685`、Guest cycle spent `1524`/`1689`、指针错误 time `1523`/`1688` 均与原始 issue 描述一致。
- RTL 根因：`src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala`（commit `7a3e976da3c3a13fa612cea352b4a18750a50ce8`）L1088/L1140 的全局单寄存器 `cross16BDeqReg`，以及 L1232-L1255 的 `sbufferFireNum`/`deqCount`/`io.sqDeqCnt`/`deqPtrExtNext` 记账；修复提交 `a03ddb8a47cf6395b40b2d53c204a47bb3c13c28`（#5855）改为按请求 `deqPtrMove` 记账，作为旁证记录，未用于本次运行。
- 触发程序：主路径 `case/programs/bin/cross16b_off44.bin`（循环中 PC `0x8000103a` 的 `sd t0,44(s0)`，有效地址 `0x8003002c`，覆盖 `0x8003002c..0x80030033`）；补充路径 `case/programs/bin/cross16b_off60.bin`（PC `0x80001076` 的 `sd t0,60(s1)`，有效地址 `0x8002203c`，同时跨 16B 与 64B）。完整因果链见 `report/run_report.md` 与 `report/wave_analysis_report.md`。

## RISC-V 规范分析

未进行 RISC-V 规范分析。本案例是内部 StoreQueue 指针记账断言缺陷，不宣称 ISA 规范违例，因此不生成规范分析产物。

## 波形分析

- 完整波形：`run/wave_full/cross16b_off44-selfcheck.vcd`（301,742,340 字节，SHA256 `2d35e63483cb7c4244a6a79d2bd23028db90daae13dc33cefb47796476628395`）与 `run/wave_full/cross16b_off60-selfcheck.vcd`（337,696,645 字节，SHA256 `ef7fa17d8bdfdc3b06bbee51f50e3f223774fe01fda3d2dfbf57781838baa90b`），均 `complete=true`，EMU SHA256 `0d4cdfcf84d45bac981a6532d5d7b9960e0a44e2df60dd7553c7172683c3a829`；分析/报告完成后清理，元数据保留在各记录与清单中，不进入交付包。
- 关键窗口：`run/wave/cross16b_off44-selfcheck_window.vcd`（81,487 字节，SHA256 `7cf02b4292b4abae1af7c607117219f0487825cce42916991d90e2830f17bcc6`）、`run/wave/cross16b_off60-selfcheck_window.vcd`（166,392 字节，SHA256 `8f526496246918db0fbe253f183d702a6c6b7ea10c7e04e1c5101a04b1184047`）与文本事件 `run/wave/text/cross16b_off44-selfcheck_events.txt`、`run/wave/text/cross16b_off60-selfcheck_events.txt`。
- 分析产物：`report/wave_analysis.json`、`report/wave_analysis_report.md`、`run/wave/wave_manifest.json`；工具 wavekit 0.8.3，`TOP.clock` 上升沿采样。
- 一致性：`bug_consistency=consistent`、置信度 `high`。自动检查 C1-C4 pass、C5-C7 unknown；人工复核 C8/W5 追踪 off44 cycles 1521-1525 与 off60 cycles 1628-1632，确认 `cross16BDeqReg` 在拆分写请求完成后的下一周期被后继普通存储提前清零，`sbufferFireNum=3`/`io_sqDeqCnt=2` 使 `deqPtr` 多推进 1；最终 off44 VCD cycles 1572/1573 与 off60 cycle 1737 观测到 `deqPtr > rdataPtr`，分别与日志 time=1523/1688 指针断言一致（VCD cycle 与 guest log time 偏移 49）。

## 已知限制与未验证项

- issue 显式给 `MinimalConfig`，未显式声明 NUM_CORES；按 XiangShan emu 默认与共享精确匹配 EMU 构建日志推断 `NUM_CORES=1`（`required_cores_source=inferred_default`）。
- 共享精确匹配 EMU 以 `EMU_THREADS=16` 构建，issue 构建命令使用 `EMU_THREADS=2`；相同 commit/config/cores/trace 下断言与 Guest cycles 1524/1689 一致。
- issue 归档仅提供 raw BIN，无原始 ELF/汇编源；包内 ELF/disasm/src 由 BIN 反汇编逐字节重建（`elf_kind=reconstructed`），重建 BIN/ELF/disasm 与保留文件逐字节一致。
- issue 提到的 within-16B offset 56 对照程序未包含在附件 zip 中，本包未构造/运行该对照。
- issue 运行命令显式 `--no-diff`，本包未使用 NEMU/Spike 参考模型；`reference.model=selfcheck`。
- 仿真启动时打印 `constantin.txt` 缺失警告（`run/runs/cross16b_off44-selfcheck/emu.log:2`、`run/runs/cross16b_off60-selfcheck/emu.log:2`），不影响执行与确定性断言。
- 未在修复后 EMU 上对照复跑；修复提交 #5855 仅作旁证。
- 未进行 RISC-V 规范分析；本缺陷为内部 StoreQueue 指针记账断言，不宣称 ISA 规范违例。
- 完整波形已按策略清理，仅保留路径、字节数、SHA256 与 purge 元数据及派生关键窗口。

## 文件来源

- issue 描述、元数据、评论与归档程序来自 issue 输入目录 `case/attachments/`（`description.md`、`metadata.json`、`cross16b_deqptr_rdataptr.zip`、`program-01.scala`、`program-02.txt`、`program-03.S` 等）。
- EMU 由共享 `artifacts/legacy-build` 精确匹配预构建只读复制，来源记录见 `artifacts/emulator/build_provenance.json`、`artifacts/emulator/local_index.json` 与 `artifacts/emulator/build.log`。
- 程序四件套与重建脚本来源及校验记录见 `case/programs/programs.json` 与 `case/issue.json`。
