# #7028 RISC-V 规范分析

## 来源与版本

- 规范：The RISC-V Instruction Set Manual
- 版本：`v20260120 Official Release`（经 `/xs-riscv-manual` 在线核验为最新正式版；核验时间 `2026-12-23T10:39:24+08:00`）
- 卷：
  - Volume II: Privileged Architecture — PDF：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf`
  - Volume I: Unprivileged Architecture — PDF：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf`
- 官方文档入口：`https://docs.riscv.org/reference/isa/`
- 页面编号说明：以下同时给出规范印刷页（printed page）与 1-based PDF 页。

## 总体结论

- 总体判定：`violation`（高置信度）
- 本 issue 的 DUT 行为把跨 4KiB 页 store 的高 4 字节写到物理相邻页 `0x80049000`，而不是高页 VA `0x100011000` 按 Sv39 翻译得到的 PA `0x8004a000`，违反以下规范条款。`PBMT=NC` 仅覆盖 PMAs 与缓存/排序属性，不改变地址翻译，不豁免该要求。
- 本问题通过程序自检与 NEMU difftest 架构可见差异确认；不依赖 trap/stval 路径。

## 规范条款与逐项分析

### F1 Sv39 页翻译与页内偏移

- 文献：Privileged Architecture，Volume II，`v20260120`，§12.4.1 Addressing and Memory Protection，印刷页 136，PDF 页 143
- 链接：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=143`
- 要求：Sv39 使用 27-bit VPN 逐级查表得到 44-bit PPN；12-bit 页内偏移（`VA[11:0]`）不参与地址翻译，直接作为物理页内偏移。不同虚拟页可映射到任意物理页，物理上相邻不是架构保证。
- 观测：目标 `stub_smbs` 的跨页 store 高半 VA `0x100011000` 在同一波形中已由页表翻译得到 PA `0x8004a000`（`run/wave_full/smbs2_ncbr-nemu.vcd` cycle 5075 `io_splitStoreResp_bits_paddr=0x8004a000`，cycle 5076 `sqControl.paddr=0x8004a000`），但最终 StoreQueue 于 cycle 6125 将高半写到 `0x80049000`（也未采用低页翻译 PA `0x80048ffc` 的页内高地址 `0x8004a000`）。`0x80049000` 是低页 paddr `0x80048ffc` 对齐后 +8 的物理相邻地址。
- 判定：`violation`。高半写入地址必须来自高半 VA 的翻译结果 `0x8004a000`，不能由低页物理地址加偏移推导。

### F2 跨页边界 misaligned store 分解与两次翻译

- 文献：
  - Privileged Architecture，Volume II，`v20260120`，§15.5.2 Guest-Page Faults，印刷页 176，PDF 页 183（`#page=183`）
  - Unprivileged Architecture，Volume I，`v20260120`，§2.6 Load and Store Instructions，印刷页 34，PDF 页 53（`#page=53`）
- 要求：跨越页边界的 misaligned access 涉及两次地址翻译（规范明确说明 misaligned access 跨页时涉及两个 translation）；Unprivileged §2.6 说明 misaligned load/store 可由 EEI 支持、分解执行或触发 trap，且分解后的访问不保证原子性。无论实现选择何种分解方式，架构上每一部分都应按其所属虚拟页完成地址翻译与权限检查。
- 观测：`run/runs/smbs2_ncbr-selfcheck/emu.log` 与 `run/runs/smbs2_ncbr-nemu/emu.log` 均显示低半写低页正确位置（`p` 读回 `0x4433221111111111`），高半 `0x88776655` 却写到 `q` 所在的物理相邻页 `0x80049000`，而真正高页 `r`（`0x8004a000`）保持哨兵值 `0x3333333333333333`。
- 判定：`violation`。分解本身是允许的实现方式，错误在于高半未使用其所属高虚拟页的翻译地址。

### F3 Svpbmt PBMT=NC 的语义范围

- 文献：Privileged Architecture，Volume II，`v20260120`，§12.8 Svpbmt v1.0，印刷页 141，PDF 页 148，Table 43（`#page=148`）
- 要求：PTE 的 PBMT 字段（bits 62–61）覆盖对应页面的 PMAs；Table 43 规定 PBMT=NC（编码 1）为 non-cacheable、idempotent、weakly-ordered（RVWMO）、main memory。PBMT 是对该页物理内存访问属性的修饰，不改变 Sv39 VPN→PPN 翻译结果，也不允许把访问落到另一页。
- 观测：本程序按 issue 描述为跨页 store 设置 `SMB_PBMT`，高页映射 PBMT=NC 并正确翻译到 PA `0x8004a000`；错误路径将高半写到 `0x80049000`，与 PBMT 属性无关，是翻译结果/地址选择错误。
- 判定：`violation`（辅助条款；即使 PBMT=NC 生效，高半访问地址仍必须是 `0x8004a000`）。

## 未验证项

- 未对 stval/trap CSR 行为作判定：本次复现中目标 store 未触发 store page fault 或 guest-page fault，`--no-diff` 以 GOOD TRAP 结束、`--diff` 由 difftest 因 store commit mismatch 主动 ABORT；不声称 §12.1.9 Supervisor Trap Value 的 stval 规则在本例被违反。
- 未对外部 memory model/缓存一致性工具做独立形式化验证：本分析仅依据规范条款、EMU 运行日志与波形观测。
- 未验证 issue 描述中的两个 control 程序（`smbs2_ncnb.bin`、`smbs2_cbr.bin`）的规范行为，因为本包未运行它们。

## 证据引用

- 程序与反汇编：`case/programs/src/smbs2_ncbr.s`、`case/programs/disasm/smbs2_ncbr.disasm`（`800002cc: sd a4,0(t0)`）
- difftest 日志：`run/runs/smbs2_ncbr-nemu/emu.log`（REF `0x8004a000` vs DUT `0x80049000`，data `0x88776655`，mask `0x0f`）
- 自检日志：`run/runs/smbs2_ncbr-selfcheck/emu.log`（`p4433221111111111 q2222222288776655 r3333333333333333`）
- 波形分析：`report/wave_analysis_report.md`、`report/wave_analysis.json`（cycle 5069 拆分、5075 翻译 `0x8004a000`、5417 错误 flush、6125 fallback `0x80049000`）
- RTL 源码（精确 commit `9c53db086a3b5bfe7a95a57e18de0e9662d64a38`）：`src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:641-645`、`src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:1205,1209,1251`、`src/main/scala/xiangshan/backend/rob/RobBundles.scala:210-212`、utility `2f0743f...:CircularQueuePtr.scala:>`
