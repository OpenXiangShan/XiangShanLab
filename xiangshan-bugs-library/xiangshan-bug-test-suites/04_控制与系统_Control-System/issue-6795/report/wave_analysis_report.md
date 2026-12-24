# #6795 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样；完整波形为 `run/wave_full/dte-sdt-sie-selfcheck.vcd`，派生关键窗口为 `run/wave/dte-sdt-sie_window.vcd`，事件文本为 `run/wave/text/dte-sdt-sie_events.txt`。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80000200`（`bug_triggered` marker）
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/dte-sdt-sie_window.vcd`（源波形 cycles `4250..4431`，time `8500..8862`）
- 完整波形：`run/wave_full/dte-sdt-sie-selfcheck.vcd`（870,641,347 bytes，SHA256 `b1cd6819040c796308fc8542d66700860e22f0e9fe9c9b73ba53ceddcf89a439`，complete=true；分析/报告完成后清理，仅保留路径、字节数、SHA256、complete 与清理元数据，不进入 deliver）
- 反汇编目标指令：`.insn 4, 0x006b`（位于 `case/programs/disasm/dte-sdt-sie.disasm` 的 `0x80000200`）

结论：波形直接观察到 issue 报告的核心 RTL 机制——“menvcfg.DTE=0 时隐藏的 `reg_SDT` 仍为 1，但可见 `sstatus.SDT=0`；随后 `csrsi sstatus,2` 的 alias 写入携带 `0x200000002`，而 `w_wen=0`、`reg_SIE` 保持 0”。程序沿 `beqz t5,0x80000200` 进入 `bug_triggered` marker，emu 日志报告 `HIT GOOD TRAP at pc = 0x80000200`。这些证据与 issue 描述及 Chisel 代码行为一致，判定波形与 bug 一致。

## 运行与配置

- Issue：`issue-6795`，RTL commit `1fd6f257469ba99a00004595c92a3e5d482e9619`，分支 `kunminghu-v2`，单核 CHI VIP 环境。
- EMU：`artifacts/emulator/emu-1fd6f257469ba99a00004595c92a3e5d482e9619-KunminghuV2Config`（trace-enabled，KunminghuV2Config，1 core；issue 未给出精确 CONFIG，按同 commit 运行证据推断选择，详见 `run/version.json` 与 `case/issue.json`）。
- 运行目录：`run/runs/dte-sdt-sie-selfcheck/`，结果 `outcome=good_trap`，`HIT GOOD TRAP at pc = 0x80000200`，instrCnt=55，cycleCnt=4376，exit_code=0。
- 程序：`case/programs/bin/dte-sdt-sie.bin`（由 `case/programs/src/dte-sdt-sie.s` 重建，ELF 为 reconstructed，编译后 BIN 与原始 BIN 逐字节一致；见 `case/programs/programs.json`）。程序先置 `menvcfg.DTE=1`、`henvcfg.DTE=1`，写入 `sstatus.SDT=1`、`vsstatus.SDT=1`，再关闭 `menvcfg.DTE`，随后执行 `csrsi sstatus,2` 请求 SIE。

## 覆盖范围

- 程序：`dte-sdt-sie.bin`
- 时间窗口：源波形 cycles `4250..4431`，time `8500..8862`（派生窗口 VCD 重新基准化时间戳；事件文本使用源波形绝对 cycle/time）
- 已读取信号数：63，包含 40 个自动 PC/CSR/UART 基线信号与 23 个额外 CSR 探针。关键探针位于 `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_intExuBlock.exus_7.csr.csrMod`：`mstatus.reg_SDT`、`mstatus.sstatus_SDT`、`mstatus.regOut_SDT`、`mstatus.reg_SIE`、`mstatus.sstatus_SIE`、`mstatus.menvcfg_DTE`、`mstatus.w_wen`、`mstatus.wAliasSstatus_wen`、`mstatus.wAliasSstatus_wdata`、`mstatus.sstatusRdata`、`menvcfg.reg_DTE`、`menvcfg.w_wen`、`henvcfg.reg_DTE`、`henvcfg.regOut_DTE`、`henvcfg.menvcfg_DTE`、`henvcfg.w_wen`、`vsstatus.reg_SDT`、`vsstatus.regOut_SDT`、`vsstatus.regOut_SIE`、`vsstatus.reg_SIE`、`vsstatus.menvcfg_DTE`、`vsstatus.w_wen`。

## 关键事件

### W1 目标 PC 0x80000200 在波形中被观察到

- `cycle=4425..4428`：`rob.io_commits_info_0_debug_pc[49:0] = 0x80000200`（stage=rob_commit，match=exact）。
- `cycle=4429..4431`：`rob.io_commits_info_7_debug_pc[49:0] = 0x80000200`（stage=rob_commit，match=exact）。
- 目标 PC 对应 `bug_triggered` marker `.insn 4, 0x006b`；emu 日志在同一 PC 报告 HIT GOOD TRAP。

### W2 DTE 关闭后隐藏 raw reg_SDT 保持 1，而可见 SDT 为 0

- `cycle=4329`：`csrw sstatus,t0`（PC `0x8000003c`）写入 SDT 后，`mstatus.reg_SDT=1`、`mstatus.regOut_SDT=1`、`mstatus.sstatus_SDT=1`、`mstatus.sstatusRdata=0x201000000`；`cycle=4330` endpoint `io_bits_sstatus=0x201000000`。
- `cycle=4338`：`csrw vsstatus,t0`（PC `0x80000040`）后 `vsstatus.reg_SDT=1`、`regOut_SDT=1`；`cycle=4339` endpoint `io_bits_vsstatus=0x201000000`。
- `cycle=4352`：`csrw menvcfg,0`（PC `0x80000048`）后 `menvcfg.reg_DTE=0`、`mstatus.menvcfg_DTE=0`、`henvcfg.menvcfg_DTE=0`、`vsstatus.menvcfg_DTE=0`；可见 `mstatus.sstatus_SDT=0`、`vsstatus.regOut_SDT=0`、`henvcfg.regOut_DTE=0`，但隐藏 `mstatus.reg_SDT=1`、`vsstatus.reg_SDT=1` 仍保持为 1；`mstatus.sstatusRdata=0x200000000`。
- `cycle=4353`：endpoint `io_bits_sstatus=0x200000000`、`io_bits_vsstatus=0x200000000`，确认架构可见 SDT 为 0。
- 这一组值与 issue 描述的“menvcfg_DTE=0, raw reg_SDT=1, visible sstatus_SDT=0”一致（按信号值比对；issue 给出的 6,026,000 ps 属于其原运行时间轴）。

### W3 csrsi sstatus,2 请求 SIE 时被隐藏 SDT 清除

- `cycle=4392..4396`：PC `0x80000084` 的 `csrsi sstatus,2` 在 rob_commit 中提交；对应 alias 写操作在 `cycle=4394`。
- `cycle=4394`：`mstatus.wAliasSstatus_wen=1`，`mstatus.wAliasSstatus_wdata=0x200000002`（bit24=隐藏 `reg_SDT`，bit1=请求的 SIE）；同时 `mstatus.w_wen=0`、`mstatus.menvcfg_DTE=0`、`mstatus.reg_SDT=1`、`mstatus.sstatus_SDT=0`、`mstatus.reg_SIE=0`、`mstatus.sstatus_SIE=0`。
- `cycle=4395`：`wAliasSstatus_wen` 回到 0，`mstatus.reg_SIE` 仍为 0，`mstatus.sstatus_SIE=0`，`mstatus.sstatus_SDT=0`，`mstatus.sstatusRdata=0x200000000`。
- 这说明 alias 写请求确实带有 SIE=1 与隐藏 SDT=1，但写后 reg_SIE 未被置 1；与 issue 给出的 alias 写数据 `0x200000002` 及“SIE cannot be set after DTE is disabled”现象一致。

### W4 程序路径：beqz t5 跳转到 bug_triggered marker

- `cycle=4401` 后 `csrr s3,sstatus`（PC `0x80000088`）读取到 `sstatusRdata=0x200000000`；`s3 & 0x1000002 = 0`，不等于期望的 `2`。
- `cycle=4414` 提交 `0x800000bc`（`beq t5,t6,0x80000100`，未跳转到 spec_passed）；`cycle=4415`/`4418` 提交 `0x800000c0`（`beqz t5,0x80000200`，跳转到 bug_triggered）。
- `cycle=4425..4431` 提交目标 PC `0x80000200`；emu 日志报告 `HIT GOOD TRAP at pc = 0x80000200`，instrCnt=55、cycleCnt=4376。

### W5 反汇编对应关系

- `case/programs/disasm/dte-sdt-sie.disasm`：`80000084: 10016073 csrsi sstatus,2`；`80000088: 100029f3 csrr s3,sstatus`；`800000bc: 05ff0263 beq t5,t6,0x80000100`；`800000c0: 140f0063 beqz t5,0x80000200`；`80000200: 0000006b .insn 4, 0x006b`。
- 目标指令 `.insn 4, 0x006b` 是程序 bug_triggered 分支的终止 marker，emu 识别为 HIT GOOD TRAP。

## RTL 对照

- RTL commit `1fd6f257469ba99a00004595c92a3e5d482e9619`，`src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:578-593`：
  - `writeSstatusSDT := Mux(this.menvcfg.DTE.asBool, wAliasSstatus.wdataFields.SDT.asBool, reg.SDT.asBool)`
  - `writeSDT := Mux(w.wen, writeMstatusSDT, wAliasSstatus.wen && writeSstatusSDT)`
  - `when (writeSDT) { reg.SIE := false.B }`
  - `sstatus.SDT := regOut.SDT && menvcfg.DTE`
- 当 DTE=0 且存在 sstatus alias 写时，`writeSstatusSDT` 回退到原始 `reg.SDT`；本波形中原始 `reg_SDT=1`，因此 `writeSDT` 被误置为 1，随后清除请求的 `reg.SIE`，导致可见 `sstatus.SIE` 保持 0。候选修复（未在本次运行中执行）见 `case/attachments/issue-6795/source/program-03.txt`：`writeSstatusSDT := this.menvcfg.DTE.asBool && wAliasSstatus.wdataFields.SDT.asBool`。

## Bug 一致性检查

- 判定：`consistent`（置信度 `high`）
- 一致性依据：C4 `target_pc_in_waveform=pass` 且 C6 `reported_actual_matches_waveform=pass`，结合手工 CSR 探针与 Chisel 对照；不存在与 issue 矛盾的波形证据。

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x80000200 来源：cli:--target-pc，与 bug_triggered marker 一致 |
| C3 target_pc_in_disasm | `pass` | `case/programs/disasm/dte-sdt-sie.disasm` 在 0x80000200 有 `.insn 4, 0x006b` |
| C4 target_pc_in_waveform | `pass` | cycle 4425..4431 的 rob_commit PC 信号观察到 0x80000200 |
| C5 trap_mepc_matches_target | `unknown` | 自检程序直接分支到 marker，不进入异常处理，未观察 trap CSR 更新（对本案不适用） |
| C6 reported_actual_matches_waveform | `pass` | issue 报告的 DTE 关闭后 raw reg_SDT=1、可见 SDT=0、wAliasSstatus_wen=1、w_wen=0、alias wdata=0x200000002 与 cycle 4352/4353/4394/4395 波形逐项一致 |
| C7 uart_matches_run_result | `unknown` | 程序无 UART RESULT 行；通过执行到 marker 由 emulator 给出 HIT GOOD TRAP，无 UART 文本可比对 |

### 未验证项

- C5 trap_mepc_matches_target：本次程序不触发异常，不涉及 trap CSR。
- C7 uart_matches_run_result：无 UART RESULT 输出。
- 本次运行使用 `--no-diff` 自检模式，未在同一波形运行中做 NEMU/Spike 逐指令对照；NEMU 参考实现同样保留 SDT 状态，不适合作为本 bug 判据。
- issue 给出的波长时间 6,026,000 ps 对应原运行时间轴；本次运行时间轴不同，因此按信号值与事件序列比对，不比较绝对时间戳。
- 完整波形在报告完成后清理，仅保留派生关键窗口、事件文本与记录元数据。

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 手动深度复核使用 `wavekit` 0.8.3 读取 `run/wave_full/dte-sdt-sie-selfcheck.vcd` 的 cycle 4250..4431 窗口及额外 CSR 探针；结论基于上述可复查事件，不外推到未观察信号。
