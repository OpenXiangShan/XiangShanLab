# #7027 带程序复现 · reproduced

核心bug:PBMT=NC/IO 的 load 首次访问仍在 s0 推测访问 DCache，其 delayed TL corrupt 被合入硬件异常向量 s3_out.bits.uop.exceptionVec(hardwareError)，但该趟 LoadUnit 不写回、不触发 trap，且 LoadQueueUncache 因 s2_has_exception 拒绝入队，导致该 load 既不能完成也不能重放，ROB 头永久等待而挂起。

原始 difftest 判定：`reproduced`（issue Environment 指定 `--no-diff`，本次以 UART 自检签名与 issue 对照）
RTL 提交 `9c53db086a3b5bfe7a95a57e18de0e9662d64a38` · Config `KunminghuV2Config` · EMU `matched`（1 core，VCD trace，threads 16，difftest 0）
参考模型：`selfcheck`（`--no-diff`，UART 输出与 trap 计数自检）
候选程序 4 个 · 实际运行 4 次（均采集完整波形）
- 反汇编：`case/programs/disasm/nc-err.disasm`、`nc-control.disasm`、`io-err.disasm`、`io-control.disasm`

## 触发条件合取式

(处理器为 XiangShan kunminghu-v2 提交 9c53db086a 的 KunminghuV2Config 单核配置)
∧ (处理器支持 Svpbmt 扩展)
∧ (EMU 以 difftest 关闭方式运行)
∧ (执行一条 load 指令)
∧ (该 load 的 Sv39 叶页表项 PBMT 字段为 NC(01) 或 IO(10))
∧ (该 load 的 Sv39 叶页表项映射到物理行 Y)
∧ (执行前 menvcfg.PBMTE=1)
∧ (执行前 satp 启用 Sv39 地址翻译)
∧ (执行前处理器处于 S 模式)
∧ (执行前 L1D 中存在该 load 所访问物理行 Y 的有效可缓存副本)
∧ (执行前该 L1D 可缓存副本带有 TL corrupt 标记)
∧ (执行前不存在更高优先级的异常或重放原因)

完整规则：
(处理器为 XiangShan kunminghu-v2 提交 9c53db086a 的 KunminghuV2Config 单核配置) ∧ (处理器支持 Svpbmt 扩展) ∧ (EMU 以 difftest 关闭方式运行) ∧ (执行一条 load 指令) ∧ (该 load 的 Sv39 叶页表项 PBMT 字段为 NC(01) 或 IO(10)) ∧ (该 load 的 Sv39 叶页表项映射到物理行 Y) ∧ (执行前 menvcfg.PBMTE=1) ∧ (执行前 satp 启用 Sv39 地址翻译) ∧ (执行前处理器处于 S 模式) ∧ (执行前 L1D 中存在该 load 所访问物理行 Y 的有效可缓存副本) ∧ (执行前该 L1D 可缓存副本带有 TL corrupt 标记) ∧ (执行前不存在更高优先级的异常或重放原因) ⇒ 该 load 作为不使用 DCache 数据的 NC/IO 访问经 LoadQueueUncache 正常完成，或对该 load 精确报告 hardwareError（cause 19）并继续执行；其后续指令可退休，核心不得挂起。

## 运行结果

运行环境：精确匹配的 trace-enabled VCD EMU（RTL `9c53db086a`、`KunminghuV2Config`、1 core、threads 16、difftest 0、chiseldb 1、constantin 0），运行参数 `--no-diff -C 15000 --dump-wave-full`。由于该 EMU 以 `-DCONFIG_NO_DIFFTEST` 构建，日志不打印 `HIT GOOD TRAP` / `EXCEEDING CYCLE/INSTR LIMIT` 终止行，运行采用 UART 输出自检。

| 运行 | 程序 | UART 输出 | 自检 | 波形 | 结论 |
|---|---|---|---|---|---|
| `nc-err-selfcheck` | `nc-err.bin` | `S` / `r 01` / `n`，之后无 `v` 行 | 期望正则全匹配、禁止正则未匹配 | `run/wave_full/nc-err-selfcheck.vcd` 完整 | 复现挂起 |
| `nc-control-selfcheck` | `nc-control.bin` | `S` / `r 00` / `n` / `v 0000000000000000 00 00` | 同上 | `run/wave_full/nc-control-selfcheck.vcd` 完整 | 对照正常完成 |
| `io-err-selfcheck` | `io-err.bin` | `S` / `r 01` / `n`，之后无 `v` 行 | 同上 | `run/wave_full/io-err-selfcheck.vcd` 完整 | 复现挂起 |
| `io-control-selfcheck` | `io-control.bin` | `S` / `r 00` / `n` / `v 0000000000000000 00 00` | 同上 | `run/wave_full/io-control-selfcheck.vcd` 完整 | 对照正常完成 |

- 四份日志均含 `Core  0's Commit SHA is: 9c53db086a, dirty: 0`，确认运行时 RTL 提交与预期一致。
- `nc-err.bin`/`io-err.bin` 中，cacheable 重载 `0x80000180` 命中被注入 TL corrupt 的物理行 `Y=0x80500000`，触发一次 cause 19（`r 01`，处理器在 trap handler 中计数并跳过）；随后 S 模式 PBMT=NC（VA `0xC0500000`）/ PBMT=IO（VA `0x100500000`）的 alias load `0x80000220` 不再退休，UART 只输出到 `n`，截至 15000 cycle 无 `v` 完成行。
- `nc-control.bin`/`io-control.bin` 通过 `#define NOINJ 1` 跳过 CtrlUnit 注入：`r 00` 表明无 cause 19 trap，alias load `0x800001f4` 正常完成并到达 `ecall`（`0x800001fc`），打印 `v 0000000000000000 00 00`。
- 与 issue 原始结果（`-C 200000`）定性一致：原图 err 在打印 `r 1`、`n` 后于 200000 cycles 触发 `EXCEEDING CYCLE/INSTR LIMIT`（`instrCnt` 7821/7822），control 打印 `r 0`、`v 0` 并在 10628/10674 cycles 到达 `HIT GOOD TRAP`。

## RTL 分析与最小复现

- 输入目录包含 `description.md`、`metadata.json` 和 `source/program-01..03.scala`；原附件 `nc-first-pass-err.zip` 不存在且链接返回 HTTP 404。依据 issue 描述与源码摘录构造四个最小程序：`nc-err`、`nc-control`、`io-err`、`io-control`，四件套位于 `case/programs/{bin,elf,disasm,src}/`，均由 `case/programs/src/build.sh` 生成并经独立目录重建验证 BIN/ELF 逐字节一致。
- 构造流程：M 模式安装 Sv39 根页表（1 GiB 超级页），使物理行 `Y=0x80500000` 在 L1D 中成为脏有效行；通过 CtrlUnit（`0x38022000`）写 bank7 mask（`0x48`）与 one-shot data 注入控制字（`0x809`），用同 set 8 次 16 KiB 步长访问驱逐 `Y`，使携带 corrupt 的 ReleaseData 污染 L2 副本并 disarm；随后 cacheable 重载 `Y`（`0x80000180`），corrupt Grant 使该行带 TL corrupt 并触发 cause 19；trap handler 在 `s7` 计数并 `mepc+=4`。接着写 `menvcfg.PBMTE`、`satp` 启用 Sv39、`sfence.vma`，以 `mstatus.MPP=S` 执行 `mret` 进入 S 模式，分别经 PBMT=NC（`0xC0500000`）或 PBMT=IO（`0x100500000`）alias load 同一物理行，最后 `ecall` 返回 M 模式打印 `v`。对照程序仅以 `NOINJ` 跳过 CtrlUnit 注入。
- 缺陷机制（提交 `9c53db086a`）：PBMT=NC/IO 的 load 首次访问仍向 DCache 发出推测请求；其 `s1_out.nc`/`s2_uncache` 为真使 `s2_troublem`、`s2_safe_wakeup`、`s2_safe_writeback` 均不成立，因此该趟不写回、不唤醒且不走 NC 数据路径。L1D 中同一物理行的可缓存副本携带 delayed TL corrupt 时，`LoadUnit.scala:1647-1651` 将 `hardwareError` 合入该 uop 的 `exceptionVec`；但该趟 `s3_out.valid` 为 0（`LoadUnit.scala:1582`、`1643`），没有有效 writeback 也没有 replay cause。`LoadUnit.scala:1374` 允许该 uop 进入 `LoadQueueUncache`，而 `LoadQueueUncache.scala:364` 的 `s2_enqueue` 要求 `!s2_has_exception`，因而拒绝入队。结果该 load 既不写回、不入 uncache 队列、不触发 trap、也不重放，ROB 头永久等待。修复提交 `18d5397a5c25f2e0e0f3bd2abe93d7d33719a9ff`（`fix(LoadUnit): ignore late DCache errors on NC and IO loads (#7047)`）将 s3 `hardwareError` 门控为仅 `s3_uses_dcache = !(s3_in.nc || s3_in.mmio || s3_nc_with_data)` 时置位。

## AI 语义复核

- 判定：`semantic_verdict=matches_issue`、`issue_validity=valid`、`reproduced=true`、`is_rtl_bug=true`、`program_reproduced=true`、`deliver=true`。
- 证据链：err 与 control 构成合取对照。只有同时具备 L1D 可缓存副本 TL corrupt（CtrlUnit 注入 + 驱逐传播）与 PBMT=NC/IO alias load 时，alias load 才不退休且无 `v` 行；去掉注入（`NOINJ`）后相同 alias load 正常完成并打印 `v 0000000000000000 00 00`，排除了启动、页表、Svpbmt/Sv39 配置、UART 或自检逻辑问题。
- 运行在精确匹配 RTL commit/config/1 core 的 RTL EMU 上实际触发，属运行时 RTL 缺陷（`is_rtl_bug=true`）；不是构建期、配置类或参考模型差异问题。`--no-diff` 自检直接对应 issue Environment 的 difftest disabled，且 issue 原始行为为 err 挂起、control 正常完成。
- 原附件缺失（HTTP 404），程序为构造最小复现；issue metadata 标明 `has_comments=false`，输入目录无评论文件；本次未抓取评论。

## RISC-V 规范分析

未进行 RISC-V 规范分析。本 issue 判定为 XiangShan 内部 LoadUnit/LoadQueueUncache 的进展性（liveness）缺陷：在 PBMT=NC/IO load 遇到 L1D 同物理行 delayed corruption 标记时，实现既不完成访问也不报告异常/重放；复现依赖实现私有的 CtrlUnit pseudo-ECC 注入与内部微架构行为，未据此提出规范条款主张，因此未生成 `report/spec_analysis_report.{md,json}`。

## 波形分析

- 使用 wavekit 0.8.3 对四份完整波形执行 `scripts/wave_analyze.py`（全部 4 个 run），生成派生窗口 `run/wave/*_window.vcd`、事件摘录 `run/wave/text/*_events.txt`、`run/wave/wave_manifest.json`，以及 `report/wave_analysis_report.md`、`report/wave_analysis.json`。
- 一致性判定：`bug_consistency.verdict=consistent`（置信度 `high`，`runs=4`）。每个 run 的 C1（reproduced 且 is_rtl_bug）、C2（目标 PC 解析）、C3（目标 PC 在反汇编）、C4（目标 PC 在波形 ROB commit 事件中观察到）、C5（trap CSR 的 mepc/mcause 与目标 PC 匹配）均 `pass`；C6/C7 为 `unknown`（issue 字段未以 CSR 赋值形式给出实际值，且无自检 RESULT 行/波形 UART 信号），无 fail/contradiction。
- 每条 run 的目标 PC 与波形证据：`nc-err-selfcheck`/`io-err-selfcheck` 目标 `0x80000180`，在 cycle 5177-5202 的 ROB commit PC 信号中观察到，cycle 5322 的 CSR trap 快照显示 `mcause=0x13`、`mepc=0x80000180`、`mtval=0x80500000`，对应反汇编 `ld t0,0(a7)`；`nc-control-selfcheck`/`io-control-selfcheck` 目标 `0x800001fc`，在 cycle 5994-6001/6012-6019 的 ROB commit 中观察到，cycle 6005/6023 的 trap 快照显示 `mcause=0x9`、`mepc=0x800001fc`，对应反汇编 `ecall`。窗口事件同时记录 UART 输出：err 为 `S/r 01/n`（无 `v`），control 为 `S/r 00/n/v 0000000000000000 00 00`。
- 完整波形 `run/wave_full/` 仅用于分析，不进入交付包、`manifest.json` 或 `SHA256SUMS`；分析/报告完成后由 `scripts/purge_full_waves.py` 清理并保留路径、字节数、SHA256、`complete`、`purged`/`purged_at`/`purge_reason`。关键窗口位于 `run/wave/`，随交付包提供。

## 结论

- verdict：`reproduced`；`is_rtl_bug=true`；`program_reproduced=true`；`deliver=true`。
- 在精确匹配 RTL 提交 `9c53db086a3b5bfe7a95a57e18de0e9662d64a38`、`KunminghuV2Config`、1 core 的 trace-enabled VCD EMU 上，`nc-err.bin` 与 `io-err.bin` 均在注入 L1D TL corrupt 后使 PBMT=NC/IO 首次 load 无法退休（无 `v` 行），而 `NOINJ` 对照 `nc-control.bin` 与 `io-control.bin` 均正常完成并打印 `v 0000000000000000 00 00`；与 issue 报告的 err 挂起、control 正常完成一致。
- 波形一致性 `consistent`（`high`）；隔离复跑与交付校验由 `scripts/finalize_repro.py` 记录于 `validation/reproduce.json` 与 `validation/*.json`。

产物目录：`../run/result.json`
