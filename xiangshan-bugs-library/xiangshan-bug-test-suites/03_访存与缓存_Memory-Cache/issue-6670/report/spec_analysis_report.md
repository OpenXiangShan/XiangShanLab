# #6670 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/xs_ppn_high_perm-nemu/emu.log`、`run/runs/xs_ppn_high_perm_s4-nemu/emu.log`、`run/runs/xs_ppn_high_perm_s5-nemu/emu.log`、`case/programs/disasm/xs_ppn_high_perm.disasm:114`、`case/programs/disasm/xs_ppn_high_perm_s4.disasm:114`、`case/programs/disasm/xs_ppn_high_perm_s5.disasm:114`、`run/wave/xs_ppn_high_perm-nemu_window.vcd`、`run/wave/xs_ppn_high_perm_s4-nemu_window.vcd`、`run/wave/xs_ppn_high_perm_s5-nemu_window.vcd`、`report/wave_analysis.json`
- RTL 证据：`src/main/scala/xiangshan/cache/mmu/MMUConst.scala:144-172`、`MMUBundle.scala:805-818,851-852`、`PageTableWalker.scala:184-193,260-266,1483-1487`、`L2TLB.scala:932-939`、`TLB.scala:455-473,499-547`（commit `09453ff8f44e`）

## 规范依据

### 1. 页表项权限检查必须先于物理地址形成并触发 page fault

- 手册版本：RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release（https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf）
- 卷/章节：Volume II §12.3.2 Virtual Address Translation Process；§12.4 Sv39 规定 Sv39 沿用同一算法，仅 `LEVELS=3`、`PTESIZE=8`。
- 页码：§12.3.2 手册第 134 页 / PDF 第 141 页；§12.4 手册第 136-137 页 / PDF 第 143-144 页
- 规范原文（step 6）：
  > 6. Determine if the requested memory access is allowed by the pte.u bit, given the current privilege mode and the value of the SUM and MXR fields of the mstatus register. If not, stop and raise a page-fault exception corresponding to the original access type.
- 规范原文（step 8）：
  > 8. Determine if the requested memory access is allowed by the pte.r, pte.w, and pte.x bits. If not, stop and raise a page-fault exception corresponding to the original access type.
- 规范要求：到达叶 PTE 后，step 6 先检查 `U/SUM/MXR`，step 8 检查 `R/W/X`；任一检查失败都必须立即停止翻译并抛出与原始访问类型对应的 page fault。因此，s4（U=1、S-mode、`SUM=0`）必须在 step 6 报 load page fault（`mcause=13`），s3（W=0 store）和 s5（X=0 instruction fetch）必须在 step 8 分别报 store/AMO page fault（`15`）和 instruction page fault（`12`）。

### 2. 只有翻译成功后才能用完整 PTE PPN 形成物理地址

- 卷/章节：Volume II §12.3.2 Virtual Address Translation Process，step 10；§12.4 Sv39
- 页码：§12.3.2 手册第 134 页 / PDF 第 141 页；§12.4 手册第 136-137 页 / PDF 第 143-144 页
- 规范原文（step 10）：
  > 10. The translation is successful. The translated physical address is given as follows:
  > ⚫ pa.pgoff = va.pgoff.
  > ⚫ If i>0, then this is a superpage translation and pa.ppn[i-1:0] = va.vpn[i-1:0].
  > ⚫ pa.ppn[LEVELS-1:i] = pte.ppn[LEVELS-1:i].
- 规范原文（§12.4）：
  > The algorithm for virtual-to-physical address translation is the same as in Section 12.3.2, except LEVELS equals 3 and PTESIZE equals 8.
- 规范要求：step 10 仅在步骤 1-9 全部通过后到达。物理地址由完整 `pte.ppn` 形成，Sv39 的 `pte.ppn` 为 44 位，且 §12.4 明确不允许窄物理地址实现忽略高位 PPN。本案例四个叶 PTE 的完整 PPN 为 `0x80000080006`（PTE bit 53 即 PPN bit 43），超过 XiangShan DefaultConfig 的 41 位 PPN（`PAddrBits=53`，可表示的 PPN 仅 41 位）；该物理地址无效条件只能在权限检查通过并进入 step 10 后出现，不能在 s3/s4/s5 中抢先覆盖 page fault。

### 3. PMA 违规属于 access fault，与 page fault 类别不同

- 卷/章节：Volume II §3.6 Physical Memory Attributes
- 页码：手册第 64 页 / PDF 第 71 页
- 规范原文：
  > Precisely trapped PMA violations manifest as instruction, load, or store access-fault exceptions, distinct from virtual-memory page-fault exceptions.
- 规范要求：翻译得到的物理地址若不在可实现/可访问的物理内存或 PMA 范围内，应按访问类型触发 access fault；但权限检查失败时仍必须按规定触发 page fault，不能以物理地址/PMA 的 access fault 替代更早的权限 page fault。只有权限允许的 s6 进入 step 10 后，因完整 PPN 指向无效物理地址而报 load access fault（`mcause=5`）才符合规范流程。

### 4. mcause 编码与翻译过程中的异常优先级

- 卷/章节：Volume II §3.1 Machine-Level CSRs，Table 16（mcause）与 Table 17（Synchronous exception priority）
- 页码：Table 16 手册第 50 页 / PDF 第 57 页；Table 17 手册第 51 页 / PDF 第 58 页
- 规范表格与原文：
  - Table 16：`mcause=1/5/7` 分别为 instruction/load/store-or-AMO access fault；`mcause=12/13/15` 分别为 instruction/load/store-or-AMO page fault。
  - Table 17：
    > During address translation for an explicit memory access: 13, 15, 5, 7 First encountered page fault or access fault
    > When a virtual address is translated into a physical address, the address translation algorithm determines what specific exception may be raised.
- 规范要求：翻译期间的异常类型由 §12.3.2 算法首先遇到的失败决定。由于 s3/s4/s5 在 step 6 或 step 8 已因权限失败停止，首先遇到的是 `15/13/12` 对应的 page fault，而不是进入 step 10 后才可能出现的 access fault。

## 行为对比

三个附件程序均在 RTL commit `09453ff8f44e`、`DefaultConfig`、1 core、bundled NEMU 参考下运行，均以 `diff_mismatch` 结束：

| case | 程序与反汇编 | 叶 PTE 权限与访问 | 规范/REF 期望 | RTL 实际 | 运行证据 |
|---|---|---|---|---|---|
| s3 | `xs_ppn_high_perm.bin`；`case/programs/disasm/xs_ppn_high_perm.disasm:114` 为 `800020ea: e718 sd a4,8(a4)`（展开 `00e73423`） | `D A R V`（W=0），S-mode `sd` | step 8 失败 → store/AMO page fault `15` | store/AMO access fault `7` | `run/runs/xs_ppn_high_perm-nemu/emu.log:61,87,185` |
| s4 | `xs_ppn_high_perm_s4.bin`；`case/programs/disasm/xs_ppn_high_perm_s4.disasm:114` 为 `800020ea: 00873e03 ld t3,8(a4)` | `D A U X W R V`（U=1、S-mode `SUM=0`），`ld` | step 6 失败 → load page fault `13` | load access fault `5` | `run/runs/xs_ppn_high_perm_s4-nemu/emu.log:61,87,185` |
| s5 | `xs_ppn_high_perm_s5.bin`；`case/programs/disasm/xs_ppn_high_perm_s5.disasm:114` 为 `800020ea: 000700e7 jalr a4` | `D A W R V`（X=0），跳转至 `0x40003000` 取指 | step 8 失败 → instruction page fault `12` | instruction access fault `1` | `run/runs/xs_ppn_high_perm_s5-nemu/emu.log:60-61,87,185` |

- s3：RTL 在 `0x800020ea` 报 `cause=0x7`；REF 状态为 `mcause=0xf, mepc=0x800020ea, mtval=0x40001008`；difftest 报 `right=0xf / wrong=0x7`。
- s4：RTL 在 `0x800020ea` 报 `cause=0x5`；REF 状态为 `mcause=0xd, mepc=0x800020ea, mtval=0x40002008`；difftest 报 `right=0xd / wrong=0x5`。
- s5：RTL 在 `0x800020ea` 提交 `jalr a4` 后在 `0x40003000` 取指并报 `cause=0x1`；REF 状态为 `mcause=0xc, mepc=0x40003000, mtval=0x40003000`；difftest 报 `right=0xc / wrong=0x1`。
- s6 控制例（`D A X W R V`，权限允许的 `ld`）：issue 描述 NEMU 与 Spike 均报 load access fault `5`，XiangShan 也为 `5`。本包未单独执行 s6（三份程序的 difftest 均在各自首个不匹配 case 处停止），但该行为与 step 10 形成完整 PPN 后再检查物理地址的规范顺序一致。

## 判定与推理

- 为什么构成规范违背：§12.3.2 的步骤顺序是规范算法的一部分。s3/s4/s5 的叶 PTE 权限分别明确禁止 store、S-mode 访问 U 页、instruction fetch，因此必须在 step 6/8 以对应 page fault（`15/13/12`）结束。RTL 在页表遍历阶段将高 PPN 直接标记为 `ppn_af`，并在 L1 TLB 中用 `!af` 屏蔽 `ldPermFail`/`stPermFail`/`instrPermFail`，使尚未进入 step 10 的访问提前得到 access fault（`7/5/1`），直接改变了规范规定的异常码和优先级。
- 源码因果链：
  - `MMUConst.scala:144-172`：DefaultConfig 下 `PAddrBits=53`、`ppnLen=41`、`ptePPNLen=44`、`gvpnLen=38`，因此 PTE PPN 的高位 `ppn_high` 可非零。
  - `MMUBundle.scala:805-818`：`PteBundle.isPf()` 只检查 PTE 编码/保留位、PBMT、非叶位、`!V`、W-without-R、NAPOT 和错位 superpage，不包含 `U/SUM/MXR` 与访问类型 `R/W/X` 权限检查。
  - `MMUBundle.scala:851-852`：`PteBundle.isAf() = !(ppn_high === 0.U) && perm.v`，对任何有效且高位 PPN 非零的 PTE 无条件给出 access-fault 指示。
  - `PageTableWalker.scala:184-193,260-266`：`ppn_af = pte.isAf()`，并由 `resp_af` 在页表遍历响应中返回，早于 L1 TLB 权限检查；`PageTableWalker.scala:1483-1487` 的 `// accessFault > pageFault > ppn_af` 仅覆盖 PTE 级编码检查。
  - `L2TLB.scala:932-939`：`isPf = pte_in.isPf(...) || !pte_in.isLeaf()`，而 `isAf = pte_in.isAf() && ... && !isPf`，因此对于权限本身不被允许的叶 PTE，`isAf` 仍可与后续 TLB 权限失败并存。
  - `TLB.scala:455-473,499-547`：L1 TLB 计算 `modeCheck`、`ldPermFail`、`stPermFail`、`instrPermFail`，但用 `!af` 屏蔽 `hasPf` 及各命令的 `pf`，并在 `af` 置位时直接输出 access fault，导致权限 page fault 被高 PPN 的 access fault 抢先覆盖。
- 是否属于实现定义或未规定行为：步骤 6/8/10 的顺序和“权限失败必须停止并报对应 page fault”是规范性算法，不是实现定义选项。手册未单独逐字规定“PTE PPN 超出实现物理地址宽度且权限允许时应报哪个具体异常码”；本报告依据 step 10 形成的物理地址、§3.6 的 PMA/access-fault 区分、Table 16/17 的编码与优先级，以及 NEMU/Spike 对 s6 的行为，判定权限允许时应报 load access fault `5`。这一细节不影响 s3/s4/s5 的违规判定。
- 替代解释排除：不能把高 PPN 叶 PTE 解释为编码保留或无效 PTE。Sv39 的 PTE bit 53 位于 44 位 PPN 字段内，而不是保留位；且权限位与本 case 的页表结构均已由程序重建和运行日志确认。程序与配置也未引入偏差：3 个原始 BIN 与重建源逐字节一致，EMU commit/config/cores 精确匹配。

## 覆盖范围与未确认项

- 已核对章节：Volume II §3.1 Table 16/17、§3.6 Physical Memory Attributes、§12.3.2 Virtual Address Translation Process、§12.4 Sv39。
- 未确认项：
  - issue 描述的 VS-mode G-stage 变体（期望 store guest-page fault `23` 且 `mtval2` 置位，RTL 报 store access fault `7`）未随附独立二进制，本包未直接运行验证。
  - s6 控制例（权限允许、期望/实际均为 load access fault `5`）和无 difftest 时的 `res_8`（`0x800021c0`）终态未在本包单独执行；本包三个程序的 difftest 均在各自首个错误 case 处中止。
  - 本包未单独运行 Spike；Ref 行为来自 issue 描述与 bundled NEMU（commit `4cf9983`，其源码 commit 无法仅由 `.so` 二进制独立验证）。
  - 波形分析覆盖主程序运行的目标 PC 与 CSR 可观测状态；未直接读取页表遍历器/TLB 内部信号，精确修复方案需 RTL owner 确认。

## 参考

- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=141
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=143
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=144
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=71
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=57
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=58
- https://github.com/OpenXiangShan/XiangShan/issues/6670
- RTL commit `09453ff8f44e9d2b526e6149c60e1dc3f08c7192`: `src/main/scala/xiangshan/cache/mmu/MMUConst.scala`, `MMUBundle.scala`, `PageTableWalker.scala`, `L2TLB.scala`, `TLB.scala`
