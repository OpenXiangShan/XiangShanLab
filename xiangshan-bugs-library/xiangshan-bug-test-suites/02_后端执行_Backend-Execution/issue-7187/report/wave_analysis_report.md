# #7187 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形，按 `TOP.clock` 上升沿采样。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`0x80000042`
- 时钟/采样沿：`TOP.clock` / `posedge`
- 关键窗口波形：`run/wave/vset_rd_window.vcd`（cycles `1335..1579`，44685 bytes，SHA256 `11691de9f608e984c431019de6d5dda65271b2b476721f420f7afcb658da3d68`）
- 完整波形：`run/wave_full/vset_rd-nemu.vcd`（286596907 bytes，SHA256 `c8a505b117454b81fa7d2adf223dbbce3c0650bfc9546c19500f6169a0f85400`；用于分析，分析/报告完成后清理并保留路径、字节数、SHA256、complete 与清理元数据，不进入 deliver）
- 反汇编指令：`vsetvl	s1,sp,a7`

## 覆盖范围

- 程序：vset_rd.bin
- 时间窗口：cycles `1335..1579`，time `2670..3158`
- 已读取信号数：81（含 8 路 PC、CSR/HCSR、UART、ROB DiffInstrCommit lane0-2 写回字段与 io_commits_info lane0-1）

## 未覆盖 / 未验证项

- 仅覆盖当前选中程序
- 自动脚本原始核对只读取有限的 PC/CSR/UART 信号；本报告补充了人工 wavekit 采样（DiffInstrCommit 与 ROB io_commits_info），未在波形内直接探测译码/重命名内部 uop 通道
- 关键窗口为选定信号的派生 VCD；完整波形位于 run/wave_full/，分析/报告完成后清理并保留元数据，不随 deliver 交付

## 关键事件

### W1 目标 PC 0x80000042 在波形中被观察到

- `cycle=1485` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000042`（stage=rob_commit match=exact）
- `cycle=1486` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000042`（stage=rob_commit match=exact）
- `cycle=1487` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000042`（stage=rob_commit match=exact）
- `cycle=1488` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000042`（stage=rob_commit match=exact）
- `cycle=1489` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000042`（stage=rob_commit match=exact）
- `cycle=1490` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000042`（stage=rob_commit match=exact）
- `cycle=1491` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000042`（stage=rob_commit match=exact）
- `cycle=1492` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` = `0x80000042`（stage=rob_commit match=exact）
- `cycle=1493` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000042`（stage=rob_commit match=exact）
- `cycle=1494` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000042`（stage=rob_commit match=exact）
- `cycle=1495` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000042`（stage=rob_commit match=exact）
- `cycle=1496` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_7_debug_pc[49:0]` = `0x80000042`（stage=rob_commit match=exact）

### W4 目标 PC 与反汇编指令对应

- `cycle=1485` `disasm` = `811174d7`（vsetvl	s1,sp,a7）

### W5 目标 vsetvl(0x80000042) 的 DiffInstrCommit 记录为 rfwen=0/wdest=0x00，与 issue 的 wen 0/dst 00 一致，且 ROB 提交信息呈现 uop0 字段

- `cycle=1492` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.difftest_commit_valid` = `1`（lane0 valid=1 skip=0 rfwen=0 wdest=0x00 wpdest=0x01 pc=0x80000042 instr=0x811174d7 robIdx=0x10 index=0）
- `cycle=1492` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_isVset` = `1`（ROB lane0 isVset=1 rfWen=0 basicDebug_ldest=0 basicDebug_pdest=1 basicDebug_vd=9 debug_fuType=0x20000000（cycles 1485..1492））
- `cycle=1492` `run/runs/vset_rd-nemu/emu.log:26` = `wen 0 dst 00`（[16] commit pc 0000000080000042 inst 811174d7 wen 0 dst 00 data 5555aaaa5555b000 idx 010）
- `cycle=1492` `case/programs/disasm/vset_rd.disasm` = `811174d7`（80000042: 811174d7 vsetvl s1,sp,a7（rd=x9））

### W6 目标 vsetvl 后随读回 addi x20,x9,0 正常以 rfwen=1/wdest=0x14 提交，证明架构寄存器写入发生而仅 DiffInstrCommit 记录漏报

- `cycle=1505` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.difftest_commit_valid` = `1`（lane0 valid=1 skip=0 rfwen=1 wdest=0x14 wpdest=0x15 pc=0x80000046 instr=0x00048a13 robIdx=0x11 index=0）
- `cycle=1505` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_rfWen` = `1`（ROB lane0 isVset=0 rfWen=1 basicDebug_ldest=20 basicDebug_pdest=21 debug_fuType=0x40）
- `cycle=1505` `run/runs/vset_rd-nemu/emu.log:27` = `wen 1 dst 20 data 0000000000000004`（[17] commit pc 0000000080000046 inst 00048a13 wen 1 dst 20 data 0000000000000004 idx 011）

### W7 对照 vsetvli(0x80000062) 的 DiffInstrCommit 记录保留 rfwen=1/wdest=0x09，且与紧随读回共享物理目的 p29

- `cycle=1514` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.difftest_commit_1_valid` = `1`（lane1 valid=1 skip=0 rfwen=1 wdest=0x09 wpdest=0x1d pc=0x80000062 instr=0x0d0174d7 robIdx=0x15 index=1）
- `cycle=1514` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_1_isVset` = `1`（ROB lane1 isVset=1 rfWen=1 basicDebug_ldest=9 basicDebug_pdest=29 basicDebug_vd=9 debug_fuType=0x10000000）
- `cycle=1514` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.difftest_commit_2_wdest[7:0]` = `0x14`（lane2 readback addi @0x80000066 valid=1 rfwen=1 wdest=0x14 wpdest=0x1d instr=0x00048a13 robIdx=0x16；与 vsetvli 共享 p29（move elimination 别名））
- `cycle=1514` `run/runs/vset_rd-nemu/emu.log:31` = `wen 1 dst 09 data 0000000000000004`（[21] commit pc 0000000080000062 inst 0d0174d7 wen 1 dst 09 data 0000000000000004 idx 015）

### W8 另外两次 vsetvl(0x80000082/0x800000a2) 同样为 rfwen=0/wdest=0x00，而读回提交为 rfwen=1/wdest=0x14，程序最终正常 HIT GOOD TRAP

- `cycle=1525` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.difftest_commit_valid` = `1`（lane0 vsetvl 0x80000082 valid=1 rfwen=0 wdest=0x00 wpdest=0x03 pc=0x80000082 instr=0x811074d7 robIdx=0x1b）
- `cycle=1538` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.difftest_commit_valid` = `1`（lane0 readback 0x80000086 valid=1 rfwen=1 wdest=0x14 wpdest=0x25 pc=0x80000086 instr=0x00048a13 robIdx=0x1c）
- `cycle=1555` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.difftest_commit_valid` = `1`（lane0 vsetvl 0x800000a2 valid=1 rfwen=0 wdest=0x00 wpdest=0x04 pc=0x800000a2 instr=0x812174d7 robIdx=0x20）
- `cycle=1568` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.difftest_commit_valid` = `1`（lane0 readback 0x800000a6 valid=1 rfwen=1 wdest=0x14 wpdest=0x2d pc=0x800000a6 instr=0x00048a13 robIdx=0x21）
- `cycle=1576` `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.difftest_commit_valid` = `1`（lane0 ebreak 0x800000aa valid=1 rfwen=0 wdest=0x00 pc=0x800000aa instr=0x0005006b robIdx=0x22；run 结束 HIT GOOD TRAP）

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| C2 target_pc_resolved | `pass` | 目标 PC 0x80000042 来源：cli:--target-pc |
| C3 target_pc_in_disasm | `pass` | 反汇编 case/programs/disasm/vset_rd.disasm: 80000042:	811174d7          	vsetvl	s1,sp,a7 |
| C4 target_pc_in_waveform | `pass` | 在 25 个波形事件中观察到目标 PC |
| C5 trap_mepc_matches_target | `unknown` | 程序无 trap，按设计在 0x800000aa ebreak 处 HIT GOOD TRAP；波形中未观察到 trap CSR 更新（mcause/scause/vscause 与 mepc/sepc/vsepc/mtval/stval 等） |
| C6 reported_actual_matches_waveform | `pass` | 目标 vsetvl(0x80000042) 在 cycle 1492 的 DiffInstrCommit 记录为 rfwen=0/wdest=0x00/wpdest=0x01，ROB 提交信息为 isVset=1/rfWen=0/ldest=0/pdest=1/vd=9，与 issue 的 wen 0/dst 00 一致；紧随读回 addi(0x80000046) 以 rfwen=1/wdest=0x14 提交，且对照 vsetvli(0x80000062) 为 rfwen=1/wdest=0x09，证明缺陷是 vsetvl 提交记录丢失写字段而非架构寄存器未写 |
| C7 uart_matches_run_result | `unknown` | 无自检 RESULT 行或波形 UART 信号不可用 |

### 未验证项

- C5 trap_mepc_matches_target: 程序无 trap，按设计在 0x800000aa ebreak 处 HIT GOOD TRAP；未观察到 trap CSR 更新
- C7 uart_matches_run_result: 无自检 RESULT 行或波形 UART 信号不可用
- 波形直接采样提交级 DiffInstrCommit 与 ROB 提交信息；译码/ROB 内部 uop0/uop1 字段来源由 ab00d4358 的 DecodeUnitComp.scala:340-353、RobBundles.scala:149,159-160、Rob.scala:1558-1570 及修复提交 609d04c716 交叉核对，未在波形内单列内部 uop 信号

## RTL 机制核对

`ab00d4358062c21b334d02e8df73a0a0c8ddd766` 中 `DecodeUnitComp.scala:340-353` 对 `vsetvl` 交换两个 uop：uop0 为 `fuType=vsetiwf`、`ldest=Vl_IDX`、`rfWen=false`、`vlWen=true`，uop1 为 `fuType=vsetiwi`、`ldest=dest`、`rfWen=true`、`vlWen=false`。ROB 只在入队时锁存 `firstUop` 的 `ldest`/`rfWen` 等字段（`RobBundles.scala:149,159-160`、`Rob.scala:195,202`），而 `Rob.scala:1558-1570` 使用 ROB 表项中的 `rfWen`、`ldest` 组成 `difftest.rfwen`/`wdest`（并由 `basicDebug.vd` 处理向量目的）。因此波形 cycle 1492 的 `rfwen=0 wdest=0` 正是 uop0 字段泄漏到 `DiffInstrCommit` 的结果；修复提交 `609d04c7162de02e2d9044e4db215bcd44cc8a51` 在 ROB 中追踪 in-flight 的 vset `rfWen/ldest!=0` uop1 目的并在提交时覆盖 `difftest.rfwen/wpdest/wdest`，与波形证据一致。

- 目标 vsetvl `0x80000042`：cycle 1492 lane0 `valid=1 rfwen=0 wdest=0x00 wpdest=0x01 robIdx=0x10`；ROB lane0 cycles 1485..1492 `isVset=1 rfWen=0 ldest=0 pdest=1 vd=9 fuType=0x20000000`
- 架构写回证据：cycle 1505 lane0 读回 `addi x20,x9,0 @0x80000046` `rfwen=1 wdest=0x14 wpdest=0x15 robIdx=0x11`，提交日志 `emu.log:27` 数据为 `4`；后续两次 vsetvl 及其读回同样呈现 `rfwen=0/wdest=0` 与 `rfwen=1/wdest=0x14`
- 对照 `vsetvli 0x80000062`：cycle 1514 lane1 `rfwen=1 wdest=0x09 wpdest=0x1d robIdx=0x15`，同周期 lane2 读回 `addi x20,x9,0 @0x80000066` `rfwen=1 wdest=0x14 wpdest=0x1d`，两者共享物理目的 p29，证明 vsetvli 的提交记录与架构写回一致
- 运行在 `0x800000aa` 的 ebreak 正常结束并输出 `HIT GOOD TRAP`，`diffs=[]`，说明缺陷仅在 `DiffInstrCommit` 提交记录字段而非架构状态/参考模型比较

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于波形分析；分析/报告完成后自动删除以节省空间，仅保留路径、字节数、SHA256、complete、`purged`/`purged_at`/`purge_reason` 元数据，完整波形不进入交付包。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与文本事件摘录，随 deliver 交付。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 FST/VCD 直接裁剪。

## 备注

- deep trace 使用 wavekit 0.8.3 直接读取完整 VCD 的原始信号变化并按 TOP.clock 上升沿采样；关键窗口包含 81 个信号（PC/CSR/UART 以及 ROB DiffInstrCommit lane0-2、io_commits_info lane0-1），覆盖 cycle 1335..1579。
