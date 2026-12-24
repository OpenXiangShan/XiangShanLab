# #7310 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/vleff-stale-mtval2.bin-nemu/emu.log`（difftest `mtval2` right=`0x000000001000148e`、wrong=`0x0000000030000c8e`，`ABORT`）、`run/runs/vleff-stale-mtval2.bin-nodiff/emu.log`（UART `C=15 V=40001238 G=30000c8e L=10`，`HIT BAD TRAP`）、`run/runs/control-no-vleff.bin-nemu/emu.log`、`run/runs/control-no-vleff.bin-nodiff/emu.log`；RTL 证据 `src/main/scala/xiangshan/cache/mmu/TLB.scala:69,331-380,410-436`、`src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala:296-310` @ `f2145ad6dd`
- 核心判断：`ld` 在 `sd` 改写 VS 级 PTE 并执行 `sfence.vma` 之后访问 VA `0x40001238`，当前 VS 级映射给出的 GPA 为 `0x40005238`（G-stage 页错误，`mtval2` 应为 `0x40005238 >> 2 = 0x1000148e`）。RTL 在 M-mode guest-page fault 中写入的 `mtval2 = 0x30000c8e` 对应 `0xC0003238`，即 `sfence.vma` 之前旧 PTE 映射下的 GPA（也是此前 `vle8ff.v` 非零元素 fault 留下的 stale `resp_gpa_gvpn`），不是本次 faulting GPA；违反 §15.5.2 与 §15.4.4 的 mtval2 规范要求。

## 规范依据

- 手册版本：*The RISC-V Instruction Set Manual, Volume II: Privileged Architecture*，`v20260120`，`latest_verified`（2026-12-22 经 `/xs-riscv-manual` 核验为最新正式版）
- 补充手册：*The RISC-V Instruction Set Manual, Volume I: Unprivileged Architecture*，`v20260120`，`latest_verified`
- 官方入口：`https://docs.riscv.org/reference/isa/v20260120/`

### F1 Guest-page fault 的非零 `mtval2` 必须对应 `mtval` 中的精确虚拟地址（`violation`）

- 卷/章节：Volume II §15.5.2 Guest-Page Faults
- 页码：手册第 176 页 / PDF 第 183 页
- 规范原文：
  > On a guest-page fault, CSR mtval or stval is written with the faulting guest virtual address as usual, and mtval2 or htval is written either with zero or with the faulting guest physical address, shifted right by 2 bits.
  >
  > When a guest-page fault is not due to an implicit memory access for VS-stage address translation, a nonzero guest physical address written to mtval2/htval shall correspond to the exact virtual address written to mtval/stval.
- 规范要求：本次 `ld` 的 VS 级 PTE 有效，G-stage 翻译显式访问的 GPA 失败，不属于 VS 级页表隐式访存；因此若 `mtval2` 非零，必须对应 `mtval` 中精确虚拟地址 `0x40001238` 在当前页表下的 faulting GPA。
- 行为对比：`mtval=0x40001238`；按 `sd s2,0(s1)` 写入的新 PTE（`NEWG=0x40005000`）与 `sfence.vma`，该 VA 对应的 GPA 为 `0x40005238`，`mtval2` 应为 `0x40005238 >> 2 = 0x1000148e`。NEMU 参考（`run/runs/vleff-stale-mtval2.bin-nemu/emu.log`）给出 `right = 0x000000001000148e`，DUT 给出 `wrong = 0x0000000030000c8e`；`--no-diff` 运行 UART 输出 `C=0000000000000015 V=0000000040001238 G=0000000030000c8e L=0000000000000010`。`0x30000c8e << 2 = 0xC0003238` 是旧 PTE（`OLDG=0xC0003000`）下的 GPA，不是本次 faulting GPA。

### F2 `mtval2` 在 M-mode guest-page fault 时应为 faulting guest physical address（`violation`）

- 卷/章节：Volume II §15.4.4 Machine Second Trap Value (mtval2) Register
- 页码：手册第 173 页 / PDF 第 180 页
- 规范原文：
  > When a guest-page-fault trap is taken into M-mode, mtval2 is written with either zero or the guest physical address that faulted, shifted right by 2 bits.
  >
  > mtval2 is a WARL register that must be able to hold zero and may be capable of holding only an arbitrary subset of other 2-bit-shifted guest physical addresses, if any.
- 规范要求：M-mode 接收 guest-page fault 时，`mtval2` 只能写 0 或“实际 fault 的 guest physical address >> 2”。WARL 允许只支持部分 GPA 值，但实现当前已输出非零值，因此该非零值必须对应实际 faulting GPA（此处为 `0x40005238 >> 2 = 0x1000148e`）。
- 行为对比：DUT 输出 `0x30000c8e`（`0xC0003238 >> 2`），是 `vle8ff.v` 非零元素 fault 时 PTW 取回的旧 GPA（`TLB.scala:367-374` 写入的 `resp_gpa_gvpn=0xC0003`），在 `sfence.vma` 后仍被 `TLB.scala:410` 的 `Mux(p_hit, p_gvpn, resp_gpa_gvpn)` 复用；既非 0，也非本次 faulting GPA。

### F3 `sfence.vma` 后后续翻译不得使用旧页表映射的 GPA（`violation`）

- 卷/章节：Volume II §15.5.3 Memory-Management Fences（辅以 §12.2.1 Supervisor Memory-Management Fence Instruction）
- 页码：§15.5.3 手册第 176 页 / PDF 第 183 页；§12.2.1 手册第 127 页 / PDF 第 134 页
- 规范原文：
  > When V=1, the virtual-address argument to SFENCE.VMA is a guest virtual address within the current virtual machine, and the ASID argument is a VS-level ASID within the current virtual machine. ... The SFENCE.VMA instruction orders stores only to the VS-level address-translation structures with subsequent VS-stage translations for the same virtual machine, i.e., only when hgatp.VMID is the same as when the SFENCE.VMA executed.
  >
  > Executing an SFENCE.VMA instruction guarantees that any previous stores already visible to the current RISC-V hart are ordered before certain implicit references by subsequent instructions in that hart to the memory-management data structures. ... SFENCE.VMA is also used to invalidate entries in the address-translation cache associated with a hart
- 规范要求：程序在 VS 模式改写 `VSL0[1]` 为 `PTE(0x40005000, VLEAF)` 后执行 `sfence.vma`；后续 `ld` 的 VS-stage 翻译必须观察到新 PTE，其 guest physical address 为 `0x40005238`，不能再报告旧映射 `0xC0003000` 对应的 GPA。
- 行为对比：DUT 报告 `mtval2=0x30000c8e`（旧 GPA `0xC0003238`）。RTL 中 `flush_mmu`（`TLB.scala:69`）只参与 `refill`（`TLB.scala:267`）等路径，未清理 `need_gpa`/`resp_gpa_refill`/`resp_gpa_gvpn`/`need_gpa_vpn` 状态（`TLB.scala:331-380` 的清理条件不含 `flush_mmu`）；`VMergeBuffer.scala:296-310` 对 `entry.fof` 且 `vstart =/= 0` 只截断 `vl`，不产生异常/redirect，因此 vleff 非零元素 fault 留下的旧 GPA 状态跨 `sfence.vma` 存活，并被后续 `ld` 复用。

### F4 `vle8ff.v` 非零元素 fault 截断 `vl` 且不触发 trap 是规范行为（`compliant`）

- 卷/章节：Volume I §31.7.7 Unit-stride Fault-Only-First Loads
- 页码：手册第 308 页 / PDF 第 327 页
- 规范原文：
  > These instructions execute as a regular load except that they will only take a trap caused by a synchronous exception on element 0. If element 0 raises an exception, vl is not modified, and the trap is taken. If an element > 0 raises an exception, the corresponding trap is not taken, and the vector length vl is reduced to the index of the element that would have raised an exception.
- 规范要求：`vle8ff.v` 从 VA `0x40000ff0` 加载 32 字节，元素 0..15 位于 `0x40000ff0..0x40000fff`（有效映射），元素 16 起进入 `0x40001000`（G-stage fault），因此 `vl` 应被截断为 16 且不进入 trap。
- 行为对比：两次运行的 `vl` 均为 `0x10`（`L=0000000000000010`），与规范一致；该指令本身行为正确，问题在于其非零元素 fault 被吞掉后 TLB 中 `need_gpa` 状态未被清理。

### F5 异常原因编码 `mcause=21` 为 Load guest-page fault（`compliant`）

- 卷/章节：Volume II §15.2 Hypervisor and Virtual Supervisor CSRs（Table 中异常编码）
- 页码：手册第 155 页 / PDF 第 162 页
- 规范原文：
  > 21 Read-only 0 Load guest-page fault
- 规范要求：`ld` 触发 G-stage 翻译失败应报告 `mcause=21`。
- 行为对比：`--no-diff` UART 输出 `C=0000000000000015`（`0x15=21`），NEMU difftest 也在该指令 `0x8000014c`（`ld s11,0(s7)`）报告 `mtval2` 差异；原因编码正确。

## 行为对比

- Issue/架构期望：`sd` 更新 VS 级 PTE 并 `sfence.vma` 后，`ld` 于 `0x8000014c` 访问 VA `0x40001238` 触发 Load Guest Page Fault，`mcause=21`、`mtval=0x40001238`、`mtval2=0x1000148e`；程序 `a0=0` 输出 `HIT GOOD TRAP at pc=0x800002c4`。
- 实际 RTL 行为：同一次运行 `mcause=21`、`mtval=0x40001238`，但 `mtval2=0x30000c8e`；difftest 报 `mtval2 different ... right = 0x000000001000148e, wrong = 0x0000000030000c8e` 并 `Core 0: ABORT`（`instrCnt=74, cycleCnt=5,296`）；`--no-diff` 打印 `G=0000000030000c8e` 并以 `a0=1` 走 `HIT BAD TRAP at pc=0x800002d0`。
- 偏差与证据：`0x30000c8e << 2 = 0xC0003238` 与旧 PTE `OLDG=0xC0003000` 加页内偏移 `0x238` 完全吻合；`control-no-vleff.bin`（将 `vle8ff.v` 替换为 `nop`）在同一 EMU 上得到 `G=000000001000148e`、`L=0000000000000020`、`HIT GOOD TRAP at pc=0x800002c4`，说明缺少 vleff 非零元素 fault 时不会残留旧 GPA 状态。

## 判定与推理

- 为什么构成规范违背：§15.5.2 明确要求非隐式 VS-stage 访存引起的 guest-page fault 中，非零 `mtval2` 必须对应 `mtval` 中的精确 VA；§15.4.4 要求 `mtval2` 为 0 或实际 faulting GPA >> 2；§15.5.3/§12.2.1 要求 `sfence.vma` 后的 VS-stage 翻译观察到新页表。DUT 写入的 `0x30000c8e` 对应旧页表映射下的 GPA，三者均不满足。
- 是否属于实现定义、未规定、扩展或 draft 行为：`mtval2` 是 WARL，允许实现只支持部分 2-bit 移位 GPA 或写 0；但本实现写入了非零值，规范对非零值的“must correspond to faulting GPA”要求是 ratified 的（`shall`/`must`），不属于实现定义自由度。`mtval2` 的 WARL 限制只影响“能否写某些 GPA”，不能解释写入另一个地址的旧映射 GPA。
- 替代解释或反例：程序在 `ld` 前执行了 `sd` 与 `sfence.vma`，无自修改代码、无缺 `FENCE.I` 问题；`control-no-vleff` 对照证明页表、陷阱处理、UART 自检逻辑本身正确，且 NEMU 参考在同一程序同一指令上给出 `0x1000148e`，排除了程序/参考模型错误。

## 覆盖范围与未确认项

- 已核对章节：Volume II §15.4.4、§15.5.2、§15.5.3、§12.2.1、§15.2（异常编码）；Volume I §31.7.7。
- 未核对 / 待确认：未逐一核对 Ssdbltrap/Svinval 等扩展对 `mtval2`/TLB flush 的附加规定（本测试未启用这些扩展）；`mtinst` 的具体取值未在本次分析中作为判据（程序只读取 `mtval2`）。

## 参考

- Privileged Architecture v20260120：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=183`（§15.5.2，PDF 第 183 页）、`#page=180`（§15.4.4，PDF 第 180 页）、`#page=134`（§12.2.1，PDF 第 134 页）、`#page=162`（§15.2，PDF 第 162 页）
- Unprivileged Architecture v20260120：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=327`（§31.7.7，PDF 第 327 页）
- 包内证据：`run/runs/vleff-stale-mtval2.bin-nemu/emu.log`、`run/runs/vleff-stale-mtval2.bin-nodiff/emu.log`、`run/runs/control-no-vleff.bin-nemu/emu.log`、`run/runs/control-no-vleff.bin-nodiff/emu.log`、`case/programs/disasm/vleff-stale-mtval2.disasm`
- RTL 源码：`src/main/scala/xiangshan/cache/mmu/TLB.scala`、`src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala` @ `f2145ad6dd8cd2568711123c28ea5859ef1a60f6`
