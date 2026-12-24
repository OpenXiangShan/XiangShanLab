# #5846 NewStoreQueue: cross16BDeqReg 提前清零导致 deqPtr 多推进 — 交付说明

## 结论

- 复现判定：`reproduced`（`reproduced=true`，`program_reproduced=true`，`semantic_verdict=matches_issue`，`issue_validity=valid`）。
- 缺陷性质：`is_rtl_bug=true`，`deliver=true`。真实运行时 RTL 缺陷：XiangShan kmhv3 StoreQueue（`NewStoreQueue.scala`）使用全局单个寄存器 `cross16BDeqReg` 跟踪跨 16 字节存储拆分；在 Sbuffer 背压使两个拆分写请求跨周期完成、且第 1 个拆分写请求完成周期有后继普通存储经写端口 0 写入 Sbuffer 时，`cross16BDeqReg` 被提前清零，`sbufferFireNum` 将两个半部分别计为出队信用，使 `deqPtr` 比 `rdataPtr` 多推进 1，触发 `Why deqPtr > rdataPtr? something error!`、`pointer update error!` 与 `NewStoreQueue.sv:36913/37081` 断言并中止仿真。
- 波形一致性：`consistent`（置信度 `high`，含人工复核 C8/W5）；触发条件合取式与 `case/issue.json:trigger_conditions` 严格一致；严格校验与 `/dev/shm` 隔离复跑由 `scripts/finalize_repro.py` 执行。

## 目录结构

```text
issue-5846/
├── README.md
├── case/
│   ├── issue.json                  # issue 元数据、commit、trigger_conditions
│   ├── programs/
│   │   ├── programs.json           # 四件套路径、SHA256 与重建记录
│   │   ├── bin/test.bin
│   │   ├── elf/test.elf
│   │   ├── disasm/test.disasm
│   │   └── src/{test.s,test.ld,build.sh}
│   ├── attachments/                # description.md、metadata.json、归档日志等
│   └── comments.{json,md}
├── artifacts/
│   ├── emulator/                   # 精确匹配预构建 EMU、build.log、provenance、local_index
│   └── references/ready-nemu.so    # NEMU 参考模型（SHA256 已核对）
├── run/
│   ├── result.json                 # 汇总判定、EMU/参考模型、runs、wave
│   ├── version.json                # commit / EMU / 参考模型来源记录
│   ├── runs/test-nemu/             # command.json、emu.log、result.json
│   └── wave/                       # 派生关键窗口 VCD、事件文本、wave_manifest.json
├── report/
│   ├── run_report.md               # 复现报告
│   ├── wave_analysis.json          # 波形一致性分析
│   └── wave_analysis_report.md     # 波形分析报告
└── validation/                     # 打包与严格校验产物（由 finalize 生成）
```

完整波形 `run/wave_full/test-nemu.vcd` 仅用于分析，分析/报告完成后清理并保留元数据，不进入交付包、`manifest.json` 或 `SHA256SUMS`。

## 快速校验

```bash
python3 tools/validate_repro/validate_repro.py --strict .
python3 scripts/finalize_repro.py --check .
```

在项目根目录下，可对交付目录执行 `scripts/finalize_repro.py --check 2026_issue/2026_issue_deliver/kmhv3/issue-5846`。

## 快速复跑

在包根目录执行（与 `run/runs/test-nemu/command.json` 一致，包内相对路径）：

```bash
artifacts/emulator/emu-001f69e97d07b252e716dd4dda6091eb2345f2b1 \
  -i case/programs/bin/test.bin \
  --diff artifacts/references/ready-nemu.so \
  -I 20000 -C 20000 \
  --dump-wave-full --wave-path=run/wave_full/test-nemu.vcd \
  -s 20260421 --force-dump-result
```

预期结果：exit code 1，`outcome=assertion`；日志包含 `Core  0's Commit SHA is: 001f69e97d, dirty: 0`、`Assertion failed at .../NewStoreQueue.sv:36913.`、`...NewStoreQueue.sv:37081.`、`Core 0: ABORT at pc = 0x80000d02`、`Core-0 instrCnt = 498, cycleCnt = 9,080, IPC = 0.054846`、`Seed=20260421 Guest cycle spent: 9,084`、`time= 9083 ...storeQueue: Why deqPtr > rdataPtr? something error!` 与 `...storeQueue: pointer update error!`。

重建程序四件套（隔离输出目录执行，不改动保留文件）：

```bash
bash case/programs/src/build.sh <output-dir>
```

重建 BIN 与保留 `case/programs/bin/test.bin` 逐字节一致（SHA256 `d47f5c8c8b82295316342ea2bd844fea128cdea3fdb75d806d217e4d23b56afd`）；重建 disasm 与规范化保留 disasm 逐字节一致；重建 ELF 与保留 ELF 存在工具链元数据差异，详见 `case/programs/programs.json`。

## 证据与判定

- EMU：`artifacts/emulator/emu-001f69e97d07b252e716dd4dda6091eb2345f2b1`（SHA256 `997dcc1dd10f4fc87eda6f8c2e5fedda854522b4930d7a94fbc11fc558472b09`），commit `001f69e97d`、`DefaultConfig`、`NUM_CORES=1`、trace=vcd、difftest=1、chiseldb=1，构建日志最终 rc=0，命中共享 `artifacts/legacy-build` 精确预构建并只读复制。
- 参考模型：`artifacts/references/ready-nemu.so`（SHA256 `da4920bd2aef8d2f9b59b9c24885d2fdd12d3dd20d24b13244cee235d85b96a3`），来自归档 ready-to-run 子模块；`commit_verified=false`、`commit_source=user_supplied_unverified`。
- 运行：`run/runs/test-nemu/emu.log` 与 `run/runs/test-nemu/result.json`；`outcome=assertion`，`exit_code=1`，`duration_seconds=21.303`，`timed_out=false`。断言行号、ABORT pc `0x80000d02`、`instrCnt=498`、`cycleCnt=9080`、`IPC=0.054846`、Seed/Guest cycle 与指针错误 time `9083` 均与原始 issue 归档一致。
- RTL 根因：`src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala`（commit `001f69e97d07b252e716dd4dda6091eb2345f2b1`）L1088/L1140 的全局单寄存器 `cross16BDeqReg`，以及 L1232-L1255 的 `sbufferFireNum`/`deqCount`/`io.sqDeqCnt`/`deqPtrExtNext` 记账；修复提交 `a03ddb8a47cf6395b40b2d53c204a47bb3c13c28`（#5855）改为按请求 `deqPtrMove` 记账，作为旁证记录，未用于本次运行。
- 触发程序：`case/programs/bin/test.bin`；最终缺陷触发的跨 16 字节存储为 PC `0x80000d66` 的 `sd a4,0(t4)`（有效地址 `0x8000a37f`，覆盖 `0x8000a37f..0x8000a386`）。完整因果链见 `report/run_report.md` 与 `report/wave_analysis_report.md`。

## RISC-V 规范分析

未进行 RISC-V 规范分析。本案例是内部 StoreQueue 指针记账断言缺陷，不宣称 ISA 规范违例，因此不生成规范分析产物。

## 波形分析

- 完整波形：`run/wave_full/test-nemu.vcd`，1,680,454,781 字节，SHA256 `744a4eb5d1d07213ac87b8655881ea2ff4881d1a4e1794b2e8f33d47e534a17f`，`complete=true`，EMU SHA256 `997dcc1dd10f4fc87eda6f8c2e5fedda854522b4930d7a94fbc11fc558472b09`；分析/报告完成后清理，元数据保留在各记录与清单中，不进入交付包。
- 关键窗口：`run/wave/test-nemu_window.vcd`（cycles `8712..9133`，time `17424..18266`，238,686 字节，SHA256 `b94f9cfe0eededfd1f8ebb9a06942151084f1e02bbc615ac6b93229079468f94`）与文本事件 `run/wave/text/test-nemu_events.txt`（10,198 字节，SHA256 `f2a249c469bbcd5289e83e7cd8eb7a803da533c348168e3a4e401c0eb2eb4d78`）。
- 分析产物：`report/wave_analysis.json`、`report/wave_analysis_report.md`、`run/wave/wave_manifest.json`；工具 wavekit 0.8.3，`TOP.clock` 上升沿采样。
- 一致性：`bug_consistency=consistent`、置信度 `high`。自动检查 C1-C4 pass、C5-C7 unknown；人工复核 C8/W5 追踪到 cycles 9114-9132 `cross16BDeqReg` 在拆分半部间提前清零，8 次 Sbuffer 完成使 deqPtr 17→25 而 7 次 `writeSbufferWire` 仅使 rdataPtr 17→24，VCD cycles 9132/9133 出现 `deqPtr > rdataPtr` 且 `cmtPtr < deqPtr`，与日志 time=9083 指针断言及仿真终止一致。

## 已知限制与未验证项

- issue 未显式声明 CONFIG/NUM_CORES，按归档与共享精确匹配 EMU 构建日志推断 `DefaultConfig`、`NUM_CORES=1`。
- 原始归档日志来自 `dirty: 1` 构建，复用的共享精确 EMU 为 `dirty: 0`；断言与指针错误签名、计数器完全一致。
- 归档 build 命令使用 FST trace，复用的共享精确 EMU 使用 VCD trace；归档 run 命令含 `--enable-fork -X 10` 与 lightsss 路径，本包强制完整 VCD 波形且不传 `--enable-fork`。
- 参考 `ready-nemu.so` 仅验证文件 SHA256，未运行时验证内嵌 commit（`commit_verified=false`、`commit_source=user_supplied_unverified`）。
- 归档仅提供 BIN/ELF/disasm 未提供原始 `.s`；重建 BIN/规范化 disasm 逐字节一致，但重建 ELF 在段对齐、属性表、符号表等工具链元数据上与保留 ELF 不同，已在 `case/programs/programs.json` 逐项记录。
- 仿真启动时打印 `constantin.txt` 缺失警告（`run/runs/test-nemu/emu.log:2`），不影响执行与确定性断言。
- 未在修复后 EMU 上对照复跑；修复提交 #5855 仅作旁证。
- 未进行 RISC-V 规范分析；本缺陷为内部 StoreQueue 指针记账断言，不宣称 ISA 规范违例。
- 完整波形已按策略清理，仅保留路径、字节数、SHA256 与 purge 元数据及派生关键窗口。

## 文件来源

- issue 描述、元数据、评论与归档程序来自 issue 输入目录 `case/attachments/`（`description.md`、`metadata.json`、`source/bug-report.tar.gz` 等）。
- EMU 由共享 `artifacts/legacy-build` 精确匹配预构建只读复制，来源记录见 `artifacts/emulator/build_provenance.json`、`artifacts/emulator/local_index.json` 与 `artifacts/emulator/build.log`。
- 参考模型 `artifacts/references/ready-nemu.so` 来自 issue 归档 `source/bug-report.tar.gz` 的 ready-to-run 子模块，SHA256 核对一致。
- 程序四件套与重建脚本来源及校验记录见 `case/programs/programs.json` 与 `case/issue.json`。
