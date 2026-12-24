# #7309 iTLB: blocked port 2 deadlocks on same-cycle PTW response after mode switch — 交付说明

## 结论

- verdict：`reproduced`
- reproduced：`true`
- is_rtl_bug：`true`
- deliver：`true`
- 核心 bug：iTLB blocked port 2 在 HS→VS 模式切换后，同一周期同时发生 `io.ptw.req(2).fire` 与旧请求 PTW 响应到达时，用仍为 0（noS2xlate）的陈旧 `miss_req_s2xlate_reg` 与新响应 `s2xlate=3` 比较，误判 `hit=false` 并清除 `miss_req_v`、保留 `miss_v=1`，且不再发出 PTW 请求，导致 IFU 永久停留在 `m_tlbResp`、前端死锁。
- RTL commit：`f2145ad6dd8cd2568711123c28ea5859ef1a60f6`（kunminghu-v2）
- EMU：`artifacts/emulator/emu-f2145ad6dd8c-kmhv2-c1-th0-tvcd`，`KunminghuV2Config`，1 core，trace-enabled（VCD），SHA256 `a753b1818a720461098ccc2916c4f8204311b8d06a2ab801c67f4f870ac63346`
- 参考模型：`artifacts/references/ready-nemu.so`（NEMU，commit `75ef4aed42da43fe6da78e020398c072d3e4a3c5`，取自 ready-to-run@05f8ea688bfae924d1189edd8aaec05b5e2f5ab8 提交说明），SHA256 `377727a6fa50e243c491e0e03f9a5706b117ae947c23f9d79e1b106b556f8a20`
- 复现运行：2 次 NEMU difftest 运行（触发 `itlb-port2-deadlock-nemu` + 对照 `control-nobubble-nemu`），均生成完整波形；`--no-diff` 两条命令未单独重跑。
- 详细报告：`report/run_report.md`、`report/wave_analysis_report.md`、`report/repro_lesson.md`

## 目录结构

```text
issue-7309/
├── README.md
├── manifest.json
├── SHA256SUMS
├── case/
│   ├── issue.json
│   ├── comments.json
│   ├── attachments/                # 原始附件（zip、raw BIN、原始 .S、build.sh、link.ld 等）
│   └── programs/
│       ├── programs.json
│       ├── bin/                    # 触发/对照 raw BIN
│       ├── elf/                    # 由宏展开 .s 重建的 ELF（elf_kind=reconstructed）
│       ├── disasm/                 # 反汇编
│       └── src/                    # 原始 .orig.S、展开 .s、build.sh、link.ld
├── artifacts/
│   ├── emulator/                   # trace-enabled EMU 及构建/校验记录
│   └── references/                 # ready-nemu.so
├── run/
│   ├── version.json
│   ├── result.json
│   ├── runs/                       # 两次运行的 command/environment/emu.log/result
│   └── wave/
│       ├── wave_manifest.json
│       ├── itlb-port2-deadlock-nemu_window.vcd
│       ├── control-nobubble-nemu_window.vcd
│       └── text/                   # 关键周期事件文本
├── report/
│   ├── run_report.md
│   ├── repro_lesson.md
│   ├── wave_analysis.json
│   └── wave_analysis_report.md
├── environment/
└── validation/
```

完整波形 `run/wave_full/**` 仅用于分析，已按策略清理，不包含在交付包中；其路径、字节数、SHA256、`complete` 和清理元数据保留在 `run/result.json`、`run/wave/wave_manifest.json` 与 `report/wave_analysis.json` 中。

## 快速校验

```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

校验应返回 `result: PASS`，且包内不包含 `run/wave_full/**`。

## 快速复跑

在包根目录执行（命令使用包内相对路径）：

触发运行（NEMU difftest，预期死锁 ABORT）：

```bash
./artifacts/emulator/emu-f2145ad6dd8c-kmhv2-c1-th0-tvcd \
  -i case/programs/bin/itlb-port2-deadlock.bin \
  --diff artifacts/references/ready-nemu.so \
  -C 200000 \
  --dump-wave-full --wave-path=run/wave_full/itlb-port2-deadlock-nemu.vcd
```

预期签名：`No instruction of core 0 commits for 15000 cycles, maybe get stuck`，随后 `Core 0: ABORT at pc = 0x80001234`，`instrCnt = 61,186, cycleCnt = 55,809`，退出码非 0。参考耗时约 1667 s（1 core）。

对照运行（预期正常结束）：

```bash
./artifacts/emulator/emu-f2145ad6dd8c-kmhv2-c1-th0-tvcd \
  -i case/programs/bin/control-nobubble.bin \
  --diff artifacts/references/ready-nemu.so \
  -C 200000 \
  --dump-wave-full --wave-path=run/wave_full/control-nobubble-nemu.vcd
```

预期签名：UART 输出 `OK`，`Core 0: HIT GOOD TRAP at pc = 0x800012e4`，`instrCnt = 61,198, cycleCnt = 41,182`，退出码 0。参考耗时约 1143 s（1 core）。

说明：`--dump-wave-full` 生成完整 VCD，需要约 13.7 GB（触发）/ 11.3 GB（对照）临时空间；若仅验证结果可省略该参数，但本包按流程要求实际运行均采集了完整波形。`--no-diff` 模式在 issue 中也有记录：触发预期 `EXCEEDING CYCLE/INSTR LIMIT at pc = 0x80001234`（`instrCnt = 61,186, cycleCnt = 200,000`），对照预期 `HIT GOOD TRAP at pc = 0x800012e4`；本次未单独重跑。

## 证据与判定

- 触发运行：`run/runs/itlb-port2-deadlock-nemu/emu.log`（第 4 行内嵌 commit marker `Core  0's Commit SHA is: f2145ad6dd, dirty: 0`；第 8 行 no-commit 看门狗；第 187 行 `ABORT at pc = 0x80001234`；第 188 行计数），结果 `run/runs/itlb-port2-deadlock-nemu/result.json`，退出码 1。
- 对照运行：`run/runs/control-nobubble-nemu/emu.log`（UART `OK`；`HIT GOOD TRAP at pc = 0x800012e4`；计数），结果 `run/runs/control-nobubble-nemu/result.json`，退出码 0。
- 语义复核与 RTL 机制：`report/run_report.md`（含 `AI 语义复核` 与 `RTL 分析`）。
- 判定汇总：`run/result.json`（`verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`program_reproduced=true`、`deterministic_verdict=reproduced`）。
- 触发 run 的 `base_outcome` 为 `unknown_exit`（`run_emu.py` 的结果正则未覆盖 `ABORT` 文本），但原始日志与 issue 预期完全一致；对照 run 为 `good_trap`。
- 程序四件套与重建一致性：`case/programs/programs.json`（触发/对照 BIN 均与原始附件逐字节一致；ELF 为重建产物并标注 `elf_kind=reconstructed`）。

## RISC-V 规范分析

未进行 RISC-V 规范分析。本 issue 的判定基于匹配 commit 的 RTL EMU 实际运行结果与波形/源码机制核对，不依赖规范条文判定。

## 波形分析

- 完整波形采集：触发与对照 run 均使用 trace-enabled EMU 在 `run/wave_full/` 生成完整 VCD（触发 13,719,979,263 字节，SHA256 `8cecd8f83f82b3acdb9574568e63cf1d2fe543dbb119c5ce37c56ec96832c574`；对照 11,252,348,095 字节，SHA256 `53271ab465df45ee312744861a5142202d742aa4876aa8df78b0d5b1208a6787`）。分析完成后已清理完整波形并保留路径、大小、SHA256 与 `purged/purged_at/purge_reason` 元数据。
- 分析工具：wavekit 0.8.3；关键窗口位于 `run/wave/`：
  - `run/wave/itlb-port2-deadlock-nemu_window.vcd`（cycles 40830..40930）
  - `run/wave/control-nobubble-nemu_window.vcd`（cycles 40760..40860）
  - 事件文本：`run/wave/text/itlb-port2-deadlock-nemu_events.txt`、`run/wave/text/control-nobubble-nemu_events.txt`
- 一致性判定：`report/wave_analysis.json` 中 `bug_consistency.verdict = consistent`，`confidence = high`，`status = pass`；触发波形直接证明 cycle 40906 同周期 PTW 请求/响应下 `miss_req_s2xlate_reg=0` 与 `ptw_resp.s2xlate=3` 不匹配导致 `hit=false`、`miss_v=1`、`req_out_v_2=1`、IFU 停在 `m_tlbResp` 且 40858 后无提交；对照波形证明响应晚一拍到达时 reg=3 匹配、hit 成功、FSM 恢复并输出 `OK\n`、最终提交 `0x800012e4`。
- 完整报告：`report/wave_analysis_report.md`。

## 已知限制与未验证项

- 实际 EMU 为 `KunminghuV2Config` 1 core、`EMU_THREADS=0`、`WITH_CONSTANTIN=0`、VCD 波形构建，与 issue 描述中的 `EMU_THREADS=8` / `WITH_CONSTANTIN=1` 配置不同；结论基于实际运行 EMU 的日志与波形。
- issue 中的 `--no-diff` 两条命令未单独重跑；其预期签名记录在 `case/issue.json` 与本 README。
- 参考模型 `ready-nemu.so` 无内嵌 commit marker，`run/version.json` 标记 `commit_verified=false`；其 commit 来源为 ready-to-run@05f8ea688bfae924d1189edd8aaec05b5e2f5ab8 的提交说明。
- 原始附件仅提供 raw BIN 与宏参数化 `.S`，包内 ELF/disasm 为按宏展开 `.s` 重建的产物（`elf_kind=reconstructed`）；两个重建 BIN 均与原始附件 BIN 逐字节一致。
- 日志 `ABORT at pc = 0x80001234` 来自 ROB difftest trap event 的默认/末槽位 PC 选择（`Rob.scala:1645-1660`），并非实际停住的取指 PC；波形确认实际停住取指 PC 为 `0x100010006`（PA `0x80007006`）。
- 波形周期与日志 `cycleCnt` 存在固定偏移（触发 +54、对照 +55）；issue 表格触发周期与波形周期偏移为 +54。
- 触发运行 `run_emu.py` 正则未识别 `ABORT`，结果中 `base_outcome=unknown_exit`，已由原始日志人工核对。
- 交付包不包含完整波形文件；如需重新采集请按“快速复跑”执行，并预留约 13.7 GB / 11.3 GB 空间。

## 文件来源

- 原始材料：`case/attachments/`（issue 附件 zip、原始 raw BIN `itlb-port2-deadlock.bin`/`control-nobubble.bin`、原始宏参数化 `itlb-port2-deadlock.S`、`build.sh`、`link.ld`、`README.md`、`SHA256SUMS` 及 `description.md` 等）；`case/issue.json` 与 `case/comments.json` 来自 issue 输入目录。
- 程序与重建：`case/programs/bin/` 为原始附件 BIN；`case/programs/src/*.s` 为按 `FETCH_BUBBLE=1/0` 宏展开后的可回编译源码；`case/programs/elf/`、`case/programs/disasm/` 为由这些 `.s` 与 `link.ld` 重建的 ELF 与反汇编；重建 BIN 与原始 BIN 逐字节一致。
- 运行产物：`artifacts/emulator/`（trace-enabled EMU 及构建记录）、`artifacts/references/ready-nemu.so`、`run/runs/**`、`run/wave/**`、`run/result.json`、`run/version.json` 为本次审计生成/采集。
- 报告与校验：`report/**`、`environment/**`、`validation/**`、`manifest.json`、`SHA256SUMS` 为本次审计生成。
