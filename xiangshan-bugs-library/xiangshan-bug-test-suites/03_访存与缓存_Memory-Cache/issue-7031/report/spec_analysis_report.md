# #7031 RISC-V 规范分析

## 结论摘要

- 规范判定：`not_covered`
- 置信度：`high`
- 对应运行证据：`run/runs/repro_ld.bin-nemu/emu.log`（NEMU `isa mbmc check failed, vaddr=0x000000008060d000, paddr=0x000000008030d000, len=0x8, type=0x1, mode=0x1`，difftest 报 `a3/mode/mstatus/mepc/mtval/mcause` 差异并 `ABORT`）、`run/runs/repro_st.bin-nemu/emu.log`（`Mismatch for store commits`，DUT 提交了 NEMU 未提交的 store）、`run/runs/repro_ld.bin-nodiff/emu.log`（`HIT BAD TRAP at pc = 0x800002ac`，`instrCnt = 6,457, cycleCnt = 7,017`）、`run/runs/repro_st.bin-nodiff/emu.log`（`ABORT at pc = 0x800002c8`，`instrCnt = 6,455, cycleCnt = 7,055`）、`run/runs/control.bin-nodiff/emu.log`（`HIT GOOD TRAP at pc = 0x8000029c`，`instrCnt = 6,463, cycleCnt = 7,159`）；RTL 证据 `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:528,553,566,605,610,692,696,739,829`、`src/main/scala/xiangshan/cache/mmu/L2TLB.scala:713-719,880-881`、`src/main/scala/xiangshan/cache/mmu/MMUBundle.scala:220`、`src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala:166-176,1257-1263` @ `9c53db086a3b5bfe7a95e18de0e9662d64a38`
- 核心判断：`mbmc` CSR `0xbc2`（BMA/BME/CMODE/BCLEAR）及 bitmap check 不在标准 RISC-V 手册中定义；它位于标准划定的 custom read/write CSR 地址段 `0xBC0-0xBFF`，属于实现/平台自定义扩展。因此标准规范无法对“bitmap 拒绝的页是否必须触发 access fault”给出规范性要求，本 issue 的缺陷是 XiangShan 实现内部偏离自身 bitmap check 契约（RTL `PageTableWalker.scala:166-167,1257-1259` 明确以 access fault 表示 bitmap check 失败，NEMU 参考同样以 access fault 处理），而不是标准 RISC-V 规范违背。标准对 access fault 的 cause 编码（5/7）和 `mtval` 语义有明确规定，相关行为本身合规。

## 规范依据

- 手册版本：*The RISC-V Instruction Set Manual, Volume II: Privileged Architecture*，`v20260120`，`latest_verified`（2026-12-22 经 `/xs-riscv-manual` 核验为最新正式版，`Status: up to date`）
- 官方入口：`https://docs.riscv.org/reference/isa/v20260120/`
- 检索结果：在 privileged volume 中以 `mbmc` 检索匹配 0 页；标准手册未定义 `mbmc` CSR、`BME`/`CMODE`/`BMA`/`BCLEAR` 位或 bitmap check 行为。

### F1 `mbmc` CSR 0xbc2 与 bitmap check 属于自定义扩展，标准未定义（`not_covered`）

- 卷/章节：Volume II §2.1 CSR Address Mapping Conventions
- 页码：手册第 15 页 / PDF 第 22 页
- 规范原文：
  > 10   11   11XX   0xBC0-0xBFF   Custom read/write
- 规范要求：标准手册把 CSR 地址 `0xBC0-0xBFF` 划为自定义可读写地址段；§2.1（手册第 13 页 / PDF 第 20 页）同时说明 custom 地址不会被未来标准扩展重新定义。`0xbc2` 落在该自定义段内，标准手册没有定义其字段、bitmap check 算法，也没有规定 bitmap 拒绝的物理页必须产生何种异常。
- 行为对比：Issue/程序期望在 `mbmc.BME=1, CMODE=0` 且 bitmap 拒绝 PA `0x80305000`/`0x8030d000` 时，两个目标访问都触发 access fault（`a0=0`，`HIT GOOD TRAP`）；实际 `repro_ld.bin` 的 load 与 `repro_st.bin` 的 store 未触发 access fault，分别以 `HIT BAD TRAP`/`ABORT` 结束。RTL 与 NEMU 参考都实现该自定义检查：`PageTableWalker.scala:166-167,1257-1259` 将 `bitmap_checkfailed` 并入 `pte.isAf()`/`ppn_af` 以 access fault 表示 bitmap check 失败；NEMU `src/memory/paddr.c:317-327` 在 `isa_bmc_check_permission` 失败时调用 `raise_read_access_fault`/`raise_access_fault`（NEMU commit `de1cb67b`）。
- 判定与推理：由于 MBMC 不在标准手册覆盖范围内，不能据此判定“违反 RISC-V 标准规范”；但可以确认实现自身约定 bitmap check 失败应触发 access fault，而 `PageTableCache.scala:829` 的 stage1 `cf` 取用了当前 check stage 的 live `l0cfs` 而非锁存的 `resp_res.l0.bitmapCheck.cfs`，导致被拒绝 lane 5 被标为有效，违反实现自身的契约。

### F2 access fault 的异常原因编码为 5（load）/ 7（store/AMO）（`compliant`）

- 卷/章节：Volume II §3.1 Machine-Level CSRs（Table 16. Machine cause register values after trap）
- 页码：手册第 50 页 / PDF 第 57 页
- 规范原文：
  > 0   5 Load access fault
  >
  > 0   7 Store/AMO access fault
- 规范要求：load 触发的物理访问拒绝报告 `mcause=5`（Load access fault），store/AMO 报告 `mcause=7`（Store/AMO access fault）。
- 行为对比：NEMU 在 `repro_ld.bin` 的 `ld` 访问 S1 page 5（VA `0x8060d000`，PA `0x8030d000`）时报告 `mcause=5`、`mepc=0x80000244`、`mtval=0x8060d000`（`run/runs/repro_ld.bin-nemu/emu.log` L88）；DUT 在此前 `repro_ld.bin` 的 store 访问 S0 page 5（VA `0x80605000`）时正确报告 `mcause=7`、`mepc=0x8000023c`、`mtval=0x80605000`（同日志 L190-192 的 wrong 值）。`repro_st.bin` 的 store 差异同样是 DUT 未触发 store access fault（`Mismatch for store commits`）。
- 判定与推理：标准 cause 编码被两侧正确使用；本缺陷是 bitmap 拒绝的 lane 被错误标为有效，导致本应发生的 access fault 未发生，而不是 cause 编码错误。

### F3 物理内存保护违规映射为 load/store access-fault（`compliant`，标准对照）

- 卷/章节：Volume II §3.7 Physical Memory Protection
- 页码：手册第 72 页 / PDF 第 79 页
- 规范原文：
  > Attempting to execute a load, load-reserved, or cache-block management instruction which accesses a physical address within a PMP region without read permissions raises a load access-fault exception. Attempting to execute a store, store-conditional, AMO, or cache-block zero instruction which accesses a physical address within a PMP region without write permissions raises a store access-fault exception.
- 规范要求：标准 PMP 对无读/写权限的物理地址访问分别抛出 load/store access-fault；这是标准中“物理地址访问权限拒绝 → access fault”的对应机制。
- 行为对比：本 issue 的 bitmap 检查不是 PMP 规则（测试未配置 PMP 拒绝），但实现把 bitmap check 失败映射到同一类 access-fault 异常（`PageTableWalker.scala:166-167,1257-1259`；NEMU `paddr.c:317-327`），其异常类别与标准 PMP 语义一致。NEMU 参考对 load 报 `mcause=5`，对 store 报 `mcause=7`。
- 判定与推理：标准 PMP 条款只作为 access-fault 语义的对照；MBMC 本身不属于 PMP，不能据此声称 PMP 违规。

### F4 物理内存属性（PMA）违规精确报告为 access-fault（`compliant`，标准对照）

- 卷/章节：Volume II §3.6 Physical Memory Attributes
- 页码：手册第 64 页 / PDF 第 71 页
- 规范原文：
  > Precisely trapped PMA violations manifest as instruction, load, or store access-fault exceptions, distinct from virtual-memory page-fault exceptions.
- 规范要求：标准 PMA 检查失败应精确表现为 instruction/load/store access-fault，而不是 page fault。
- 行为对比：实现将 bitmap check 失败归入 access fault 而非 page fault（`PageTableWalker.scala:166-167`；NEMU `raise_read_access_fault`/`raise_access_fault`），与标准对物理属性检查失败的异常分类一致；本测试的 bitmap 拒绝不是标准 PMA。
- 判定与推理：仅作异常分类对照；MBMC 是独立的自定义检查，不由 PMA 条款覆盖。

### F5 access-fault 的 `mtval` 应写入 faulting virtual address（`compliant`）

- 卷/章节：Volume II §3.1.16 Machine Trap Value (mtval) Register
- 页码：手册第 52 页 / PDF 第 59 页
- 规范原文：
  > If mtval is written with a nonzero value when a breakpoint, address-misaligned, access-fault, page-fault, or hardware-error exception occurs on an instruction fetch, load, or store, then mtval will contain the faulting virtual address.
  >
  > When page-based virtual memory is enabled, mtval is written with the faulting virtual address, even for physical-memory access-fault exceptions.
- 规范要求：若实现为 access-fault 写入非零 `mtval`，该值应为触发访问的虚拟地址；开启分页时即使物理访问失败也写虚拟地址。
- 行为对比：NEMU 对 S1 page 5 的 load 报 `mtval=0x8060d000`（VA），DUT 对 S0 page 5 的 store 报 `mtval=0x80605000`（VA）；两者都等于对应访问的虚拟地址（`run/runs/repro_ld.bin-nemu/emu.log` L88、L191）。`repro_st.bin-nodiff` 与 `control.bin-nodiff` 通过程序自检的 trap 记录判定访问是否 fault，未直接读取 `mtval`。
- 判定与推理：已发生的 access fault 的 `mtval` 取值符合标准；缺陷仍是本应发生的 fault 未发生。

### F6 标准 M-mode 物理访问检查由 PMP/PMA 与可选 mseccfg 控制，MXR/SUM 不影响其 access-fault（`compliant`，标准对照）

- 卷/章节：Volume II §3.1.6.4 Memory Privilege in mstatus Register；§3.1 Machine-Level CSRs（mseccfg.MML / pmpcfg.L）
- 页码：§3.1.6.4 手册第 35 页 / PDF 第 42 页；mseccfg/pmpcfg.L 手册第 58 页 / PDF 第 65 页
- 规范原文：
  > The MXR and SUM mechanisms only affect the interpretation of permissions encoded in page-table entries. In particular, they have no impact on whether access-fault exceptions are raised due to PMAs or PMP.
  >
  > With the current spec M-mode can access any memory region unless restricted by a PMP rule with the pmpcfg.L bit set.
- 规范要求：标准中 M-mode 物理内存访问检查由 PMP/PMA（以及可选 `mseccfg.MML`/Smepmp 扩展）控制，`mstatus.MXR/SUM` 只影响 PTE 权限解释，不影响 PMA/PMP 引起的 access-fault；标准未定义 M-mode 的 bitmap check CSR。
- 行为对比：测试程序在 M-mode 初始化页表与 `mbmc` CSR，随后在 S-mode 执行访问；`mbmc` 检查在 S-mode 访问时生效，NEMU 日志 `mode=0x1`（S-mode）记录 bitmap check 失败。标准手册中 `mbmc` 检索为 0 页，M-mode 自定义检查不受标准条款约束。
- 判定与推理：标准对 M-mode 检查的条款不覆盖 MBMC；实现把自定义 bitmap check 接入与 PMA/PMP 类似的 access-fault 路径，属于实现定义行为。

## 行为对比

- Issue/架构期望：`mbmc.BME=1, CMODE=0`，bitmap 拒绝 S0/S1 page 5（PA `0x80305000`、`0x8030d000`）；DTLB 只接收通过 bitmap check 的 lane；`repro_ld.bin` 与 `repro_st.bin` 的两个目标访问都应触发 access fault，程序 `a0=0` 并 `HIT GOOD TRAP`（`repro_ld` pc `0x80000298`、`repro_st` pc `0x800002a0`）；`control.bin`（pair 之间插入 fence）`HIT GOOD TRAP at pc=0x8000029c`。
- 实际 RTL 行为：
  - `repro_ld.bin --no-diff`：`HIT BAD TRAP at pc = 0x800002ac`（code 1，load 未 fault，store fault），`instrCnt=6,457, cycleCnt=7,017`（`run/runs/repro_ld.bin-nodiff/emu.log` L27926-27927）。
  - `repro_st.bin --no-diff`：`ABORT at pc = 0x800002c8`（code 2，store 未 fault，load fault），`instrCnt=6,455, cycleCnt=7,055`（`run/runs/repro_st.bin-nodiff/emu.log` L8-9）。
  - `control.bin --no-diff`：`HIT GOOD TRAP at pc = 0x8000029c`（code 0），`instrCnt=6,463, cycleCnt=7,159`（`run/runs/control.bin-nodiff/emu.log` L27926-27927）。
  - `repro_ld.bin --diff`：NEMU 在 `ld` 访问 `0x8060d000` 时报告 `isa mbmc check failed` 并取 load access fault（`mcause=5, mepc=0x80000244, mtval=0x8060d000`），DUT 未取 fault；difftest 报 `a3 different ... right = 0x0000000000000000, wrong = 0x5a5a00008030d000` 及 `mode/mstatus/mepc/mtval/mcause` 差异并 `ABORT`（`instrCnt=6,438, cycleCnt=6,935`，`run/runs/repro_ld.bin-nemu/emu.log` L64,L187-194）。
  - `repro_st.bin --diff`：`Mismatch for store commits`，DUT 提交了 PA `0x80305000` 的 store（pc `0x80000240`），NEMU 未提交（`instrCnt=6,424, cycleCnt=6,796`，`run/runs/repro_st.bin-nemu/emu.log` L12,L16-17）。
  - `control.bin --diff`：无差异，`HIT GOOD TRAP at pc = 0x8000029c`（`instrCnt=6,463, cycleCnt=7,159`，`run/runs/control.bin-nemu/emu.log` L27928-27929）。
- 偏差与证据：`PageTableCache.scala:692,696` 在 `stageCheck(1).fire` 将 `check_res`（其中 `cfs = l0cfs`）锁存进 `resp_res`，walker 路径 `toFsm.bitmapCheck.get.cfs` 使用 `resp_res.l0.bitmapCheck.get.cfs`（`:739`）；但 stage1 响应 `stage1.entry(i).cf` 在 `:829` 直接取 live `l0cfs(i)`。当 pair 的另一个请求已进入 check stage 时，`l0cfs` 是后一个请求的 bitmap 结果。`L2TLB.scala:880-881` 用 `cf_equal` 判断 sibling lane 是否可合并，`L2TLB.scala:713-719` 在 `bitmap_enable` 时调用 `ptwResp_to_sector_4kptwResp`；`MMUBundle.scala:220` 的 `addr_low_hit = valididx(vpn(2,0))` 使 L1 TLB 对 lane 5 命中，不再访问 L2TLB，从而绕过 bitmap access fault。

## 判定与推理

- 为什么构成或不构成规范违背：标准 RISC-V 手册没有定义 `mbmc` CSR `0xbc2` 或 bitmap check；`0xbc2` 位于 §2.1 划定的 custom read/write 段 `0xBC0-0xBFF`，因此标准无法判定“bitmap 拒绝是否必须触发 access fault”，总体判定为 `not_covered`。一旦实现自定义该检查，标准中 access fault 的 cause 5/7（§3.1 Table 16）与 `mtval` 写 faulting VA（§3.1.16）条款仍适用；本实现对这些已发生 fault 的编码与 `mtval` 行为合规。缺陷在于实现内部：stage1 `cf` 串用了另一请求的 bitmap 检查结果，导致自定义 bitmap 契约未被正确执行。
- 是否属于实现定义、未规定、扩展或 draft 行为：MBMC/bitmap check 是自定义扩展（实现/平台定义），不是 ratified 标准条款，也不是 draft；报告不将其表述为标准规范违背。issue 的有效性来自 XiangShan RTL 自身实现（`PageTableWalker.scala:166-167,1257-1259` 明确用 access fault 表示 bitmap check 失败）与 NEMU 参考模型的一致行为，以及程序在精确匹配 RTL commit/config/cores 的 EMU 上实际触发 difftest 差异和对照程序通过。
- 替代解释或反例：`control.bin` 在 pair 的 store 与 load 之间插入 fence，两个目标访问均正确 fault 并 `HIT GOOD TRAP`，排除了页表、bitmap 内容、陷阱处理或程序自检逻辑错误；`repro_ld.bin`/`repro_st.bin` 仅在无 fence 的 pair 下分别出现 load/store 目标未 fault，与 `PageTableCache.scala:829` 的跨请求 `cf` 串用机制一致；NEMU 在同一程序上给出符合标准 cause 5/7 与 `mtval` 的期望值。

## 覆盖范围与未确认项

- 已核对章节：Volume II §2.1（custom CSR 地址映射，手册第 13/15 页，PDF 第 20/22 页）；§3.1（mcause Table 16，第 50 页/PDF 57；mseccfg/pmpcfg.L，第 58 页/PDF 65）；§3.1.6.4（MXR/SUM 与 PMA/PMP，第 35 页/PDF 42）；§3.1.16（mtval，第 52 页/PDF 59）；§3.6（PMA，第 64 页/PDF 71）；§3.7（PMP，第 72 页/PDF 79）。检索 `mbmc` 在 privileged volume 匹配 0 页。
- 未核对 / 待确认：未找到标准手册之外的 XiangShan MBMC 正式文档；本报告关于“bitmap check 失败应触发 access fault”的实现契约依据是 RTL 源码（`PageTableWalker.scala:166-167,1257-1259`）与 NEMU 参考实现（`paddr.c:317-327`，commit `de1cb67b`），而非标准手册条款。未核对 S-mode/VS-mode 下其他自定义扩展（如 SMBLOCKCTL）与 MBMC 的交互；本测试只启用 `mbmc.BME=1, CMODE=0`。

## 参考

- Privileged Architecture v20260120：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=22`（§2.1，PDF 第 22 页）、`#page=20`（§2.1，PDF 第 20 页）、`#page=57`（§3.1 Table 16，PDF 第 57 页）、`#page=65`（§3.1 mseccfg/pmpcfg.L，PDF 第 65 页）、`#page=42`（§3.1.6.4，PDF 第 42 页）、`#page=59`（§3.1.16，PDF 第 59 页）、`#page=71`（§3.6，PDF 第 71 页）、`#page=79`（§3.7，PDF 第 79 页）
- 包内证据：`run/runs/repro_ld.bin-nemu/emu.log`、`run/runs/repro_st.bin-nemu/emu.log`、`run/runs/control.bin-nemu/emu.log`、`run/runs/repro_ld.bin-nodiff/emu.log`、`run/runs/repro_st.bin-nodiff/emu.log`、`run/runs/control.bin-nodiff/emu.log`、`case/programs/disasm/repro_ld.disasm`、`case/programs/disasm/repro_st.disasm`、`case/programs/disasm/control.disasm`
- RTL 源码：`src/main/scala/xiangshan/cache/mmu/PageTableCache.scala`、`src/main/scala/xiangshan/cache/mmu/L2TLB.scala`、`src/main/scala/xiangshan/cache/mmu/MMUBundle.scala`、`src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala` @ `9c53db086a3b5bfe7a95a57e18de0e9662d64a38`
- NEMU 参考源码：`src/isa/riscv64/system/mmu.c:1460-1474`、`src/memory/paddr.c:317-328`、`src/isa/riscv64/local-include/csr.h:1290-1297` @ `de1cb67b1a1d1c946ac0e985b869e04470d1719e`
