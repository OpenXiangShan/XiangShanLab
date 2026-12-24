# RISC-V 规范分析 #7307

- Issue：XiangShan kmhv2 #7307（`Frontend: sinval.vma after prefetch.i G-stage fault leaves iTLB stuck and deadlocks`）
- 手册：`The RISC-V Instruction Set Manual`，edition `v20260120`（经 `/xs-riscv-manual` 核验为 `latest_verified` 最新正式版；Volume I Unprivileged / Volume II Privileged）
- 总体判定：`violation`（置信度 `high`）
- 结论摘要：`prefetch.i` 作为 cache-block prefetch HINT，在 G-stage `X=0` 的页上不应触发异常；程序确实未在 `prefetch.i` 处陷入。但 `sfence.w.inval; sinval.vma zero, zero; ...; sfence.inval.ir` 是 Svinval 规定的合法序列，按 Volume II §12.9 必须等价于同参数的 `SFENCE.VMA`；缺陷 RTL 在 `sinval.vma` 后遗留 iTLB `need_gpa=1`/`resp_gpa_refill=0`，使后续正常取指 miss 永远 replay 而不发 PTW 请求，程序无法执行到 `sfence.inval.ir`，永久停顿。对照 `control-sfence.bin`（以 `sfence.vma` 替换 `sinval.vma`）和 `control-no-gpf.bin`（G-stage `X=1`）均打印 `PASS` 并 `HIT GOOD TRAP`，隔离出 `SINVAL.VMA` 与 G-stage `X=0` 的交互路径。

## 规范条目

### F1. `prefetch.i` HINT 语义（Volume I §20.4.2.2，手册第 102 页 / PDF 第 121 页）

> A cache-block prefetch instruction is permitted to access the specified cache block whenever a load instruction, store instruction, or instruction fetch is permitted to access the corresponding physical addresses. If access to the cache block is not permitted, a cache-block prefetch instruction does not raise any exceptions and shall not access any caches or memory. During address translation, the instruction does not check the accessed and dirty bits and neither raises an exception nor sets the bits.

- 期望：`prefetch.i` 访问 G-stage `X=0` 的 `0x400f1000` 是 HINT，不产生架构异常；也不得破坏后续正常取指的翻译状态。
- 观察：程序在三个 `prefetch.i`（`0x400f0024`/`0x400f002c`/`0x400f0034`，反汇编器以 `ori zero,...` 显示其编码）处未触发异常；失败发生在 `sinval.vma` 之后的正常取指。
- 判定：`compliant`（就 `prefetch.i` 本身不触发异常而言）；其微架构副作用导致的停顿在 F2/F4 评估。
- 证据：`case/programs/src/sinval-prefetchi-deadlock.s`、`case/programs/disasm/sinval-prefetchi-deadlock.disasm`、`run/runs/sinval-prefetchi-deadlock.bin-nodiff/emu.log`、`run/runs/control-no-gpf.bin-nemu/emu.log`。

### F2. Svinval 序列等价性（Volume II §12.9，手册第 143 页 / PDF 第 150 页）

> When executed in order (but not necessarily consecutively) by a single hart, the sequence SFENCE.W.INVAL, SINVAL.VMA, and SFENCE.INVAL.IR has the same effect as a hypothetical SFENCE.VMA instruction in which:
> - the values of rs1 and rs2 for the SFENCE.VMA are the same as those used in the SINVAL.VMA,
> - reads and writes prior to the SFENCE.W.INVAL are considered to be those prior to the SFENCE.VMA, and
> - reads and writes following the SFENCE.INVAL.IR are considered to be those subsequent to the SFENCE.VMA.

- 期望：程序在 VS 模式按序执行 `sfence.w.inval`（`0x400f0014`）、`sinval.vma zero, zero`（`0x400f0038`）、900 条 `addi` sled 与 `sfence.inval.ir`（`0x400d0000`），序列等价于 `SFENCE.VMA`，程序应到达 `sfence.inval.ir` 并打印 `PASS`、以 `HIT GOOD TRAP`（`pc=0x80000314`）结束。
- 观察：`sinval-prefetchi-deadlock.bin` 未到达 `0x400d0000`；`--no-diff` 在 `pc=0x400c02fc` 报 `EXCEEDING CYCLE/INSTR LIMIT`（`instrCnt=14,544, cycleCnt=30,000`）；NEMU difftest 在同一 PC 报 `No instruction of core 0 commits for 15000 cycles, maybe get stuck`，随后 `s8 different at pc = 0x00400c02fc, right = 0x000000000000015a, wrong = 0x0000000000000159` 并 `ABORT`。对照 `control-sfence.bin` 打印 `PASS` 并 `HIT GOOD TRAP`。
- 判定：`violation`。
- 推理：RTL `DecodeUnit.scala:448-460` 对 `SINVAL_VMA` 未置 `flushPipe`，而 `TLB.scala:337-345` 仅在 `isitlb && flush_pipe(i)` 时清理 `need_gpa`；`sinval.vma` 的 `flush_mmu=1` 不会清除 iTLB 的 `need_gpa`/`resp_gpa_refill`。随后 `TLB.scala:599-609` 对每个正常取指 miss 走 `need_gpa && !need_gpa_req_match && !resp_gpa_refill` 分支，只回 replay、不发 PTW 请求，永久停顿。
- 证据：`case/programs/src/sinval-prefetchi-deadlock.s`、`case/programs/disasm/sinval-prefetchi-deadlock.disasm`、`run/runs/sinval-prefetchi-deadlock.bin-nodiff/emu.log`、`run/runs/sinval-prefetchi-deadlock.bin-nemu/emu.log`、`run/runs/control-sfence.bin-nodiff/emu.log`。

### F3. `SINVAL.VMA` 权限与虚拟指令异常（Volume II §12.9，手册第 143 页 / PDF 第 150 页）

> SINVAL.VMA, HINVAL.VVMA, and HINVAL.GVMA require the same permissions and raise the same exceptions as SFENCE.VMA, HFENCE.VVMA, and HFENCE.GVMA, respectively. ... When hstatus.VTVM=1, an attempt to execute SINVAL.VMA in VS-mode also raises a virtual-instruction exception.

- 期望：本程序在 `hstatus.VTVM=0` 的 VS 模式执行 `sinval.vma zero, zero`，不应触发虚拟指令/非法指令异常。
- 观察：日志中 `0x400f0038` 没有异常陷入；NEMU difftest 的失败是 sled 中 `s8` 值差异，而不是 `sinval.vma` 处的 trap。
- 判定：`compliant`。
- 证据：`case/programs/src/sinval-prefetchi-deadlock.s`、`run/runs/sinval-prefetchi-deadlock.bin-nemu/emu.log`。

### F4. 两阶段翻译 G-stage 权限（Volume II §15.5，手册第 176 页 / PDF 第 183 页）

> Access type permissions—readable, writable, or executable—are checked during G-stage translation the same as for VS-stage translation.

- 期望：G-stage PTE 对 GPA `0xa0000000`（VA `0x400f1000` 的映射）`X=0`，拒绝该页取指；`prefetch.i` HINT 不触发异常（F1），而可执行的 `0x400c0000`/`0x400d0000`/`0x400f0000` 正常取指应能继续翻译执行。
- 观察：G-stage `X=0` 被进入 `need_gpa` 路径处理；但在 `sinval.vma` 之后，正常可执行页的取指 miss 永久 replay，程序无法推进。`control-no-gpf.bin` 将 `0x400f1000` 的 G-stage PTE 改为 `X=1` 后打印 `PASS` 并 `HIT GOOD TRAP`。
- 判定：`violation`（G-stage 权限编码本身正确，但后续合法取指无法完成翻译，破坏两阶段翻译的架构进展语义；与 F2 同根因）。
- 证据：`case/programs/src/sinval-prefetchi-deadlock.s`、`run/runs/sinval-prefetchi-deadlock.bin-nodiff/emu.log`、`run/runs/control-no-gpf.bin-nemu/emu.log`、`src/main/scala/xiangshan/cache/mmu/TLB.scala:337-345`、`src/main/scala/xiangshan/cache/mmu/TLB.scala:599-609`。

### F5. 内存管理 fence（Volume II §15.5.3，手册第 176 页 / PDF 第 183 页）

> When V=1, the virtual-address argument to SFENCE.VMA is a guest virtual address within the current virtual machine, and the ASID argument is a VS-level ASID within the current virtual machine.

- 期望：`control-sfence.bin` 用 `sfence.vma zero, zero` 替换 `sinval.vma zero, zero`，应完成同一路径并 `PASS`/`HIT GOOD TRAP`。
- 观察：`control-sfence.bin` 输出 `PASS`，`Core 0: HIT GOOD TRAP at pc = 0x80000314`，`instrCnt=15,166`（实际 cycleCnt 见 `run/runs/control-sfence.bin-nodiff/emu.log`）。
- 判定：`compliant`。
- 证据：`case/programs/src/control-sfence.s`、`case/programs/disasm/control-sfence.disasm`、`run/runs/control-sfence.bin-nodiff/emu.log`、`run/runs/control-sfence.bin-nemu/emu.log`。

## 未验证项

- 标准手册不规定微架构内部 `need_gpa` 状态机；根因判定来自 RTL 源码、运行日志与波形证据，规范判定针对架构可见的永久停顿与 Svinval 序列语义。
- 未测试 `hstatus.VTVM=1` 的虚拟指令异常路径；程序在 `VTVM=0` 下运行。
- 未逐一核对 `HINVAL.VVMA`/`HINVAL.GVMA` 或其他扩展与本缺陷的交互。

## 手册来源

- `https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=121`
- `https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=149`
- `https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=150`
- `https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=183`
