# #6885 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`（置信度 `high`）。
- 核心判断：跨页取指在 `PC=0x80200000` 触发隐式 VS-stage PTE 读取的 instruction guest-page fault（cause=20）时，DUT 写出的 `mtval2/htval` 为 `0x2000fbf1`（对应 GPA `0x8003efc4`），而故障隐式 PTE 读取的真实 GPA 为 `0x8003f000`。规范要求 `mtval2/htval` 为 0 或故障 GPA 右移 2 位（`0x2000fc00`）；DUT 既未写 0，也未写正确的右移值，因此违反 §15.2.8、§15.4.4 与 §15.5.2。
- 对应运行证据：`run/runs/IGPFOFF01.elf-nemu/emu.log:193-197`、`run/runs/IGPFOFF06.elf-nemu/emu.log:193-197`、`run/wave/IGPFOFF01.elf-nemu_window.vcd`（cycle 6419）、`run/wave/IGPFOFF06.elf-nemu_window.vcd`（cycle 6453）、`report/wave_analysis_report.md` 的深层因果证据。
- RTL 依据（commit `1fd6f257469ba99a00004595c92a3e5d482e9619`）：`src/main/scala/xiangshan/frontend/icache/IPrefetch.scala:238-250`、`src/main/scala/xiangshan/backend/GPAMem.scala:29-35`、`src/main/scala/xiangshan/Parameters.scala:866-867`。

## 规范依据

手册版本：RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release（<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf>）。

### F1 guest-page fault 的 htval（§15.2.8）

- 卷/章节：Volume II §15.2.8 Hypervisor Trap Value (htval) Register。
- 页码：手册第 161 页 / PDF 第 168 页。
- 规范原文：
  > When a guest-page-fault trap is taken into HS-mode, htval is written with either zero or the guest physical address that faulted, shifted right by 2 bits. For other traps, htval is set to zero, but a future standard or extension may redefine htval’s setting for other traps.
  >
  > A guest-page fault may arise due to an implicit memory access during first-stage (VS-stage) address translation, in which case a guest physical address written to htval is that of the implicit memory access that faulted—for example, the address of a VS-level page table entry that could not be read.
- 规范要求：htval 可以写 0；若写非零值，则必须是故障 guest physical address 右移 2 位。隐式 VS-stage 访问引起的故障，该 guest physical address 必须是发生故障的隐式访问地址（如 VS-level PTE 地址）。

### F2 guest-page fault 的 mtval2（§15.4.4）

- 卷/章节：Volume II §15.4.4 Machine Second Trap Value (mtval2) Register。
- 页码：手册第 173 页 / PDF 第 180 页。
- 规范原文：
  > When a guest-page-fault trap is taken into M-mode, mtval2 is written with either zero or the guest physical address that faulted, shifted right by 2 bits. For other traps, mtval2 is set to zero, but a future standard or extension may redefine mtval2’s setting for other traps.
  >
  > If a guest-page fault is due to an implicit memory access during first-stage (VS-stage) address translation, a guest physical address written to mtval2 is that of the implicit memory access that faulted. Additional information is provided in CSR mtinst to disambiguate such situations.
- 规范要求：mtval2 可以写 0；若写非零值，则必须是故障 guest physical address 右移 2 位；隐式 VS-stage 访问时必须报告该隐式访问的地址。

### F3 guest-page fault 的组合报告规则（§15.5.2）

- 卷/章节：Volume II §15.5.2 Guest-Page Faults。
- 页码：手册第 176 页 / PDF 第 183 页。
- 规范原文：
  > On a guest-page fault, CSR mtval or stval is written with the faulting guest virtual address as usual, and mtval2 or htval is written either with zero or with the faulting guest physical address, shifted right by 2 bits. CSR mtinst or htinst may also be written with information about the faulting instruction or other reason for the access, as explained in Section 15.6.3.
  >
  > When an instruction fetch or a misaligned memory access straddles a page boundary, two different address translations are involved. When a guest-page fault occurs in such a circumstance, the faulting virtual address written to mtval/stval is the same as would be required for a regular page fault. Thus, the faulting virtual address may be a page-boundary address that is higher than the instruction’s original virtual address, if the byte at that page boundary is among the accessed bytes.
- 规范要求：跨页取指在页边界触发 guest-page fault 时，`mtval/stval` 写页边界虚拟地址，且 `mtval2/htval` 必须为 0 或故障 GPA 右移 2 位。

### F4 隐式 VS-stage 访问的 mtinst/htinst 编码（§15.6.3）

- 卷/章节：Volume II §15.6.3 Transformed Instruction or Pseudoinstruction for mtinst or htinst（Table 56 续至印刷页 186）。
- 页码：手册第 185 页 / PDF 第 192 页；Table 56 的 RV64 隐式读项位于手册第 186 页 / PDF 第 193 页。
- 规范原文：
  > For guest-page faults, the trap instruction register is written with a special pseudoinstruction value if: (a) the fault is caused by an implicit memory access for VS-stage address translation, and (b) a nonzero value (the faulting guest physical address) is written to mtval2 or htval. If both conditions are met, the value written to mtinst or htinst must be taken from Table 56; zero is not allowed.
  >
  > Table 56: 0x00003000 — 64-bit read for VS-stage address translation (RV64)
- 规范要求：隐式 VS-stage 访问且 `mtval2/htval` 非零时，`mtinst/htinst` 必须取 Table 56 的伪指令值；RV64 隐式读为 `0x3000`。

## 行为对比

- Issue/架构期望：两程序在 `PC=0x80200000` 跨页取指，触发 `cause=20` 的 instruction guest-page fault；`mepc/sepc=0x80200000`，`mtval/stval=0` 或 `0x80200000`；隐式 VS-stage PTE 读取的 GPA 为 `0x8003f000`，`mtval2/htval` 必须为 0 或 `0x8003f000 >> 2 = 0x2000fc00`，`mtinst/htinst` 为 `0x3000`。
- 实际 RTL 行为：
  - `run/runs/IGPFOFF01.elf-nemu/emu.log` L195-L197：M-route 在 `pc=0x008020000e` 报告 `mtval2 different`，`right=0x2000fc00`、`wrong=0x2000fbf1`，随后 `ABORT at pc = 0x8020000e`，`instrCnt=435`、`cycleCnt=6369`。
  - `run/runs/IGPFOFF06.elf-nemu/emu.log` L195-L197：HS-route 在相同 cursor PC 报告 `htval different`，`right=0x2000fc00`、`wrong=0x2000fbf1`，随后 `ABORT at pc = 0x8020000e`，`instrCnt=444`、`cycleCnt=6403`。
  - 关键窗口波形 `run/wave/IGPFOFF01.elf-nemu_window.vcd` cycle 6419：`mcause=0x14`、`mepc=0x80200000`、`mtval=0x80200000`、`mtval2=0x2000fbf1`、`mtinst=0x3000`，与日志的 M-route 值一致。
  - 关键窗口波形 `run/wave/IGPFOFF06.elf-nemu_window.vcd` cycle 6453：`scause=0x14`、`sepc=0x80200000`、`stval=0x80200000`、`htval=0x2000fbf1`、`htinst=0x3000`、`mepc=0x801ff000`，与日志的 HS-route 值一致。
- 深层波形成因（`report/wave_analysis_report.md`）：
  - run1 cycle 6404：IFU `f3_gpaddr=0x8003efc0`、`f3_isForVSnonLeafPTE=1`，向 GPAMem `waddr=0x10` 写入 `wdata_gpaddr=0x8003efc0`、`isForVSnonLeafPTE=1`；cycle 6405 起其他槽位写入正确的 `0x8003f000`。
  - run1 cycle 6414：GPAMem 以 `ftqPtr=0x10`、`ftqOffset=2` 读取；cycle 6415 `exceptionReadData_gpaddr=0x8003efc4`、`isForVSnonLeafPTE=1`，`ftqOffset_reg=2`。run2 的同一点位为 cycle 6449（`ftqPtr=0x11`），结果同样是 `0x8003efc4`。
  - 偏移链：`IPrefetch.scala@1fd6f257` L238-L250 对所有 gpf 执行 `s1_req_gpaddr_tmp(i) - (i << blockOffBits)`，未排除 `isForVSnonLeafPTE`；本配置 `blockOffBits=6`，故 `0x8003f000 - (1 << 6) = 0x8003efc0`。`GPAMem.scala@1fd6f257` L29-L35 统一做 `gpa = gpabase + Cat(ftqOffset, 0.U(instOffsetBits.W))`；`Parameters.scala@1fd6f257` L866-L867 给出 `instOffsetBits=1`，故 `0x8003efc0 + (2 << 1) = 0x8003efc4`，`0x8003efc4 >> 2 = 0x2000fbf1`。
- 偏差与证据：`cause=20`、`xepc=0x80200000`、`xtval=0x80200000` 与规范一致；`mtinst/htinst=0x3000` 也与 Table 56 一致，说明 DUT 自身把该异常识别为隐式 VS-stage 读。偏差集中在非零的 `mtval2/htval`：DUT 写出的 `0x2000fbf1` 解码为 `0x8003efc4`，而非隐式 PTE 读取地址 `0x8003f000` 的右移值 `0x2000fc00`。

## 判定与推理

- 为什么构成规范违背：§15.2.8 与 §15.4.4 明确允许写 0，但一旦写非零值，就必须是 faulting guest physical address 右移 2 位；隐式 VS-stage 访问的 faulting GPA 是该隐式访问的地址。DUT 写出的值是 `0x2000fbf1`，既不是 0，也不是 `0x8003f000 >> 2 = 0x2000fc00`，而是由内部指令取指偏移算术产生的 `0x8003efc4 >> 2`。因此该非零 `htval/mtval2` 值违反上述要求。
- 实现细节与规范边界：RISC-V 手册不规定 XiangShan 的 `IPrefetch/GPAMem` 结构、`ftqOffset`、`instOffsetBits`、`blockOffBits` 或 `isForVSnonLeafPTE` 等内部信号；这些只用于解释错误值的来源，不构成规范条文。规范规定的是架构可见的 `htval/mtval2` 值必须为 0 或故障 GPA 右移 2 位。由于 DUT 选择写非零值，就必须满足后一条件。
- 替代解释或反例：若 DUT 将 `mtval2/htval` 写为 0，按规范该次 guest-page fault 报告将是允许的；但当前实现写入了非零错误值，因此不能以“规范允许 0”为由视为合规。另一个可能的辩解是 `0x8003efc4` 是某个取指字节的 GPA；但 §15.2.8/§15.4.4 明确要求隐式 VS-stage 访问报告隐式访问本身的地址（即 PTE 读取地址），而不是叠加指令偏移后的地址。`mtinst/htinst=0x3000` 进一步确认该异常就是隐式 PTE 读。

## 覆盖范围与未确认项

- 已核对章节：Privileged v20260120 §15.2.8、§15.4.4、§15.5.2、§15.6.3 与 Table 56。
- 已核对证据：两条运行日志、关键窗口波形与事件文本、深层 GPAMem/IFU/Prefetcher 波形证据、`run/result.json`、`report/wave_analysis_report.md`、issue 期望/实际行为，以及对应 RTL 源码行号。
- 未核对 / 待确认：未修改 RTL 并重跑验证修复；未构建 PTW/页表遍历到 CSR 提交的完整逐周期因果链（PTW 宽窗口仅得到零散记录）；未覆盖其他页大小、虚拟内存模式、偏移或参考模型；未使用 Spike 交叉验证。

## 参考

- RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release
  - §15.2.8 Hypervisor Trap Value (htval) Register：手册第 161 页 / PDF 第 168 页，<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=168>
  - §15.4.4 Machine Second Trap Value (mtval2) Register：手册第 173 页 / PDF 第 180 页，<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=180>
  - §15.5.2 Guest-Page Faults：手册第 176 页 / PDF 第 183 页，<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=183>
  - §15.6.3 Transformed Instruction or Pseudoinstruction for mtinst or htinst：手册第 185 页 / PDF 第 192 页，<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=192>；Table 56 RV64 隐式读项：手册第 186 页 / PDF 第 193 页，<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=193>
- XiangShan issue #6885：<https://github.com/OpenXiangShan/XiangShan/issues/6885>
- XiangShan RTL `1fd6f257469ba99a00004595c92a3e5d482e9619`：
  - `src/main/scala/xiangshan/frontend/icache/IPrefetch.scala:238-250`
  - `src/main/scala/xiangshan/backend/GPAMem.scala:29-35`
  - `src/main/scala/xiangshan/Parameters.scala:866-867`
