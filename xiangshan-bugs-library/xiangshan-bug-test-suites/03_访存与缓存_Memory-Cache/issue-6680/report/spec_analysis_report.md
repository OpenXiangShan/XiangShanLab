# #6680 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/gvma_addr_sel-nemu/emu.log:11-21,69,197-199`、`case/programs/disasm/gvma_addr_sel.disasm:67,87`、`run/wave/gvma_addr_sel_window.vcd`、`report/wave_analysis.json`
- RTL 证据：`src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:1215-1256`、`src/main/scala/xiangshan/backend/fu/Fence.scala:71-72`（commit `42f87803d10bc21bbc5df2807a2fc07db6c9dc89`）
- issue 异常说明：issue-6680 的标题与评论附件指向 HLV.D 跨页问题（`xs-rt-017-hlv.zip`），但正文、程序 `SHAs` 与日志签名均描述地址限定的 `hfence.gvma` G-stage non-leaf 页表缓存未失效问题（与 open duplicate #6681 相同）。本分析针对正文与程序实际实录的 gvma 缺陷。

## 规范依据

### 1. 地址 + VMID 限定的 `HFENCE.GVMA` 必须失效匹配的 G-stage 转换缓存项

- 手册版本：RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release（https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf）
- 卷/章节：Volume II §15.3.2 Hypervisor Memory-Management Fence Instructions
- 页码：§15.3.2 正文位于手册第 170 页 / PDF 第 177 页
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
- 页码：§15.5.1 正文位于手册第 175 页 / PDF 第 182 页
- 规范原文：
  > The conversion of an Sv32x4, Sv39x4, Sv48x4, or Sv57x4 guest physical address is accomplished with the same algorithm used for Sv32, Sv39, Sv48, or Sv57, as presented in Virtual Address Translation Process, except that: hgatp substitutes for the usual satp; for the translation to begin, the effective privilege mode must be VS-mode or VU-mode; when checking the U bit, the current privilege mode is always taken to be U-mode; and guest-page-fault exceptions are raised instead of regular page-fault exceptions.
- 规范要求：Sv39x4 的 G-stage 转换复用 Sv39 的 Virtual Address Translation Process。该算法的 step 2 会隐式读取根表与各中间层页表；当软件重定向根 non-leaf 并执行匹配的 `HFENCE.GVMA` 后，后续遍历必须沿当前根及其新下一级指针前进，不能继续使用旧的中间层指针。

### 3. step 2 的隐式页表读取可以缓存，但页表修改后必须由 fence 使相关缓存失效

- 卷/章节：Volume II §12.3 Sv32: Page-Based 32-bit Virtual-Memory Systems
- 页码：手册第 135 页 / PDF 第 142 页
- 规范原文：
  > The results of implicit address-translation reads in step 2 may be held in a read-only, incoherent address-translation cache but not shared with other harts. ... Entries in the address-translation cache may then satisfy subsequent step 2 reads if the ASID associated with the entry matches the ASID loaded in step 0 or if the entry is associated with a global mapping. To ensure that implicit reads observe writes to the same memory locations, an SFENCE.VMA instruction must be executed after the writes to flush the relevant cached translations.
- 规范要求及适用关系：§12.3 说明 step 2 的隐式读取可以进入地址转换缓存并满足后续 step 2 读取，但软件写页表后必须由 fence 清除相关缓存，否则可能继续使用旧 PTE。§12.3 位于基础分页转换章节，文字中以 `SFENCE.VMA` 为例；§15.5.1 将同一转换算法复用于 G-stage，§15.3.2 明确给出了 G-stage 对应的 `HFENCE.GVMA` 失效要求。

## 行为对比

`gvma_addr_sel.bin` 在 `hgatp` 中配置 Sv39x4、VMID=1，并在 `onlyStage2` 模式下执行：

1. 首次访问目标 GPA，读到 `0x1111111111111111`。
2. 原地把叶 PTE 改为指向 `page_new`，执行地址限定的 `hfence.gvma a2,a1`（`a2=page_old>>2`、`a1=1`），随后读到 `0x2222222222222222`；该步 DUT 与 NEMU 一致。
3. 在 `retarget_root`（`case/programs/src/gvma_addr_sel.s:124-149`）中将根 non-leaf 改指向新表 `g_l1b/g_l0b/page_third`，再次执行相同的地址限定 `hfence.gvma a2,a1`，随后执行 `case/programs/src/gvma_addr_sel.s:55-62` 中的 `ld s2,0(a0)`（`0x800000d0`）。

| 项目 | 规范/NEMU 期望 | RTL 实际 | 证据 |
| --- | --- | --- | --- |
| 根 non-leaf 重定向后的目标地址 | 沿新根/新中间层遍历，得到 PPN `0x8000e`，读到 `0x3333333333333333` | 仍沿旧 L1/L2 non-leaf 遍历，得到 PPN `0x8000d`，读到 `0x2222222222222222` | `run/runs/gvma_addr_sel-nemu/emu.log:11-21` 显示 `s2xlate=2 (onlyStage2)`、`REF pte.val=0x200038df`/`ppn=0x8000e`、`DUT ppn=0x8000d`、`diff = 0x3` |
| 目标加载提交值 | `s2 = 0x3333333333333333` | `0x800000d0` 提交 `dst 18 data 2222222222222222` | `run/runs/gvma_addr_sel-nemu/emu.log:69`；`case/programs/disasm/gvma_addr_sel.disasm:67`；`report/wave_analysis.json` W1-W5 |
| difftest 结果 | 不应出现 mismatch，应继续运行到正常结束 | 在 `0x80000112` 报 `s2 different`，right=`0x3333333333333333`、wrong=`0x2222222222222222`，Core 0 ABORT | `run/runs/gvma_addr_sel-nemu/emu.log:197-199`；`case/programs/disasm/gvma_addr_sel.disasm:87` |

## 判定与推理

- **违反 §15.3.2**：地址 + VMID 限定的 `hfence.gvma` 本应使与 `GPA>>2` 及 `VMID=1` 匹配的 G-stage 缓存项失效。RTL `PageTableCache.scala:1215-1219` 仅按 `l0` VPN 计算哈希/清除掩码，`PageTableCache.scala:1233-1256` 在 `rs1!=x0` 分支只更新 `l0v/spv`，`l1v/l2v` 保持不变；`Fence.scala:71-72` 只是把 `rs1!=x0` 路径导向该地址限定分支。允许更宽清除，但保留匹配项本身不符合规范。
- **违反 §15.5.1**：Sv39x4 复用 Sv39 step-2 隐式读取流程；根 non-leaf 已更新且匹配 fence 已执行，后续遍历仍命中旧非叶缓存，说明 G-stage 翻译未反映当前页表。日志的 REF/DUT PPN 差异（`0x8000e` vs `0x8000d`）直接证明路径分歧。
- **与 §12.3 的缓存模型一致**：§12.3 允许缓存 step-2 隐式读取，但要求写页表后用 fence 清除相关项。该条款与 §15.3.2、§15.5.1 共同支持将匹配的 intermediate/non-leaf 缓存项纳入本 issue 的失效义务。
- **架构影响**：软件在更新 G-stage non-leaf 后执行了匹配的 `hfence.gvma`，但后续 VS/VU 访存仍通过旧页表完成翻译，导致读取陈旧映射、difftest 分叉并触发 ABORT。这是可观测的架构行为错误，而不是性能差异或测试程序自身问题。

## 覆盖范围与未确认项

- 波形未直接观测 `PageTableCache` 的 `l1v/l2v` 内部寄存器；缓存未失效的根因由 RTL 源码、日志 L11-L21 的 REF/DUT PPN 差异及目标指令提交值交叉确认，精确修复位置需 RTL owner 确认。
- issue 记录的外部 Hunt Verilator EMU 与 NEMU 二进制哈希本地不可得；本次使用本地 verified 的 `42f87803` DefaultConfig 1-core trace-enabled EMU，以及给出 `right=0x3333333333333333` 的 bundled `ready-nemu.so`（参考模型 commit `38f4687b` 为用户提供未独立验证）。
- §15.3.2 没有逐字规定具体缓存层级或逐字使用 "non-leaf" 一词；本报告依据 §15.3.2 的匹配 GPA/VMID 失效规则、§15.5.1 对 Sv39x4 遍历算法（含 step 2 隐式读取）的复用，以及 §12.3 对地址转换缓存与 fence 的说明作出判定。
- 未运行完整 RISC-V 架构合规测试套件；仅运行 issue 原始附件程序并进行规范条款对照。
- issue-6680 标题与评论附件 `xs-rt-017-hlv.zip` 指向 HLV.D 跨页问题，与正文 SHA256/日志签名不符（正文链接 `files/33189607` 已失效，同 SHA256 的 `xs-rt-018-gvma.zip` 从同批 issue-6681 附件恢复并记录在 `case/attachments/manifest.json`）；本报告针对正文实录的 gvma 缺陷。

## 参考

- [RISC-V Instruction Set Manual Volume II v20260120 PDF §15.3.2 (PDF p.177)](https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=177)
- [RISC-V Instruction Set Manual Volume II v20260120 PDF §15.5.1 (PDF p.182)](https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=182)
- [RISC-V Instruction Set Manual Volume II v20260120 PDF §12.3 (PDF p.142)](https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=142)
- [RISC-V Instruction Set Manual Volume II v20260120 PDF §12.2 (PDF p.136)](https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=136)
- [XiangShan issue #6680](https://github.com/OpenXiangShan/XiangShan/issues/6680)
- XiangShan commit `42f87803d10bc21bbc5df2807a2fc07db6c9dc89`: `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala`, `src/main/scala/xiangshan/backend/fu/Fence.scala`
