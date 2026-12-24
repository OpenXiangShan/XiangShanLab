# #7093 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/amo-refill-replay-selfcheck/emu.log`、`run/runs/amo-control-selfcheck/emu.log`、`case/programs/disasm/amo-refill-replay.disasm`、`src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala:80,466-467,479-485,857-864,897-901`、`src/main/scala/xiangshan/mem/pipeline/AtomicsUnit.scala:337-369`

## 规范依据

- 手册版本：The RISC-V Instruction Set Manual, Volume I: Unprivileged Architecture，`v20260120`（`latest_verified`，最新已验证正式版），https://docs.riscv.org/reference/isa/v20260120/
- 卷/章节：Volume I（Unprivileged）§13.4 "Zaamo" Extension for Atomic Memory Operations
- 页码：手册第 72 页 / PDF 第 91 页
- 规范原文：
  > The atomic memory operation (AMO) instructions perform read-modify-write operations for multiprocessor synchronization and are encoded with an R-type instruction format. These AMO instructions atomically load a data value from the address in rs1, place the value into register rd, apply a binary operator to the loaded value and the original value in rs2, then store the result back to the original address in rs1.
- 规范要求：`amoadd.d rd, rs2, (rs1)` 必须作为一次原子 read-modify-write 执行：从 rs1 所指地址原子地读取原值，把该原值写入 rd，对原值和 rs2 相加，再把结果写回原地址。对被检查的这一次动态 AMO 指令而言，rd 必须得到该指令首次且唯一一次修改前的内存旧值，内存必须只被该指令修改一次。

## 行为对比

- Issue/架构期望：`amo-refill-replay.bin` 在 `0x80000174` 执行 `amoadd.d t0,t1,(a4)`（`t1=1`，`a4=DATA+64*s+8`，初始内存值为 0）时，每一次动态 AMO 都应使 `t0=0`、内存最终为 1；64 个 set 全部通过后 `s8=0`，程序以 `a0=s8=0` 在 `0x800001b0` 执行 `HIT GOOD TRAP`。`amo-control.bin` 通过 `prefetch.r` 消除 B/C 的 BtoT miss，作为正常对照应得到 `HIT GOOD TRAP`。
- 实际 RTL 行为：`amo-refill-replay.bin` 在 `--no-diff` 下以 `a0=s8>0` 结束并输出 `HIT BAD TRAP at pc = 0x800001b0`。MainPipe 在 `s2_grow_perm_fail` 时仍以 `s2_req.isAMO` 产生 replay 响应（MainPipe.scala:897），且同一 refill 请求满足 `s2_can_go_to_s3`（MainPipe.scala:479-485）继续到 s3 执行 AMO 并产生 hit 响应；AtomicsUnit 在 `s_cache_resp` 收到 miss+replay 后返回 `s_cache_req`（AtomicsUnit.scala:357-361），重发请求，导致同一次动态 AMO 在硬件上执行两次。第二次执行读取到第一次执行写入的值 1，使返回值和内存检查失败，与一次原子 read-modify-write 的架构语义不符。
- 偏差与证据：动态 AMO 在两次执行中分别返回 0/1 并连续两次修改同一内存位置；Issue 带 difftest 日志记录 `atomic instr mismatch goldenMem, mem: 0x0, t: 0x1, op: 0xf, addr: 0x808000c8`；本包 `amo-refill-replay-selfcheck` 输出 `HIT BAD TRAP`，而 `amo-control-selfcheck` 输出 `HIT GOOD TRAP`，差异归因于同一 `amoadd.d` 指令的 BtoT 升级路径。

## 判定与推理

- 为什么构成规范违背：§13.4 把 AMO 定义为原子 read-modify-write，并要求在 rd 中返回从内存原子读出的旧值，再把结果写回原地址。同一动态 `amoadd.d` 在 RTL 中执行两次，使第二次执行把第一次执行写入的 1 当成旧值返回并再次写回，既改变了 rd 应得到的原值（应为 0），也使内存效果不同于单次原子加一（应为 1），直接违反 AMO 的原子 read-modify-write 架构语义。
- 是否属于实现定义、未规定、扩展或 draft 行为：`amoadd.d` 是已批准 A/Zaamo 扩展中的标准指令；issue 环境和程序使用标准 RV64GC（包含 A 扩展）。`--no-diff` 自检程序本身不依赖参考模型，但其失败由 RTL 重复执行 AMO 引起；上游修复提交 `f2145ad6dd8cd2568711123c28ea5859ef1a60f6`（`fix(MainPipe): do not replay an AMO refill on BtoT grow-permission failure (#7169)`，提交说明 `Fixes #7093`）也确认了该 RTL 缺陷。
- 替代解释或反例：若两次执行由软件重复发出两条 `amoadd.d`，则返回值 1、内存 2 是合法程序语义；但本包反汇编在 `0x80000174` 只有一条 `amoadd.d`，且 `amo-control.bin` 在同一位置执行同一指令但无 BtoT miss 时通过，故排除程序自身重复指令或参考模型差异。

## 覆盖范围与未确认项

- 已核对章节：Volume I `v20260120` §13.4 "Zaamo" Extension for Atomic Memory Operations，印刷页 72-73 / PDF 页 91-92；§13.1 "Specifying Ordering of Atomic Instructions"（用于确认 AMO 编码与 LR/SC/AMO 关系，印刷页 67 / PDF 页 86）。
- 未核对 / 待确认：本包使用 `--no-diff` 自检，未接入 NEMU/Spike 参考库重现 issue 的原始 difftest goldenMem 日志；原始 difftest 行为来自 issue 描述。规范文本没有使用“exactly once”字样，本报告的一次性要求在“原子 read-modify-write 并在 rd 返回修改前原值”的规范定义下推导，不等同于额外规范条款。

## 参考

- https://docs.riscv.org/reference/isa/v20260120/
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=91
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=92
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=86
