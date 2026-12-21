# #6669 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/xs_ppn_high_seq_g-nemu/emu.log`、`case/programs/disasm/xs_ppn_high_seq_g.disasm:141`、`run/wave/xs_ppn_high_seq_g-nemu_window.vcd`、`report/wave_analysis.json`
- RTL 证据：`src/main/scala/xiangshan/cache/mmu/MMUBundle.scala:851-852,1031-1044,1066-1092`、`PageTableCache.scala:769-809,837-843,989-1009`、`L2TLB.scala:916-983`、`MMUConst.scala:144-172`（commit `09453ff8f44e`）

## 规范依据

### 1. Sv39 不得忽略高位 PPN

- 手册版本：RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release（https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf）
- 卷/章节：Volume II §12.4.1 Addressing and Memory Protection；§12.4 Sv39: Page-Based 39-bit Virtual-Memory System
- 页码：手册第 136 页 / PDF 第 143 页
- 规范原文：
  > The algorithm does not admit the possibility of ignoring high-order PPN bits for implementations with narrower physical addresses.
- 规范要求：即使实现的物理地址宽度窄于 Sv39 PTE 的 44 位 PPN 字段，也不允许直接忽略高位 PPN 并截断到别名物理地址。§12.4.1 同时说明 Sv39 将 27 位 VPN 经三级页表翻译为 44 位 PPN。

### 2. 翻译成功的物理地址由 PTE PPN 直接组成

- 卷/章节：Volume II §12.3.2 Virtual Address Translation Process（Sv39 由 §12.4 规定沿用该算法，仅 LEVELS=3、PTESIZE=8）
- 页码：§12.3.2 手册第 134 页 / PDF 第 141 页；§12.4 手册第 137 页 / PDF 第 144 页
- 规范原文（伪代码 step 10）：
  > 10. The translation is successful. The translated physical address is given as follows:
  > ⚫ pa.pgoff = va.pgoff.
  > ⚫ If i>0, then this is a superpage translation and pa.ppn[i-1:0] = va.vpn[i-1:0].
  > ⚫ pa.ppn[LEVELS-1:i] = pte.ppn[LEVELS-1:i].
  >
  > The algorithm for virtual-to-physical address translation is the same as in Section 12.3.2, except LEVELS equals 3 and PTESIZE equals 8.
- 规范要求：成功翻译时物理页号必须包含 `pte.ppn[2:0]`（包括高位 PPN 位）；不能把有效 PTE 的 PPN 高位丢弃后生成另一个物理地址。

### 3. 物理内存属性违反对应 access fault

- 卷/章节：Volume II §3.6 Physical Memory Attributes；§3.1 Machine-Level CSRs Table 16（mcause）与 Table 17（Synchronous exception priority）
- 页码：§3.6 手册第 64 页 / PDF 第 71 页；Table 16 手册第 50 页 / PDF 第 57 页；Table 17 手册第 51 页 / PDF 第 58 页
- 规范原文：
  > Precisely trapped PMA violations manifest as instruction, load, or store access-fault exceptions, distinct from virtual-memory page-fault exceptions.
  >
  > During address translation for an explicit memory access: 13, 15, 5, 7 First encountered page fault or access fault
  >
  > When a virtual address is translated into a physical address, the address translation algorithm determines what specific exception may be raised.
- 表格值：Table 16 中 `mcause=5` 为 Load access fault，`mcause=7` 为 Store/AMO access fault，`mcause=12/13/15` 为 page fault。
- 规范要求：若 PTE 翻译得到的完整物理地址不落在可访问物理内存/PMA 范围内，访问应按对应访问类型触发 access fault（本 issue 为 load，`mcause=5`），而非 page fault，更不应静默截断后成功访问。

## 行为对比

- Issue/架构期望：Sv39 下 `l0[7]` 的叶 PTE `pte.val = 0x00100000200018cf` 的完整 PPN 为 `0x40000080006`（PTE bit 52 = PPN bit 42），物理地址为 `0x0040000080006000`，超出 XiangShan 的物理地址/PMA 范围。对 `0x40007000` 的 load 必须在 `0x8000213a` 触发 `mcause=5`、`mepc=0x8000213a`、`mtval=0x40007000`，与此前是否访问同 8-PTE 块中的其他 PTE 无关。
- 实际 RTL 行为：RTL 09453ff8f44e 运行 `xs_ppn_high_seq_g.bin` 时，先经 `l0[0..6]` 对同 8-PTE 块执行 load+store，随后 `l0[7]` 的访问未触发任何异常。difftest L1 TLB 检查给出 `DUT ppn=0x80006`、`REF ppn=0x40000080006`（差异恰为 `0x40000000000`）；目标 `0x8000213a: ld t4,0(a4)` 提交 `t4=0x1122334455667788`；NEMU 参考状态为 `mcause=5, mepc=0x8000213a, mtval=0x40007000`，而 RTL 为 `mcause=0, mepc=0x800020ec, mtval=0`。
- 波形证据：完整波形中目标 PC `0x8000213a` 在 cycle `8474..8566` 被 decode/rename 观察到；cycle `9670` 窗口内 CSR 快照为 `mcause=0x0, mepc=0x800020ec, mtval=0x0, mstatus=0xa00000080`，与 difftest 报告的 RTL 实际状态一致，未出现预期的 `mcause=5` trap。
- RTL 源码对照：
  - `MMUConst.scala:144-172`：DefaultConfig 下 `PAddrBits=53`、`ppnLen=41`，而 Sv39 完整 PTE PPN 为 44 位、`gvpnLen=38`。
  - `MMUBundle.scala:851-852`：`PteBundle.isAf() = !(ppn_high === 0.U) && perm.v`，首次遍历可识别高位 PPN 并标记 access fault。
  - `MMUBundle.scala:1031-1044,1066-1075,1086-1092`：L0 页表缓存 `PtwEntries` 将 PPN 存为 `UInt(gvpnLen.W)`（38 位），命中比较仅检查 tag/asid/vmid/vs，不保存 PPN 高位或 `ppn_af` 状态。
  - `PageTableCache.scala:837-843,989-1009`：L0 refill 一次缓存对齐的 8 个 PTE；`PageTableCache.scala:769-809` 的 L0 命中路径返回缓存中的截断 PPN 且 `af := false.B`。
  - `L2TLB.scala:916-952`：首次遍历合并路径保留 `pte_in.getPPN()(ptePPNLen-1, sectortlbwidth)` 并计算 `isAf = pte_in.isAf() && ... && !isPf`，说明高位 PPN 的 access-fault 语义在首轮遍历存在，但在 L0 页表缓存命中时丢失。

## 判定与推理

- 为什么构成规范违背：§12.4.1 明确禁止对更窄物理地址实现忽略高位 PPN；§12.3.2 step 10 与 §12.4 规定物理页号直接来自 `pte.ppn[LEVELS-1:i]`。RTL 在 L0 页表缓存中丢弃 PPN bit 42 并以截断后的 `0x80006` 访问物理内存，完成 load 并返回数据，直接违反上述规定；相关物理地址不在可访问物理内存/PMA 范围内，按 §3.6 与 Table 16/17 应触发 load access fault（`mcause=5`）。
- 是否属于实现定义、未规定、扩展或 draft 行为：截断高位 PPN 并不是实现定义选项——§12.4.1 用明确否定语句排除了该行为。手册没有单独逐字规定“PTE PPN 超出实现物理地址宽度时应抛 access fault 还是 page fault”的异常码细节，但结合 §3.6（精确捕获的 PMA 违规定义为 access fault）和 NEMU/Spike 参考行为，实际期望为 load access fault（`mcause=5`）。核心违规（使用截断物理地址而非 fault）不依赖该异常码细节。
- 替代解释或反例：可假设该 PTE 因高位 PPN 不可用而应视为无效/保留编码并触发 page fault；但 Sv39 PTE bits 60-54 才是保留位，PTE bit 52 属于 PPN 字段，且 §12.4.1 明确不允许忽略高位 PPN。因此“高位 PPN 被忽略”不能被解释为合法实现选择。程序与配置层面也已排除替代解释：ELF/BIN 重建逐字节一致，EMU commit/config/cores 精确匹配，NEMU 参考本身保留了完整 PPN。

## 覆盖范围与未确认项

- 已核对章节：Volume II §3.1 Table 16/17、§3.6 Physical Memory Attributes、§12.3.2 Virtual Address Translation Process、§12.4 Sv39、§12.4.1 Sv39 Addressing and Memory Protection。
- 未核对 / 待确认：
  - 手册未逐字规定窄物理地址实现遇到超出宽度的 PPN 时的具体异常码；本报告依据 §12.4.1 + §3.6 + §3.1 表 16/17 与 NEMU/Spike 行为判定为 load access fault。
  - 本次仅覆盖 Sv39、load 访问与 `xs_ppn_high_seq_g.bin`；store/instruction 与 VS-mode G-stage 变体属于 issue-6670，不在本次分析范围。
  - 未直接读取 L0 页表缓存内部信号；缓存命中路径为源码与行为一致推断，波形分析覆盖目标 PC 与 CSR 可观测状态。

## 参考

- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=141
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=143
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=144
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=71
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=57
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=58
- https://github.com/OpenXiangShan/XiangShan/issues/6669
- RTL commit `09453ff8f44e9d2b526e6149c60e1dc3f08c7192`: `src/main/scala/xiangshan/cache/mmu/MMUConst.scala`, `MMUBundle.scala`, `PageTableCache.scala`, `L2TLB.scala`
