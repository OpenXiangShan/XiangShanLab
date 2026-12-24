# #7028 StoreMisalignBuffer: a cross-page store writes to the wrong page after ROB wraparound — 交付说明

## 结论

- `verdict=reproduced`，`reproduced=true`，`program_reproduced=true`，`is_rtl_bug=true`，`deliver=true`。
- 根因：跨页 store 在 StoreMisalignBuffer `s_block` 等待 StoreQueue 出队期间已 committed，后续 redirect 与已提交 store 的 ROB 环形指针比较因 `RobSize=160`（非 2 的幂）和 8-bit value 的 `CircularQueuePtr.>` 实现而误判 `needFlush=true`；flush 清空 SMB 高页译文状态，StoreQueue 出队时走 `paddrLow+8` fallback，把高 4 字节写到物理相邻页 `0x80049000` 而非翻译高页 `0x8004a000`。
- 证据：精确匹配 EMU 上 NEMU difftest 报 `Mismatch for store commits`（REF addr `0x8004a000` vs DUT addr `0x80049000`，data `0x88776655`，mask `0x0f`）并 ABORT；`--no-diff` 自检输出错误 `q/r` 后 GOOD TRAP。详细说明见 `report/run_report.md` 与 `run/result.json`。

## 目录结构

- `README.md`：本交付说明
- `manifest.json`、`SHA256SUMS`：包清单与完整性校验
- `case/`：issue 原文/附件、`case/issue.json`、`case/programs/`（4 个候选程序的 bin/elf/disasm/src 四件套与 `programs.json`）
- `artifacts/emulator/`：精确匹配 EMU 及构建/验证日志；`artifacts/references/`：NEMU 参考库
- `run/result.json`、`run/version.json`：机器可读判定与版本/子模块信息
- `run/runs/`：两次实际运行的日志、命令与结果
- `run/wave/`：关键窗口 VCD、事件文本摘录与 `run/wave/wave_manifest.json`
- `report/run_report.md`：主报告；`report/wave_analysis_report.md`、`report/wave_analysis.json`：波形分析报告与 JSON；`report/spec_analysis_report.md`、`report/spec_analysis.json`：RISC-V 规范分析；`report/repro_lesson.md`：复现经验
- `environment/`、`validation/`：环境与完整性记录
- `run/wave_full/`：完整波形目录在工作区分析完成后清理，不入交付包；仅在 JSON 中保留路径、字节数、SHA256、`complete`、`purged`/`purged_at`/`purge_reason`

## 快速校验

```bash
sha256sum -c SHA256SUMS
python3 "$HOME/.claude/skills/xs-repro/scripts/finalize_repro.py" --check .
```

校验会核对包内所有非完整波形文件、JSON 元数据及波形窗口。`SHA256SUMS` 不包含完整波形（`run/wave_full/**`），因此完整波形不随交付分发。

## 快速复跑

在交付包目录中，EMU 每次运行都会生成完整波形到临时 `run/wave_full/`（复跑前创建该目录；该目录不进入交付清单）：

```bash
mkdir -p run/wave_full
artifacts/emulator/emu -i case/programs/bin/smbs2_ncbr.bin --diff artifacts/references/ready-nemu.so --ram-size=256MB -C 3000000 --dump-wave-full --wave-path=run/wave_full/smbs2_ncbr-nemu.vcd
artifacts/emulator/emu -i case/programs/bin/smbs2_ncbr.bin --no-diff --ram-size=256MB -C 3000000 --dump-wave-full --wave-path=run/wave_full/smbs2_ncbr-selfcheck.vcd
```

预期：第一条命令 `exit_code=1` 并打印 `Mismatch for store commits`（REF `0x8004a000` vs DUT `0x80049000`）及 ABORT at pc `0x80001468`；第二条命令 `exit_code=0` 并打印 `HIT GOOD TRAP at pc = 0x80000230`，UART 自检为 `p4433221111111111 q2222222288776655 r3333333333333333`（期望 `q2222222222222222 r3333333388776655`）。复跑后如需重新清理，可运行技能目录的 `scripts/purge_full_waves.py`。

## 证据与判定

- 精确匹配：RTL commit `9c53db086a3b5bfe7a95a57e18de0e9662d64a38`（运行期 marker `SHA=9c53db086a, dirty: 0`），`KunminghuV2Config`，`NUM_CORES=1`，trace-enabled EMU，`artifacts/emulator/build.log` 记录构建完成与 `rc=0`。
- 两次实际运行：
  - `run/runs/smbs2_ncbr-nemu/emu.log`：difftest store commit mismatch，REF `0x8004a000` / DUT `0x80049000`，mask `0x0f`，data `0x88776655`，ABORT pc `0x80001468`。
  - `run/runs/smbs2_ncbr-selfcheck/emu.log`：错误自检 `p4433221111111111 q2222222288776655 r3333333333333333`，GOOD TRAP。
- 波形逐周期因果链：cycle 5062 SMB 入队；5069 拆分；5075 高页翻译 `0x8004a000`；5079 目标指令真实提交（`commitValid=1`）；5416 redirect 误 flush；5417 SMB 清空；6124 SQ 出队但 `crossPageWithHit=0`；6125 fallback 写 `sb1 addr=0x80049000`。
- 程序清单与四项 SHA256：`case/programs/programs.json`、`run/result.json:programs`。
- 完整结果与语义复核：`run/result.json`；主报告：`report/run_report.md`；运行报告与语义复核详见该报告及其 `ai_triage` 字段。

## RISC-V 规范分析

- 已通过 `/xs-riscv-manual` 核验最新正式版 `v20260120 Official Release`（2026-12-23 核验）。
- 关键条款（印刷页/PDF 页）：Privileged Vol II §12.4.1（p136 / p143，Sv39 VPN→PPN 与页内偏移不翻译）、§15.5.2（p176 / p183，跨页 misaligned access 涉及两次翻译）、§12.8 / Table 43（p141 / p148，PBMT=NC 只覆盖 PMAs 不改变翻译）、Unprivileged Vol I §2.6（p34 / p53，misaligned access 可分解但各部分仍按自身翻译）。
- 判定：DUT 将高半写到 `0x80049000` 而翻译高页为 `0x8004a000`，属于规范违反（`overall_verdict=violation`）；PBMT=NC 不构成豁免。
- 详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析

- 使用 wavekit 0.8.3 分析完整波形 `run/wave_full/smbs2_ncbr-nemu.vcd`（及 `smbs2_ncbr-selfcheck.vcd` 的采集完整性）；关键窗口与事件文本在 `run/wave/`，包括 `run/wave/smbs2_ncbr-nemu_window.vcd`（cycles `4702..5374`）与 `run/wave/wave_manifest.json`。
- 一致性判定：`consistent`（高置信度）；目标 PC `0x800002cc` 的真实提交在 cycle 5079 slot 0（`commitValid=1`），错误 flush 在 5417，fallback 高半写入在 6125。
- 完整波形按策略清理，不进入 deliver；仅保留路径、字节数、SHA256、`complete` 与 `purged`/`purged_at`/`purge_reason` 元数据。
- 详见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

## 已知限制与未验证项

- issue 附件仅提供原始 `.bin` 与 `.s`（无原始 ELF）；四个 ELF 均由已验证 `.s` 重建，标记 `elf_kind=reconstructed`，重建 BIN 与原始 BIN 逐字节一致。
- `ready-nemu.so` 的 NEMU commit `de1cb67b1a1d1c946ac0e985b869e04470d1719e` 为 `user_supplied_unverified`（`commit_verified=false`），未声称与目标 RTL commit 的 ready-to-run 子模块 blob 一致。
- 候选中的 `smbs2_nc48br.bin`、`smbs2_ncnb.bin`、`smbs2_cbr.bin` 本包未实际运行（仅运行 `smbs2_ncbr.bin` 的 difftest 与 selfcheck 两次）。
- `smbs2_ncbr-nemu` 的 helper 将 difftest ABORT（exit_code=1）归类为 `outcome=unknown_exit`；实际日志已明确记录 `Mismatch for store commits` 与 ABORT，且 selfcheck 正则匹配到 mismatch 行。
- 波形一致性检查 C5（trap CSR 路径）因缺陷不经过 trap 而标记 `unknown`；C7（selfcheck 波形 UART 逐周期信号）未人工逐周期核对而标记 `unknown`；selfcheck 全波形未做额外逐周期因果追踪。
- 完整波形 `run/wave_full/**` 不随交付包分发，仅在元数据中保留校验信息。

## 文件来源

- `case/attachments/original_input/`：issue #7028 原始输入与附件；`case/programs/` 四件套由附件原始 BIN 与重建 ELF/反汇编生成，构建记录见 `case/programs/programs.json`。
- `artifacts/emulator/`：从共享只读 EMU 索引/旧构建目录原样复制，未修改共享目录；构建日志与 SHA256 见 `artifacts/emulator/` 与 `run/version.json`。
- `artifacts/references/ready-nemu.so`：包内随附 NEMU 参考库（SHA256 已核对，commit 来源见上）。
- `run/wave/`：由完整波形经 wavekit 派生的关键窗口与文本摘录；完整波形 `run/wave_full/` 已按策略清理，元数据保留在 `run/result.json`、`run/wave/wave_manifest.json`、`report/wave_analysis.json`。
- 规范引用：`v20260120 Official Release`，官方 PDF 链接见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
