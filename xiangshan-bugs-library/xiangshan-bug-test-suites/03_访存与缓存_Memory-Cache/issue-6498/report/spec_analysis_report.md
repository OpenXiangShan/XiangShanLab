# #6498 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/misalign-canon-min-riscv64-xs.bin-nemu/emu.log`（`Mismatch for store commits` at PC `0x800003de`；`ABORT at pc = 0x80001f72`）、`case/attachments/misalign-canon-poc-results/run_nodiff.log`（T3 `traps=0 cause=0 tval=0`；T1 非 canonical 起始 `traps=1 cause=15 tval=4000000000`）、`report/wave_analysis_report.md` 与 `report/wave_analysis.json`（cycle 18803–18921 的 SMB/StoreUnit/DTLB/ROB/CSR 证据）
- 核心判断：Sv39 开启时，跨页 `sd` 的高半有效地址 `0x0000004000000000` 是非 canonical 地址，规范强制要求触发 page fault；RTL 在 misalign-buffer 流上因 `checkfullva=0` 跳过 prefault 检查，未触发异常并提交了该 store，因此构成规范违背。

## 规范依据

### F1：Sv39 canonical 地址检查与 page-fault 强制要求

- 手册版本：RISC-V Privileged Architecture, v20260120 Official Release
- URL：https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf
- 卷/章节：Volume II §12.4.1 Addressing and Memory Protection（Sv39）
- 页码：手册第 136 页 / PDF 第 143 页
- 规范原文：
  > Instruction fetch addresses and load and store effective addresses, which are 64 bits, must have bits 63–39 all equal to bit 38, or else a page-fault exception will occur.
- 规范要求：在 Sv39 地址翻译开启时，64-bit load/store 有效地址的 bits 63–39 必须全部等于 bit 38；否则必须触发 page-fault exception。对于 misaligned access，拆分后的每个访问部分分别形成有效地址并接受该检查。

### F2：Store/AMO page fault 的 cause 编码

- 手册版本：RISC-V Privileged Architecture, v20260120 Official Release
- 卷/章节：Volume II §12.1.8 Supervisor Cause (scause) Register；Table 37（表头从手册第 120 页 / PDF 第 127 页开始，条目延续至第 121 页）
- 页码：手册第 121 页 / PDF 第 128 页
- 规范原文（Table 37）：
  > 0    15    Store/AMO page fault
- 规范要求：store/AMO 访问因页表翻译或权限/地址有效性触发 page fault 并陷入 S-mode 时，`scause.Exception Code` 应为 15。

### F3：`stval` 的 informative value 为平台可选

- 手册版本：RISC-V Privileged Architecture, v20260120 Official Release
- 卷/章节：Volume II §12.1.9 Supervisor Trap Value (stval) Register
- 页码：手册第 121 页 / PDF 第 128 页
- 规范原文：
  > The hardware platform will specify which exceptions must set stval informatively, which may unconditionally set it to zero, and which may exhibit either behavior, depending on the underlying event that caused the exception.
  >
  > If stval is written with a nonzero value when a misaligned load or store causes an access-fault, page-fault, or hardware-error exception, then stval will contain the virtual address of the portion of the access that caused the fault.
- 规范要求：`stval` 是否写入 faulting VA 或置 0 由平台规定；若写入非零值，则 misaligned load/store 的 page fault 应记录导致 fault 的那一部分访问的虚拟地址（本场景中为 `0x0000004000000000`）。

### 背景：Sv48 对应规则（未由本次运行动态验证）

- 卷/章节：Volume II §12.5.1 Addressing and Memory Protection（Sv48）
- 页码：手册第 137 页 / PDF 第 144 页
- 规范原文：
  > Instruction fetch addresses and load and store effective addresses, which are 64 bits, must have bits 63–48 all equal to bit 47, or else a page-fault exception will occur.
- 说明：issue 标题同时提到 Sv39/Sv48；本次最小复现只使用 Sv39（`satp=0x8000000000080003`），Sv48 仅作代码/规范背景参考，不作为本次判定的动态证据。

## 行为对比

- Issue/架构期望：Sv39 开启、S-mode 下，程序在 PC `0x800003de` 执行 `sd a5,0(a4)`，有效地址为 `0x0000003ffffffffc`。该 8-byte store 跨过 4KB 边界，高 4 字节部分的有效地址为 `0x0000004000000000`；其 bits 63–39 为 0、bit 38 为 1，不满足 canonical 要求。按 §12.4.1，必须触发 Store/AMO page fault（cause 15），不得提交该 store，也不得写入 `P_LOW` 或映射在 `0xffffffc000000000` 的 `P_HI` 别名页。
- 实际 RTL 行为：
  - `StoreMisalignBuffer` 在 cycle 18803 检测到 `cross4KBPageBoundary=1`，将 SD 拆为低半 `SW @0x3ffffffffc mask=0xf000` 与高半 `SW @0x4000000000 mask=0xf`（cycle 18804）。
  - 高半地址由 50-bit `VAddrBits` 中的 `req.vaddr + 4.U` 生成；进入 64-bit `fullva` 时高位补 0，成为 `0x0000004000000000`。
  - misalign-buffer 流经 `StoreUnit` 时 `checkfullva=0`、`frm_mabuf=1`；`TLB` 只在 `checkfullva=1` 时计算 `pf39/pf48`，因此 `prepf_0=0`、`pf_st=0`。
  - DTLB 对高半请求 `0x4000000000` 最终返回 `paddr=0x80009000`（cycle 18916），即 `0xffffffc000000000` 映射的 `P_HI` 页。
  - `SBuffer` 在 cycle 18920 同时呈现两笔 store：`addr=0x80008ff8, mask=0x00f0, data=0x4433221100000000` 与 `addr=0x80009000, mask=0x000f, data=0x0000000088776655`，两者 `pc=0x800003de`、`robidx=0x1a`。
  - `ROB` 在 cycle 18921 以 `commitValid_0=1` 提交目标 PC `0x800003de`；周期 18680–18925 内 `scause/stval/mcause/mtval/vscause/vstval/htval` 均为 0 且无变化，`sepc=0x80000740` 为旧值，未发生任何 trap。
- 偏差与证据：规范要求的 page-fault exception 没有发生；`scause` 未写入 15；目标 store 被提交并写入别名物理页。对应证据为 `run/runs/misalign-canon-min-riscv64-xs.bin-nemu/emu.log`、`report/wave_analysis.json` 的 W2–W7、`case/attachments/misalign-canon-poc-results/run_nodiff.log` 与 `run_diff_nemu.log`。

## 判定与推理

- 为什么构成规范违背：§12.4.1 对 Sv39 有效地址的 canonical 条件使用强制语气（must ... or else a page-fault exception will occur）。高半 `0x4000000000` 的 bits 63–39 不全等于 bit 38，因此无论低半地址是否合法，拆分后的该部分访问都必须触发 page fault。实际 RTL 未触发异常并提交了 store，直接违反该规范要求。
- 是否属于实现定义、未规定、扩展或 draft 行为：不是。canonical 检查是 Sv39 规范对地址有效性的强制要求；`checkfullva` 的置位策略是 RTL 内部实现选择，不能免除该架构义务。只有 `stval` 是否写入具体 faulting VA 属于实现定义/平台可选（见 F3），本报告没有把 `stval=0` 本身当作独立违背。
- 替代解释或反例：
  - 参考模型误报：原始附件同一页表布局下，T1 `sd @0x4000000000` 在 RTL 上正确触发 `cause=15, tval=0x4000000000`，说明首次发射路径的 canonical 检查工作正常；NEMU 对 T3 不提交 store，行为与规范一致。
  - 配置或程序问题：本包运行使用匹配 RTL `2e148b41d5` 的 `DefaultConfig` 1-core EMU；波形确认 `satp=0x8000000000080003`（Sv39）且 `privilegeMode=1`（S-mode），目标 `sd` 地址确为 `0x0000003ffffffffc`，拆分后的高半确为 `0x4000000000`。
  - 可能有人认为高半仅 50-bit 地址不构成 64-bit 有效地址：不规范。SD 是 8-byte 访问，其第二个 4-byte 部分的架构有效地址是 `0x0000003ffffffffc + 4 = 0x0000004000000000`；`VAddrBits=50` 是 RTL 内部存储宽度选择，不能改变架构有效地址语义。

## 覆盖范围与未确认项

- 已核对：
  - v20260120 Official Release Privileged Manual 中 Sv39 §12.4.1（p136/PDF143）、§12.1.8 / Table 37（p121/PDF128）、§12.1.9（p121/PDF128），以及 Sv48 §12.5.1（p137/PDF144）背景文本。
  - 目标运行日志、原始附件 no-diff/diff 日志、反汇编 `case/programs/disasm/misalign-canon-min-riscv64-xs.disasm`、最小程序源码与可回编译汇编。
  - 完整波形中 SMB、StoreUnit_0/1、DTLB、SBuffer、ROB 与 CSR/HCSR 的关键握手、状态和值；详见 `report/wave_analysis_report.md`。
- 未确认 / 未覆盖：
  - 本次最小复现未执行 Sv48 路径；未动态验证 Sv48 的四级页表行为。
  - 仅验证 T3 store 路径；未在本次运行中单独执行 load（T4）或 `sh`（T5）路径，也未覆盖 U-mode 下的权限交互。
  - 未直接读取物理内存阵列以核对 `P_LOW`/`P_HI` 最终字节；波形证据为 DTLB 最终物理地址 `0x80009000` 与 SBuffer/difftest 数据接口。
  - 未执行脱离原仓库的独立环境复跑（`validation/reproduce.json` 为 `not_run`）。

## 参考

- RISC-V Privileged Architecture v20260120 PDF：https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf
  - §12.4.1 Addressing and Memory Protection（Sv39）：#page=143
  - §12.1.8 / Table 37： #page=128
  - §12.1.9 Supervisor Trap Value： #page=128
  - §12.5.1 Addressing and Memory Protection（Sv48）： #page=144
- RTL commit `2e148b41d52307bb90d0e7812462dacd90bc8b33`：
  - `src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:113-117,189-197,214-229,306,396-398`
  - `src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:227-230,349-364,452-504`
  - `src/main/scala/xiangshan/cache/mmu/TLB.scala:145-150,200-225,464-478`
- 包内证据：`run/runs/misalign-canon-min-riscv64-xs.bin-nemu/emu.log`、`report/wave_analysis_report.md`、`report/wave_analysis.json`、`case/attachments/misalign-canon-poc-results/run_nodiff.log`、`case/attachments/misalign-canon-poc-results/run_diff_nemu.log`。
