# #7294 Unit-stride vector later-element mcontrol6 trigger overrides earlier Page/Access Fault — 交付说明

## 结论

- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`f2145ad6dd8cd2568711123c28ea5859ef1a60f6`；CONFIG：`DefaultConfig`；NUM_CORES：`1`
- 参考模型：NEMU（ready-to-run，`artifacts/references/ready-nemu.so`，sha256 `377727a6fa50e243c491e0e03f9a5706b117ae947c23f9d79e1b106b556f8a20`）；EMU：`artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-DefaultConfig-c1-tvcd-th16-db1-ci0-d1`（sha256 `0477f631b6aa80601c7fd4b0c7eea3ea909013a70a3a311976e4f42dc653b05c`）
- 核心问题：16 字节单元步长向量 beat 内更早活动元素的 Page/Access Fault 被后一元素 mcontrol6 数据地址 trigger 覆盖，DUT 报 `mcause=3`、`mtval=0x80201004`、`vstart=e_trig`，load 还在 `vstart` 之前破坏 `vd`。

## 目录结构

- `case/`：原始 issue 附件（`case/attachments/issue-7294/`）、`case/issue.json`、程序四件套（`case/programs/{bin,elf,disasm,src}/`）、`case/programs/programs.json`
- `artifacts/`：包内精确匹配 EMU（`artifacts/emulator/`，含 `build.log`、`commit.txt`、`difftest_profile.json`、`submodules.txt`）与参考模型（`artifacts/references/ready-nemu.so`）
- `run/`：`run/version.json`、`run/result.json`、每 run 记录（`run/runs/<run>/{command,environment,result}.json` 与 `emu.log`）、关键窗口（`run/wave/`，含 `wave_manifest.json` 与 `text/`）；`run/wave_full/` 完整波形已按策略清理并保留清理元数据
- `report/`：`report/run_report.md`、`report/spec_analysis_report.md`、`report/spec_analysis.json`、`report/wave_analysis_report.md`、`report/wave_analysis.json`、`report/repro_lesson.md`
- `environment/`：打包时生成的版本与依赖记录（`versions.json`、`dependencies.json`）
- `validation/`：完整性、可移植性与隔离复跑记录（`integrity.json`、`portability.json`、`reproduce.json`）

## 快速校验

```bash
sha256sum -c SHA256SUMS
python3 ~/.claude/skills/xs-repro/scripts/build_delivery_package.py --check .
python3 ~/.claude/skills/xs-repro/scripts/finalize_repro.py --check .
```

## 快速复跑

在包根目录执行（包内相对路径，不依赖外部工作区）：

```bash
# NEMU difftest（四个程序逐一替换 <stem>）
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-DefaultConfig-c1-tvcd-th16-db1-ci0-d1 \
  -i case/programs/bin/<stem>.bin \
  --diff artifacts/references/ready-nemu.so \
  --ram-size=256MB -C 20000 \
  --dump-wave-full --wave-path=run/wave_full/<stem>.bin-nemu.vcd

# --no-diff 自检
artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-DefaultConfig-c1-tvcd-th16-db1-ci0-d1 \
  -i case/programs/bin/<stem>.bin \
  --no-diff --ram-size=256MB -C 20000 \
  --dump-wave-full --wave-path=run/wave_full/<stem>.bin-nodiff.vcd
```

- 四个 `<stem>`：`vse32_pmp_af_elem0_trig_elem1`、`vle32_pmp_af_elem0_trig_elem1`、`vse32_sv39_pf_elem1_trig_elem2`、`vle32_sv39_pf_elem1_trig_elem2`。
- 期望 NEMU difftest 输出：`mtval different ... right = 0x0000000080201000, wrong = 0x0000000080201004`、`mcause different ... right = 7/5/15/13, wrong = 3`、`vstart different ... right = 0/0/1/1, wrong = 1/1/2/2`，load 另含 `v8_low different`，随后 `Core 0: ABORT at pc = ...`，退出码 1。
- 期望 `--no-diff` 输出：PMP 用例 `Core 0: HIT BAD TRAP at pc = 0x80000090`，Sv39 用例 `Core 0: HIT BAD TRAP at pc = 0x80000130`，退出码 1。
- 周期上限：`-C 20000`；本包实测 NEMU run 在 8,492-8,881 cycles 内结束，自检 run 在 8,537-8,918 cycles 内结束。完整波形约 1.7 GB/run，注意磁盘空间。
- 若只需快速验证、不采集完整波形，可去掉 `--dump-wave-full --wave-path=...`；但正式复跑必须保留完整波形采集。

## 证据与判定

- 汇总结果：`run/result.json`（`verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`semantic_verdict=matches_issue`、`deterministic_verdict=reproduced`）。
- NEMU difftest 证据：
  - `run/runs/vse32_pmp_af_elem0_trig_elem1.bin-nemu/emu.log:184-188`（right mcause=7, mtval=0x80201000, vstart=0；wrong mcause=3, mtval=0x80201004, vstart=1）
  - `run/runs/vle32_pmp_af_elem0_trig_elem1.bin-nemu/emu.log:185-190`（right mcause=5；wrong mcause=3；另 `v8_low` right=0xe6fda4b47efd3c73 vs wrong=0xe6fda4b4f7ca8e68）
  - `run/runs/vse32_sv39_pf_elem1_trig_elem2.bin-nemu/emu.log:184-188`（right mcause=15, vstart=1；wrong mcause=3, vstart=2）
  - `run/runs/vle32_sv39_pf_elem1_trig_elem2.bin-nemu/emu.log:184-189`（right mcause=13；wrong mcause=3；另 `v8_low` right=0xe6fda4b400000000 vs wrong=0x200000cf00000000）
- 自检证据：四个 `run/runs/*-nodiff/emu.log:29898-29899` 均 `HIT BAD TRAP`（PMP pc=0x80000090，Sv39 pc=0x80000130）。
- 详细报告：`report/run_report.md`（含 RTL 机制、修复方向与逐 run 表格）。

## RISC-V 规范分析

已进行，详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。总体判定 `violation`（high confidence）：RISC-V Unprivileged Architecture v20260120 §31.17/§31.17.1（手册第 369-370 页 / PDF 第 388-389 页）要求向量陷阱 `vstart` 为实际陷阱元素索引且 `vstart` 之前元素结果已提交；§31.7.7（手册第 308 页 / PDF 第 327 页）只允许 load 改写陷阱索引之后的元素；§31.7（手册第 304 页 / PDF 第 323 页）的 unit-stride 元素访问无序不豁免精确陷阱。Debug Spec 1.0 §5.3 Table 13（手册第 60-61 页 / PDF 第 65-66 页）与 §5.7.12（手册第 78-79 页 / PDF 第 83-84 页）的 breakpoint 优先级仅作用于单个精确 trigger/异常点，不定义同一向量指令跨元素优先级，记为 `ambiguous`。

## 波形分析

完整波形在分析期间生成于 `run/wave_full/`，报告写完后已清理，原始路径、字节数和 SHA256 保留在各 JSON 的清理元数据中（`purged=true`、`purged_at`、`purge_reason`）；完整波形不进入交付包。交付关键窗口见 `run/wave/`，波形清单见 `run/wave/wave_manifest.json`，分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`。使用 wavekit 0.8.3 分析全部 8 个 run，`bug_consistency.verdict=consistent`（confidence=high，contradictions=[]）；人工深度核对逐周期确认目标 beat 同时存在更早元素异常与后一元素 trigger，`vecVaddrOffset`/`vecTriggerMask`/`vstart` 按 trigger 元素生成，`TrapHandle` 选中 `breakpoint(3)` 并写 `mcause=3`、`mtval=0x80201004`。

## 已知限制与未验证项

- 独立环境复现：`validation/reproduce.json` 记录 `/dev/shm` 包副本隔离复跑状态（由收尾流程生成）。
- 程序来源：issue 仅提供 `.S` 与 `link.ld`，没有预编译 ELF/BIN；包内四个程序均由 `case/programs/src/build.sh` 从 `.s` 生成（`kind=built`），隔离重建的 BIN/ELF/disasm 与包内逐字节一致。`vle32_sv39_pf_elem1_trig_elem2.s` 是根据 issue description 派生的 load 变体（`origin` 以 `constructed/` 开头），issue `source/` 未单独提供该文件。
- 配置差异：issue 指定 `DefaultConfig`、1 core、Verilator emu、NEMU ready-to-run；包内共享 EMU 为同一 RTL commit/config/cores 的已验证 trace-enabled 构建，构建选项为 `EMU_THREADS=16`、`EMU_TRACE=1`（VCD）、`WITH_CONSTANTIN=0`。issue 未说明线程数/Constantin 选项，存在构建选项差异。
- 参考模型：`artifacts/references/ready-nemu.so` 从 RTL commit 固定的 `ready-to-run` 子模块 blob 提取，sha256 与 ready-to-run 记录一致；NEMU commit 来自提交信息（`75ef4aed42da43fe6da78e020398c072d3e4a3c5`），库内无独立可读 commit 字符串，故 `commit_verified=false`、`provenance_verified=true`。
- 未测试范围：未覆盖 masked vector（`v0.t`）、vl>4 多 16 字节 beat 组合或 S-mode 其他页大小；未运行修复版 RTL 对照（issue 无修复 commit）。修复方向仅来自 issue 描述，未在本包验证。
- 波形限制：`endpoint.vrf` 波形值未反映 load 破坏后的 `v8`，load 目的寄存器破坏以 difftest `v8_low` 差异为证据。

## 文件来源

- 原始材料：`case/issue.json`、`case/attachments/issue-7294/{description.md,metadata.json,source/program-01..05}`（原样复制，未改动）。
- 恢复/重建程序：`case/programs/src/{link.ld,build.sh,vse32_pmp_af_elem0_trig_elem1.s,vle32_pmp_af_elem0_trig_elem1.s,vse32_sv39_pf_elem1_trig_elem2.s,vle32_sv39_pf_elem1_trig_elem2.s}`；前三个 `.s` 来自 issue `source/program-02..04.S`，`vle32_sv39_pf_elem1_trig_elem2.s` 为按 description 派生的 load 变体；`case/programs/{bin,elf,disasm}/` 由 `build.sh` 生成。
- 运行产物：`run/runs/*/{command,environment,result}.json`、`run/runs/*/emu.log`、`run/result.json`、`run/version.json`、`run/wave/*`；完整波形 `run/wave_full/*` 已清理，仅保留元数据。
- 生成元数据：`report/*`（除原始 issue 外均为本包生成）、`environment/*`、`validation/*`、`manifest.json`、`SHA256SUMS`（由打包脚本生成）。
