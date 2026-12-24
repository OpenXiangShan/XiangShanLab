# #6420 带程序复现 · reproduced

核心bug:XiangShan 的 MemTrigger 在 CBO（cache-block operation）访存触发路径选择 DcacheLineBitsEq()，仅比较 (vaddr>>6)==(tdata2>>6) 的 64B 块号并完全忽略 mcontrol6.match；同时 tiggerVaddrHit 的 Mux 丢弃了唯一把 matchType 送入 TriggerCmp 的 triggerHitVec，导致 CBO 上 match=GE 断点监听漏触发、match=LT 既误触发又漏触发、链式范围 watchpoint 失效，而标量 store 仍按 EQ/GE/LT 正常比较。

原始 selfcheck 判定：`reproduced`（`selfcheck`，UART `RESULT` 16 字节匹配预期但为故障掩码 0x0964 而非规范掩码 0xF56E，打印 `BUG_REPRODUCED` 并以 `HIT BAD TRAP` 结束）

RTL 提交 `e12436c7cba86b195deec24981976d78bc263661`（kunminghu-v2）· Config `KunminghuV2Config` · NUM_CORES `1` · EMU `matched` · `artifacts/emulator/emu-e12436c7cba86b195deec24981976d78bc263661-KunminghuV2Config`（SHA256 `ac98e5d627465d3b90bb37efcc2d54de527e779163f281e5fcfd24b348abec0d`，size 296305648 bytes）
参考模型：`selfcheck`（`--no-diff`，bare-metal M-mode UART 自检；issue 未提供原始可执行程序或参考模型日志）

候选程序 1 个 · 实际运行 1 次
- `cbo_trigger_match.bin`（raw，constructed from issue 描述 + RTL 片段与 Debug Spec v1.0）反汇编：`case/programs/disasm/cbo_trigger_match.disasm`

## 触发条件合取式

(RTL commit e12436c7cba86b195deec24981976d78bc263661)
∧ (CONFIG=KunminghuV2Config)
∧ (NUM_CORES=1)
∧ (执行前特权级为 M-mode)
∧ (mstatus.MIE=1)
∧ (s0=0x80003000（64 字节对齐有效地址 B）)
∧ (mcontrol6 type=6)
∧ (mcontrol6 dmode=0)
∧ (mcontrol6 action=0)
∧ (mcontrol6 M=1)
∧ (mcontrol6 STORE=1)
∧ (mcontrol6 select=0)
∧ (mcontrol6 size=0)
∧ (tselect/tdata1/tdata2 写入后回读一致并等待 32 个 nop)
∧ (执行 cbo.zero (s0))
∧ (mcontrol6.match=LT（3）)
∧ (tdata2=B（0x80003000）)

完整规则：(RTL commit e12436c7cba86b195deec24981976d78bc263661) ∧ (CONFIG=KunminghuV2Config) ∧ (NUM_CORES=1) ∧ (执行前特权级为 M-mode) ∧ (mstatus.MIE=1) ∧ (s0=0x80003000（64 字节对齐有效地址 B）) ∧ (mcontrol6 type=6) ∧ (mcontrol6 dmode=0) ∧ (mcontrol6 action=0) ∧ (mcontrol6 M=1) ∧ (mcontrol6 STORE=1) ∧ (mcontrol6 select=0) ∧ (mcontrol6 size=0) ∧ (tselect/tdata1/tdata2 写入后回读一致并等待 32 个 nop) ∧ (执行 cbo.zero (s0)) ∧ (mcontrol6.match=LT（3）) ∧ (tdata2=B（0x80003000）) ⇒ 在 probe_04（0x800005e0）不触发断点异常（mcause 不因该指令被置为 3）；按 Debug Spec v1.0 §5.5.3 option 1 compare values 为 B..B+63，均不小于 tdata2=B，故 LT 不匹配。

说明：本条合取式对应当前程序实际复现的 b04 假阳性探针（probe_04 的 `cbo.zero (s0)`、match=LT、tdata2=B）。同一缺陷在程序其他探针中还表现为 b00-b03/b05/b12/b14 漏触发和 b04 误触发；预期与观测的完整对照见下节探针表。标量 store 对照 b09-b11/b13 不走 CBO 分支，全部符合 `TriggerCmp` 的 EQ/GE/LT 语义。

## 运行结果

- 运行目录：`run/runs/cbo_trigger_match.bin-selfcheck/`；命令、环境与逐行结果见 `command.json`、`environment.json`、`emu.log`、`result.json`。
- 运行命令（包内相对路径）：`artifacts/emulator/emu-e12436c7cba86b195deec24981976d78bc263661-KunminghuV2Config -i case/programs/bin/cbo_trigger_match.bin --no-diff --ram-size=256MB -C 200000 --dump-wave-full --wave-path=run/wave_full/cbo_trigger_match.bin-selfcheck.vcd`
- 结果：outcome `bad_trap`、exit_code `1`、timed_out `false`、duration 33.022 s（timeout 12000 s）。
- UART 日志（`emu.log`）：
  - L3：`RESULT: 00 00 00 00 01 00 00 01 00 01 01 00 00 01 00 00`，即 16 位掩码 `0x0964`；预期规范掩码（option 1）为 `0xF56E`（字节 `01 01 01 01 00 01 00 01 00 01 01 00 01 01 01 00`）。
  - L4：`BUG_REPRODUCED`
  - L27915：`Core  0's Commit SHA is: e12436c7cb, dirty: 0`（内嵌 marker 与要求的 RTL commit 一致）。
  - L27918：`Core 0: HIT BAD TRAP at pc = 0x8000144c`（程序检测到掩码不等于规范掩码后以 a0=1 触发 sim-trap）。
  - L27919：`Core-0 instrCnt = 2,149, cycleCnt = 13,464, IPC = 0.159611`。
- 程序探针期望/实际对照（每位 1 表示在探针 PC 观察到 `mcause=3` 断点异常）：

| 探针 | 指令与 trigger | EA / 期望（option 1） | RTL 实际 | 结论 |
|---|---|---|---|---|
| b00 | `cbo.zero`, GE, tdata2=B-0x40 | @B / 1 | 0 | 漏触发 |
| b01 | `cbo.flush`, GE, tdata2=B-0x40 | @B / 1 | 0 | 漏触发 |
| b02 | `cbo.inval`, GE, tdata2=B-0x40 | @B / 1 | 0 | 漏触发 |
| b03 | `cbo.clean`, GE, tdata2=B-0x40 | @B / 1 | 0 | 漏触发 |
| b04 | `cbo.zero`, LT, tdata2=B | @B / 0 | 1 | 误触发（probe_04=0x800005e0，spec 不应触发） |
| b05 | `cbo.zero`, LT, tdata2=B+0x400 | @B / 1 | 0 | 漏触发 |
| b06 | `cbo.zero`, LT, tdata2=B-0x40 | @B / 0 | 0 | 正常阴性 |
| b07 | `cbo.zero`, EQ, tdata2=B+0x10 | @B / 1 | 1 | 同块 EQ 命中（符合 option 1） |
| b08 | `cbo.zero`, EQ, tdata2=B+0x1000 | @B / 0 | 0 | 正常阴性 |
| b09 | `sd zero`, GE, tdata2=B-0x400 | @B / 1 | 1 | 标量 store 对照正常 |
| b10 | `sd zero`, LT, tdata2=B+0x400 | @B / 1 | 1 | 标量 store 对照正常 |
| b11 | `sd zero`, LT, tdata2=B | @B / 0 | 0 | 标量 store 对照正常 |
| b12 | chain: slot0 GE B+0x20 chain=1, slot1 LT B+0x2000；`cbo.zero` | @B+0x40 / 1 | 0 | 链式范围监听漏触发 |
| b13 | 同 b12 trigger；`sd zero` | @B+0x40 / 1 | 1 | 标量链式对照正常 |
| b14 | `cbo.zero`, GE, tdata2=0 | @B / 1 | 0 | 漏触发（issue 示例） |
| b15 | `cbo.zero`, LT, tdata2=0 | @B / 0 | 0 | 正常阴性 |

- 掩码核对：b15..b00 依次为 `0 0 0 0 1 0 0 1 0 1 1 0 0 1 0 0` = `0x0964`；规范 option 1 为 `1111 0101 0110 1110` = `0xF56E`。b04 的 1 正是 RTL 以块号相等代替 LT 的半线比较（`(B>>6)==(B>>6)`）而误报；b00-b03、b05、b14 的 0 正是 GE/LT 被降为块号相等后漏报；b12 的 0 与 b13 的 1 对照直接证明链式范围监听只坏在 CBO 分支。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.99）；`issue_validity=valid`；`is_rtl_bug=true`。
- Issue 期望：issue 指出 CBO 的 store trigger 仅比较 cache-block index 并丢弃 `mcontrol6.match`；`match=EQ` 恰好仍正确，`match=GE`/`LT` 失效，普通标量 store 不受影响；依据 Debug Spec 1.0 Sdtrig Cache Operations，CBO 必须按 store 匹配并遵守所选 compare-value 选项上的 match 语义。issue 给出的可观察例子包括 GE tdata2=0（应命中而漏）、LT tdata2=0x40 @0x40（不应命中而误触发）、LT tdata2=0x400 @0x40（应命中而漏），以及链式范围 watchpoint 在 `cbo.zero` 上失效而普通 store 正常。
- 实际观察：EMU 在 `e12436c7cb, dirty: 0` 上输出 `RESULT` 掩码 0x0964 并 `BUG_REPRODUCED`：GE（b00-b03、b05、b12、b14）全部漏触发，LT tdata2=B @B（b04）误触发，EQ 同块 b07 触发/异块 b08 不触发，标量 store 对照 b09/b10/b11/b13 全部按 GE/LT 与链式语义工作。这与 issue 描述的“仅 CBO 路径丢失 matchType、退化为块号 EQ”逐项一致。
- 理由：b04 的误触发与 b00-b03/b05/b12/b14 的漏触发不能由“trigger 未生效/地址未匹配”解释，因为相同 tdata1/tdata2 配置在标量 store 对照 b09-b11/b13 上均按预期触发，且 b04 在 0x800005e0 的 `cbo.zero` 上确实产生了 `mcause=3`。RTL 源码定位到 `Debug.scala` 的 `MemTrigger.DcacheLineBitsEq()` 与 `tiggerVaddrHit` Mux，以及 `Trigger.scala:239-249` 的 `TriggerCmp`，完整解释全部现象。
- 替代解释：已排除构建/配置/环境问题——EMU commit、`KunminghuV2Config`、1 core、trace-enabled 均由共享 verified 索引与包内 `artifacts/emulator/build.log`（`HasCMO: true`、`SHA=e12436c7cb`、`dirty=0`、`make rc=0`）验证，运行内嵌 marker 一致；同 commit 的 `DefaultConfig` 因 `HasCMO=false` 使第一条 `cbo.zero` 非法，不能执行本 issue 的 CBO 路径，故不作为可用 EMU。参考模型采用规范自检而非外部 Spike/NEMU，期望值来自官方 Debug Spec v1.0 原文与 issue 描述，不存在参考模型不匹配。
- 证据：`run/runs/cbo_trigger_match.bin-selfcheck/emu.log`、`run/version.json`、`case/issue.json`、`report/wave_analysis_report.md`、`report/spec_analysis_report.md`。

## RTL 分析

- 缺陷位置（RTL commit `e12436c7cba86b195deec24981976d78bc263661`）：
  - `src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala`：`MemTrigger.DcacheLineBitsEq()` 对每个使能 trigger 计算 `!tdata.select && !debugMode && en && tdata.store && io.isCbo && (vaddr >> DCacheLineOffset) === (tdata.tdata2 >> DCacheLineOffset)`，其中 `DCacheLineOffset=6`（64 字节块），完全不读取 `tdata.matchType`；
  - 同文件 `val tiggerVaddrHit = Mux(isCacheLine, cacheLineEq, Mux(isVectorStride, hitVecVectorStride, triggerHitVec))` 在 `isCacheLine`/CBO 时直接选择 `cacheLineEq`，丢弃了唯一调用 `TriggerCmp`、把 EQ/GE/LT 纳入比较的 `triggerHitVec`（`getTriggerHitVec()`）；
  - `TriggerCheckCanFire` 依赖 `tiggerVaddrHit` 做链式触发判定，因此 slot0（GE）与 slot1（LT）的 chain 范围监听在 CBO 上同样退化为块号相等，b12 漏触发而标量 store b13 正常；
  - `src/main/scala/xiangshan/backend/fu/util/Trigger.scala:239-249`：`TriggerCmp` 按 `tdata.matchType` 用 `MuxLookup` 计算 `eq`/`ge`/`lt`（EQ/GE/LT），这是普通 store 走 `triggerHitVec` 时的正确路径。
- 机制与架构影响：CBO 指令访问整块 64B，规范要求按 store 匹配并施加所选 compare-value 选项（option 1 为块内全部地址，option 2 为块起始地址，option 3 为指令有效地址）及 `mcontrol6.match` 语义。RTL 把 `match` 替换成块号相等的对称区间判定：对 GE，块号相等只能当 `tdata2` 位于同一块时命中（b00-b03/b05/b14 均漏）；对 LT，同一块时 `tdata2>=B` 仍误报（b04），不同块时又漏报（b05）；对链式范围 watchpoint，CBO 覆盖范围中段时两端比较均失败（b12）。结果是调试器在 CBO 上遗漏 watchpoint，或对不该命中的块误入断点/调试异常，而普通标量 store 保持正常，形成与指令类型相关的触发语义分裂。
- 配置推断证据：issue 未显式写 CONFIG/NUM_CORES，但要求 `kunminghu-v2` 分支且缺陷位于 CBO 路径；`DefaultConfig` 的 `HasCMO=false` 使 CBO 指令非法，`KunminghuV2Config`（`DefaultConfig ++ WithCHI`）设置 `HasCMO=true`。共享 `verified` EMU 的 `artifacts/emulator/build.log` 记录 `--config KunminghuV2Config`、`--num-cores 1`、`HasCMO: true`、`[CommitIDModule] SHA=e12436c7cb; dirty=0`、make 完成且 rc=0，运行内嵌 marker 与 `run/version.json` 一致。`DefaultConfig` 候选因早期试运行第一条 `cbo.zero` 触发非法指令而被排除，未作为证据保留。
- 程序与重建：`case/programs/src/cbo_trigger_match.s` 为基于 issue 描述、RTL 片段和 Debug Spec v1.0 构造的纯汇编 M-mode 16-probe 自检程序；`case/programs/src/build.sh` 使用 `riscv64-unknown-elf-gcc 16.1.0`、`-march=rv64imafdc_zicsr_zifencei_zicboz_zicbom -mabi=lp64d`，链接脚本 `case/programs/src/link.ld`。四件套 SHA256：
  - BIN `case/programs/bin/cbo_trigger_match.bin` = `07f96816e458878d13fb14272f774590e6773093e544b0192e8eb6a1fd16a709`（28672 bytes）
  - ELF `case/programs/elf/cbo_trigger_match.elf` = `ddcce5c87e99769ea8db9a99281f989671a427625397a186604f52de1465d757`
  - 反汇编 `case/programs/disasm/cbo_trigger_match.disasm` = `88d52546ba99ee83e386a2ec80544e03c9ae820b38f70d528f67babb433cf514`
  - 源码 `case/programs/src/cbo_trigger_match.s` = `aa5d9880d2d6b5e7d3071761bdfe3f2ed1aff7291c3b0bb5afc4be4f3b910173`
- 重建验证：在隔离临时目录执行 `case/programs/src/build.sh` 重建，BIN/ELF/disasm 与保留四件套逐字节一致（`cmp -s` 通过，SHA256 相同）。因 issue 输入没有原始 BIN/ELF，ELF 明确标记为 `constructed`，不声称与不存在的原始二进制一致。参见 `case/programs/programs.json`。
- 关键地址：入口 `0x80000000`；b00 `0x80000140`、b01 `0x80000268`、b02 `0x80000390`、b03 `0x800004b8`、b04 `0x800005e0`（`cbo.zero (s0)`，机器码 `0044200f`）、b05 `0x80000708`、b06 `0x80000830`、b07 `0x80000958`、b08 `0x80000a80`、b09 `0x80000ba8`、b10 `0x80000cd0`、b11 `0x80000df8`、b12 `0x80000fa8`、b13 `0x80001158`、b14 `0x8000127c`、b15 `0x800013a0`；结果打印循环 `0x80001414`；bug trap word `0x8000144c`；spec pass `0x80001454`；trap handler `0x80001480`；数据缓冲 B=`0x80003000`。
- 偏差说明：issue To Reproduce 使用 `dmode=1`、`action=1` 进入 Debug Mode（依赖调试器）；构造程序改在 M-mode 下以 `dmode=0`、`action=0` 断点异常（`mcause=3`）、`M=1`、`STORE=1`、`mstatus.MIE=1` 触发，以便在无 JTAG 环境下观察同一 `DcacheLineBitsEq` 缺陷。两者走同一触发比较路径，但进入 Debug Mode 的 `action=1`/JTAG 路径未单独覆盖。

## 规范分析摘要

- 最新正式版核验：通过 `/xs-riscv-manual` 校验 ISA 卷最新正式版 `v20260120`（2026-12-24 核验，Unprivileged Vol I §20.7.4 `cbo.zero`，印刷页 109 / PDF 页 128）；同时直接下载并校验官方最新 `The RISC-V Debug Specification, v1.0`（2025-02-21 Ratified，PDF `https://docs.riscv.org/reference/debug/v1.0/_attachments/riscv-debug-specification.pdf`，SHA256 `ce2787b25233a6109c9bc767b2bc497798148b721390f72fb9b48ff0ed986fc8`）。`/xs-riscv-manual` 只覆盖 ISA 卷，不含 Debug Specification，故 Debug 规则按官方 v1.0 PDF 直接核验并记录版本/章节/印刷页/PDF 页；详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- 总体判定：`violation`（置信度 `high`）。
- 关键条款与发现：
  - §5.5.3 Cache Operations（印刷页 63-64 / PDF 页 68-69）：CBO 必须按 store 匹配，仅 `size=0` 且 `select=0` 时匹配，并要求实现 options 1/2/3 中其一作为 compare values；`match` 定义在这些 compare values 上。F1 判定：RTL 的块号相等在 GE/LT 下不等于任一允许选项（GE/LT 均为单调半线，块号相等为有界区间），违反 §5.5.3。
  - §5.7.12 mcontrol6（标题印刷页 78 / PDF 页 83；`match` 字段印刷页 83 / PDF 88）：`match=0` EQ、`2` GE、`3` LT，比较作用于 compare values 的低 XLEN 位；`chain` 要求相邻 slot 都满足 match 条件才允许触发。F2/F3 判定：CBO 丢弃 `match` 导致 GE 漏、LT 双向错，chain 规则在 CBO 上被破坏，违反 §5.7.12。
  - §5.2 Actions（标题印刷页 59 / PDF 64；Table 12 action 编码印刷页 60 / PDF 65）：`action=0` 触发 breakpoint exception。本程序采用 M-mode `action=0` 路径观察到 `mcause=3`，与规范一致。
  - F4（合规项）：`match=EQ` 在 option 1 下“块内某字节等于 tdata2”等价于块号相等，故 b07/b08 的 EQ 行为在 option 1 下合规、应保留，不应作为缺陷主张。
- 结论边界：b00-b05、b12、b14 的 mismatch 在规范允许的 option 1/2/3 任意一种下都成立；b07 的 EQ 同块命中仅在 option 1 下要求且实际通过。未验证项包括外部 Spike 参考运行、`dmode=1/action=1` Debug Mode 入口、S/U 态触发、向量 `highBitsEq` 路径及非 64B 对齐基址，详见规范报告。

## 波形分析

- 已按强制策略捕获完整波形：`run/wave_full/cbo_trigger_match.bin-selfcheck.vcd`（2,658,154,977 bytes，SHA256 `42232595466149641edf13fef70a2c92eb3a656f78f2f5db0de56e622c47e20a`，complete=true，truncated=false），使用 wavekit 0.8.3 按 `TOP.clock` 上升沿分析。
- 目标 PC `0x800005e0`（`probe_04` 的 `cbo.zero (s0)`，机器码 `0044200f`）。波形在 ROB commit 事件（cycles 5449..5460）观测到目标 PC，并在 cycle 5459 观测到 trap/CSR 快照 `mcause=0x3`、`mepc=0x800005e0`、`mtval=0x80003000`（M-mode，`mtvec=0x80001480`），直接证明 b04 在规范不应触发的 LT tdata2=B 上误触发断点异常；随后 trap handler 将 `mepc` 推进到 `0x800005e4`（cycle 5595）。窗口内还可见 b07（`0x80000958`）、b09（`0x80000ba8`）、b10（`0x80000cd0`）、b13（`0x80001158`）等后续探针的 trap/mepc 更新序列，以及 cycle 13519 的 UART 输出 `RESULT: 00 00 00 00 01 00 00 01 00 01 01 00 00 01 00 00`，与运行日志一致。
- 自动检查 C1-C7：C1 reproduced_and_rtl_bug、C2 target_pc_resolved、C3 target_pc_in_disasm、C4 target_pc_in_waveform、C5 trap_mepc_matches_target、C7 uart_matches_run_result 均为 `pass`；C6 reported_actual_matches_waveform 为 `unknown`（issue 未给出可映射 CSR 的 RTL 实际值，深层微架构因果链需人工复核）。`bug_consistency.verdict=consistent`（置信度 `high`），矛盾项无。
- 完整波形仅在分析期间位于 `run/wave_full/`；报告完成后已清理（purged=true，purge_reason=wave_analysis_report_written），并在 `run/result.json`、`run/runs/cbo_trigger_match.bin-selfcheck/result.json`、`run/wave/wave_manifest.json`、`report/wave_analysis.json` 保留路径、字节数、SHA256、complete 与清理元数据，完整波形不进入 deliver。
- 交付派生证据：关键窗口 `run/wave/cbo_trigger_match.bin-selfcheck_window.vcd`（171756 bytes，SHA256 `c536fee78b15eb096ac02bb09f597b5baeef22fc89e1bfdea73b5138ba434e53`，cycles 5299..7144，time 10598..14288，40 个信号）与文本事件摘录 `run/wave/text/cbo_trigger_match.bin-selfcheck_events.txt`（10175 bytes，SHA256 `500d13389cd8da327080c05d1def275d4c9c3ac78e1eddd196a3f3ef7623a6aa`）。报告：`report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

## 结论

- `verdict=reproduced`；`reproduced=true`；`program_reproduced=true`；`is_rtl_bug=true`；`deliver=true`；`issue_validity=valid`；`semantic_verdict=matches_issue`；`deterministic_verdict=reproduced`。
- 证据闭环：精确匹配的 `e12436c7cba86b195deec24981976d78bc263661` / `KunminghuV2Config` / 1-core trace-enabled EMU 上实际运行构造的自检程序，观测到与 issue 一致的掩码 0x0964 与 `BUG_REPRODUCED`；RTL 源码 `Debug.scala` `DcacheLineBitsEq`/`tiggerVaddrHit`/`TriggerCheckCanFire` 与 `Trigger.scala:239-249` `TriggerCmp` 解释全部探针结果；波形直接确认目标 PC 0x800005e0 的 `mcause=3`/`mepc=0x800005e0` trap 快照和 UART RESULT 行；RISC-V Debug Specification v1.0 判定为 `violation`；标量 store 对照排除环境与编程错误。
- 交付候选与 workplace 共用包结构；`validation/reproduce.json` 记录 `/dev/shm` 隔离复跑结果。

## 已知限制与未验证项

- 输入 issue 仅包含 `description.md`、`metadata.json` 与 RTL 源码片段 `case/attachments/issue-6420/source/program-01.scala`，没有可运行 BIN/ELF；本包 `cbo_trigger_match.bin`/`.elf`/`.disasm` 由构造源码 `case/programs/src/cbo_trigger_match.s` 经 `case/programs/src/build.sh` 重建，ELF 为 `constructed`，不声称与原始二进制一致。
- issue 未显式声明 CONFIG/NUM_CORES；依据 branch `kunminghu-v2` 与 CBO 需要 `HasCMO=true` 推断采用共享 verified 索引的 `KunminghuV2Config`/1-core EMU（threads=16，trace=vcd，difftest/chiseldb 编入但运行时 `--no-diff`）。同 commit 的 `DefaultConfig` 因 `HasCMO=false` 使 CBO 非法，未被采用。
- 主复现路径由 issue 的 Debug Mode（`dmode=1`/`action=1`/JTAG）改为 M-mode 合法触发（`dmode=0`/`action=0` 断点异常、`mstatus.MIE=1`）；两者经过同一 `DcacheLineBitsEq` 缺陷，但 `action=1` 进入 Debug Mode 及 JTAG/调试器交互未单独覆盖。
- trap handler 期望 `mepc` 等于保存的探针 PC 并在处理后将 `mepc+=4` 跳过故障指令；该程序内约定用于统计每个探针是否触发异常，不等价于对任意 `action=0` 异常返回地址语义的通用验证。
- 规范期望值采用 Debug Spec v1.0 §5.5.3 option 1；b00-b05、b12、b14 的违反在三种 compare-value 选项下均成立，b07 的 EQ 同块命中仅在 option 1 下要求且实际行为一致。未运行外部 Spike 参考模型；未覆盖向量 `highBitsEq`、S/U 态触发、非 64B 对齐基址及 `dmode=1` 路径。
- 只运行一个构造程序、一次 EMU 运行和单核配置；关键窗口 VCD 仅保留选定信号（PC/CSR/UART），不含 trigger 内部信号，微架构因果链结合 RTL 源码与行为对照得出；完整波形约 2.66 GB，已按策略清理并保留元数据，交付包只包含 `run/wave/` 派生关键窗口与文本摘录。
- 独立环境复跑由收尾脚本在 `/dev/shm` 包副本执行，结果以 `validation/reproduce.json` 为准。

## 证据文件

- `case/issue.json`、`case/attachments/issue-6420/`（`description.md`、`metadata.json`、`source/program-01.scala`）
- `case/programs/programs.json`、`case/programs/{bin,elf,disasm,src}/cbo_trigger_match.*`、`case/programs/src/{link.ld,build.sh}`
- `artifacts/emulator/emu-e12436c7cba86b195deec24981976d78bc263661-KunminghuV2Config`、`artifacts/emulator/build.log`、`artifacts/emulator/local_index.json`
- `run/version.json`、`run/result.json`
- `run/runs/cbo_trigger_match.bin-selfcheck/{command.json,environment.json,emu.log,result.json}`
- `run/wave/wave_manifest.json`、`run/wave/cbo_trigger_match.bin-selfcheck_window.vcd`、`run/wave/text/cbo_trigger_match.bin-selfcheck_events.txt`
- `report/run_report.md`、`report/repro_lesson.md`、`report/wave_analysis_report.md`、`report/wave_analysis.json`、`report/spec_analysis_report.md`、`report/spec_analysis.json`
- `validation/reproduce.json`、`validation/integrity.json`、`validation/portability.json`、`environment/versions.json`、`environment/dependencies.json`（由打包收尾生成/刷新）
