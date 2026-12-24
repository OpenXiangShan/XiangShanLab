# #7305 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/prefetch-nc-dram.bin-nemu/emu.log`、`run/runs/prefetch-nc-dram.bin-nodiff/emu.log`、`run/runs/prefetch-nc-mmio.bin-nodiff/emu.log`；RTL `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1037-1038,1237-1242,1555`、`src/main/scala/xiangshan/cache/dcache/DCacheWrapper.scala:1717-1719`（RTL commit `f2145ad6dd`）

## 规范依据

- 手册版本：RISC-V Instruction Set Manual, Volume II (Privileged Architecture) 与 Volume I (Unprivileged ISA), **v20260120 Official Release**（`latest_verified`，2026-12-22 通过 `/xs-riscv-manual` 的 `lookup.py --check-update` 核验为官方最新版；https://docs.riscv.org/reference/isa/v20260120/）
- 卷/章节：
  - Volume II §12.8 "Svpbmt" Extension for Page-Based Memory Types, Version 1.0
  - Volume I §20.4.2.2 Page-Fault, Guest-Page-Fault, and Access-Fault Exceptions
  - Volume I §20.6.3 Cache-Block Prefetch Instructions
  - Volume I §20.7.5-20.7.7 prefetch.i / prefetch.r / prefetch.w
- 页码：
  - Volume II §12.8：手册第 141 页 / PDF 第 148 页（Table 43、PBMT 覆盖 PMA、别名一致性说明）；手册第 142 页 / PDF 第 149 页（不同 cacheability 属性的别名导致一致性丢失）
  - Volume I §20.4.2.2：手册第 102 页 / PDF 第 121 页
  - Volume I §20.6.3：手册第 107 页 / PDF 第 126 页（起始）至第 108 页 / PDF 第 127 页（Zicbop 指令表）
  - Volume I §20.7.7 prefetch.w：手册第 111 页 / PDF 第 130 页
- 规范原文：
  > Table 43. Encodings for PBMT field in Sv39, Sv48, and Sv57 PTEs.
  > PMA 0 None; NC 1 Non-cacheable, idempotent, weakly-ordered (RVWMO), main memory; IO 2 Non-cacheable, non-idempotent, strongly-ordered (I/O ordering), I/O.
  > "In Sv39, Sv48, and Sv57, bits 62-61 of a leaf page table entry indicate the use of page-based memory types that override the PMA(s) for the associated memory pages."
  > "When Svpbmt is used with non-zero PBMT encodings, it is possible for multiple virtual aliases of the same physical page to exist simultaneously with different memory attributes. ... In such cases, the behaviors dictated by the attributes (including coherence, which is otherwise unaffected) may be violated."
  > "Accessing the same location using different cacheability attributes may cause loss of coherence."（Volume II §12.8 末段，手册第 142 页）
  > "A cache-block prefetch instruction is permitted to access the specified cache block whenever a load instruction, store instruction, or instruction fetch is permitted to access the corresponding physical addresses. If access to the cache block is not permitted, a cache-block prefetch instruction does not raise any exceptions and shall not access any caches or memory."（Volume I §20.4.2.2）
  > "A prefetch.w instruction indicates to hardware that the cache block ... is likely to be accessed by a data write (i.e. store) in the near future. An implementation may opt to cache a copy of the cache block in a cache accessed by a data write in order to improve memory access latency, but this behavior is not required."（Volume I §20.7.7）
- 规范要求：PBMT=NC 是页级内存属性，覆盖 PMA，要求对应物理页以 non-cacheable、幂等、RVWMO 主存语义访问；PBMT=IO 要求 non-cacheable、非幂等、强 I/O 序语义。Zicbop 预取是 HINT，只能在与 load/store/fetch 同样被允许访问的物理地址上访问缓存块；它不得改变架构可见的缓存一致性语义。软件用同一物理地址的 cacheable 别名（PBMT=PMA）与 non-cacheable 别名（PBMT=NC）访问时，两种 cacheability 属性之间的交互不得导致数据陈旧。

## 行为对比

- Issue/架构期望：`prefetch.w` 访问映射为 `PBMT=NC` 的页时，应遵守该页的 non-cacheable 属性，不得在 L1D 中分配可缓存行；随后经 `PBMT=NC` 的 store 直接写入 DRAM 后，经 `PBMT=PMA` 的 cacheable 别名 load 应读到新值 `0xdeadbeefcafebabe`。MMIO（CLINT `0x38000100`，`PBMT=NC` 或 `IO`）上的预取不得向 MMIO 地址发出 cache line 的 TileLink `AcquireBlock`。
- 实际 RTL 行为：`LoadUnit.scala:1037` 把 `s1_out.nc` 与 `!s1_prf` 相与，清除了软件预取的 `PBMT=NC` 属性；`s1_out.mmio` 仅对 `Pbmt.isIO` 置位（1038 行）。在 stage 2，`s2_actually_uncache`（1237 行）对 `PBMT=NC` 的预取为 `false.B`，因此 `io.dcache.s2_kill`（1555 行）不置位，预取请求进入 DCache 并在 L1D 中分配缓存行。DRAM 场景下，随后经 `PBMT=NC` 的 store 更新内存为 `0xdeadbeefcafebabe`，经 `PBMT=PMA` 别名 load 命中陈旧 L1D 行读回 `0x1111222233334444`（difftest `t1 different at pc = 0x0080000d04, right = 0xdeadbeefcafebabe, wrong = 0x1111222233334444`；`--no-diff` 打印 `ALIAS_VAL=1111222233334444` 并 HIT BAD TRAP）。MMIO 场景下，DCache 对 MMIO 物理地址发出 TileLink `AcquireBlock`，触发 `DCacheWrapper.scala:1718` 的 `PmemRanges` 断言。
- 偏差与证据：上述行为违背 PBMT=NC 的 non-cacheable 内存属性与不同 cacheability 别名之间的一致性要求（Volume II §12.8，手册第 141-142 页）；同时 `prefetch.w` 作为 HINT 不应导致架构可见的陈旧读或向非主存 PMA 区域发起 cache line 获取（Volume I §20.4.2.2、§20.7.7）。对照 `PBMT=IO` 镜像（`control-io-dram.bin`、`control-io-mmio.bin`）在同一 EMU 上均正确通过，进一步说明缺陷在于软件预取清除了 `PBMT=NC` 属性。

## 判定与推理

- 为什么构成规范违背：Svpbmt 规定 PBMT=NC 覆盖 PMA 并要求 non-cacheable 访问；RTL 对软件预取屏蔽了该属性，导致 L1D 为 NC 页分配缓存行，并在同一物理地址的 cacheable 别名上返回陈旧数据，属于可观测的架构级数据一致性错误。预取虽为 HINT，但规范并未允许 HINT 破坏内存属性语义或导致陈旧读；对 MMIO 地址发起 cacheable line 获取还触发 RTL 内部 `PmemRanges` 断言中止。
- 是否属于实现定义、未规定、扩展或 draft 行为：PBMT 编码与 NC/IO 语义由已批准的 Svpbmt 1.0 明确定义（v20260120 手册）；Zicbop 预取为已批准扩展，是否实际分配缓存行属实现选择，但该选择必须尊重页面的 PBMT 属性。该缺陷不属于实现定义或 draft 行为。
- 替代解释或反例：已通过 `control-io-dram.bin` / `control-io-mmio.bin`（仅把 PTE.PBMT 从 NC 改为 IO）排除程序错误与参考模型错误；NEMU difftest 与 `--no-diff` 自检结果一致；`kunminghu-v3`（`NewLoadUnit.scala`）保留预取的 `isNC` 并在进入 DCache 前 kill，说明该行为并非预期设计。

## 覆盖范围与未确认项

- 已核对章节：Volume II §12.8 Svpbmt（PBMT 编码、覆盖 PMA、别名一致性）；Volume I §20.4.2.2、§20.6.3、§20.7.5-20.7.7（预取权限、异常与 HINT 语义）。
- 未核对 / 待确认：未进一步核对 PMP/PMA 章节中具体实现定义的内存区域划分；MMIO 场景下预取是否允许产生非缓存 line 获取取决于平台 PMA 定义，但 RTL 内部 `PmemRanges` 断言明确表明该事务在本实现中不合法。

## 参考

- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=148
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=149
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=121
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=126
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=130
- `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala`（RTL commit `f2145ad6dd`）
- `src/main/scala/xiangshan/cache/dcache/DCacheWrapper.scala`（RTL commit `f2145ad6dd`）
