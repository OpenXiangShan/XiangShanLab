# #6661 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`medium`
- 对应运行证据：`run/runs/t47-selfcheck/emu.log`、`run/runs/t49-selfcheck/emu.log`、`run/wave/text/t47_pte_g_stale_fault_events.txt`、`run/t47_pte_g_stale_fault.spike.log`、`run/t49_pte_g_cross_asid.spike.log`
- RTL 证据：`src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:1009,1118,1130`、`src/main/scala/xiangshan/cache/mmu/MMUBundle.scala:950-954`（commit `09453ff8f44e`）

## 规范依据

- 手册版本：RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release（https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf）
- 卷/章节：Volume II §12.2 Supervisor Instructions
- 页码：手册第 129 页 / PDF 第 136 页
- 规范原文：
  > This specification permits the caching of PTEs whose V (Valid) bit is clear. Operating systems must be written to cope with this possibility, but implementers are reminded that eagerly caching invalid PTEs will reduce performance by causing additional page faults.
- 规范要求：允许缓存 V=0 的 PTE；软件修改 PTE 后需通过 SFENCE.VMA 处理可能的旧缓存项。因此“缓存 V=0 fault”本身合规，问题在于该缓存项的 global 语义及其对失效/匹配规则的影响。

## 规范依据：V 位与 G 位

- 卷/章节：Volume II §12.3 Sv32: Page-Based 32-bit Virtual-Memory Systems；§12.4 Sv39: Page-Based 39-bit Virtual-Memory System
- 页码：§12.3 手册第 131 页 / PDF 第 138 页；§12.3 手册第 132 页 / PDF 第 139 页；§12.4 手册第 137 页 / PDF 第 144 页
- 规范原文：
  > The V bit indicates whether the PTE is valid; if it is 0, all other bits in the PTE are don’t-cares and may be used freely by software.
  >
  > The G bit designates a global mapping. Global mappings are those that exist in all address spaces. For non-leaf PTEs, the global setting implies that all mappings in the subsequent levels of the page table are global.
  >
  > The PTE format for Sv39 is shown in Figure 70. Bits 9-0 have the same meaning as for Sv32.
- 规范要求：Sv39 的 V/G 位语义与 Sv32 相同。当 V=0 时，PTE 无有效映射，G 等其余位为 don't-care，软件可自由使用；只有有效映射的 G 位才表示 global mapping，或由有效非叶 PTE 的 G 位向下继承。

## 规范依据：SFENCE.VMA 与缓存匹配

- 卷/章节：Volume II §12.2 Supervisor Instructions（SFENCE.VMA）；§12.3 Sv32 translation algorithm
- 页码：SFENCE.VMA 手册第 128 页 / PDF 第 135 页；translation cache matching 手册第 135 页 / PDF 第 142 页
- 规范原文：
  > If rs1=x0 and rs2≠x0, the fence orders all reads and writes made to any level of the page tables, but only for the address space identified by integer register rs2. Accesses to global mappings (see Section 12.3.1) are not ordered. The fence also invalidates all address-translation cache entries matching the address space identified by integer register rs2, except for entries containing global mappings.
  >
  > A cached ... address-translation cache may then satisfy subsequent step 2 reads if the ASID associated with the entry matches the ASID loaded in step 0 or if the entry is associated with a global mapping.
- 规范要求：只有真正包含 global mapping 的缓存项才可享受 ASID 限定 SFENCE.VMA 的豁免，并可跨 ASID 命中；非 global 项必须按 ASID 失效/匹配。

## 行为对比

- Issue/架构期望：两个工作负载的有效祖先 PTE 均为 G=0，目标叶 PTE 初始为 V=0,G=1（因 V=0，G 为软件自用位）。首次访问触发 page fault 后，t47 在修复 PTE 后执行 `sfence.vma x0, asid1`，t49 修复为非 global PTE 并切换到 ASID 2。Spike 对两程序均只发生 1 次 page fault 并读到 `0x5a`，输出 `RESULT: 01 5a`。
- 实际 RTL 行为：RTL 09453ff8f44e 对 `t47_pte_g_stale_fault.bin` 与 `t49_pte_g_cross_asid.bin` 均输出 `RESULT: 02 00`（两次 page fault、读到 0）。波形显示目标指令 `0x80000248: lbu s6,0(s7)` 首次触发 `mcause=0xd`（load page fault），`mepc=0x80000248`、`mtval=0x80200000`（cycle 2703）；之后重复 fault，UART 输出 `RESULT: 02 00`（cycle 7670）。
- 偏差与证据：
  - `PageTableCache.scala:1009` 在 l0 refill 时直接使用 `memPtes.map(_.perm.g).andR` 生成 `l0g`，未按 PTE 有效性筛选。
  - `PageTableCache.scala:1118` 的 ASID-qualified SFENCE.VMA 失效掩码排除 `l0g`；`PageTableCache.scala:1130` 的 address+ASID 路径同样排除 `l0g`。
  - `MMUBundle.scala:950-954` 用 `perm.get.g` 作为 `is_global`，并在 `asid_hit` 中对 global 项跳过 ASID 比较。
  - 因此 V=0 PTE 的原始 G 位把缓存 fault 错标为 global，导致 t47 的 ASID-qualified fence 不能清除它、t49 切换 ASID 后仍命中旧 fault。

## 判定与推理

- 为什么构成规范违背：规范明确 V=0 时其余 PTE 位为 don't-care，不再具备映射属性；G 位只在有效映射上表示 global mapping。RTL 却以 V=0 PTE 的 G 位赋予缓存 fault 全局语义，进而使其绕过 ASID 限定的 SFENCE.VMA 失效并被跨 ASID 复用，违背了 §12.2 的失效要求与 §12.3 的缓存匹配条件。
- 是否属于实现定义、未规定、扩展或 draft 行为：缓存 V=0 PTE 本身是规范明确允许的实现选择（F1 判 compliant）；但一旦缓存，规范仍以“entry containing global mappings / associated with a global mapping”作为失效豁免和跨 ASID 复用的条件。手册没有逐字规定缓存 invalid PTE 的内部标签格式，因此将 G=1 的 V=0 缓存 fault 解释为“global mapping”属于实现缺陷而非规范授权，置信度定为 medium。
- 替代解释或反例：若 V=0 PTE 的 G 位仍被视为架构可见的 global 标记，则 RTL 行为可解释为“软件错误地把 invalid PTE 标为 global”；但规范明确 V=0 时其他位均为 don't-care 且软件可自由使用，软件在 invalid PTE 中置 G=1 是合法用法，不能反过来约束 OS 的 ASID 隔离或 ASID 限定 fence。因此该替代解释不能成立。

## 覆盖范围与未确认项

- 已核对章节：§12.2 Supervisor Instructions、§12.3 Sv32（PTE 格式、translation algorithm）、§12.4 Sv39。
- 未核对 / 待确认：未运行 Sv32/Sv48/Sv57 变体；未验证其他缓存层级是否也存在同类 invalid-PTE-G 标签问题；规范未规定 cached invalid PTE 的内部表示细节。

## 参考

- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=135
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=136
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=138
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=139
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=142
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=144
- https://github.com/OpenXiangShan/XiangShan/issues/6661
- RTL commit `09453ff8f44e9d2b526e6149c60e1dc3f08c7192`: `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala`, `src/main/scala/xiangshan/cache/mmu/MMUBundle.scala`
