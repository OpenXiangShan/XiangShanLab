# #6420 CBO store triggers drop `mcontrol6.match` (block-index EQ only; `GE`/`LT` broken) — 交付说明

## 结论

- 判定：`reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`；`issue_validity=valid`；`semantic_verdict=matches_issue`
- RTL commit：`e12436c7cba86b195deec24981976d78bc263661`（kunminghu-v2）；CONFIG：`KunminghuV2Config`；NUM_CORES：`1`
- 参考模型：`selfcheck`（`--no-diff`，bare-metal M-mode UART `RESULT` 16 探针自检；未使用外部 Spike/NEMU 参考库）
- EMU：`matched`，`artifacts/emulator/emu-e12436c7cba86b195deec24981976d78bc263661-KunminghuV2Config`（SHA256 `ac98e5d627465d3b90bb37efcc2d54de527e779163f281e5fcfd24b348abec0d`，296305648 bytes，threads=16，trace=vcd，difftest/chiseldb 编入但运行时 `--no-diff`）
- 核心 bug：`MemTrigger.DcacheLineBitsEq()` 对 CBO 仅比较 `(vaddr >> 6) === (tdata2 >> 6)` 的 64B 块号并忽略 `mcontrol6.match`，而 `tiggerVaddrHit` 的 Mux 又丢弃了唯一使用 `TriggerCmp` 的 `triggerHitVec`，导致 CBO 上 GE 漏触发、LT 双向错、链式范围监听失效；标量 store 仍正常。
- 规范分析：`violation`（RISC-V Debug Specification v1.0 §5.5.3/§5.7.12，置信度 `high`）；波形一致性：`consistent`（置信度 `high`）

## 目录结构

- `case/`：原始 issue 材料（`case/attachments/issue-6420/` 的 `description.md`、`metadata.json`、`source/program-01.scala`）、`case/issue.json`、构造程序四件套 `case/programs/{bin,elf,disasm,src}/cbo_trigger_match.*` 及 `case/programs/src/{link.ld,build.sh}`、`case/programs/programs.json`
- `artifacts/`：包内精确匹配 EMU 二进制、构建日志与 commit/config 证据（`artifacts/emulator/`：EMU 二进制、`build.log`、`local_index.json`）；无需外部参考库
- `run/`：版本与结果（`run/version.json`、`run/result.json`）、运行记录（`run/runs/cbo_trigger_match.bin-selfcheck/{command.json,environment.json,emu.log,result.json}`）、完整波形清理元数据与派生关键窗口（`run/wave/`）
- `report/`：复现报告 `report/run_report.md`、复用经验 `report/repro_lesson.md`、RISC-V 规范分析 `report/spec_analysis_report.md`/`spec_analysis.json`、波形分析 `report/wave_analysis_report.md`/`wave_analysis.json`
- `environment/`：运行环境与依赖记录（`environment/versions.json`、`dependencies.json`）
- `validation/`：完整性、可移植性与独立环境复跑记录（`validation/integrity.json`、`portability.json`、`reproduce.json`）

## 快速校验

```bash
sha256sum -c SHA256SUMS
python3 <xs-repro-skill-dir>/scripts/build_delivery_package.py --check .
```

`manifest.json` 与 `SHA256SUMS` 由打包工具生成，不包含 `run/wave_full/**`；完整波形只在分析期间存在，分析报告完成后已清理并保留元数据，不进入交付包。

## 快速复跑

在包根目录执行（使用相对路径，需可写当前目录；完整波形约 2.66 GB，分析后请清理）：

```bash
mkdir -p run/wave_full
artifacts/emulator/emu-e12436c7cba86b195deec24981976d78bc263661-KunminghuV2Config \
  -i case/programs/bin/cbo_trigger_match.bin \
  --no-diff --ram-size=256MB -C 200000 \
  --dump-wave-full \
  --wave-path=run/wave_full/cbo_trigger_match.bin-selfcheck.vcd
```

期望输出签名：

```text
RESULT: 00 00 00 00 01 00 00 01 00 01 01 00 00 01 00 00
 BUG_REPRODUCED
```

复现程序自检期望规范 option-1 掩码为 `0xF56E`（`01 01 01 01 00 01 00 01 00 01 01 00 01 01 01 00`），在该缺陷 RTL 上实际得到 `0x0964`，因此打印 `BUG_REPRODUCED` 后以 a0=1 触发 sim-trap：终态应为 `Core 0: HIT BAD TRAP at pc = 0x8000144c`，outcome `bad_trap`、exit_code `1`。周期上限 `-C 200000`，运行超时记录 12000 s（本次实际 33.022 s）。完整环境与独立复跑记录见 `validation/reproduce.json`。

## 证据与判定

- 运行 ID：`cbo_trigger_match.bin-selfcheck`；日志 `run/runs/cbo_trigger_match.bin-selfcheck/emu.log`：
  - L3 `RESULT: 00 00 00 00 01 00 00 01 00 01 01 00 00 01 00 00`（掩码 0x0964；规范 option 1 期望 0xF56E）
  - L4 `BUG_REPRODUCED`
  - L27915 `Core  0's Commit SHA is: e12436c7cb, dirty: 0`
  - L27918 `Core 0: HIT BAD TRAP at pc = 0x8000144c`
  - L27919 `Core-0 instrCnt = 2,149, cycleCnt = 13,464, IPC = 0.159611`
- 判定依据：16 个探针覆盖 `cbo.zero`/`cbo.flush`/`cbo.inval`/`cbo.clean` 的 GE/LT/EQ、标量 store 对照与链式范围监听。b00-b03 与 b05、b14 的 GE/LT 均漏触发，b04（LT tdata2=B @B）误触发，b12 CBO 链式范围漏触发；b07 同块 EQ 触发、b08 异块不触发，b06/b08/b15 阴性正常；标量 store 对照 b09、b10、b11、b13 均按 `TriggerCmp` 正确工作。该结果逐项符合 issue 描述的“CBO 路径仅保留块号 EQ、丢弃 `match`”。
- RTL 定位：`src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala` 的 `MemTrigger.DcacheLineBitsEq()`、`tiggerVaddrHit` Mux 与 `TriggerCheckCanFire`；`src/main/scala/xiangshan/backend/fu/util/Trigger.scala:239-249` 的 `TriggerCmp`。
- EMU 配置证据：issue 未显式写 CONFIG/NUM_CORES，因 branch `kunminghu-v2` 且 CBO 需 `HasCMO=true` 推断 `KunminghuV2Config`/1 core；包内 `artifacts/emulator/build.log` 记录 `--config KunminghuV2Config`、`--num-cores 1`、`HasCMO: true`、`[CommitIDModule] SHA=e12436c7cb; dirty=0`、make 完成 rc=0，运行内嵌 marker 与 `run/version.json` 一致；同 commit 的 `DefaultConfig` 因 `HasCMO=false` 使 CBO 非法，未被采用。
- 详细报告：`report/run_report.md`；结构化记录：`run/result.json`、`run/version.json`、`case/issue.json`；反汇编：`case/programs/disasm/cbo_trigger_match.disasm`（目标探针 `0x800005e0: cbo.zero (s0)`，机器码 `0044200f`）。

## RISC-V 规范分析

已核验官方最新 `The RISC-V Debug Specification, v1.0`（2025-02-21 Ratified；PDF `https://docs.riscv.org/reference/debug/v1.0/_attachments/riscv-debug-specification.pdf`，SHA256 `ce2787b25233a6109c9bc767b2bc497798148b721390f72fb9b48ff0ed986fc8`）。`/xs-riscv-manual` 覆盖最新 ISA 卷 `v20260120`（`cbo.zero` 见 Unprivileged Vol I §20.7.4，印刷页 109 / PDF 页 128），不含 Debug Specification，因此 Debug 规则直接基于官方 v1.0 PDF 核验并记录版本、章节、印刷页与 PDF 页。总体判定 `violation`（置信度 `high`）：

- §5.5.3 Cache Operations（印刷页 63-64 / PDF 页 68-69）：CBO 必须按 store 匹配，仅 `size=0` 且 `select=0` 匹配，并要求实现三种 compare-value 选项之一；`match` 定义在这些 compare values 上。RTL 使用块号相等，GE/LT 与三种选项均不符。
- §5.7.12 mcontrol6（标题印刷页 78 / PDF 页 83；`match` 字段印刷页 83 / PDF 页 88）：EQ/GE/LT 比较语义及 chain 规则。CBO 丢弃 `match` 造成 GE 漏、LT 双向错，并破坏链式范围监听。
- §5.2 Actions（标题印刷页 59 / PDF 页 64；Table 12 印刷页 60 / PDF 页 65）：`action=0` 为 breakpoint exception；本程序在 M-mode 下按该路径观察 `mcause=3`。
- 合规项：option 1 下 `match=EQ` 的块号相等等价于“块内某字节等于 tdata2”，b07/b08 实际通过，不应要求修改。

详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析

完整波形在分析期间生成于 `run/wave_full/cbo_trigger_match.bin-selfcheck.vcd`（2,658,154,977 bytes，SHA256 `42232595466149641edf13fef70a2c92eb3a656f78f2f5db0de56e622c47e20a`，complete=true，truncated=false），已用 wavekit 0.8.3 按 `TOP.clock` 上升沿分析，随后清理完整波形并在 `run/result.json`、`run/runs/cbo_trigger_match.bin-selfcheck/result.json`、`run/wave/wave_manifest.json`、`report/wave_analysis.json` 中保留路径、字节数、SHA256、`complete` 与 `purged`/`purged_at`/`purge_reason` 元数据；完整波形不进入交付。交付的关键窗口与文本摘录在 `run/wave/`：`run/wave/cbo_trigger_match.bin-selfcheck_window.vcd`（171756 bytes，SHA256 `c536fee78b15eb096ac02bb09f597b5baeef22fc89e1bfdea73b5138ba434e53`，cycles 5299..7144，40 信号）与 `run/wave/text/cbo_trigger_match.bin-selfcheck_events.txt`（10175 bytes，SHA256 `500d13389cd8da327080c05d1def275d4c9c3ac78e1eddd196a3f3ef7623a6aa`）；清单见 `run/wave/wave_manifest.json`。分析报告见 `report/wave_analysis_report.md`，结构化结果见 `report/wave_analysis.json`。`bug_consistency.verdict=consistent`（置信度 `high`）：目标 PC `0x800005e0` 在波形 ROB commit 事件出现，cycle 5459 观测到 `mcause=0x3`、`mepc=0x800005e0`、`mtval=0x80003000` 的 trap/CSR 快照，cycle 13519 的 UART 输出与日志 `RESULT` 行一致；自动检查 C1-C5、C7 通过，C6 为 `unknown`（issue 未给出可映射 CSR 的 RTL 实际值，微架构因果链结合源码复核）。

## 已知限制与未验证项

- 输入 issue 只有描述、元数据与 RTL 源码片段，没有原始可运行 BIN/ELF；`case/programs/elf/cbo_trigger_match.elf` 与 `bin`/`disasm` 均由构造源码 `case/programs/src/cbo_trigger_match.s` 经 `case/programs/src/build.sh` 重建，ELF 标记为 `constructed`，不声称与不存在的原始二进制一致；隔离重建的四件套逐字节一致（`cmp -s` 与 SHA256 相同）。
- issue 未明确声明 CONFIG/NUM_CORES；本次推断使用共享 verified 索引的 `KunminghuV2Config`/1-core trace-enabled EMU（threads=16，trace=vcd，difftest/chiseldb 编入但运行时 `--no-diff`），并用 UART 自检裁决，未运行外部 Spike/NEMU 参考库；同 commit 的 `DefaultConfig` 因 `HasCMO=false` 导致 CBO 非法，未采用。
- issue To Reproduce 使用 `dmode=1`/`action=1` 进入 Debug Mode（需调试器/JTAG）；本程序改在 M-mode 下以 `dmode=0`/`action=0` 断点异常（`mcause=3`）、`mstatus.MIE=1` 触发同一 `DcacheLineBitsEq` 缺陷，未覆盖 `action=1` 进入 Debug Mode、JTAG 交互及 S/U 态触发。
- 程序 trap handler 约定探针 PC 作为 `mepc` 并在处理后 `mepc+=4` 返回，用于统计探针是否触发异常，不等价于对任意 `action=0` 异常返回地址行为的通用验证；主要违反项 b00-b05、b12、b14 在规范三种 compare-value 选项下均成立，b07 的 EQ 同块命中仅在 option 1 下要求且实际通过。
- 规范核验未覆盖向量 `highBitsEq`、非 64B 对齐基址、select=1、其他 trigger 类型与模式；波形关键窗口只包含选定 PC/CSR/UART 信号，不含 trigger 内部信号，完整因果解释结合 RTL 源码与探针行为对照得出。
- 只运行一个构造程序、一次 EMU 运行、单核配置；完整波形约 2.66 GB，已按策略清理，交付包只包含 `run/wave/` 派生窗口与文本摘录。
- 独立环境复现：`validation/reproduce.json` 由收尾脚本在 `/dev/shm` 包副本中执行并记录状态，以该文件为准。

## 文件来源

- 原始 issue 材料：`case/attachments/issue-6420/description.md`、`metadata.json`、`source/program-01.scala` 与 `case/issue.json`（来自输入 issue 目录，未修改原始输入）。
- 恢复/构造程序：`case/programs/src/cbo_trigger_match.s`、`link.ld`、`build.sh` 为基于 issue 描述、RTL 片段和 Debug Spec v1.0 构造的可回编译源码；`case/programs/{bin,elf,disasm}/cbo_trigger_match.*` 由该源码经 `build.sh` 生成并验证逐字节重建一致，详见 `case/programs/programs.json`。
- 包内 EMU：`artifacts/emulator/emu-e12436c7cba86b195deec24981976d78bc263661-KunminghuV2Config` 与 `build.log` 从共享 verified 索引/构建证据复制，`local_index.json` 记录索引与构建日志核对结果；共享 `artifacts/emu/`、`artifacts/legacy-build/` 与 issue 输入目录未修改。
- 运行与分析产物：`run/`、`report/`、`environment/`、`validation/`、`manifest.json`、`SHA256SUMS`（后两项及 `environment/`、`validation/` 由打包收尾生成/刷新）。
