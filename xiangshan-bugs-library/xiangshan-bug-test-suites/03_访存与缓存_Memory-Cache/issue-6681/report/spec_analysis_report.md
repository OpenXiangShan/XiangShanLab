# #6681 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/gvma_addr_sel-nemu/emu.log:11-21,69,197-199`、`case/programs/disasm/gvma_addr_sel.disasm:67,87`、`run/wave/gvma_addr_sel_window.vcd`、`report/wave_analysis.json`
- RTL 证据：`src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:1215-1256`、`src/main/scala/xiangshan/backend/fu/Fence.scala:71-72`（commit `42f87803d10bc21bbc5df2807a2fc07db6c9dc89`）

## 规范依据

### 1. 地址 + VMID 限定的 `HFENCE.GVMA` 必须失效匹配的 G-stage 转换缓存项

- 手册版本：RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release（https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf）
- 卷/章节：Volume II §15.3.2 Hypervisor Memory-Management Fence Instructions
- 页码：§15.3.2 手册第 169-170 页 / PDF 第 176-177 页；下列 `HFENCE.GVMA` 正文位于手册第 170 页 / PDF 第 177 页
- 规范原文：
  > If operand rs1≠x0, it specifies a single guest physical address, shifted right by 2 bits, and if operand rs2≠x0, it specifies a single virtual machine identifier (VMID).
  >
  > HFENCE.GVMA need not flush the former cache, but it must flush entries from the latter cache that match the HFENCE.GVMA’s address and VMID arguments.
  >
  > For such implementations, any entry whose guest virtual address maps to a guest physical address that matches the HFENCE.GVMA’s address and VMID arguments must be flushed.
  >
  > Simpler implementations of HFENCE.GVMA can ignore the guest physical address in rs1 and the VMID value in rs2 and always perform a global fence for the guest-physical memory management of all virtual machines, or even a global fence for all memory-management data structures.
- 规范要求：当地址限定的 `HFENCE.GVMA` 以 `rs1≠x0` 指定 GPA>>2、以 `rs2≠x0` 指定 VMID 时，实现可以采取更宽的清除策略（按 VMID 全清或全局清除），但不能保留与该 GPA/VMID 匹配的 G-stage 转换缓存项；对合并缓存（GVA 直接映射到 SPA）而言，其映射目标 GPA 与该地址/VMID 匹配的条目同样必须被清除。

### 2. Sv39x4 G-stage 沿用 Sv39 的页表遍历算法

- 卷/章节：Volume II §15.5.1 Guest Physical Address Translation
- 页码：§15.5.1 手册第 174-175 页 / PDF 第 181-182 页；算法复用原文位于手册第 175 页 / PDF 第 182 页
- 规范原文：
  > The conversion of an Sv32x4, Sv39x4, Sv48x4, or Sv57x4 guest physical address is accomplished with the same algorithm used for Sv32, Sv39, Sv48, or Sv57, as presented in Virtual Address Translation Process, except that:
  > - hgatp substitutes for the usual satp;
  > - for the translation to begin, the effective privilege mode must be VS-mode or VU-mode;
  > - when checking the U bit, the current privilege mode is always taken to be U-mode; and
  > - guest-page-fault exceptions are raised instead of regular page-fault exceptions.
- 规范要求：Sv39x4 的 G-stage 转换不是另一套自由实现的算法，而是复用 Sv39 的 Virtual Address Translation Process。该算法的 step 2 会隐式读取根表与各中间层页表；当软件重定向根 non-leaf 后，后续遍历必须沿着当前根及其新下一级指针走，而不能继续使用旧的中间层指针。

### 3. step 2 的隐式页表读取可以缓存，但页表修改后必须由 fence 使相关缓存失效

- 卷/章节：Volume II §12.3 Sv32: Page-Based 32-bit Virtual-Memory Systems
- 页码：手册第 135 页 / PDF 第 142 页
- 规范原文：
  > The results of implicit address-translation reads in step 2 may be held in a read-only, incoherent address-translation cache but not shared with other harts. The address-translation cache may hold an arbitrary number of entries, including an arbitrary number of entries for the same address and ASID. Entries in the address-translation cache may then satisfy subsequent step 2 reads if the ASID associated with the entry matches the ASID loaded in step 0 or if the entry is associated with a global mapping. To ensure that implicit reads observe writes to the same memory locations, an SFENCE.VMA instruction must be executed after the writes to flush the relevant cached translations.
- 规范要求及适用关系：§12.3 说明 step 2 的隐式读取可以进入地址转换缓存并满足后续 step 2 读取，但软件写页表后必须由 fence 清除相关缓存，否则可能继续使用旧 PTE。§12.3 位于基础分页转换章节，因此文字中以 `SFENCE.VMA` 为例；§15.5.1 将同一转换算法复用于 G-stage，而 §15.3.2 明确给出了 G-stage 对应的 `HFENCE.GVMA` 失效要求。
- 补充佐证（非直接判定依据）：§12.2 Supervisor Instructions（手册第 129 页 / PDF 第 136 页）指出，软件修改 non-leaf PTE 时应执行 `SFENCE.VMA with rs1=x0`；这进一步表明 non-leaf 页表项及其缓存是否失效属于架构转换一致性问题。

## 行为对比

`gvma_addr_sel.bin` 在 `hgatp` 中配置 Sv39x4、VMID=1，并在 `onlyStage2` 模式下依次执行：

1. 首次访问目标 GPA，读到 `0x1111111111111111`。
2. 原地把叶 PTE 改为指向 `page_new`，执行地址限定的 `hfence.gvma a2,a1`（`a2=page_old>>2`、`a1=1`），随后读到 `0x2222222222222222`；该步 DUT 与 NEMU 一致。
3. 将根 non-leaf 改指向新表 `g_l1b/g_l0b/page_third`，再次执行相同的地址限定 `hfence.gvma a2,a1`，再执行 `0x800000d0: ld s2,0(a0)`。

| 项目 | 规范/NEMU 期望 | RTL 实际 | 证据 |
| --- | --- | --- | --- |
| 根 non-leaf 重定向后的目标地址 | 沿新根/新中间层遍历，得到 PPN `0x8000e`，读到 `0x3333333333333333` | 仍沿旧 L1/L2 non-leaf 遍历，得到 PPN `0x8000d`，读到 `0x2222222222222222` | `run/runs/gvma_addr_sel-nemu/emu.log:11-21` 显示 `REF ppn 0x8000e != DUT ppn 0x8000d`，`s2xlate=2 (onlyStage2)` |
| 目标加载提交值 | `s2 = 0x3333333333333333` | `0x800000d0` 提交 `dst 18 data 2222222222222222` | `run/runs/gvma_addr_sel-nemu/emu.log:69`；`case/programs/disasm/gvma_addr_sel.disasm:67` |
| difftest 结果 | 不应出现 mismatch，应继续运行到正常结束 | 在 `0x80000112` 报 `s2 different`，right=`0x3333333333333333`、wrong=`0x2222222222222222`，Core 0 ABORT | `run/runs/gvma_addr_sel-nemu/emu.log:197-199`；`case/programs/disasm/gvma_addr_sel.disasm:87` |

波形也直接确认：目标加载指令 `0x800000d0`（`0x00053903`，`ld s2,0(a0)`）在 cycle 9146 正式提交，其写回值来自 cycle 9145 ROB writeback port 22 与 `intRegFilePart0..3` 对物理寄存器 107 的写入，拼成 `0x2222222222222222`，与日志 L69 及 difftest 的 `wrong` 值完全一致（见 `report/wave_analysis.json` 与 `run/wave/gvma_addr_sel_window.vcd`）。

## 判定与推理

- 为什么构成规范违背：§15.3.2 要求地址 + VMID 匹配的 `HFENCE.GVMA` 清除匹配的 G-stage 转换缓存项；§15.5.1 明确 Sv39x4 使用 Sv39 的遍历算法；§12.3 说明 step 2 的隐式读取可以缓存并满足后续读取，但页表写入后必须由 fence 清除相关缓存。程序在第二次 fence 前后修改了根 non-leaf，并把 `rs1` 设为 `page_old>>2`、`rs2` 设为匹配的 VMID=1；DUT 仍保留旧的 L1/L2 non-leaf 缓存，导致后续遍历沿旧下一级指针读到旧页 `0x2222...`，直接违反匹配缓存项必须失效的要求。
- 源码因果链（RTL commit `42f87803d10bc21bbc5df2807a2fc07db6c9dc89`）：
  - `src/main/scala/xiangshan/backend/fu/Fence.scala:71-72`：`sfence.bits.rs1 := uop.data.imm(4, 0) === 0.U`、`sfence.bits.rs2 := uop.data.imm(9, 5) === 0.U`。因此 `bits.rs1`/`bits.rs2` 为高表示对应寄存器域为 `x0`，而 `rs1!=x0`、`rs2!=x0` 的地址 + VMID 限定路径进入 `otherwise` 分支。
  - `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:1215-1219`：`hfenceg_gvpn = (addr << 2)` 后只为 L0 计算 `l0hashVpn`、`l0vpnhit` 和 `l0flushMask`，没有为 L1/L2 non-leaf 生成对应的地址匹配/失效掩码。
  - `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:1221-1232`：`bits.rs1` 为高（`rs1=x0`）时，才根据 `rs2` 清除 `l0v/l1v/l2v/spv` 或按 VMID 清除。
  - `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:1233-1256`：`rs1!=x0` 的地址限定分支（包括 `rs2!=x0` 的匹配 VMID 子分支）只更新 `l0v` 与 `spv`，没有更新 `l1v`/`l2v`。因此 L1 TLB refill 仍命中旧 L1/L2 non-leaf 条目，沿旧页表链读到旧叶页。
- 是否属于实现定义或未规定行为：不是。§15.3.2 允许实现采取比地址 + VMID 精确匹配更宽的清除（例如按 VMID 全清或全局清除），但不允许保留匹配的缓存项；§15.5.1 明确复用了 Sv39 算法；§12.3 也明确要求页表写入后用 fence 使相关缓存失效。本实现“只清 l0v/spv、保留 l1v/l2v”的选择比规范要求更窄。
- 替代解释排除：程序来自 issue 原始附件，重建 BIN 与原附件逐字节一致；EMU commit `42f87803`、`DefaultConfig`、1 core 与附件 `ISSUE.md` 及构建日志一致；NEMU 在同一路径给出 `right=0x3333333333333333`。日志 L11-L21 的 REF/DUT PPN 差异与 RTL 分支缺失相互印证，排除了程序错误和配置不一致。

## 覆盖范围与未确认项

- 已核对章节：Volume II §15.3.2、§15.5.1、§12.3，并参考 §12.2 关于 non-leaf PTE 修改后执行 fence 的说明。
- 未核对 / 待确认：
  - 波形未直接观测 `PageTableCache` 的 `l1v`/`l2v` 内部寄存器；根因由 RTL 源码、日志 L11-L21 的 REF/DUT PPN 差异和目标指令提交值交叉确认，精确修复位置需 RTL owner 确认。
  - issue 记录的外部 Hunt Verilator EMU 与 NEMU 二进制哈希本地不可得；本次使用本地 verified 的 `42f87803` `DefaultConfig` 1-core trace-enabled EMU，以及给出 `right=0x3333333333333333` 的 bundled `ready-nemu.so`。
  - §15.3.2 没有逐字规定具体缓存层级或逐字使用 “non-leaf” 一词；本报告将 G-stage 中间层缓存纳入失效要求，是依据 §15.3.2 的匹配 GPA/VMID 失效规则、§15.5.1 对 Sv39x4 遍历算法（含 step 2 隐式读取）的复用，以及 §12.3 对隐式地址转换缓存与 fence 的规范说明。
  - 未运行完整 RISC-V 架构合规测试套件；仅运行 issue 原始附件程序并进行规范条款对照。

## 参考

- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=177
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=182
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=142
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=136
- https://github.com/OpenXiangShan/XiangShan/issues/6681
- RTL commit `42f87803d10bc21bbc5df2807a2fc07db6c9dc89`: `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala`, `src/main/scala/xiangshan/backend/fu/Fence.scala`
