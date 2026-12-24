# #5792 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。自动检查 C1–C7 与人工微架构复核共同得出 bug 一致性判定。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x8000029c`（反汇编 `ld s1,0(a2)`）
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/repro_window.vcd`（cycles `8880..8980`）
- 完整波形：`run/wave_full/repro-selfcheck.vcd`（用于分析；分析/报告完成后清理完整波形并保留路径、字节数、SHA256、complete 与清理元数据；不进入 deliver）
- 核心触发周期：**cycle 8896**（wavekit 周期编号，对应日志 cycleCnt 约 8842；日志 cycleCnt=9612 与波形终止周期约 9666 存在约 54 周期偏移）

## 覆盖范围

- 程序：`case/programs/bin/repro.bin`
- 时间窗口：cycles `8880..8980`，time `17760..17960`
- 已读取信号数：105（含自动搜索的 PC/CSR/UART 信号与手动附加的 `memBlock` 内部信号）
- 关键模块路径前缀：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.`

## 未覆盖 / 未验证项

- 仅覆盖当前程序与 RTL commit 89261767d3 / DefaultConfig / 1 core。
- C5 `trap_mepc_matches_target` 为 `unknown`：程序在 S-mode 执行 `ecall` 后进入 M-mode `trap_entry` 打印 `RESULT: PASS`，该 trap 的 `mepc=0x800002ac` 是 ecall 地址而非目标 PC 0x8000029c；issue 为内部流水线契约缺陷，不声称 trap 对应目标 PC。
- C6 `reported_actual_matches_waveform` 为 `unknown`：issue 文本没有可直接映射到 CSR 的 RTL 实际值；实际证据来自微架构信号（见 W5–W8）。
- 波形的 `uop_pc` 字段呈现与反汇编不一致的异常取值，本报告不引用该字段；目标指令由反汇编地址 0x8000029c 结合 `robIdx=68`、`vaddr=0x40400000`、`paddr=0x88000000` 及信号时序交叉确认。
- issue 原附件 `test_MemBlock_replay.py` 中的 `sq_datainvalid_matchinvalid_nuke` 场景组合未逐信号重放；本包以别名虚拟页构造了同一 `matchInvalid` 与非零 replay cause 同周期机制。
- 关键窗口为选定信号的派生 VCD；完整波形位于 `run/wave_full/`，分析/报告完成后清理并保留元数据，不随 deliver 交付。

## 关键事件

### W1 目标 PC 0x8000029c 在波形中被观察到

- 自动扫描在 36 个波形事件中命中 `0x8000029c`，包括 `rename`、`dispatch` 与 `rob_commit` 等阶段（见 `report/wave_analysis.json` W1 的完整事件列表）。
- target_pc 解析：`report/wave_analysis.json` 中 `target_pc=0x8000029c`，反汇编对应 `00063483  ld s1,0(a2)`（`case/programs/disasm/repro.disasm`）。
- 说明：`ibuffer` 的 halfword 匹配事件取值 `0x4000014e` 属于半字对齐匹配噪声，反向/正向精确匹配事件均为 `0x8000029c`。

### W2 约在目标指令窗口内观察到 CSR 状态更新

- `cycle=8995`：`mcause=0x9, mepc=0x800002ac, mtvec=0x800002bc, privilegeMode=0x3, satp=0x8000000000080008`。
- 这是测试程序末尾 `ecall` 进入 `trap_entry` 打印 `RESULT: PASS` 的正常 trap 路径，与内部契约缺陷不矛盾。

### W3 波形 UART 输出与运行日志结果行一致性比对

- `cycle=9666`：`TOP.SimTop.difftest_uart_out = RESULT: PASS`，与 `run/runs/repro-selfcheck/emu.log` L8 一致。

### W4 目标 PC 与反汇编指令对应

- `case/programs/disasm/repro.disasm: 8000029c: 00063483 ld s1,0(a2)`。

### W5 cycle 8896：matchInvalid 回滚与 lqWriteValid 写回同周期并存，cause 保留并同周期入队 replay

关键证据（均来自同一次完整波形，位于关键窗口 cycles 8880..8980 内）：

- `inner_LoadUnit_0.s3.matchInvalid = 1`
- `inner_LoadUnit_0.s3.rollbackValid_probe = 1`
- `inner_LoadUnit_0.s3.io_rollback_valid = 1`，`io_rollback_bits_level = 1`，`io_rollback_bits_robIdx_value = 68`
- `inner_LoadUnit_0.s3.lqWriteValid = 1`
- `inner_LoadUnit_0.s3.io_pipeIn_valid = 1`，`io_pipeIn_bits_matchInvalid = 1`
- `inner_LoadUnit_0.s3.lqWriteCause_6 = 1`（C_DM）、`lqWriteCause_8 = 1`（C_BC）
- `inner_LoadUnit_0.s3.lqWriteCauseOH_enc = 0x40`（PriorityEncoderOH 选中 bit 6）
- `inner_LoadUnit_0.s3.io_lqWrite_bits_rep_info_cause_6 = 1`
- `inner_LoadUnit_0.s3.io_lqWrite_bits_isLoadReplay = 1`
- `inner_LoadUnit_0.s3.io_lqWrite_bits_uop_robIdx_value = 68`
- `inner_LoadUnit_0.s3.io_lqWrite_bits_vaddr = 0x40400000`，`io_lqWrite_bits_paddr = 0x88000000`
- `inner_lsq.loadQueue.loadQueueReplay.io_enq_0_valid = 1`，`needEnqueue_0 = 1`，`enqIndex = 3`
- `loadQueueReplay.io_enq_0_bits_uop_robIdx_value = 68`，`io_enq_0_bits_vaddr = 0x40400000`，`io_enq_0_bits_rep_info_cause_6 = 1`
- 同周期 `inner_LoadUnit_0.s3.io_redirect_valid = 0` 且 `loadQueueReplay.io_redirect_valid = 0`（redirect 尚未到达）

即：rollback 路径与携带非零 replay cause 的 LSQ/LRQ 条目在同一周期同时建立，违背单终态契约。

### W6 cycle 8895：StoreQueue forwardModule 返回 matchInvalid 且转发数据被 vaddr 掩码屏蔽

- `inner_lsq.storeQueue.forwardModule.io_query_0_s2Resp_valid = 1`
- `inner_lsq.storeQueue.forwardModule.io_query_0_s2Resp_bits_matchInvalid = 1`
- `inner_lsq.storeQueue.forwardModule.s2CanForward = 1`
- `inner_lsq.storeQueue.forwardModule.s2PaddrMatchVec = 1`（物理地址匹配）
- `inner_lsq.storeQueue.forwardModule.s2DataInValid = 1`
- `inner_lsq.storeQueue.forwardModule.s2SafeForward = 1`
- cycle 8896 时 `forwardModule` 相关响应保持，随后在 LoadUnit_0.s3 呈现上述 matchInvalid + replay cause 同周期。

### W7 对照：正常 replay 与仅 matchInvalid 情形

- cycle 8892（正常 replay，robIdx=33，vaddr=0x40000200，paddr=0x88000200）：
  - `matchInvalid = 0`、`rollbackValid_probe = 0`
  - `lqWriteValid = 1`、`lqWriteCause_6 = 1`、`lqWriteCause_8 = 1`、`lqWriteCauseOH_enc = 0x40`
  - `io_lqWrite_bits_rep_info_cause_6 = 1`、`isLoadReplay = 1`
  - `loadQueueReplay.io_enq_0_valid = 1`、`needEnqueue_0 = 1`、`enqIndex = 0`
  - 正常 replay 只有单一路径，无回滚并存。
- cycle 8956（LoadUnit_2 仅 matchInvalid 对照）：
  - `matchInvalid = 1`、`rollbackValid_probe = 1`、`lqWriteValid = 1`
  - 但 `lqWriteCause` 各位全 0（`lqWriteCauseOH_enc = 0`），无携带非零 cause 的 replay 条目
  - 支持触发条件需要 `matchInvalid` 与非零 replay cause 同周期。

### W8 redirect 延迟：回滚与 replay 并存窗口

- cycle 8897–8904：LoadUnit_0 `matchInvalid` 保持为 1，`lqWriteValid` 已为 0，rollback robIdx=68 保持；replay 入队已结束。
- cycle 8899：`loadQueueReplay.io_redirect_valid = 1`、`level = 1`、`robIdx = 68`；`LoadUnit_0.io_redirect_valid = 1`、`level = 1`、`robIdx = 68`。
- 即 rollback redirect 在 replay 入队（cycle 8896）之后 3 个周期才到达 LoadQueueReplay/LoadUnit_0，期间形成回滚与 replay 两条路径并存，随后被 flush 清除，这也是架构结果被掩盖为 `RESULT: PASS` 的原因。

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x8000029c 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/repro.disasm: 8000029c: 00063483 ld s1,0(a2) |
| C4 target_pc_in_waveform | `pass` | 在 36 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `unknown` | 波形中存在 CSR 更新，但未证明这些 trap 对应目标 PC；程序 ecall trap 的 mepc=0x800002ac 属正常结束路径 |
| C6 reported_actual_matches_waveform | `unknown` | issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为由 W5–W8 人工复核 |
| C7 uart_matches_run_result | `pass` | 波形 UART 输出包含运行日志结果行 `RESULT: PASS` |

人工复核未发现矛盾：cycle 8896 的 `matchInvalid` + `lqWriteValid` + 非零 `lqWriteCause` + 同周期 replay 入队与 issue 描述及修复提交 `0fc006cf` 的断言 `!(lqWriteValid && matchInvalid && lqWriteCause.asUInt.orR)` 完全一致。

### 未验证项

- C5 trap_mepc_matches_target: 波形中存在 CSR 更新，但未证明这些 trap 对应目标 PC
- C6 reported_actual_matches_waveform: issue/日志未给出可映射到 CSR 的 RTL 实际值；深层微架构行为需人工按 07 文档复核
- 自动脚本完成确定性核对；完整因果解释已由 W5–W8 人工复核补充。

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- 人工复核使用 wavekit 0.8.3 在完整波形上核对 cycle 8892、8895–8896、8897–8904、8899、8956 等周期；关键窗口保留 cycles 8880..8980 的 105 个信号。
- cycle 编号为 wavekit 采样周期；日志 cycleCnt=9612，波形终止周期约 9666（偏移约 54），两者通过 UART `RESULT: PASS` 与 GOOD TRAP 终止事件对应一致。
