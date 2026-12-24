# #7304 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/btot-lost-store.bin-nemu/emu.log`（`[ERROR][time=9027] ...missQueue.entries_1: BtoT request will never evict a way`；`cacheid=1,mask=ff,realpaddr=0x85014820: Refill test failed!`；`Gold: 5a5a5a5a5a5a5a5a...` / `Core: 1111222233334444...`；`Core 0: HIT BAD TRAP at pc = 0x80000570`）、`run/runs/btot-lost-store.bin-selfcheck/emu.log`、对照 `run/runs/control-noprobe.bin-nemu/emu.log` 与 `run/runs/control-noprobe.bin-selfcheck/emu.log`；波形证据 `report/wave_analysis.json` / `report/wave_analysis_report.md`（完整波形 `run/wave_full/*.vcd` 分析后清理，派生窗口 `run/wave/*_window.vcd`）；RTL 证据 `src/main/scala/xiangshan/cache/dcache/mainpipe/MissQueue.scala:1268-1284,706-715`、`src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala:375-394,1047-1054,906-946` @ `f2145ad6dd8cd2568711123c28ea5859ef1a60f6`。
- 核心判断：Core 0 在 `0x8000047c` 执行的 `sd t0,0(s8)`（写 `0x5a5a5a5a5a5a5a5a` 到 `0x85014800`）已由 ROB 在 cycle 9013 提交；随后 DCache 因 `btot_ways_for_set` 的 OR 归并错误在 `entries_0` store miss 上锁存 `occupy_way=0x0`，以 `s3_way_en=0x0` 完成（data/meta/tag 写全部 no-op，仅 `store_hit_resp` 确认完成），导致该 store 静默丢失；同 hart 后续 `ld` 在 cycle 9247 提交并读到旧值 `0x1111222233334444`。该执行违反 RVWMO 的 Load Value Axiom 与 load/store 架构语义。

## 规范依据

- 手册版本：*The RISC-V Instruction Set Manual, Volume I: Unprivileged Architecture*，`v20260120`，`latest_verified`（2026-12-22 经 `/xs-riscv-manual` 核验为最新正式版）
- 官方入口：`https://docs.riscv.org/reference/isa/v20260120/`
- 补充手册：无（本判定仅依赖 Volume I Unprivileged Architecture；未以特权/虚拟化章节作为判据）

### F1 Load and Store Instructions（`violation`）

- 卷/章节：Volume I §2.6 Load and Store Instructions
- 页码：手册第 33 页 / PDF 第 52 页
- 规范原文：
  > Loads copy a value from memory to register rd. Stores copy the value in register rs2 to memory.
- 规范要求：Store 将 rs2 的值写入内存，load 从内存读取值到 rd；已提交的 store 必须对其后同 hart 的 load 可见（规范另在 RVWMO 中给出精确的 load value 规则）。
- 期望行为：Core 0 在 0x8000047c 执行 sd t0,0(s8) 将 0x5a5a5a5a5a5a5a5a 写入 0x85014800；该 store 已由 ROB 提交。随后 0x800004c0 的 ld s4,0(s8) 应读回 0x5a5a5a5a5a5a5a5a。
- 观察行为：波形 cycle 9013 ROB lane0 提交 0x8000047c (debug_instr=0x005c3023, commitType=0x3 store)，但 DCache entries_0 的 store miss 在 cycle 9083 以 s3_way_en=0x0 完成，data/meta/tag 写端口 valid 而 way_en=0（全部 no-op），仅通过 store_hit_resp id=0 确认完成；cycle 9245 difftest_refill 返回 data_0=0x1111222233334444；cycle 9247 ld 0x800004c0 提交，emu.log 报 Refill test failed (addr 85014800 Gold 5a5a... Core 1111...)，程序随后在 0x80000570 触发 XSTrap。
- 判定推理：store 指令已提交，但后续同地址 load 未观察到该 store 写入的值，而是读到旧值 0x1111222233334444，直接违背 store 写入内存并由后续 load 读回的架构语义；根因是 DCache 写端口 way_en=0 导致阵列写入被静默丢弃。
- 证据引用：`run/runs/btot-lost-store.bin-nemu/emu.log`、`run/runs/btot-lost-store.bin-selfcheck/emu.log`、`report/wave_analysis.json`、`report/wave_analysis_report.md`、`case/programs/disasm/btot-lost-store.disasm`

### F2 Load Value Axiom（`violation`）

- 卷/章节：Volume I §18.1.4.1 Load Value Axiom
- 页码：手册第 89 页 / PDF 第 108 页
- 规范原文：
  > Each byte of each load i returns the value written to that byte by the store that is the latest in global memory order among the following stores:
  >
  >  1. Stores that write that byte and that precede i in the global memory order
  >  2. Stores that write that byte and that precede i in program order
- 规范要求：每个 load 的每个字节必须返回在其 global memory order 中（或 program order 中）写该字节的最近 store 所写的值。
- 期望行为：同 hart 的 store 0x8000047c (sd t0,0(s8), 写 0x5a5a5a5a5a5a5a5a 到 0x85014800) 在 program order 上先于 load 0x800004c0 (ld s4,0(s8))；load 必须返回 0x5a5a5a5a5a5a5a5a。
- 观察行为：波形 cycle 9013 store 已提交；cycle 9083 store miss 以 way_en=0 完成（无阵列写入）；cycle 9245 difftest_refill_data_0=0x1111222233334444，cycle 9247 load 提交后读到旧值；emu.log L55833-55836 显示 Gold 0x5a5a... / Core 0x1111...。
- 判定推理：store 在 program order 上先于 load 且写入同一 8 字节地址；load 返回的 0x1111222233334444 不是该 store 写入的值。无论选择何种满足 PPO 的 global memory order，load 都无法合法返回旧值，故 Load Value Axiom 被违反。
- 证据引用：`report/wave_analysis.json`、`report/wave_analysis_report.md`、`run/runs/btot-lost-store.bin-nemu/emu.log`

### F3 Memory Model Axioms（`violation`）

- 卷/章节：Volume I §18.1.4 Memory Model Axioms
- 页码：手册第 89 页 / PDF 第 108 页
- 规范原文：
  > An execution of a RISC-V program obeys the RVWMO memory consistency model only if there exists a global memory order conforming to preserved program order and satisfying the load value axiom, the atomicity axiom, and the progress axiom.
- 规范要求：程序执行只有在存在满足 preserved program order 且满足 load value axiom、atomicity axiom、progress axiom 的 global memory order 时才遵守 RVWMO。
- 期望行为：该 2-core 程序的执行应遵守 RVWMO，存在满足全部公理的 global memory order。
- 观察行为：同 hart 的 committed store 0x8000047c 与后续 load 0x800004c0 之间没有任何其他 store 写 0x85014800（程序在中间仅做 fence 与读取同步标志），但 load 读到旧值 0x1111222233334444；store 在 cycle 9083 因 way_en=0 未写入阵列，load 在 cycle 9245 从 L2 取回旧值。
- 判定推理：Load Value Axiom 是 RVWMO 的必要条件；F2 已证明其被违反，因此不存在满足全部公理的 global memory order，该执行不遵守 RVWMO。
- 证据引用：`report/wave_analysis_report.md`、`case/programs/src/btot-lost-store.s`、`run/runs/btot-lost-store.bin-nemu/emu.log`

### F4 Definition of the RVWMO Memory Model（`violation`）

- 卷/章节：Volume I §18.1 Definition of the RVWMO Memory Model
- 页码：手册第 85 页 / PDF 第 104 页
- 规范原文：
  > Under RVWMO, code running on a single hart appears to execute in order from the perspective of other memory instructions in the same hart, but memory instructions from another hart may observe the memory instructions from the first hart being executed in a different order.
- 规范要求：RVWMO 下，单 hart 代码从该 hart 其他 memory 指令视角看按顺序执行；内存一致性模型规定 load 可返回的值。
- 期望行为：store 0x8000047c 与 load 0x800004c0 同属 Core 0，从 Core 0 自身 memory 指令视角应按 program order 观察；load 应看到 store 写入的 0x5a5a5a5a5a5a5a5a。
- 观察行为：同一 hart 的 committed store 被静默丢弃，随后 load 读到 0x1111222233334444；该行为不能由跨 hart 乱序观察解释（Core 1 的 amoswap 仅对 0x8500c800 发起 Probe(toN)，不写 0x85014800）。
- 判定推理：§18.1 明确单 hart 内 memory 指令按序可见；本 case 中丢失的 store 与后续 load 在同一 hart，且 Core 1 未写该地址，load 返回旧值无法由多 hart 弱内存序解释。
- 证据引用：`report/wave_analysis_report.md`、`case/programs/src/btot-lost-store.s`、`run/runs/btot-lost-store.bin-nemu/emu.log`

### F5 Load Values（`not_applicable`）

- 卷/章节：Volume I §20.4.1.2 Load Values
- 页码：手册第 100 页 / PDF 第 119 页
- 规范原文：
  > An invalidate operation may change the set of values that can be returned by a load. In particular, an additional condition is added to the Load Value Axiom:
  >
  >  ⚫ If an invalidate operation i precedes a load r and operates on a byte x returned by r, and no store to x appears between i and r in program order or in the global memory order, then r returns any of the following values for x:
- 规范要求：§20.4.1.2 为 cache-block management 的 invalidate 操作向 Load Value Axiom 增加附加条件；它适用于 CMO invalidate，而不是把跨核 coherence Probe 本身定义为架构可见的 load value 例外。
- 期望行为：本程序的 Probe(toN) 是 Core 1 amoswap 对 0x8500c800 触发的缓存一致性失效（Core 0 ProbeQueue 在 cycle 8995 收到，addr=0x8500c800, param=2），不是对 0x85014800 的 CMO invalidate；因此不能以 §20.4.1.2 为 load 返回旧值 0x1111222233334444 提供合法性。
- 观察行为：波形显示 Probe(toN) 在 cycle 9000 于 MainPipe s3 以 way_en=0x8 将 way3 meta 置为 Nothing (meta_coh_state=0x0)，未触及 0x85014800 所在数据；随后 store 0x85014800 在 cycle 9083 以 way_en=0 完成而丢失，load 在 cycle 9245 从 L2 读到旧值。
- 判定推理：§20.4.1.2 的附加条件不适用于本 case 的跨核 coherence Probe；它不构成规范违背的独立依据，也不豁免 §18.1.4.1 的 Load Value Axiom 违反。
- 证据引用：`report/wave_analysis_report.md`、`report/wave_analysis.json`

### F6 Load and Store Instructions（实现特定退出判据）（`not_specified`）

- 卷/章节：Volume I §2.6 Load and Store Instructions（实现特定退出判据）
- 页码：手册第 33 页 / PDF 第 52 页
- 规范原文：
  > Loads copy a value from memory to register rd. Stores copy the value in register rs2 to memory.
- 规范要求：RISC-V 规范不定义自定义指令 0x0005006b (0x6b 自定义 trap 编码) 或仿真器的 HIT BAD TRAP 输出；这些仅作为测试程序的退出/判据，不单独构成规范违背。
- 期望行为：规范层面的判定依据是 committed store 与后续 load 的可见性；程序自定义 trap 指令仅用于将结果报告给仿真器。
- 观察行为：程序在 lost_store_trap 0x80000570 执行 0x0005006b，ROB cycle 9320 提交且 basicDebug_isXSTrap=1；emu.log 输出 Core 0: HIT BAD TRAP at pc = 0x80000570。对照程序在 0x8000052c 以 HIT GOOD TRAP 退出。
- 判定推理：自定义 trap 指令和 HIT BAD TRAP 文本属于实现/测试平台约定，规范未规定；真正违反规范的是 F1–F4 所证实的 committed store 丢失与 Load Value Axiom 违反。
- 证据引用：`case/programs/disasm/btot-lost-store.disasm`、`case/programs/src/btot-lost-store.s`、`run/runs/btot-lost-store.bin-nemu/emu.log`、`report/wave_analysis_report.md`

## 行为对比

| 项目 | 规范/期望 | 实测（DUT） | 结论 |
| --- | --- | --- | --- |
| `0x8000047c` store 提交 | 已提交 store 写入 `0x85014800` 的值为 `0x5a5a5a5a5a5a5a5a` | ROB cycle 9013 提交 `0x8000047c` (`debug_instr=0x005c3023`, `commitType=0x3`) | 提交成立 |
| DCache 写端口 | 写入 8 字节到对应 cache way | cycle 9083 `s3_way_en=0x0`；`io_data_write_valid=1` `data_0=0x5a5a5a5a5a5a5a5a` `wmask=0xff`；`io_meta_write_valid=1` / `io_tag_write_valid=1` 但 `way_en=0`；`io_store_hit_resp_valid=1` `bits_id=0` | 写操作全部 no-op，store 被静默丢弃 |
| 后续同地址 load | 返回 store 写入的 `0x5a5a5a5a5a5a5a5a` | cycle 9245 `difftest_refill_data_0=0x1111222233334444`；cycle 9247 `ld 0x800004c0` 提交；emu.log `Refill test failed! addr: 85014800 Gold: 5a5a... Core: 1111...` | 违反 Load Value Axiom |
| 程序退出 | 读到新值则 `done0` `0x8000052c` GOOD TRAP | 读到旧值，分支跳转 `lost_store_trap`，cycle 9320 提交 `0x80000570` XSTrap，emu.log `HIT BAD TRAP at pc = 0x80000570` | 与缺陷行为一致 |
| 对照 `control-noprobe.bin` | 无 Probe(toN) 时不触发 BtoT 冲突 | `run/runs/control-noprobe.bin-nemu/emu.log`: 无断言/无 Refill test failed，`HIT GOOD TRAP at pc = 0x8000052c`, `instrCnt=9,293`, `cycleCnt=9,265` | 对照通过 |

## 判定与推理

1. 规范层面，同 hart 的 `sd` 先于 `ld`（program order），且 `ld` 访问相同 8 字节。`§18.1.4.1 Load Value Axiom` 要求 `ld` 每个字节返回 program order 或 global memory order 中最近写该字节的 store 所写的值；本 case 中该 store 就是已提交的 `0x8000047c`，因此 `ld` 必须返回 `0x5a5a5a5a5a5a5a5a`。
2. 实际波形显示 store miss 在 `way_en=0` 下完成且未写入任何阵列；后续 load 从 L2 读到旧值 `0x1111222233334444`。这直接违反 `§2.6` 的 load/store 架构语义与 `§18.1.4.1`，并导致 `§18.1.4` 的 RVWMO 公理不成立（不存在满足 Load Value Axiom 的 global memory order）。
3. `§20.4.1.2 Load Values` 的附加条件针对 cache-block management 的 invalidate 操作，本 case 的 `Probe(toN)` 是跨核 coherence 协议事件，不能为旧值提供合法性；`§18.1` 关于单 hart 按序可见的陈述进一步排除多 hart 乱序解释（Core 1 的 `amoswap.d` 只对 `0x8500c800` 发起 probe，未写 `0x85014800`）。
4. 自定义 trap 指令 `0x0005006b` 与 `HIT BAD TRAP` 输出是测试平台/实现约定，规范未规定（F6 `not_specified`）；它不改变上述架构可见的规范违背结论。
5. 结论：`violation`，置信度 `high`。缺陷本质是微架构实现（`btot_ways_for_set` 按位 OR 归并导致重复 way 折叠、PopCount 低估 in-flight BtoT 数；`PriorityEncoderOH(~4'hf)=0` 被锁存为 `occupy_way`；`way_en=0` 写端口 no-op 但 store 仍完成），不是参考模型或测试程序问题。

## 覆盖范围与未确认项

- 已确认：`btot-lost-store.bin` 在 NEMU difftest 与 selfcheck 两种模式均复现（assertion + Refill test failed + HIT BAD TRAP `0x80000570`）；`control-noprobe.bin` 两种模式均 `HIT GOOD TRAP 0x8000052c` 且无断言/无 Refill 错误。
- 已确认：波形 cycle 9013 store 提交、cycle 9083 `s3_way_en=0x0` 写 no-op、cycle 9245 stale refill、cycle 9247 load 提交、cycle 9252 分支、cycle 9320 trap 与 emu.log 一致；R1/R2 波形逐项核对一致。
- 未验证/边界：未核验其他特权级/虚拟化扩展（如 H-extension）下该微架构缺陷的额外影响；本 case 仅运行 M/S 态双核程序。
- 未验证/边界：未对 Core 1 的全部指令与内存序做完整 formal RVWMO 验证；Core 1 在本 case 仅作为 Probe(toN) 触发源。
- 未验证/边界：RISC-V 规范不规定 Probe(toN)/BtoT 等微架构实现细节；本报告只依据规范对架构可见的 load 返回值和内存模型公理判定。

## 参考

- Volume I §2.6 Load and Store Instructions，手册第 33 页 / PDF 第 52 页：https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=52
- Volume I §18.1 Definition of the RVWMO Memory Model，手册第 85 页 / PDF 第 104 页：https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=104
- Volume I §18.1.4 Memory Model Axioms，手册第 89 页 / PDF 第 108 页：https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=108
- Volume I §18.1.4.1 Load Value Axiom，手册第 89 页 / PDF 第 108 页：https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=108
- Volume I §20.4.1.2 Load Values，手册第 100 页 / PDF 第 119 页：https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=119
- Volume I §A.3 Explaining the RVWMO Rules，手册第 603-605 页 / PDF 第 622-624 页：https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=622
- 报告与证据：`report/run_report.md`、`report/wave_analysis_report.md`、`report/wave_analysis.json`、`report/spec_analysis.json`、`run/result.json`、`run/version.json`、`run/wave/wave_manifest.json`。

