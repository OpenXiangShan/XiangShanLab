# #6848 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/mm007f1b-nemu/emu.log:6,189,194,197,198-199`、`run/runs/mm007f1b-nodiff/emu.log:29846,29849-29850`、`case/programs/disasm/mm007f1b.disasm`、`report/wave_analysis.json`

## 规范依据

- 手册版本：RISC-V Instruction Set Manual, Volume II: Privileged Architecture，`v20260120 Official Release`（`latest_verified`，<https://docs.riscv.org/reference/isa/v20260120/>）
- 卷/章节：Volume II §15.5.1 Guest Physical Address Translation；§15.5 Two-Stage Address Translation；§15.5.2 Guest-Page Faults；§15.3.2 Hypervisor Memory-Management Fence Instructions
- 页码：§15.5.1 印刷页 175 / PDF 页 182；§15.5 印刷页 174 / PDF 页 181；§15.5.2 印刷页 176 / PDF 页 183；§15.3.2 印刷页 169-170 / PDF 页 176-177
- 规范原文：
  > Address bits 63:41 must all be zeros, or else a guest-page-fault exception occurs.

  > For any virtual memory access, the original virtual address is converted in the first stage by VS-level address translation, as controlled by the vsatp register, into a guest physical address. The guest physical address is then converted in the second stage by guest physical address translation, as controlled by the hgatp register, into a supervisor physical address.

  > On a guest-page fault, CSR mtval or stval is written with the faulting guest virtual address as usual, and mtval2 or htval is written either with zero or with the faulting guest physical address, shifted right by 2 bits.

  > If hgatp.MODE is changed for a given VMID, an HFENCE.GVMA with rs1=x0 (and rs2 set to either x0 or the VMID) must be executed to order subsequent guest translations with the MODE change—even if the old MODE or new MODE is Bare.
- 规范要求：Sv39x4 G-stage 地址的 `63:41` 位必须全为 0，否则产生 guest-page-fault；两级翻译必须依次经过 VS-stage 和 G-stage，guest-page fault 时 `htval` 写 0 或 faulting GPA 右移 2 位。改变同一 VMID 的 `hgatp.MODE` 后，需要 `HFENCE.GVMA` 且 `rs1=x0` 来约束后续翻译。

## 行为对比

- Issue/架构期望：在同 VMID `hgatp` Bare→Sv39x4 切换及不足的地址特定 `HFENCE.GVMA` 后，目标 GPA `2^41` 只能得到旧 Bare 映射（读 0）或新 Sv39x4 下的 guest-page fault（`scause=0x15`、`htval=0x8000000000`），不得出现任意第三映射。
- 实际 RTL 行为：在精确匹配 commit `fe2288cb09361b65afa26be3f403520c4b496dbf`、`DefaultConfig`、1 core 的 RTL EMU + NEMU 上，`mm007f1b.bin` 在 `pc=0x80000548` 报告 `a1 right=0xbad / wrong=0xdead000012345678`、`scause right=0x15 / wrong=0xd`、`htval right=0x8000000000 / wrong=0`，并 ABORT（`instrCnt=2056`、`cycleCnt=11874`）。no-diff 运行在 50,000 cycle 处停在 `pc=0x80000680`，未打印 `MM007F1B DONE`。
- 偏差与证据：`scause=0xd` 是此前 phase 5 无效 VS PTE walk 留下的状态，而不是 phase 6/7 目标 load 新产生的异常；DUT 因而绕过 G-stage 越界检查并返回 magic 数据。波形在 cycle 11580 观察到 GPF 状态 `scause=0x15、htval=0x8000000000、stval=0x140008000`，在 cycle 11723 观察到保留的 `scause=0xd、stval=0x80000000`，与日志和反汇编一致。

## 判定与推理

- 为什么构成规范违背：§15.5.1 对 Sv39x4 GPA 的 `63:41` 全零要求是规范性约束，违反时必须产生 guest-page fault；§15.5 要求第二级 G-stage 检查不可被绕过。实际 RTL 的 `PageTableWalker.scala:161,173-176,219-229,245-260,323-332` 在 `stage1Hit` 路径复用 stale `pte_valid/pageFault` 并抑制 `gvpn_gpf`，`PageTableCache.scala:220,363-383,651-660,714-732` 又复用 shared tag 缓存响应，使越界 GPA 返回无关页数据。
- 是否属于实现定义、未规定、扩展或 draft 行为：不属于。GPA 越界必须产生 guest-page fault 是已批准规范中的明确要求。需要区分的是 §15.3.2 的 fence 限定：地址特定 `HFENCE.GVMA` 不足时，规范允许历史翻译选择，因此 NEMU 的 new-mode GPF 不能单独作为充分 oracle；但缺少完整 fence 绝不允许第三映射，故 F3 标为 `ambiguous`，而 F1/F2 的越界映射绕过构成 `violation`。
- 替代解释或反例：旧 Bare 映射下目标 GPA 读 0，而 DUT 返回 `0xdead000012345678`；完整 `HFENCE.GVMA x0,x0` 控制实验中同一地址正确产生 GPF。固定 VS PTE、只读目标数据与唯一 magic 布局排除了程序错误和旧映射解释。PA `0x80020000` 的归属由源码、内存布局、唯一数据和对照实验推断，不声称波形直接观察到最终总线 PA。

## 覆盖范围与未确认项

- 已核对章节：Volume II §15.5.1、§15.5、§15.5.2、§15.3.2（`v20260120 Official Release`）。
- 未核对 / 待确认：未运行完整架构合规测试套件；未在修复后的 RTL 上重建 EMU 回归；波形关键窗口不包含最终物理地址总线；目标 PA 0x80020000 由源码和布局推断；NEMU 源提交未记录。

## 参考

- <https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=181>
- <https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=182>
- <https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=183>
- <https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=177>
- `run/runs/mm007f1b-nemu/emu.log`
- `run/runs/mm007f1b-nodiff/emu.log`
- `case/programs/disasm/mm007f1b.disasm`
- `report/wave_analysis.json`
- <https://github.com/OpenXiangShan/XiangShan/issues/6848>
