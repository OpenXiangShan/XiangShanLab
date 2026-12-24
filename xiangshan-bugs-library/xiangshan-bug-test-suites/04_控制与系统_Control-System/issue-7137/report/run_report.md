# #7137 带程序复现 · reproduced

核心bug:TriggerCmp 只比较 VAddrBits=50 位的 vaddr 与 tdata2 切片且 BaseTriggerIO.fromLoadStore.vaddr 端口为 UInt(VAddrBits.W)，使 mcontrol6 地址匹配 EQ 在 tdata2 高 bits[63:50] 非零时发生 50 位别名、GE/LT 在 tdata2>=2^50 时结果反相，导致断点异常错误触发或遗漏。

原始 selfcheck 判定：`reproduced`（`selfcheck`，UART RESULT 行匹配 `^RESULT: .* BUG_REPRODUCED$` 且以 good trap 结束）

RTL 提交 `015cc225bb165353b4deab0673ba0fbfe4643587` · Config `DefaultConfig`/`DefaultConfig` · EMU `matched` · `artifacts/emulator/emu-015cc225bb165353b4deab0673ba0fbfe4643587`
参考模型：`selfcheck`（`--no-diff`，bare-metal UART 自检；issue 未提供原始可执行程序或参考模型日志）

候选程序 1 个 · 实际运行 1 次
- `repro_mcontrol6_width.bin` 反汇编：`case/programs/disasm/repro_mcontrol6_width.disasm`

## 运行结果

- `repro_mcontrol6_width.bin`（raw，constructed from issue To Reproduce #1）× selfcheck → `good_trap`（退出码 0）
  - UART `RESULT` 行：`RESULT: T0=1 T1=1 T2=0 T3=1 TRAPS=0000000000000003 BUG_REPRODUCED`
  - 运行日志：`run/runs/repro_mcontrol6_width.bin-selfcheck/emu.log`；运行内嵌 commit marker 为 `Core  0's Commit SHA is: 015cc225bb, dirty: 0`（L29896）
  - 终态：`Core 0: HIT GOOD TRAP at pc = 0x80000640`（L29899）；`Core-0 instrCnt = 1,067, cycleCnt = 12,096, IPC = 0.088211`（L29900）
  - 用时：39.754 s（timeout 3600 s）；exit_code=0、timed_out=false；运行命令和完整环境记录在 `run/runs/repro_mcontrol6_width.bin-selfcheck/command.json` 与 `environment.json`
  - 期望/实际：对 EA=0x80001000 的 probe load，规范（Debug Spec v1.0 §5.7.12，mcontrol6 select=0 使用 XLEN=64 位比较值，match=equal/ge/lt 均对低 XLEN 位比较）要求 T0（EQ, tdata2=0x80001000）=1、T1（GE, tdata2=2^50）=0、T2（LT, tdata2=2^50）=1、T3（EQ, tdata2=0x00f0000080001000）=0；本次实际为 `T0=1 T1=1 T2=0 T3=1`、共 3 次断点 trap，即 T1 偷触发、T2 漏触发、T3 因 50 位别名偷触发，与 issue 描述的截断行为一致。

## AI 语义复核

- 结论：`matches_issue`（置信度 `high`）
- 是否为真实 RTL bug：`true`（依据：在 commit 015cc225bb、DefaultConfig、1-core 的匹配 trace-enabled EMU 上实际运行复现程序，观测到 issue 所述 mcontrol6 宽度截断导致的 T1/T2/T3 偏差；RTL 源码定位到 `Trigger.scala:239-249` 的 `data(VAddrBits-1,0)`/`tdata(VAddrBits-1,0)` 比较与 `Debug.scala` `BaseTriggerIO` 的 `UInt(VAddrBits.W)` 端口及 `LoadUnit.scala:1158` 将 64 位 `triggerVa` 送入 50 位端口，属于运行时 RTL 缺陷而非构建、配置或参考模型问题）
- Issue 期望：Sdtrig mcontrol6 地址匹配按 XLEN 位比较；`match=2 (ge)`/`match=3 (lt)` 对完整虚拟地址与 tdata2 做无符号比较，`match=0 (equal)` 对完整值相等比较；对 EA=0x80001000，T1 GE(2^50) 不应触发、T2 LT(2^50) 应触发、T3 EQ(0x00f0000080001000) 不应触发。
- 实际观察：UART RESULT 行输出 `T0=1 T1=1 T2=0 T3=1 TRAPS=0000000000000003 BUG_REPRODUCED`；终态 good trap 于 0x80000640；内嵌 marker `015cc225bb, dirty: 0`。
- 理由：波形在 cycle 8689 于目标 PC 0x80000254（`probe_t1` 的 `ld x7,0(x24)`，机器码 000c3383）观测到 `mcause=0x3`、`mepc=0x80000254`、`mtval=0x80001000` 的断点异常；Cycle 8466（T0, 0x8000012c）与 cycle 8988（T3, 0x800004b0）同样产生 mcause=3/mtval=0x80001000；T2 probe 0x8000037c 无 trap 快照；UART 输出（cycle 12151）与日志 RESULT 行一致，完整闭环见 `report/wave_analysis_report.md`。
- 替代解释：非构建/配置错误（EMU commit/config/1-core/内嵌 marker 全部匹配且 `--no-diff` 自检运行成功）；非参考模型不匹配（未使用外部参考库，以规范推导和 UART 自检判定）；T0=1 对照排除“触发功能未启用/配置无效”，T1/T2 互补 GE/LT 与 T3 低 50 位别名共同指向 50 位截断根因。
  - 证据：`run/runs/repro_mcontrol6_width.bin-selfcheck/emu.log`、`run/version.json`、`report/wave_analysis_report.md`、`report/wave_analysis.json`。

## RTL 分析与最小复现

- 缺陷位置：`src/main/scala/xiangshan/backend/fu/util/Trigger.scala:239-249`、`src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala`（`BaseTriggerIO`、`MemTrigger.getTriggerHitVec`、`highBitsEq`、`DcacheLineBitsEq`）、`src/main/scala/xiangshan/mem/ls/LoadUnit.scala:1158` @ `015cc225bb`。
- 机制：`TriggerCmp` 计算 `eq = data(VAddrBits-1,0) === tdata(VAddrBits-1,0)`、`ge = data(VAddrBits-1,0) >= tdata(VAddrBits-1,0)`、`lt = data(VAddrBits-1,0) < tdata(VAddrBits-1,0)`，宽度均为 `VAddrBits=50`；`BaseTriggerIO.fromLoadStore.vaddr` 与 `toLoadStore.triggerVaddr` 声明为 `UInt(VAddrBits.W)`，`LoadUnit.scala:1158` 将 TLB 的 64 位 `triggerVa`（`MMUBundle.scala:612` 为 `UInt(XLEN.W)`）赋给该 50 位端口，高 bits[63:50] 被截断；`Debug.scala` 中 `highBitsEq = (vaddr >> lowBitWidth) === (tdata.tdata2 >> lowBitWidth)` 与 `DcacheLineBitsEq` 也按 `VAddrBits` 切片。结果 `tdata2=2^50` 被截成低 50 位 0：GE 时 `0x80001000 >= 0` 偷触发、LT 时 `0x80001000 < 0` 漏触发；`tdata2=0x00f0000080001000` 被截成 `0x80001000` 与 EA 相等而别名偷触发。`triggerCanRaiseBpExp` 在 M 态要求 `mstatus.MIE=1`，本程序已设置。
- 触发条件：M 态 `mstatus.MIE=1`，配置 mcontrol6 类型 trigger（`tdata1` EQ=0x6000000000000041 / GE=0x6000000000000141 / LT=0x60000000000001c1，M=1、LOAD=1、action=0），对地址 0x80001000 执行 load，且 `tdata2` 高位非零或 `tdata2>=2^50`。
- 构造程序：`case/programs/src/repro_mcontrol6_width.s`（按 issue To Reproduce #1 构造：M 态、UART 0x40600004 输出、CSR-only trap handler 读 mcause/mepc 后 `mepc+=4` 并禁用 trigger，四个 probe 覆盖 T0 EQ 正常对照、T1 GE、T2 LT、T3 EQ 高 bits 别名），链接脚本 `case/programs/src/link.ld`，构建脚本 `case/programs/src/build.sh`。
- 四件套及 SHA256：
  - BIN：`case/programs/bin/repro_mcontrol6_width.bin` = `72256a512e6ab7cb80d1fe09c9c8c7eeb227caa564e6932820ef941613666255`
  - ELF：`case/programs/elf/repro_mcontrol6_width.elf` = `999c2f93480f8662bacb0f7c4f254bf47c1ed6000de28cd999de6289fefe08d2`
  - 反汇编：`case/programs/disasm/repro_mcontrol6_width.disasm` = `b6691a5418d1530677f045c86fb79dfb10c4727a4abf4767f8b7568072875e33`
  - 源码：`case/programs/src/repro_mcontrol6_width.s` = `258f95f05ab1d80902624c562ec4208dc12a0da2d21fcdb4109f37e64a116b7d`
- 重建验证：由源码在隔离目录重建 BIN/ELF/disasm，重建 BIN 与保留 BIN 逐字节一致（`bin_byte_identical=true`、`cmp_s_bin=true`）；由于输入 issue 只有描述、没有原始 BIN/ELF，本包 ELF 明确标为 `elf_kind: "reconstructed"`，不声称与不存在的原始 ELF 一致。参见 `case/programs/programs.json`。
- 关键地址：入口 `0x80000000`；`t0_tdata2` `0x8000008c`、`t0_tdata1` `0x8000009c`、`probe_t0` `0x8000012c`；`t1_tdata2` `0x800001b4`、`t1_tdata1` `0x800001c4`、`probe_t1` `0x80000254`（`ld x7,0(x24)`）；`t2_tdata2` `0x800002dc`、`t2_tdata1` `0x800002ec`、`probe_t2` `0x8000037c`；`t3_tdata2` `0x80000410`、`t3_tdata1` `0x80000420`、`probe_t3` `0x800004b0`；`check_spec` `0x800005f8`、`halt` `0x80000640`、`mtrap` `0x80000680`、`probe_data` `0x80001000`。
- 修复参考：issue 同时列出 kunminghu-v3 commit 3c75c53c90d86bcff671db46bfe981d3d2845c6f（行为一致，作为候选记录）及修复 PR #7138（v3）/ #7139（v2），将 TriggerCmp、BaseTriggerIO、highBitsEq 等扩展为 XLEN 宽度；本次未使用修复版 EMU 做对照。

## 波形分析摘要

- 已按强制策略捕获完整波形 `run/wave_full/repro_mcontrol6_width.bin-selfcheck.vcd`（2,442,176,373 bytes，SHA256 `1739d29956724e7e96e53bbd62731de29334475ed385178bac8535d2015eea26`，complete=true，truncated=false），并使用 wavekit 0.8.3 在 `TOP.clock` posedge 采样分析。
- 目标 PC `0x80000254`（`probe_t1` 的 `ld x7,0(x24)`，机器码 `000c3383`）；波形观察到 9 个 ROB commit 事件（cycles 8681、8684-8691），cycle 8689 的 trap/CSR 快照为 `mcause=0x3`、`mepc=0x80000254`、`mtval=0x80001000`。
- 自动检查 C1-C7 全部 pass；人工复核将 C6 由 `unknown` 改为 `pass`（依据 trap/CSR 快照与日志 RESULT 行一致），并新增 C8-C11 全部 pass；关键事件 W1-W5 覆盖目标 PC、trap 序列（8466 T0/8689 T1/8988 T3、T2 无 trap）、UART RESULT（cycle 12151）与反汇编对应；一致性判定 `consistent`，置信度 `high`，矛盾项无。
- 关键窗口为 `run/wave/repro_mcontrol6_width.bin-selfcheck_window.vcd`（105,699 bytes，SHA256 `5362b5e059920015ab7ea0362a3c60c052d7fdf71b1bc584ccff8c5039cd5aa9`，cycles 8316..9340，time 16632..18680，40 信号），文本摘录 `run/wave/text/repro_mcontrol6_width.bin-selfcheck_events.txt`；详细证据见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。完整波形仅在分析期间位于 `run/wave_full/`，报告完成后清理并保留路径、字节数、SHA256 与清理元数据，不进入 deliver；交付使用 `run/wave/` 派生窗口。

## RISC-V 规范分析摘要

- 最新正式版核验：The RISC-V Debug Specification, edition `v1.0`（官方入口 `https://docs.riscv.org/reference/debug/` 跳转至 v1.0；PDF `https://docs.riscv.org/reference/debug/v1.0/_attachments/riscv-debug-specification.pdf`，SHA256 `ce2787b25233a6109c9bc767b2bc497798148b721390f72fb9b48ff0ed986fc8`；`/xs-riscv-manual` 覆盖 ISA 卷 v20260120，不含 Debug Specification，因此本次直接使用官方最新 Debug Specification v1.0 PDF 核验；详细记录见 `report/spec_analysis_report.md` 和 `report/spec_analysis.json`）。
- 总体判定：`violation`（置信度 `high`）。
- 关键条款：§5.7.12 Match Control Type 6 (mcontrol6 at 0x7a1) 章节标题（印刷页 78 / PDF 页 83）；`select` 字段（印刷页 80 / PDF 页 85，select=0 比较值为访问的最低虚拟地址，XLEN-bit compare value）；`match` 字段（印刷页 83 / PDF 页 88，EQ/GE/LT 及 “All comparisons only look at the lower XLEN (in the current mode) bits of the compare values and of tdata2.”）；§5.7.3 Trigger Data 2 (tdata2 at 0x7a2)（印刷页 68 / PDF 页 73，XLEN-1:0 读写）。issue 文本引用 “Section 5.7.13 mcontrol6”，实际 v1.0 章节号为 §5.7.12。
- 观测的 T1 偷触发（GE, tdata2=2^50）、T2 漏触发（LT, tdata2=2^50）与 T3 别名偷触发（EQ, tdata2=0x00f0000080001000）直接违反上述低 XLEN=64 位比较规则；T0=1 为正常对照。

## 结论

- `verdict=reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`；`issue_validity=valid`；`semantic_verdict=matches_issue`。
- 证据闭环：运行成功触发 issue 所述 mcontrol6 宽度截断导致的 T0-T3 结果偏差；精确匹配 EMU commit/config/1-core/trace-enabled；RTL 源码解释 50 位端口截断与比较器宽度；波形直接证明目标 PC 0x80000254 的断点异常及 T0/T1/T3 trap 序列、T2 无 trap、UART 结果；RISC-V Debug Specification v1.0 明确判为违规。
- 产物目录 `2026_issue_kmhv2/workplace/issue-7137`（交付候选 `2026_issue_kmhv2/deliver/issue-7137`）· [result.json](../run/result.json)

## 已知限制与未验证项

- 原始 issue 只给出 To Reproduce 描述与 `code/program-01.scala`、`code/program-02.v` 片段，未提供可运行 BIN/ELF；本包程序是基于 issue 描述构造的 bare-metal 自检程序，ELF 为 reconstructed，不声称与原始二进制一致。
- issue 未明确列出 CONFIG/NUM_CORES 与完整参考模型日志；本次采用共享 verified 索引中 commit/config/core 完全匹配的 `015cc225bb` DefaultConfig 1-core trace-enabled EMU（threads=16，trace=vcd，difftest/chiseldb 编入但运行时 `--no-diff`），并采用 UART 自检（未运行外部 Spike/NEMU 参考库）。
- issue 描述使用 S 态 s=1 配置；本程序在 M 态以 M=1、LOAD=1、mstatus.MIE=1 触发 mcontrol6 地址匹配，走同一 `TriggerCmp`/`BaseTriggerIO` 50 位比较路径；未覆盖 S 态触发路径与其他 trigger 类型。
- 规范核验覆盖标量 load 地址匹配（select=0）的 EQ/GE/LT 宽度规则；未覆盖 issue 提到的 PC/execute 触发、向量 `highBitsEq` 46 位 vs 60 位、NAPOT、select=1 数据匹配、chain 与 hcontext 等。
- 只使用一个程序、一次运行和单个核心配置；关键窗口不含 TriggerCmp/trigger 内部信号，机制结论结合 RTL 源码与 T0-T3 行为差异得出；完整波形很大（约 2.44 GB），分析完成后已按策略清理并保留元数据，交付包只包含 `run/wave/` 下的关键窗口与文本摘录。
- 独立环境复跑由 `finalize_repro.py` 的 isolated rerun 在 `/dev/shm` 包副本上执行，结果记录在 `validation/reproduce.json`。

## 证据文件

- `case/issue.json`、`case/attachments/issue-7137/`（issue 原始描述与元数据）
- `case/programs/programs.json`、`case/programs/{bin,elf,disasm,src}/repro_mcontrol6_width.*`、`case/programs/src/{link.ld,build.sh}`
- `run/version.json`、`run/result.json`
- `run/runs/repro_mcontrol6_width.bin-selfcheck/{command.json,environment.json,emu.log,result.json}`
- `run/wave/wave_manifest.json`、`run/wave/repro_mcontrol6_width.bin-selfcheck_window.vcd`、`run/wave/text/repro_mcontrol6_width.bin-selfcheck_events.txt`
- `report/run_report.md`、`report/repro_lesson.md`、`report/wave_analysis_report.md`、`report/wave_analysis.json`、`report/spec_analysis_report.md`、`report/spec_analysis.json`
- `validation/reproduce.json`、`validation/integrity.json`、`validation/portability.json`、`environment/versions.json`、`environment/dependencies.json`（由打包收尾生成/刷新）
