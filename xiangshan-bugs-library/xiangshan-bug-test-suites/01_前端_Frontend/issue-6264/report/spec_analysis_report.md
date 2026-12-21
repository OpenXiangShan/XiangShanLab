# #6264 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/bug-canonical-fetch-fallthrough-riscv64-xs.bin-nemu/emu.log`、`case/original_logs/diff.log`、`case/original_logs/kmhv2.log`、`case/original_logs/nemu.log`
- 核心结论：Sv39 下顺序取指从最后一个 canonical 地址 `0x0000003FFFFFFFFFFF` 落到非 canonical 地址 `0x0000004000000000` 时，RTL 未触发 instruction page fault，而是经 root[256] 别名 PTE 执行了 PA `0x81200000` 的代码，违反 RISC-V 特权架构 §12.4.1 的强制要求。

## 规范依据

- 手册版本：RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release
- 卷/章节：Volume II §12.4.1 Addressing and Memory Protection
- 页码：手册第 136 页 / PDF 第 143 页
- 规范原文：
  > Instruction fetch addresses and load and store effective addresses, which are 64 bits, must have bits 63–39 all equal to bit 38, or else a page-fault exception will occur.
- 规范要求：Sv39 模式下，任何 64 位取指地址的 `bit[63:39]` 必须全部等于 `bit[38]`；否则必须触发 page-fault 异常。`0x0000004000000000` 的 `bit[38]=1` 而 `bit[63:39]=0`，属于非 canonical 地址，对其取指必须触发 page fault。

- 卷/章节：Volume II §3.1.15 Machine Cause (mcause) Register，Table 16
- 页码：手册第 50 页 / PDF 第 57 页
- 规范原文：
  > Interrupt=0, Exception Code=12, Description: Instruction page fault
- 规范要求：取指 page fault 必须记录为 `mcause=12`（`0xc`）。

- 卷/章节：Volume II §3.1.14 Machine Exception Program Counter (mepc) Register
- 页码：手册第 49 页 / PDF 第 56 页
- 规范原文：
  > When a trap is taken into M-mode, mepc is written with the virtual address of the instruction that was interrupted or that encountered the exception.
- 规范要求：若在 `0x4000000000` 取指触发异常，进入 M-mode 时 `mepc` 应为该 faulting virtual address `0x4000000000`。

- 卷/章节：Volume II §3.1.16 Machine Trap Value (mtval) Register
- 页码：手册第 52 页 / PDF 第 59 页
- 规范原文：
  > If mtval is written with a nonzero value when a breakpoint, address-misaligned, access-fault, page-fault, or hardware-error exception occurs on an instruction fetch, load, or store, then mtval will contain the faulting virtual address.
- 规范要求：若平台实现为取指 page fault 写入非零 `mtval`，则其值必须是 faulting virtual address（本例 `0x4000000000`）。规范同时允许部分异常将 `mtval` 写零（同一节说明平台可决定哪些异常必须提供信息），因此 `mtval=0` 单独属于平台实现选择；本平台配套 NEMU 参考模型与 issue 期望均采用非零 faulting VA。

## 行为对比

- Issue/架构期望：从 canonical 边界顺序落入 `0x4000000000` 时触发 instruction page fault，进入 M-mode 后 `mcause=12`、`mepc=0x4000000000`、`mtval=0x4000000000`，别名代码不执行，`alias flag=0x0`。
- 原始参考模型证据（`case/original_logs/nemu.log` L4-L5）：
  ```
  [test] trap = 1, mcause = 12, mtval = 0x4000000000, mepc = 0x4000000000, alias flag = 0x0
  CORRECT: fall-through to non-canonical VA raised IPF
  ```
- 原始 RTL 自检证据（`case/original_logs/kmhv2.log` L11-L15）：
  ```
  [test] trap = 0, mcause = 0, mtval = 0x0, mepc = 0x0, alias flag = 0xfa
  BUG REPRODUCED: fetch crossed canonical boundary without
    fault and executed aliased code at PA 0x81200000
  Core 0: HIT BAD TRAP at pc = 0x800004e4
  ```
- 原始 difftest 证据（`case/original_logs/diff.log` L63、L145-L152）：commit trace 最后一条为 `commit pc 0000004000000000 inst 820102b7 (lui t0,0x82010)`；随后报告 `mcause right=0xc wrong=0x0`、`mepc right=0x4000000000 wrong=0x800001cc`、`mtval right=0x4000000000 wrong=0x0`，并在 mismatch pc `0x800003da` ABORT（`instrCnt=6836`）。
- 本次实跑证据（`run/runs/bug-canonical-fetch-fallthrough-riscv64-xs.bin-nemu/emu.log` L63、L187-L194）：同样在 commit `0x4000000000` 后报告 `mcause right=0xc wrong=0x0`、`mepc right=0x4000000000 wrong=0x800001cc`、`mtval right=0x4000000000 wrong=0x0`，ABORT at `0x80000ff4`，`instrCnt=6836`，与原始失败签名一致。
- 偏差与证据：规范要求非 canonical 取指必须 fault，但 RTL 的 ITLB 路径没有传递完整 VA/canonical 检查，且 `TLB.scala` 在 7be121c71f 中将指令取指的 `pf.instr`/`gpf.instr`/`af.instr` 固定为 `false.B`；因此 `0x4000000000` 被当作合法地址翻译到别名 PA 并执行，`mcause` 保持 0、无 trap 写入 `mepc`/`mtval`。

## 判定与推理

- 为什么构成规范违背：§12.4.1 对 Sv39 取指地址的 canonical 要求是强制性的（"must have ... or else a page-fault exception will occur"）。RTL 在跨 canonical 边界的顺序取指上没有触发 page fault，并实际执行了非 canonical 地址别名映射的代码，直接违反该要求，也导致 `mcause`/`mepc` 未按 §3.1.15/§3.1.14 记录该异常。
- 是否属于实现定义、未规定、扩展或 draft 行为：不是。Sv39 canonical 检查与 instruction page fault 是已批准特权规范的强制要求。仅 `mtval` 是否写非零值（F4）属于平台选择；本平台参考模型与 issue 期望为 `0x4000000000`。
- RTL 直接原因（7be121c71f）：
  - `src/main/scala/xiangshan/frontend/IFU.scala:871-881` 中 MMIO 取指重发路径显式设置 `io.iTLBInter.req.bits.fullva := 0.U`、`checkfullva := false.B`。
  - `src/main/scala/xiangshan/frontend/icache/IPrefetch.scala:174-181` 发起 ITLB 请求时未驱动 `fullva`/`checkfullva`，而完整 PC 在 frontend 仅保留 `VAddrBits` 位，`0x4000000000` 的高位信息在 `0x3FFFFFFFFF` 截断后丢失，无法区分 canonical 与非 canonical。
  - `src/main/scala/xiangshan/cache/mmu/TLB.scala:205` 仅在 `req.bits.checkfullva` 为真时计算 `prepf`/`preaf`；且 `TLB.scala:464-478` 将 `excp.pf.instr`、`excp.gpf.instr`、`excp.af.instr` 固定为 `false.B`。
  - `src/main/scala/xiangshan/frontend/NewFtq.scala:559-577` 的 `backendException/backendIPF` 只覆盖 backend redirect（跳转/分支/CSR 目标）的 ITLB 预检查；issue 的触发路径是 sequential fall-through，不经过 redirect，因而绕过该检查。`src/main/scala/xiangshan/Bundle.scala:698-700` 的 `checkPageFault` 也只在 redirect 目标路径调用。
- 替代解释或反例：若 `0x4000000000` 是 canonical 地址（如 Sv48/Sv57 下），则不应 fault。但 Sv39 的 canonical 条件明确要求 bit63-39 等于 bit38；本用例在 Sv39 下触发，且 NEMU 参考模型在相同输入下触发 `mcause=12`，排除程序或测试自身问题。
- 上游修复佐证：XiangShan 后续提交 `104ef2eb1952d7ae7cfa1d79a12748c84024d6f4`（"fix(Frontend): use (VAddrBits + 1) width pc for ITLB canonical check"，提交信息明确 `Fixes #6264`）与 `6a5925fb3d9938f093765867f05f8c3da8ce64a6`（"fix(TLB): do pre{pf/gpf/af} check for instr"）正好补齐了 (VAddrBits+1) 位 PC、ITLB `fullva/checkfullva` 路径与指令取指预检查，与上述根因一致。

## 覆盖范围与未确认项

- 已核对章节：Volume II §12.4.1、§3.1.14、§3.1.15（Table 16）、§3.1.16。
- 已核对证据：原始 NEMU/diff/kmhv2 日志、本次 DefaultConfig 1-core difftest 与自检运行、程序反汇编、RTL 7be121c71f 源码与上游修复提交。
- 未核对 / 待确认：Sv48/Sv48x4 路径未单独实测；未运行完整指令集合规套件；`mtval` 非零值属于平台实现选择，本包按 NEMU 参考与 issue 期望记录为 `0x4000000000`。

## 参考

- RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release
  - §12.4.1 Addressing and Memory Protection：手册第 136 页 / PDF 第 143 页
  - §3.1.15 Machine Cause (mcause) Register / Table 16：手册第 50 页 / PDF 第 57 页
  - §3.1.14 Machine Exception Program Counter (mepc) Register：手册第 49 页 / PDF 第 56 页
  - §3.1.16 Machine Trap Value (mtval) Register：手册第 52 页 / PDF 第 59 页
- XiangShan issue #6264：https://github.com/OpenXiangShan/XiangShan/issues/6264
- XiangShan 7be121c71ff0534982ee0521e0b7fe8f2605a67c 源码：`src/main/scala/xiangshan/cache/mmu/TLB.scala`、`src/main/scala/xiangshan/frontend/IFU.scala`、`src/main/scala/xiangshan/frontend/icache/IPrefetch.scala`、`src/main/scala/xiangshan/frontend/NewFtq.scala`、`src/main/scala/xiangshan/Bundle.scala`
- 上游修复：`104ef2eb1952d7ae7cfa1d79a12748c84024d6f4`、`6a5925fb3d9938f093765867f05f8c3da8ce64a6`
