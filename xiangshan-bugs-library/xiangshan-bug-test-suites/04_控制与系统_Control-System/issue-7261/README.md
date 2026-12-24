# #7261 Smstateen: VS-mode writes to masked sstateen0.C modify backing register and become visible in HS-mode — 交付说明

## 结论

- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`
- RTL commit：`3c75c53c90d86bcff671db46bfe981d3d2845c6f`（短 SHA `3c75c53c90`）；CONFIG：`DefaultConfig`；NUM_CORES：1
- 参考模型：UART RESULT 自检（`selfcheck`，`--no-diff`）；issue 未提供可运行程序或 Spike/NEMU 参考日志
- EMU：`artifacts/emulator/emu-3c75c53c90d86bcff671db46bfe981d3d2845c6f`（SHA256 `75c521c49743062774a365ab32824b3586175a5095c7442c0fd6a8ba60150029`，trace-enabled VCD，`DefaultConfig`，1 core，threads 16，difftest=1，chiseldb=1）
- 主结论：NewCSR 的 sstateen0 读路径按 hstateen0/mstateen0 掩码（regOut），但写路径未对 VS 模式按 hstateen0 掩码，VS 对只读零位 C（bit0）的 `csrsi sstateen0,1` 直接更新共享 backing register `reg.C`，使该写入在陷阱回 HS 后通过 HS 读 sstateen0 暴露为 bit0=1，而 hstateen0/mstateen0 未被修改。
- 交付状态：`deliver/issue-7261` 为 workplace 包的交付副本（不含 `run/wave_full/**`）；隔离 `/dev/shm` 复跑记录见 `validation/reproduce.json`。

## 目录结构

- `case/`：原始 issue（`issue.json`）、原始附件（`attachments/issue-7261/`）、程序四件套（`programs/{bin,elf,disasm,src}`）与 `programs.json`
- `artifacts/`：精确匹配的 EMU（`emulator/`，含 `build.log`、`local_index.json`）
- `run/`：`version.json`、`result.json`、run 的 `runs/repro_sstateen0.bin-selfcheck/{command.json,environment.json,emu.log,result.json}`、关键窗口 `wave/`（`repro_sstateen0.bin-selfcheck_window.vcd`、`text/`、`wave_manifest.json`）；`wave_full/` 为分析期完整波形，收尾时已清理，元数据保留
- `report/`：`run_report.md`、`repro_lesson.md`、`spec_analysis_report.md`、`spec_analysis.json`、`wave_analysis_report.md`、`wave_analysis.json`
- `environment/`：`versions.json`、`dependencies.json`
- `validation/`：`integrity.json`、`portability.json`、`reproduce.json`

## 快速校验

```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

完整收尾校验可运行 `finalize_repro.py --check <package-dir>`（等价于 `build_delivery_package.py --check` + `validate_repro.py --strict`）。

## 快速复跑

在包根目录执行（需 trace-enabled EMU 与 `run/wave_full/` 可写；运行需采集完整波形）：

```bash
artifacts/emulator/emu-3c75c53c90d86bcff671db46bfe981d3d2845c6f \
  -i case/programs/bin/repro_sstateen0.bin \
  --no-diff -C 30000 \
  --dump-wave-full --wave-path=run/wave_full/repro_sstateen0.bin-selfcheck.vcd
```

- 期望签名：`emu.log` L3 出现 `RESULT:  pre=0000000000000000 vs=0000000000000000 post=0000000000000001 hstateen=8000000000000000 mstateen=8000000000000001 scause=000000000000000A sepc=00000000800000E0 BUG_REPRODUCED`；`exit_code=0`、`outcome=good_trap`、`Core 0: HIT GOOD TRAP at pc = 0x80000220`、`instrCnt=2221`、`cycleCnt=21628`、`IPC=0.102691`。
- 超时/周期上限：`-C 30000`（30,000 指令周期上限）；实际 instrCnt 2,221，单次运行约 530 秒（含完整 VCD 写盘）。
- 隔离复跑：`python3 <xs-repro-skill-dir>/scripts/isolated_rerun.py <package-dir>` 会在 `/dev/shm` 副本中按上述命令强制完整波形复跑，结果记录在 `validation/reproduce.json`。

## 证据与判定

- 运行记录：`run/runs/repro_sstateen0.bin-selfcheck/emu.log`（L3 UART RESULT、L35334 commit SHA、L35337 HIT GOOD TRAP、L35338 计数器）
- 结构化结果：`run/result.json`（`verdict=reproduced`、`semantic_verdict=matches_issue`、`issue_validity=valid`、`reproduced=true`、`is_rtl_bug=true`、`deliver=true`、`evidence=selfcheck`）；`run/version.json`（EMU 匹配与构建证据）
- 完整报告：`report/run_report.md`（含 `AI 语义复核`、`RTL 分析` 与 Chisel 源码位置、证据文件列表）；可复用经验见 `report/repro_lesson.md`。
- 判定要点：UART RESULT 显示 `pre=0`、`vs=0`、`post=1`，`hstateen=0x8000000000000000`、`mstateen=0x8000000000000001` 未变，`scause=0xA`、`sepc=0x800000e0`；与 issue 描述的 VS 写泄漏到 HS 可见行为一致。

## RISC-V 规范分析

已进行规范分析，详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。手册版本经 `/xs-riscv-manual` 核验为 *The RISC-V Instruction Set Manual, Volume II: Privileged Architecture* `v20260120`（`latest_verified`）；`overall_verdict=violation`、`confidence=high`。

- F1 §2.1 CSR Address Mapping Conventions（印刷页 13 / PDF 20）：读写 CSR 中只读位的写入必须被忽略；VS 写只读零位 C 更新共享 `reg.C` 并在 HS 可见（violation）。
- F2 §4.1 State Enable Extensions（印刷页 76 / PDF 83）：hstateen 中为 0 的位在 VS 访问 sstateen 时表现为只读零；RTL 仅掩码读输出（violation）。
- F3 §4.1 State Enable Extensions（印刷页 76 / PDF 83）：stateen 位为 WARL 且可为只读零；只读零位不应保留可写底层状态（violation）。
- F4 §4.2 State Enable 0 Registers（印刷页 78 / PDF 85）：C 位为 bit0，SE0 控制访问；本配置 SE0=1 允许 VS 访问（compliant）。

## 波形分析

完整波形在分析期间生成于 `run/wave_full/`，用 wavekit 分析并写完报告后已由收尾流程清理，原始路径、字节数和 SHA256 保留在清理元数据中；交付关键窗口见 `run/wave/`（`repro_sstateen0.bin-selfcheck_window.vcd`、`text/`、`run/wave/wave_manifest.json`），分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`。

- 波形一致性判定：`bug_consistency.verdict=consistent`、`confidence=high`、`status=pass`；C1-C4、C6、C7 pass，C5 unknown（目标指令 `csrrsi x0,sstateen0,1` 非 trap 指令；窗口内 trap 为故意 ecall `0x800000e0`，其 `sepc=0x800000e0` 与报告一致），`contradictions=[]`。
- 关键波形证据：W1 目标 PC `0x800000cc` 在译码通道出现；W2 cycle 8685 trap CSR 快照 `scause=0xa`、`sepc=0x800000e0`；W3 cycle 21683 UART 输出与 `emu.log` L3 完全一致；W5-W8 证明 VS 写 `sstateen0.w_wen=1`、`w_wdata=1` 使 `reg_C` 0→1 而 `regOut_C=0`，VS 读返回 0，返回 HS 后 `regOut_C=1`，HS 读 hstateen0=`0x8000000000000000`、sstateen0=`0x1`，`hstateen0.reg_C=0`、`mstateen0.reg_C=1`。

## 已知限制与未验证项

- 原始附件仅提供代码片段 `program-01.scala` 与 `program-02.S`，无原始 BIN/ELF；包内程序为按 issue 描述构造的 bare-metal 自检程序，`elf_kind=reconstructed`，重建 BIN 与保留文件逐字节一致，不声称存在原始 ELF 对照。
- issue 未声明 CONFIG/NUM_CORES 与参考模型；本次使用共享 verified 索引中同 commit/config/1-core 的 trace-enabled EMU，采用 UART RESULT 自检而非外部 Spike/NEMU 参考库。
- 波形覆盖目标 PC、CSR 读写端口、sstateen0/hstateen0/mstateen0 内部寄存器、trap CSR 快照与 UART；未覆盖整条流水线全部控制/数据信号，详见 `report/wave_analysis.json` 的 `unverified`/`not_covered`。
- 未在包内重建并运行修复版 RTL EMU；未运行 ACT4 覆盖审计；未验证 stateen 其他位的 VS 写掩码行为。
- 独立环境复跑由收尾流程在 `/dev/shm` 包副本中执行，结果见 `validation/reproduce.json`。

## 文件来源

- 原始 issue 材料：`case/issue.json`、`case/attachments/issue-7261/`（`description.md`、`source/program-01.scala`、`source/program-02.S`）。
- 构造/重建源码：`case/programs/src/repro_sstateen0.s`、`case/programs/src/link.ld`、`case/programs/src/build.sh`；`case/programs/bin/repro_sstateen0.bin`、`case/programs/elf/repro_sstateen0.elf`、`case/programs/disasm/repro_sstateen0.disasm`（由 `.s` 重建并标注 `reconstructed`）。
- 运行制品：`artifacts/emulator/`（共享精确匹配 EMU 副本及构建/commit/config 证据）。
- 生成元数据与报告：`run/version.json`、`run/result.json`、`run/runs/**`、`run/wave/**`、`report/**`、`manifest.json`、`SHA256SUMS`、`environment/**`、`validation/**`。
