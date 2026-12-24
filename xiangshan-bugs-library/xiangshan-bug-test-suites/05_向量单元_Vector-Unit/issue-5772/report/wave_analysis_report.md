# #5772 波形分析 · PASS

本分析使用 wavekit 0.8.3（VcdReader）解析并查询完整波形，按 `TOP.clock` 上升沿采样；分析完成后完整波形按策略清理，仅保留路径、字节数、SHA256、`complete` 与清理元数据。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80001064`
- 目标指令：`0x9f61b657` `vmv4r.v v12,v22`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 对应运行：`run/runs/vmv4r_illInstr-nemu/emu.log`（EMU sha256 `e3bdcb90f810511abfc53dd1d926fac1bad8c08a54f986f83b2b9a56b549bf33`，MinimalConfig，1 core）
- 关键窗口波形：`run/wave/vmv4r_illInstr-nemu_window.vcd`（cycles `1389..2041`，time `2778..4082`）
- 完整波形：`run/wave_full/vmv4r_illInstr-nemu.vcd`（373197908 bytes，sha256 `1e67bef49fffde7c3537470164910b37c043d1277d88989580c10fa09ef52089`，用于分析；分析/报告完成后清理完整波形并保留清理元数据；不进入 deliver）
- 进程结束：difftest 在 `0x80001064` 报 12 项不同后 `ABORT at pc = 0x8000022c`，`instrCnt=208`，`cycleCnt=1988`

## 覆盖范围

- 程序：`vmv4r_illInstr.bin`
- 时间窗口：cycles `1389..2041`，time `2778..4082`
- 已读取信号数：71（自动选择的 64 个 PC/CSR/UART 信号 + 分析期间从完整波形直接查询的 9 个 ROB 提交 lane 信号）
- 关键窗口 VCD 由完整波形中的 PC/CSR/UART 选定信号派生；ROB 提交 lane 信号（`io_commits_commitValid_0/1`、`io_commits_info_0_debug_pc/instr/ldest/realDestSize/fuType`、`io_commits_info_1_debug_pc/instr`）是分析期间对完整波形的直接查询，不在派生窗口 VCD 中。

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序
- 自动脚本只读取有限的 PC/CSR/UART 信号；完整流水线译码/执行内部信号未全部转储
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付
- `a2` 与 `v12–v15` 架构向量寄存器值未在波形信号中直接转储；difftest 日志记录其 diff，波形侧以 ROB 提交 `ldest=12`/`realDestSize=4` 与 CSR 状态佐证
- 无自检 `RESULT:` 行或波形 UART 输出，C7 保持 `unknown`

## 关键事件

### W1 目标 PC 0x80001064 在波形中被观察到

- `cycle=1551..1558`、`1597`、`1671`：IBuffer PC 信号收到 `0x40000832`（半字/低 32 位窗口匹配目标 PC）
- `cycle=1896` 起：`rename.io_out_*_bits_debug_pc[49:0] = 0x80001064`（精确匹配）
- `cycle=1903`、`1946..1952`：rename/dispatch 与 ROB commit 通道出现目标 PC；其中早期取指属于前一条 trap 之前的推测路径，真正的架构执行发生在 `mret` 之后

### W2 目标指令窗口内的 trap/CSR 状态更新

- `cycle=1539`：前序非法指令触发 trap，`mcause=0x2, mepc=0x80001024, mtval=0x300da073, privilegeMode=0x3, mstatus=0x8000040a001c6aa0`
- `cycle=1613`、`1682`、`1839`：后续多条非法指令依次触发 trap（`mepc=0x80001034/0x8000103c/0x80001054`），每次 handler 写 `mepc+4` 后 `mret`
- `cycle=1952`：`mcause=0x2, mepc=0x80001060, mtval=0xa6a12b77, privilegeMode=0x3, mstatus=0x8000040a001c6ea0`，对应上一条指令 `0x80001060: a6a12b77 vaesem.vs v22,v10`
- `cycle=2002`：CSR 仅 `mepc` 变化为 `0x80001064`，是 handler `0x80001004 addi a3,a3,4; 0x80001008 csrw mepc,a3` 跳过 `0x80001060` 的结果；`mtval` 仍为 `0xa6a12b77`，`mstatus/privilegeMode` 仍为 trap 入口状态
- `cycle=2013`：`0x8000100c: 30200073 mret` 后恢复 S 态，`mstatus=0x8000000a001c66a8`、`privilegeMode=0x1`，`mepc` 保持 `0x80001064`，`mtval` 保持 `0xa6a12b77`

### W4 目标 PC 与反汇编指令对应

- `cycle=1551` 起窗口内查询到 `disasm` 行 `80001064: 9f61b657 vmv4r.v v12,v22`
- 反汇编文件：`case/programs/disasm/vmv4r_illInstr.disasm`（`0x80001064` 行）

### W5 目标指令在 DUT 中正常提交并写入 v12–v15，未触发新的非法指令 trap

- `cycle=2037` ROB lane 0 提交：
  - `io_commits_info_0_debug_pc[49:0] = 0x80001064`
  - `io_commits_info_0_debug_instr[31:0] = 0x9f61b657`（`vmv4r.v v12,v22`）
  - `io_commits_info_0_debug_ldest[5:0] = 12`
  - `io_commits_info_0_realDestSize[6:0] = 4`（NREG=4，写入 `v12–v15`）
  - `io_commits_info_0_debug_fuType[35:0] = 0x02000000`
- `cycle=2037` ROB lane 1 同周期提交下一条 `0x80001068: 602d961b cpopw a2,s11`
- 从 `cycle=2013` 到 `cycle=2037` 没有新的 trap 入口：`mcause` 仍为 `0x2`，`mepc` 仍为 handler 写入的 `0x80001064`，`mtval` 仍为 `0xa6a12b77`（不是目标编码 `0x9f61b657`），`privilegeMode` 保持 `0x1`（S 态）
- 结论：DUT 将保留的错位寄存器编码 `vmv4r.v v12,v22` 正常提交并执行搬移，未产生目标指令的 illegal instruction exception。

### W6 波形 CSR 状态与 difftest 报告的 DUT 实际行为一致（自动 C6 漏检 mret 快照的人工修正）

- difftest 在 `pc=0x0080001064` 报告的 DUT 实际值：`mode wrong=1`、`mstatus wrong=0x8000000a001c66a8`、`mtval wrong=0xa6a12b77`
- 波形直接查询 `cycle=2013` 的 CSR 快照：`privilegeMode=0x1`、`mstatus=0x8000000a001c66a8`、`mtval=0xa6a12b77`，三项与日志完全一致
- 自动 C6 只遍历包含 `mcause/mepc/mtval` 变化的 trap 快照，而 `cycle=2013` 仅是 `mret` 引起的 `mstatus/privilegeMode` 变化，因此被自动逻辑漏检并误判为 `fail`；按 `07-wavekit-instruction-trace.md` 人工复核后修正为 `pass`
- 波形与日志、issue 描述一致：DUT 未在 `0x80001064` 触发 `mcause=2,mepc=0x80001064,mtval=0x9f61b657`（该状态由 NEMU 参考模型给出），而是在执行并提交目标指令后与参考模型分叉

## 根因与源码交叉验证（RTL commit fb0b7e3ea72c1882af20956686346f33374d81cd）

- `src/main/scala/xiangshan/backend/decode/VecDecoder.scala:359-362`：`VMV4R_V -> OPIVI(FuType.vmove, VmoveType.vmv4r, ..., UopSplitType.VEC_MVNR, src1 = SrcType.no)`
- `src/main/scala/xiangshan/backend/fu/FuType.scala:47,117-121,201`：`vmove` 定义在 `vecMove`，而 `isVArithMem = FuTypeOrR(fuType, vecArithOrMem)` 只覆盖 `vecArith ++ vecMem`，不包含 `vmove`
- `src/main/scala/xiangshan/backend/decode/VecExceptionGen.scala:53,158-164,240-262,299`：`vmwWholeInst` 包含 `VMV4R_V`，`vs2Emul/vdEmul` 已用 `NFtoLmul(inst.IMM5_OPIVI(2,0))` 算出 NREG=4 的 LMUL=4，`regNumIllegal = isVArithMem && (vs1NotAlign || vs2NotAlign || vdNotAlign)` 对 `vmv4r.v` 恒为 false，导致 `io.illegalInst` 中的寄存器对齐检查被屏蔽
- 波形提交证据（PC/指令/目标寄存器组大小/无新 trap）与上述源码机制一致；规范侧保留编码约束与 UNSPECIFIED 语义见 `report/spec_analysis_report.md`

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x80001064 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 `case/programs/disasm/vmv4r_illInstr.disasm`: `80001064: 9f61b657 vmv4r.v v12,v22` |
| C4 target_pc_in_waveform | `pass` | 在 60 个 PC 波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `pass` | cycle 2002 观察到 mcause=0x2, mepc=0x80001064（handler 写 mepc+4；cycle 2013 mret 返回目标 PC，目标指令本身未触发新 trap） |
| C6 reported_actual_matches_waveform | `pass` | cycle 2013 mstatus=0x8000000a001c66a8、privilegeMode=0x1、mtval=0xa6a12b77 与 difftest DUT actual 一致；cycle 2037 lane0 提交目标指令；人工复核修正自动漏检 |
| C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 矛盾项

- 无。自动脚本原先对 C6 的 `fail` 来自观察集合只包含 trap 字段变化快照而漏掉 `mret` 的 mstatus/privilegeMode 变化快照；已补充完整波形直接查询证据并修正，未发现波形与 issue/日志之间的实际矛盾。

### 未验证项

- C7 uart_matches_run_result：无自检 RESULT 行或波形 UART 信号不可用
- `a2` 与 `v12–v15` 向量寄存器未在波形中直接转储，依据 difftest 日志与 ROB 提交 `ldest=12/realDestSize=4` 佐证
- 完整流水线译码/执行内部信号未全部转储，根因依据源码与提交/CSR 行为交叉验证

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD（`run/wave/vmv4r_illInstr-nemu_window.vcd`）与事件文本摘录（`run/wave/text/vmv4r_illInstr-nemu_events.txt`），以及 `run/wave/wave_manifest.json`，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 无。
