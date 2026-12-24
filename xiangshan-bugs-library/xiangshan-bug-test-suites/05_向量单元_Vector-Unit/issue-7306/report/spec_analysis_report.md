# #7306 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/vload-need-gpa-livelock.bin-nemu/emu.log`（difftest `mepc right=0x800015b8 wrong=0x800013cc` 等 6 项差异、15000 周期 stuck、`ABORT at pc=0x800015d4`）、`run/runs/control-elem3.bin-nemu/emu.log`（UART `C=15 V=c0003000 G=30000c00 W=1`、`HIT GOOD TRAP at pc=0x800020b0`）、`run/runs/control-no-young.bin-nemu/emu.log`（UART `C=15 V=c0004000 G=30001000 W=1`、`HIT GOOD TRAP`）；波形证据 `report/wave_analysis_report.md` / `report/wave_analysis.json`；RTL 证据 `src/main/scala/xiangshan/mem/vector/VSplit.scala:525-526`、`src/main/scala/xiangshan/mem/lsqueue/VirtualLoadQueue.scala:232-234,262-269`、`src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala:356-360`、`src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala:453-481,632,694-698`、`src/main/scala/xiangshan/cache/mmu/Repeater.scala:233-246,296-302`、`src/main/scala/xiangshan/cache/mmu/TLB.scala:267,599-609` @ `f2145ad6dd`。
- 核心判断：在 VS 模式 Sv39 + Sv39x4 两级翻译下，`vlse16.v`（`0x800015b8`，vl=8）第 4 个元素访问 VA `0xc0004000`，G-stage 页仅可执行，load 触发 Load Guest Page Fault。规范要求按原始 load 访问类型进入 guest-page fault trap，写入 `mcause=21`、`mepc=0x800015b8`、`mtval=0xc0004000`、`mtval2=0xc0004000>>2=0x30001000`，向量 `vstart` 报告故障元素 4，并保证该元素最终取得进展。缺陷 RTL 在目标指令上永久 livelock：目标 PC 进入 ROB commit-info `debug_pc` 但从未提交，`mepc` 停在 warmup 的 `0x800013cc`，特权级/虚拟化状态停在 VS 模式（`privilegeMode=1`, `virtMode=1`），`vstart=0`，无 UART、无目标 trap；两个对照（故障元素移到 el3 或在 oldest 窗口内；去掉 48 条年轻标量 load）均正确 trap 并完成。该行为违反 trap 送达、trap CSR 写入与向量异常 forward progress 规范要求。

## 规范依据

- 手册版本：*The RISC-V Instruction Set Manual, Volume II: Privileged Architecture*，`v20260120`，`latest_verified`（2026-12-22 经 `/xs-riscv-manual` 核验为最新正式版）
- 补充手册：*The RISC-V Instruction Set Manual, Volume I: Unprivileged Architecture*，`v20260120`，`latest_verified`
- 官方入口：`https://docs.riscv.org/reference/isa/v20260120/`

### F1 Load guest-page fault 异常编码为 21（`compliant`）

- 卷/章节：Volume II §15.2 Hypervisor and Virtual Supervisor CSRs
- 页码：手册第 155 页 / PDF 第 162 页
- 规范原文：
  > 21 Read-only 0 Load guest-page fault
- 规范要求：G-stage load guest-page fault 的异常编码为 21（`0x15`）。
- 行为对比：warmup GPF 与两个对照在目标指令 trap 时均报告 `mcause=0x15`；主 run 的 `mcause=0x15` 是 warmup 遗留（目标 trap 未发生，见 F2/F3/F4/F5/F6）。编码本身正确。

### F2 两级翻译按原始访问类型报告 guest-page fault，并写入对应 `mtval`/`mtval2`（`violation`）

- 卷/章节：Volume II §15.5 Two-Stage Address Translation、§15.5.2 Guest-Page Faults
- 页码：手册第 176 页 / PDF 第 183 页
- 规范原文：
  > Access type permissions—readable, writable, or executable—are checked during G-stage translation the same as for VS-stage translation. For a memory access made to support VS-stage address translation (such as to read/write a VS-level page table), permissions and the need to set A and/or D bits at the G-stage level are checked as though for an implicit load or store, not for the original access type. However, any exception is always reported for the original access type (instruction, load, or store/AMO).
  >
  > Guest-page-fault traps may be delegated from M-mode to HS-mode under the control of CSR medeleg, but cannot be delegated to other privilege modes. On a guest-page fault, CSR mtval or stval is written with the faulting guest virtual address as usual, and mtval2 or htval is written either with zero or with the faulting guest physical address, shifted right by 2 bits.
  >
  > When a guest-page fault is not due to an implicit memory access for VS-stage address translation, a nonzero guest physical address written to mtval2/htval shall correspond to the exact virtual address written to mtval/stval.
- 规范要求：`vlse16.v` 的显式 load 元素 4 在 G-stage 失败，必须按原始 load 类型报告 guest-page fault，并在 trap 时写入 `mtval=0xc0004000`、`mtval2=0x30001000`（本程序 VS-stage 恒等映射，VA=GPA）。
- 行为对比：主 run 在 `0x800015b8` 上从未进入 trap；波形 `exception_valid` 仅在 cycle 0/53975，目标 PC 仅在 `debug_pc`（cycles 54939..54954）出现且无 `commitValid`，最后提交为 cycle 54955 的 `0x800015b0`，之后 15,006 周期无提交。difftest 报 `mepc right=0x800015b8 wrong=0x800013cc`、`mode right=3 wrong=1`、`mstatus right=0x800004ca00000e00 wrong=0x8000004a00000680`、`v right=0 wrong=1`、`vstart right=4 wrong=0`、`v4_low right=0 wrong=0xb67162e344c73348`。波形中的 `mtval=0xc0004000`、`mtval2=0x30001000` 来自 warmup GPF，数值虽与期望相同，但不是目标 trap 写入。对照 `control-elem3`（cycle 55262）与 `control-no-young`（cycle 55092）均正确 trap：`mcause=0x15`、`mepc=0x800015b8`、`mtval/mtval2` 分别为 `0xc0003000/0x30000c00` 与 `0xc0004000/0x30001000`。

### F3 `mtval2` 应在 guest-page-fault trap 进入 M-mode 时写入 0 或 faulting GPA >> 2（`violation`）

- 卷/章节：Volume II §15.4.4 Machine Second Trap Value (mtval2) Register
- 页码：手册第 173 页 / PDF 第 180 页
- 规范原文：
  > When a guest-page-fault trap is taken into M-mode, mtval2 is written with either zero or the guest physical address that faulted, shifted right by 2 bits. For other traps, mtval2 is set to zero, but a future standard or extension may define additional uses for mtval2.
  >
  > If a guest-page fault is due to an implicit memory access during first-stage (VS-stage) address translation, a guest physical address written to mtval2 is that of the implicit memory access that faulted.
  >
  > mtval2 is a WARL register that must be able to hold zero and may be capable of holding only an arbitrary subset of other 2-bit-shifted guest physical addresses, if any.
- 规范要求：目标显式 load 的 G-stage fault 进入 M-mode 时，`mtval2` 应为 0 或 `0xc0004000 >> 2 = 0x30001000`；本 fault 不是 VS-stage 页表隐式访存。
- 行为对比：主 run 未在目标指令进入 M-mode trap；波形 cycles 54200..69900 的 `mtval2=0x30001000` 为 warmup 遗留。对照 trap 时写入正确值：`control-elem3` `0x30000c00`，`control-no-young` `0x30001000`。WARL 自由度允许实现只支持部分 2-bit 移位 GPA 或写 0，但不能替代 guest-page-fault trap 送达；目标 trap 未发生即不满足本节要求。

### F4 `mtval` 在 load page-fault trap 时应写入 faulting virtual address（`violation`）

- 卷/章节：Volume II §3.1.16 Machine Trap Value (mtval) Register
- 页码：手册第 52 页 / PDF 第 59 页
- 规范原文：
  > When a trap is taken into M-mode, mtval is either set to zero or written with exception-specific information to assist software in handling the trap. ... If mtval is written with a nonzero value when a breakpoint, address-misaligned, access-fault, page-fault, or hardware-error exception occurs on an instruction fetch, load, or store, then mtval will contain the faulting virtual address.
- 规范要求：目标 load guest-page fault 进入 M-mode trap 时，`mtval` 应为 faulting VA `0xc0004000`（或按实现写 0；本实现选择非零 VA）。
- 行为对比：主 run 目标 trap 未发生，`mtval=0xc0004000` 是 warmup GPF 遗留且不再更新；数值恰好相同不能证明目标异常路径正确。对照在目标 trap 写入 `0xc0003000` / `0xc0004000`，与故障元素 VA 一致。

### F5 `mepc` 在 trap 进入 M-mode 时应写入 faulting 指令虚拟地址（`violation`）

- 卷/章节：Volume II §3.1.14 Machine Exception Program Counter (mepc) Register
- 页码：手册第 49 页 / PDF 第 56 页
- 规范原文：
  > When a trap is taken into M-mode, mepc is written with the virtual address of the instruction that was interrupted or that encountered the exception. Otherwise, mepc is never written by the implementation, though it may be explicitly written by software.
- 规范要求：目标 `vlse16.v` 在 `0x800015b8` 遭遇 load guest-page fault，trap 进入 M-mode 后 `mepc=0x800015b8`。
- 行为对比：difftest 报 `mepc right=0x800015b8 wrong=0x800013cc`；波形 `mepc` 在 cycle 54102 从 warmup 的 `0x800013c8` 变为 `0x800013cc` 后直到 69961 冻结。对照 trap 时 `mepc=0x800015b8`。主 run 保留 warmup 返回地址而非 faulting 指令地址，直接违反 §3.1.14。

### F6 向量异常 `vstart` 应报告故障元素并保证该元素最终取得进展（`violation`）

- 卷/章节：Volume I §31.3.7 Vector Start Index (vstart) Register、§31.17 Exception Handling
- 页码：§31.3.7 手册第 286 页 / PDF 第 305 页；§31.17 手册第 370 页 / PDF 第 389 页
- 规范原文：
  > Normally, vstart is only written by hardware on a trap on a vector instruction, with the vstart value representing the element on which the trap was taken (either a synchronous exception or an asynchronous interrupt).
  >
  > Implementations must ensure forward progress can be eventually guaranteed for the element or segment reported by vstart.
  >
  > Imprecise traps shall report the faulting element in vstart for traps caused by synchronous vector exceptions.
- 规范要求：`vlse16.v` 第 4 个元素触发同步 load guest-page fault 时，trap 应将 `vstart` 写为 4（或在 imprecise trap 中报告 faulting element 4），并保证元素 4 最终取得进展。
- 行为对比：主 run 永久 livelock（cycle 54955 后 15,006 周期无提交、无 trap、无 UART），difftest 报 `vstart right=0x4 wrong=0x0`、`v4_low right=0 wrong=0xb67162e344c73348`。两个对照正常 trap 并完成（无 difftest 差异）。主 run 既未报告故障元素 4，也未让元素 4 取得进展，违反 §31.3.7 与 §31.17。

## 行为对比

- Issue/架构期望：`vlse16.v`（`0x800015b8`）元素 4 触发 Load Guest Page Fault，trap 后 `mcause=21`、`mepc=0x800015b8`、`mtval=0xc0004000`、`mtval2=0x30001000`、`vstart=4`，程序打印 `C=0000000000000015 V=00000000c0004000 G=0000000030001000 W=0000000000000001` 并 `HIT GOOD TRAP at pc=0x800020b0`。
- 实际 RTL 行为：主 run `No instruction of core 0 commits for 15000 cycles, maybe get stuck`，commit trace 停在 `0x800015b0`，difftest 在 `pc=0x800015d4` 报 `mode/mstatus/mepc/v/v4_low/vstart` 6 项差异并 `ABORT`（`instrCnt=144,282, cycleCnt=69,907`）；无 UART，目标指令从未 trap。
- 波形核对：主 run 最后 `commitValid` 在 cycle 54955（`pc=0x800015b0`），此后至 69961 共 15,006 周期无提交；`exception_valid` 仅 cycle 0/53975；CSR 自 cycle 54110 冻结为 `mstatus=0x8000004a00000680`、`mepc=0x800013cc`、`privilegeMode=1`、`virtMode=1`、`mcause=0x15`、`mtval=0xc0004000`、`mtval2=0x30001000`；`uart_valid` 全程 0。对照 run 分别在 cycle 55262 / 55092 trap，`mcause=0x15`、`mepc=0x800015b8`，全量波形 UART 字符行与日志 L1 完全一致。
- 偏差与证据：主 run 与对照的唯一差别是故障元素位置（el4 vs el3）和年轻标量 load 数量（48 vs 0），对照均正确 trap 完成，证明程序、参考模型与 trap handler 本身正确；缺陷来自 RTL 在 el4 超出 LoadQueueReplay oldest 窗口且 Repeater/TLB 竞争下无法完成 getGpa 重放，形成永久 livelock。

## 判定与推理

- 为什么构成规范违背：规范要求 G-stage load guest-page fault 按原始访问类型报告（§15.5），trap 进入 M-mode 时写入 `mepc`（§3.1.14）、`mtval`（§3.1.16）、`mtval2`（§15.4.4/§15.5.2），向量同步异常在 `vstart` 报告故障元素并保证 forward progress（§31.3.7/§31.17）。主 run 在目标指令上既未 trap，也未让元素 4 进展，`mepc`/特权状态/`vstart`/`v4_low` 与 NEMU 期望不符，违反上述多条强制要求。
- 是否属于实现定义、未规定、扩展或 draft 行为：`mtval2` 是 WARL，允许实现只支持部分 2-bit 移位 GPA 或写 0；但本实现写非零值且目标 trap 根本未发生，WARL 自由度不能解释 trap 缺失。向量异常允许 imprecise trap，但 §31.17 明确要求 imprecise trap 也在 `vstart` 报告 faulting element，并必须保证该元素最终取得进展；主 run 两者都不满足。
- 替代解释或反例：两个对照在同一 EMU 上正确 trap 并打印预期 UART、`HIT GOOD TRAP`，排除了程序错误、页表配置错误、参考模型错误与 trap handler 错误；NEMU difftest 在同一目标指令给出 `mepc right=0x800015b8`、`vstart right=4`，说明架构期望明确。主 run 的 livelock 是 RTL 微架构缺陷，不是合法实现差异。

## 覆盖范围与未确认项

- 已核对章节：Volume II §15.2、§15.4.4、§15.5、§15.5.2、§3.1.14、§3.1.16；Volume I §31.3.7、§31.17。
- 未核对 / 待确认：未核对 guest-page fault 的 medeleg/hedeleg 委托路径（本程序 trap handler 在 M-mode，未委托）；未核对 `mtinst`/`htinst`（程序未读取）；未核对 Ssdbltrap/Svinval 等扩展（测试未启用）；未逐一核对所有向量 load 非对齐/分段场景的 `vstart` 细节；主 run 的 `v4_low` 与 `vstart` 差异来自 difftest 日志，波形未导出这两个信号。

## 参考

- Privileged Architecture v20260120：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=162`（§15.2，PDF 第 162 页）、`#page=183`（§15.5/§15.5.2，PDF 第 183 页）、`#page=180`（§15.4.4，PDF 第 180 页）、`#page=59`（§3.1.16，PDF 第 59 页）、`#page=56`（§3.1.14，PDF 第 56 页）
- Unprivileged Architecture v20260120：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=305`（§31.3.7，PDF 第 305 页）、`#page=389`（§31.17，PDF 第 389 页）
- 包内证据：`run/runs/vload-need-gpa-livelock.bin-nemu/emu.log`、`run/runs/control-elem3.bin-nemu/emu.log`、`run/runs/control-no-young.bin-nemu/emu.log`、`report/wave_analysis_report.md`、`report/wave_analysis.json`、`case/programs/src/vload-need-gpa-livelock.s`、`case/programs/disasm/vload-need-gpa-livelock.disasm`
- RTL 源码：`src/main/scala/xiangshan/mem/vector/VSplit.scala`、`src/main/scala/xiangshan/mem/lsqueue/VirtualLoadQueue.scala`、`src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala`、`src/main/scala/xiangshan/mem/lsqueue/LoadQueueReplay.scala`、`src/main/scala/xiangshan/cache/mmu/Repeater.scala`、`src/main/scala/xiangshan/cache/mmu/TLB.scala` @ `f2145ad6dd8cd2568711123c28ea5859ef1a60f6`
