# #5779 HFENCE.GVMA fails to ignore upper bits of rs2 (VMID) — 交付说明

## 结论

- **verdict**: `reproduced`
- **reproduced**: `true`
- **is_rtl_bug**: `true`
- **deliver**: `true`
- **evidence**: `difftest_mismatch`（`s2 different at pc = 0x00800000c6, right = 0x3333333333333333, wrong = 0x2222222222222222`）
- **RTL commit**: `54944b0202f43034465e3609872cbd7f971eba96`（kunminghu-v2；issue 未指定 commit，按 issue 创建前分支最新提交推断）
- **RTL 修复提交**: `ad21e8099ed6a16daa4858c29e300435abd56606`（PR #5788，`Fence.scala` 按 `VmidLength=14` 屏蔽 `rs2[15:14]`）
- **CONFIG / NUM_CORES**: `DefaultConfig` / `1`（issue 未指定，按唯一精确匹配 verified EMU 采用）
- **EMU 路径**: `artifacts/emulator/emu-54944b0202f43034465e3609872cbd7f971eba96`
- **EMU SHA256**: `32dec1b5fe034e9f887d11139d1d683d580f48af0abbce036d7514b5ac5a030c`
- **参考模型**: `artifacts/references/ready-nemu.so`（nemu commit `e79a6313ecb05b3beb85954baf555bcfe427eae9`，`commit_verified=false`，SHA256 `4cf138520da175976d603b2b619dd216813fe2ac2b9a7dc73ddca11dbe090657`）
- **核心bug**: HFENCE.GVMA 将 64-bit rs2 截断进 16-bit `SfenceBundle.id` 时未按 `VmidLength=14` 屏蔽保留位，使 rs2[15:14]（如 `0x4001` 的 bit14）参与 VMID 比较与哈希，导致 VMID=1 的旧 G-stage TLB/PageTableCache 项未被失效，后续加载读取陈旧页值。

## 目录结构

- `case/`：issue 原始材料（`issue.json`、`description.md`、`comments.md`/`comments.json`、`metadata.json`、`attachments/`）与构造程序 `programs/`（bin、elf、disasm、src、`programs.json`、`rebuild.log`）。
- `artifacts/`：精确匹配的 trace-enabled RTL EMU（`emulator/`，含 `build.log` 与 `local_index.json`）和用户提供参考模型（`references/ready-nemu.so`）。
- `run/`：版本与运行结果 `version.json`、`result.json`，运行记录 `runs/gvma_vmid_bits-nemu/{command.json,environment.json,emu.log,result.json}`，派生波形窗口 `wave/`（完整波形 `wave_full/` 仅分析期间存在，已清理）。
- `report/`：`run_report.md`、`repro_lesson.md`、`spec_analysis_report.md`、`spec_analysis.json`、`wave_analysis_report.md`、`wave_analysis.json`。
- `environment/`、`validation/`：由收尾/打包脚本生成的运行环境与复跑校验记录。
- `README.md`、`manifest.json`、`SHA256SUMS`：交付说明与完整性清单。

## 快速校验

在交付包根目录执行：

```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

## 快速复跑

```bash
artifacts/emulator/emu-54944b0202f43034465e3609872cbd7f971eba96 \
  -i case/programs/bin/gvma_vmid_bits.bin \
  --diff artifacts/references/ready-nemu.so \
  --ram-size=256MB -I 200000 -C 200000 \
  --dump-wave-full --wave-path=run/wave_full/gvma_vmid_bits-nemu.vcd
```

期望结果：difftest 报告 `s2 different at pc = 0x00800000c6, right = 0x3333333333333333, wrong = 0x2222222222222222`，退出码 1；正常完整运行约 190 秒，建议超时不低于 1200 秒，指令/周期上限 `200000/200000`。复跑时需先创建 `run/wave_full/` 目录（若不存在），且完整波形 `run/wave_full/**` 不属于交付内容。

## 证据与判定

- 运行日志：`run/runs/gvma_vmid_bits-nemu/emu.log`（L10-L13 TLB 探针 REF ppn `0x8000c` vs DUT ppn `0x8000b`；L38/L51 控制组；L60-L64 `a1=0x4001` 与目标加载；L189 difftest `right/wrong`；L190 ABORT 行）。
- 完整报告：`report/run_report.md`（首行 `核心bug:`、运行结果、RTL 分析、AI 语义复核、规范/波形摘要、结论）。
- 结构化结果：`run/result.json`（`verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`ai_triage.matches_issue=high`）。

## RISC-V 规范分析

- 手册：RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release（`latest_verified`）。
- §15.3.2（印刷页 170 / PDF 页 177）：`HFENCE.GVMA` 在 `rs2≠x0` 时必须忽略 `XLEN-1:VMIDMAX` 保留位，并清除匹配 VMID 的 G-stage 缓存项（允许更宽清除，但不能保留匹配项）。
- §15.2.10（印刷页 163 / PDF 页 170）：Sv39x4 的 `VMIDMAX=14`，因此 bit14 及以上为保留位。
- 判定：`violation`（置信度 `high`）；`rs2=0x4001` 应等效 VMID=1 并使旧映射失效，实际 RTL 保留 bit14 参与匹配导致陈旧值 `0x2222...`。
- 详情：`report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析

- 每次运行使用 trace-enabled EMU 捕获完整波形到 `run/wave_full/gvma_vmid_bits-nemu.vcd`（bytes `1778107305`，SHA256 `c11fdd75c43ec1ced1bdd3267cde70fab32ff9f02c2340a600c634dd425c5731`，`complete=true`）；分析/报告完成后按策略清理，仅保留路径、字节数、SHA256、`complete` 与 `purged`/`purged_at`/`purge_reason` 元数据。
- 分析工具：`wavekit 0.8.3` `VcdReader`，按 `TOP.clock` 上升沿采样。关键窗口 `run/wave/gvma_vmid_bits-nemu_window.vcd`（cycles `8943..9103`）、事件摘录 `run/wave/text/gvma_vmid_bits-nemu_events.txt`、清单 `run/wave/wave_manifest.json` 随交付。
- 一致性：`bug_consistency.verdict = consistent`、置信度 `high`；波形深层追踪确认 cycle 9099 目标 `0x800000c6: 00053903 ld s2,0(a0)` 提交，cycle 9098 ROB 写回端口 22 将 `0x2222222222222222` 写入 p78/ROB 77，寄存器堆分片于 cycle 9099 起读回 `0x2222`，与日志一致。C1-C4、C6 通过；C5/C7 因无 trap/UART 不适用。
- 完整波形 `run/wave_full/**` 永不进入交付包、`manifest.json` 或 `SHA256SUMS`。
- 详情：`report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

## 已知限制与未验证项

- issue 为代码审计报告，无原始可运行附件；`gvma_vmid_bits.bin` 是依据 `case/description.md`、`case/comments.md` 与 RTL 证据构造的最小 Sv39x4 G-stage-only 裸机程序。
- issue 未限定 RTL commit、CONFIG、NUM_CORES；使用 date-inferred commit `54944b0202...` 与本地唯一精确匹配的 verified DefaultConfig/1-core trace-enabled EMU；`artifacts/emulator/build.log` 与 `local_index.json` 记录配置证据。
- 参考模型 `artifacts/references/ready-nemu.so` 为用户提供，commit 未独立验证（`commit_verified=false`）；期望值由程序 `page_third` 数据与规范分析独立支撑。
- 重建验证：BIN/ELF 与独立目录重建结果逐字节一致；disasm 仅 objdump 第 2 行文件头 ELF 路径不同，正文指令流一致（`case/programs/rebuild.log`）。GCC 13.3.0 汇编 `hfence.gvma` 需要 `-march=rv64gcvh`。
- 波形未逐周期采样 TLBStorage/PageTableCache 内部条目匹配/失效比较信号，该机制由 RTL 源码、TLB 探针告警及提交值/写回波形交叉支持；未运行完整 RISC-V 合规测试套件。
- 为补齐 C6 证据曾以相同参数重采集完整波形（与原始捕获仅 4 字节差异，行为/结果一致），深层追踪后已删除；交付元数据保留原始捕获的 SHA256/字节数。
- 独立 `/dev/shm` 包副本复跑结果记录在 `validation/reproduce.json`（由收尾脚本生成并校验）；如复跑失败会阻断交付。

## 文件来源

- 原始 issue 材料：`case/issue.json`、`case/metadata.json`、`case/description.md`、`case/comments.md`、`case/comments.json`、`case/attachments/issue-5779/source/`（`program-01..04.scala` RTL 片段）。
- 构造程序源码与构建：`case/programs/src/gvma_vmid_bits.s`、`case/programs/src/link.ld`、`case/programs/src/build.sh`；生成物 `case/programs/{bin,elf,disasm}/gvma_vmid_bits.*`；元数据 `case/programs/programs.json` 与 `case/programs/rebuild.log`。
- 运行与报告：`run/version.json`、`run/result.json`、`run/runs/gvma_vmid_bits-nemu/*`、`run/wave/*`、`report/*`；EMU 与参考模型来源见 `artifacts/emulator/build.log`、`artifacts/emulator/local_index.json`、`run/version.json`。
