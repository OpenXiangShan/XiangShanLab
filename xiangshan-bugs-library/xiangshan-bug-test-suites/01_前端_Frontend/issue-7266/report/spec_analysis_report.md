# #7266 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`（违反规范）
- 置信度：`high`
- 对应运行证据：exact-commit EMU `f2145ad6dd` 的 `--no-diff` 与 NEMU difftest 运行（`run/runs/repro.bin-nodiff/emu.log` L1-L2、L27924-L27925；`run/runs/repro.bin-nemu/emu.log` L184-L190），以及 `case/programs/src/repro.s` 的页表设置和 `case/programs/disasm/repro.disasm`。
- 核心结论：程序在 S-mode、Sv39、`menvcfg.PBMTE=1` 下把 VA `0x1_0000_0000` 起 8 个 4KiB 页映射为合法叶 PTE `0xcf | (1<<61)`（V=1, R=1, W=1, X=1, A=1, D=1, PBMT=NC）；DUT 对 VA `0x10000041e` 的 32 位取指错误报告 `mcause=12`（Instruction page fault）。该 PTE 按 Sv39/Svpbmt 合法且可执行，PBMT=NC 不是 page fault 条件，因此该异常属于架构可见的非法 page fault。

## 规范依据

本次分析使用 `/xs-riscv-manual` 校验的最新正式版：**v20260120**（`latest_verified`，来源 <https://docs.riscv.org/reference/isa/>）。以下引用均为 Volume II: Privileged Architecture。

1. **§12.4 Sv39: Page-Based 39-bit Virtual-Memory System（印刷页 136，PDF 页 143）**
   - 规范文本：Sv39 指令取指地址须满足 bits 63–39 全等于 bit 38，否则产生 page-fault；27 位 VPN 经三级页表翻译为 44 位 PPN，12 位页内偏移不翻译。
   - 同节（印刷页 137，PDF 页 144）：Sv39 的 PTE 格式中 bits 62–61 保留给 Svpbmt；若未实现 Svpbmt，这两位必须由软件清零，否则产生 page-fault；bits 60–54 为保留位，置位也产生 page-fault。
2. **§12.8 "Svpbmt" Extension for Page-Based Memory Types, Version 1.0（印刷页 141，PDF 页 148）**
   - 规范文本：在 Sv39/Sv48/Sv57 中，叶 PTE 的 bits 62–61 表示 page-based memory type，覆盖对应物理页的 PMA。Table 43 定义编码：0=None（按 PMA），1=NC（Non-cacheable, idempotent, weakly-ordered (RVWMO), main memory），2=IO，3=Reserved for future standard use。叶 PTE 设置 bits 62–61=3 才保留并产生 page-fault；PBMT=NC（1）是已定义合法值。
3. **§3.1.15 Machine Cause (mcause) Register（印刷页 50，PDF 页 57，Table 16）与 §12.1.8 Supervisor Cause (scause) Register（印刷页 120–121，PDF 页 127–128）**
   - Table 16 及 scause 表定义：Exception Code 12 = `Instruction page fault`，Exception Code 1 = `Instruction access fault`，Exception Code 9 = `Environment call from S-mode`。
4. **§3.6 Physical Memory Attributes（印刷页 64，PDF 页 71）**
   - 规范文本：PMA 检查适用于所有经虚拟地址翻译后的物理内存访问；精确捕获的 PMA 违例表现为 instruction/load/store access-fault，区别于虚拟内存 page-fault。
5. **§3.7 Physical Memory Protection（印刷页 72，PDF 页 79）**
   - 规范文本：从不具有执行权限的 PMP 区域取指会产生 instruction access-fault exception。
6. **§12.1.9 Supervisor Trap Value (stval) Register（印刷页 121，PDF 128）**
   - 规范文本：当取指发生 page-fault 等异常且 stval 写入非零值时，stval 包含出错的虚拟地址；对变长指令，可取导致异常的指令片段虚拟地址，而 sepc 指向指令起始地址。因此本案例 `mtval=0x100000420` 位于 32 位 `ret`（`0x10000041e`–`0x100000421`）内部，不单独判为违规。

## 行为对比

| 项目 | 规范要求 / 程序预期 | DUT 实际行为 |
|---|---|---|
| VA `0x10000041e` 的取指 | 经 Sv39 叶 PTE 映射到 PA `0x8002041e`，PTE 为 `0xcf \| (1<<61)`：V/R/W/X/A/D=1，PBMT=NC，bits 60–54=0，合法可执行 | 报告 `mcause=12`（Instruction page fault） |
| 异常原因码 | 合法取指不应产生 page fault；若为 PMP/PMA 拒绝也应是 cause 1（Instruction access fault），不是 cause 12 | `mcause=0xc` |
| `mepc` / `mtval` | 不应发生该异常；最终仅预期 S-mode `ecall`（cause 9） | `mepc=0x10000041e`，`mtval=0x100000420`，软件打印 `SPURIOUS_TRAP` 并计入 `BUG_HITS=1` |
| 参考模型 difftest | 参考模型在该取指处不产生 trap，继续到 `mepc=0x80000144` 的正常执行路径 | NEMU 在提交 PC `0x010000040e` 报 mode/mepc/mtval/mcause 差异（另有参考版本差异导致的 mstatus 行）：`mode right=0x1/wrong=0x3`、`mcause right=0x0/wrong=0xc`、`mepc right=0x80000144/wrong=0x10000041e`、`mtval right=0x0/wrong=0x100000420`，随后 `ABORT at pc = 0x10000040e`（instrCnt=4,261，cycleCnt=102,154） |

## 判定与推理

- **F1（violation）**：`repro.s` 的 `l0_va` 页表项写入 `0xcf | (1<<61)`，其中低 10 位 `0xcf` 含 V=1、R=1、W=1、X=1、A=1、D=1，bits 62–61=1 即 PBMT=NC。规范 §12.4 与 §12.8 明确 PBMT=NC 是已定义的叶 PTE 内存类型，bits 60–54 全零且 bits 62–61 非保留值 3，因此该映射不产生 page fault，指令取指应正常完成。DUT 在 `0x10000041e` 报 instruction page fault 与规范冲突。
- **F2（violation）**：§3.1.15/§12.1.8 将 cause 12 定义为 Instruction page fault。该指令的取指在架构上合法，却提交 `mcause=0xc`（实际运行 `--no-diff` 打印 `SPURIOUS_TRAP=000000000000000c 000000010000041e 0000000100000420`、`BUG_HITS=0000000000000001` 并 `HIT GOOD TRAP at pc=0x800002b8`；NEMU difftest 在 `pc=0x010000040e` 报 `mcause right=0x0/wrong=0xc` 并 ABORT），异常原因码与实际异常条件不符，软件因此观察到虚假 trap。
- **F3（violation）**：程序在 M-mode 设置 `pmpaddr0=-1`、`pmpcfg0=0x1f`（整地址空间 R/W/X 允许），物理目标 `0x8002041e` 是普通主存。即使存在 PMA/PMP 拒绝，§3.6/§3.7 规定应为 instruction access-fault（cause 1），而 DUT 报告 cause 12，说明该异常既不是合法页表翻译失败，也不是 PMA/PMP 拒绝。
- **RTL 对应机制（非规范条文，仅用于解释证据）**：精确 commit `f2145ad6dd` 的 `IPrefetch.scala:471-474` 在 BPU stage-3 s1 flush 时拉高 `itlbFlushPipe`；`Frontend.scala:177-183` 将 `icache.io.itlbFlushPipe` 接到所有 iTLB 端口，包括阻塞式 `ifu.io.iTLBInter` 端口；`IFU.scala:764-765` 对 `PC[2:0]==6` 的 32 位非 RVC 指令产生 `needResend` 并进入阻塞 iTLB 路径；`TLB.scala:701-714` 在 `!q.outsideRecvFlush` 且阻塞端口请求有效并收到 `flush_pipe` 时伪造响应，置 `pf.instr/pf.ld/pf.st` 并清 `pbmt=0`。IFU 随后将 `tlb_exception` 与 PBMT 不匹配异常合并，page fault 优先，最终提交 `mcause=12`。完整波形在 cycle 102192 观察到唯一一次 `pf.io_itlbFlushPipe=1` 与 `itlb.req_out_v_2=1`、`ifu.needResend=1` 重合，`TLB.scala:701-714` 强制返回 `resp2_pf_instr=1`、`resp2_pbmt_0=0`、`resp2_paddr_0=0x80020420`；下一周期 IFU `mmio_exception=1`，随后 trap CSR 更新为 `mcause=12/mepc=0x10000041e/mtval=0x100000420`。

## 覆盖范围与未确认项

- 未把 `mtval=0x100000420` 单独列为违规：§12.1.9 允许取指 page fault 的 stval/mtval 指向导致异常的指令片段虚拟地址，该值落在 32 位 `ret` 指令地址范围内。
- 规范未定义微架构内部 `itlbFlushPipe`/`flushPipe` 握手和 `needResend` 状态机；相关机制依据 exact-commit RTL 源码和程序运行行为确认。
- 共享 `ready-spike.so` 参考运行在程序执行前即因 `tinfo` trigger-CSR 状态差异失败（`right=0x40, wrong=0x1000040`，第一条指令后 ABORT），未用于本规范分析的运行证据；规范判定基于 `--no-diff` 和 NEMU difftest 实际运行及 RTL 源码。
- 仅验证附件程序使用的 PBMT=NC 叶映射，未覆盖其他 PBMT 编码、其他特权级或两阶段翻译组合。

## 参考

- RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120:
  - §3.1.15 Machine Cause (mcause) Register，印刷页 50 / PDF 页 57：<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=57>
  - §3.6 Physical Memory Attributes，印刷页 64 / PDF 页 71：<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=71>
  - §3.7 Physical Memory Protection，印刷页 72 / PDF 页 79：<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=79>
  - §12.1.8 Supervisor Cause (scause) Register，印刷页 120–121 / PDF 页 127–128：<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=128>
  - §12.1.9 Supervisor Trap Value (stval) Register，印刷页 121 / PDF 页 128：<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=128>
  - §12.4 Sv39: Page-Based 39-bit Virtual-Memory System，印刷页 136–137 / PDF 页 143–144：<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=143>
  - §12.8 "Svpbmt" Extension for Page-Based Memory Types, Version 1.0，印刷页 141–142 / PDF 页 148–149：<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=148>
- 程序与运行证据：`case/programs/src/repro.s`、`case/programs/disasm/repro.disasm`、`run/runs/repro.bin-nodiff/emu.log`、`run/runs/repro.bin-nemu/emu.log`。
