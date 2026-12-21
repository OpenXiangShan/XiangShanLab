# #6022 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/seeds_221_.elf-nemu/emu.log:14,68,94,192-195`、`run/wave/text/seeds_221_.elf-nemu_events.txt`（cycles 11038、11070、11071-11090、11078）、`report/wave_analysis.json`

在 RTL `abd0f867a86b66a92d4fc5d3c6d62944725c747f`、`DefaultConfig` 与 NEMU 参考模型下，目标 PC `0x80001348` 的 `vlse64.v v16,(s5),a6` 以前序 `mulhu` 写入的 `s5=0xffff` 作为基址。波形中目标 PC 出现在 ROB commit-debug PC 窗口，但 DUT 未完成该向量 load，也未触发对应的 load access fault；运行日志记录 15000 cycles 无指令提交，并最终在 `pc=0x008000110c` 报四项 CSR 差异。DUT 保留的是先前 illegal-instruction 异常的 `mcause=2`、`mepc=0x8000133c`、`mtval=0x4923a657`，而参考侧为 `mcause=5`、`mepc=0x80001348`、`mtval=0xffff`。该行为违反向量 load 的寻址与精确异常/前进性要求，也与平台对非法地址访问应报告 load access fault 的期望不符。

## 规范依据

- 手册版本：RISC-V Instruction Set Manual, Volume I (Unprivileged) 与 Volume II (Privileged Architecture), v20260120 Official Release
- URL：https://docs.riscv.org/reference/isa/v20260120/

### Volume I §31.7.2 Vector Load/Store Addressing Modes 与 §31.7.5 Vector Constant-Stride Instructions

- 卷/章节：Volume I §31.7.2 `Vector Load/Store Addressing Modes`、§31.7.5 `Vector Constant-Stride Instructions`
- 页码：手册第 303 页 / PDF 第 322 页；手册第 306 页 / PDF 第 325 页
- 规范原文：
  > The base effective address for all vector accesses is given by the contents of the x register named in rs1.
  >
  > Vector constant-stride operations access the first memory element at the base effective address, and then access subsequent elements at address increments given by the byte offset contained in the x register specified by rs2.
  >
  > vlse64.v vd, (rs1), rs2, vm # 64-bit constant-stride load
- 规范要求：`vlse64.v` 的第一个元素访问地址是 `rs1` 中的基址；在本 issue 中 `rs1=s5=0xffff`，因此该指令必须对有效地址 `0xffff` 完成访问或对导致失败的该元素精确报告异常。

### Volume II §3.6 Physical Memory Attributes

- 卷/章节：Volume II §3.6 `Physical Memory Attributes`
- 页码：手册第 64 页 / PDF 第 71 页
- 规范原文：
  > PMAs are checked for any access to physical memory, including accesses that have undergone virtual to physical memory translation. To aid in system debugging, we strongly recommend that, where possible, RISC-V processors precisely trap physical memory accesses that fail PMA checks. Precisely trapped PMA violations manifest as instruction, load, or store access-fault exceptions, distinct from virtual-memory page-fault exceptions.
- 规范要求：物理内存访问需要按平台 PMA 检查；PMA 失败时推荐尽可能精确陷入为 instruction/load/store access-fault，而不是让流水线挂起。本平台参考模型与 issue 均将 `0xffff` 视为非法访问地址，期望报告 load access fault。

### Volume II §3.1.14, §3.1.15, §3.1.16

- 卷/章节：Volume II §3.1.14 `Machine Exception Program Counter (mepc) Register`、§3.1.15 `Machine Cause (mcause) Register`、§3.1.16 `Machine Trap Value (mtval) Register`
- 页码：手册第 49 页 / PDF 第 56 页；手册第 49-50 页 / PDF 第 56-57 页；手册第 52 页 / PDF 第 59 页
- 规范原文：
  > When a trap is taken into M-mode, mepc is written with the virtual address of the instruction that was interrupted or that encountered the exception.
  >
  > 0 5 Load access fault
  >
  > If mtval is written with a nonzero value when a breakpoint, address-misaligned, access-fault, page-fault, or hardware-error exception occurs on an instruction fetch, load, or store, then mtval will contain the faulting virtual address.
- 规范要求：若该向量 load 触发 load access fault，M-mode 的 `mepc` 应指向触发异常的向量指令 `0x80001348`，`mcause` 应为 `5`，非零 `mtval` 应为 faulting virtual address `0xffff`。

### Volume I §31.17 Exception Handling 与 §31.17.1 Precise vector traps

- 卷/章节：Volume I §31.17 `Exception Handling`、§31.17.1 `Precise vector traps`
- 页码：手册第 369 页 / PDF 第 388 页；手册第 370 页 / PDF 第 389 页
- 规范原文：
  > On a trap during a vector instruction (caused by either a synchronous exception or an asynchronous interrupt), the existing *epc CSR is written with a pointer to the trapping vector instruction, while the vstart CSR contains the element index on which the trap was taken.
  >
  > Precise vector traps require that: 1. all instructions older than the trapping vector instruction have committed their results 2. no instructions newer than the trapping vector instruction have altered architectural state ...
  >
  > Implementations must ensure forward progress can be eventually guaranteed for the element or segment reported by vstart.
- 规范要求：向量指令发生同步异常时，`*epc` 应指向正在陷入的向量指令，`vstart` 记录触发异常的元素索引；实现必须保证该元素/段最终能够取得前进进展，而不能无限期停留。

## 行为对比

- Issue/架构期望：`PC=0x80001348` 的 `vlse64.v v16,(s5),a6` 在 `s5=0xffff` 时触发 load access fault，架构状态应为 `mcause=5`、`mepc=0x80001348`、`mtval=0xffff`，并进入异常处理流程。
- 实际 RTL 行为：反汇编确认 `0x80001348` 为 `vlse64.v v16,(s5),a6`（编码 `0b0af807`）；日志确认前序 `mulhu` 写入 `x21`（`s5`）=`0xffff`。波形目标窗口观察到了目标 PC，但 CSRs 在 cycle 11070 与 11078 均为 `mcause=0x2`、`mepc=0x8000133c`、`mtval=0x4923a657`，从未出现 `mcause=5` 或 `mepc=0x80001348`。日志在 `pc=0x8000133c` 后记录 15000 cycles 无提交，随后在 `pc=0x008000110c` 与 NEMU 发生四项差异。
- 偏差与证据：DUT 未触发目标指令的 load access fault，也未完成该向量 load；它把先前的 illegal-instruction 异常状态（`0x80001338` 的 `vsext.vf2`，`mtval=0x4923a657`）保留在 CSRs 中，并在目标 PC 出现后长时间无法提交，构成挂死/无前进进展。日志中的 NEMU right 值（`mcause=5`、`mepc=0x80001348`、`mtval=0xffff`）与 issue 期望完全一致，DUT wrong 值与波形后期 CSR 快照完全一致。

## 判定与推理

- 为什么构成规范违背：`vlse64.v` 的基址有效地址由 `s5=0xffff` 唯一确定（§31.7.2、§31.7.5）；对非法地址访问，平台期望并推荐精确报告 access-fault（§3.6），且向量异常必须将 `*epc` 指向触发异常向量指令、在 `vstart` 记录元素并保证前进进展（§31.17、§31.17.1）。实际 RTL 既不完成访问也不精确陷入，`mepc` 仍指向前一条 `mulhu`，`mcause` 仍为旧 illegal-instruction，`mtval` 仍为旧指令编码，并且出现 15000 cycles 无提交挂死。这既不符合向量精确异常/前进性要求，也不符合 `mcause=5`、`mepc=0x80001348`、`mtval=0xffff` 的 load access-fault 报告要求（§3.1.14-§3.1.16）。
- 是否属于实现定义、未规定、扩展或 draft 行为：具体 PMA 映射属于平台定义，但本 issue 的非法地址 `0xffff` 及其期望 load access fault 已由 issue、NEMU 参考模型和维持者评论（确认 vec load hang，并由 PR #6020 修复）明确；一旦发生此类非法访问，`mcause`/`mepc`/`mtval` 的编码以及向量精确异常语义由手册定义，并非实现定义。§3.6 对 PMA 精确陷阱使用了 “strongly recommend” 措辞，但 §31.17.1 对前进进展使用 “must”，而 DUT 既无前进进展也未报告规范定义的异常，因此仍构成明确违背。
- 替代解释或反例：若 DUT 实际把 0xffff 视为可访问内存并成功完成 64-bit load，则可能存在平台 PMA 差异的替代解释；但本次既未观察到成功完成或后续提交，也未观察到 `mcause=5`，且 NEMU、issue 和评论一致确认它是 vec load hang，因此排除了该反例。波形未保留 `vstart`，故不对其具体元素值作推断；这不妨碍依据 `mepc`、`mcause`、`mtval`、无提交挂死和参考侧差异判定违背。

## 覆盖范围与未确认项

- 已核对章节：Volume I §31.7.2、§31.7.5、§31.17、§31.17.1；Volume II §3.1.14、§3.1.15、§3.1.16、§3.6。
- 未核对 / 待确认：未运行完整架构合规测试；保留的边界信号未包含 `vstart`、向量寄存器、ROB `valid` 与 LSQ/DCache 内部状态，未逐周期确认 `vstart` 具体元素或内部 hang 模块；未从 RTL 源单独提取 `0xffff` 的平台 PMA 映射；未构建 PR #6020 修复后的 EMU 做对照运行。

## 参考

- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=322
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=325
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=388
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=389
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=71
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=56
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=57
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=59
- Issue：https://github.com/OpenXiangShan/XiangShan/issues/6022
- 修复 PR：https://github.com/OpenXiangShan/XiangShan/pull/6020
