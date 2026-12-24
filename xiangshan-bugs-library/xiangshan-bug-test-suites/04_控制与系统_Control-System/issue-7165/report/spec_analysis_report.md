# #7165 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/hgpf_v4_m.bin-nemu/emu.log`（L83-L91、L184-L186）、`run/runs/hgpf_v4_hs.bin-nemu/emu.log`（L83-L91、L184-L186）、波形 `report/wave_analysis.json` 的 `R1.W2`/`R2.W2`、RTL `120f25407b` 的 `TrapEntryMEvent.scala`/`TrapEntryHSEvent.scala`/`CSREvent.scala`
- 违规要点：instruction guest-page fault 的 `mtval2`/`htval` 必须为 `0` 或故障 GPA 右移 2 位（高位清零）。DUT 在 `satpFlushFirstFetchFault` 路径写入 `0x3fffffe000000400`，等于把合法 41 位 Sv39x4 GPA `0x0000008000001000` 的 bit39 符号扩展成 `0xffffff8000001000` 后再右移 2 位；该值既不是 0，也不是任何合法 GPA 的 2-bit-shifted 表示，违反 §15.4.4、§15.2.8 与 §15.5.2。DUT 错误值与 issue 报告值 `0x3FFF_FFE0_0000_0400` 完全一致。

## 规范依据

- 手册版本：The RISC-V Instruction Set Manual, Volume II: Privileged Architecture，`v20260120`（`latest_verified`，由 `/xs-riscv-manual` 核验为最新正式版），https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf
- 核验日期：2026-12-23
- 卷/章节与页码（印刷页 / PDF 页）：
  - Volume II §15.4.4 `Machine Second Trap Value (mtval2) Register`：印刷页 173 / PDF 第 180 页
  - Volume II §15.2.8 `Hypervisor Trap Value (htval) Register`：印刷页 161 / PDF 第 168 页
  - Volume II §15.5 / §15.5.2 `Two-Stage Address Translation` / `Guest-Page Faults`：印刷页 176 / PDF 第 183 页
  - Volume II §12.1.11 `Supervisor Address Translation and Protection (satp) Register`：印刷页 126 / PDF 第 133 页
  - Volume II §12.2.1 `Supervisor Instructions`（SFENCE.VMA 顺序规则）：印刷页 128 / PDF 第 135 页
  - Volume II §15.6.3 `Transformed Instruction or Pseudoinstruction for mtinst or htinst` 与 Table 56：印刷页 185 / PDF 第 192 页（续至印刷页 186 / PDF 第 193 页）
  - Volume II §15.6.1 Table 50（cause 20 = Instruction guest-page fault）：印刷页 179 / PDF 第 186 页

### F1 — §15.4.4 Machine Second Trap Value (mtval2) Register

- 规范原文：
  > When a guest-page-fault trap is taken into M-mode, mtval2 is written with either zero or the guest physical address that faulted, shifted right by 2 bits.
  >
  > mtval2 is a WARL register that must be able to hold zero and may be capable of holding only an arbitrary subset of other 2-bit-shifted guest physical addresses, if any.
- 规范要求：M-mode 收到 guest-page fault 时，`mtval2` 只能写 0 或故障 GPA 右移 2 位；WARL 只允许支持 0 与部分 2-bit-shifted GPA 值，不允许带符号扩展高位的非法值。
- 期望：对于 `hgpf_v4_m`，DUT 实际采用的故障点为旧 VS 映射 `VA 0x80031000 → GPA 0x0000008000001000` 的 G-stage 转换失败，合法值为 `0` 或 `0x0000002000000400`（issue 表期望值 `0x0000_0020_0000_0400`）。若采用 NEMU 合法选择的新 `vsatp` 根页表项隐含访问故障点 GPA `0x0000008000000010`，合法值为 `0` 或 `0x0000002000000004`。
- 实测：NEMU 快照 `run/runs/hgpf_v4_m.bin-nemu/emu.log:83-91` 给出 `mtval2=0x0000002000000004`；`:184` difftest 记录 `mtval2 ... right = 0x0000002000000004, wrong = 0x3fffffe000000400`。波形 `R1.W2`（cycle 9021）中 `mcause=0x14`、`mepc=0x80031000`、`mtval=0x80031000`、`mtval2=0x3fffffe000000400`。
- 判定：`violation`。`0x3fffffe000000400` 是 `SignExt(0x0000008000001000, 64) = 0xffffff8000001000` 右移 2 位的结果，带有高 24 位符号扩展 1；它既不是 0，也不是任何合法 41 位 GPA 右移 2 位的值。与 issue 报告的错误值 `0x3FFF_FFE0_0000_0400` 完全一致。

### F2 — §15.2.8 Hypervisor Trap Value (htval) Register

- 规范原文：
  > When a guest-page-fault trap is taken into HS-mode, htval is written with either zero or the guest physical address that faulted, shifted right by 2 bits.
- 规范要求：HS-mode 收到 guest-page fault 时，`htval` 只能写 0 或故障 GPA 右移 2 位。
- 期望：`hgpf_v4_hs`（`medeleg` 将 cause 20 委托到 HS-mode）DUT 故障 GPA 同为 `0x0000008000001000`，合法值 `0` 或 `0x0000002000000400`；NEMU 故障点 GPA `0x0000008000000010` 对应 `0` 或 `0x0000002000000004`。
- 实测：`run/runs/hgpf_v4_hs.bin-nemu/emu.log:83-91` NEMU 快照 `htval=0x0000002000000004`；`:184` 记录 `htval ... right = 0x0000002000000004, wrong = 0x3fffffe000000400`。波形 `R2.W2`（cycle 9062）`scause=0x14`、`sepc=0x80031000`、`stval=0x80031000`、`htval=0x3fffffe000000400`。
- 判定：`violation`。与 F1 同源：`TrapEntryHSEvent` 的 `satpFlushFirstFetchFault` 分支把 `trapPcGPA` 经 `genTrapVA` 按 Sv39 虚拟地址符号扩展后写入 `htval`，`0x3fffffe000000400` 既非 0 也非合法 GPA>>2。

### F3 — §15.5 / §15.5.2 Two-Stage Address Translation; Guest-Page Faults

- 规范原文：
  > On a guest-page fault, CSR mtval or stval is written with the faulting guest virtual address as usual, and mtval2 or htval is written either with zero or with the faulting guest physical address, shifted right by 2 bits.
  >
  > When a guest-page fault is not due to an implicit memory access for VS-stage address translation, a nonzero guest physical address written to mtval2/htval shall correspond to the exact virtual address written to mtval/stval.
- 规范要求：guest-page fault 的 `mtval`/`stval` 写故障 guest virtual address，`mtval2`/`htval` 写 0 或故障 GPA 右移 2 位。
- 期望：VAR=5 对照无 `csrw satp`，VA `0x80031000` 经旧 VS 映射到 GPA `0x0000008000001000` 并在 G-stage 失败，`mtval2`/`htval` 应为 `0x0000002000000400`；VAR=4 DUT 实际旧映射故障 GPA 同为 `0x0000008000001000`，期望 `0` 或 `0x0000002000000400`。
- 实测：VAR=5 两个对照 `hgpf_v5_m`/`hgpf_v5_hs` 在波形 `R3.W2`/`R4.W2`（cycle 9021/9062）写入正确 `mtval2`/`htval=0x0000002000000400`，DUT 与 NEMU 无差异；VAR=4 两个用例写入 `0x3fffffe000000400`。
- 判定：`violation`。VAR=5 正常路径证明同一 EMU/参考模型/程序在非 `satpFlushFirstFetchFault` 路径符合 §15.5.2；VAR=4 的偏差定位在 `satpFlushFirstFetchFault` 路径的 `genTrapVA` 格式化，无论故障 GPA 取 RTL 的 `0x0000008000001000` 还是 NEMU 的 `0x0000008000000010`，DUT 输出均不合法。

### F4 — §12.1.11 / §12.2.1 satp 写与 SFENCE.VMA 顺序（解释 difftest right 与 issue 表 expected 的差异）

- 规范原文：
  > Note that writing satp does not imply any ordering constraints between page-table updates and subsequent address translations, nor does it imply any invalidation of address-translation caches.
  >
  > An implicit read of the memory-management data structures may return any translation for an address that was valid at any time since the most recent SFENCE.VMA that subsumes that address.
- 规范要求：`csrw satp`（VS-mode 下写 `vsatp`）后若未执行 `sfence.vma`，实现可以使用旧的有效 VS 转换，也可以使用新 `vsatp` 根页表项的转换；两者均合法。
- 期望与实测：VAR=4 程序在 `0x80030ffc` 写 `satp` 后立即在 `0x80031000` 取指，没有 `sfence.vma`。DUT 使用旧映射 `VA 0x80031000 → GPA 0x0000008000001000` 并在 G-stage 失败；NEMU 使用新 `vsatp` 根页表项隐含访问 `GPA 0x0000008000000010` 并失败。因此 difftest 的 NEMU right `0x0000002000000004`（`0x0000008000000010 >> 2`）与 issue 表中针对旧映射故障的 expected `0x0000002000000400`（`0x0000008000001000 >> 2`）不同，是合法故障点选择不同，不是任一方算错。
- 判定：`implementation_defined`。该实现自由度解释了两个正确值的来源差异；DUT 的规范违规在于把其选中的合法 GPA 错误符号扩展（F1-F3），而非选择旧 VS 映射本身。

### F5 — §15.6.3 / Table 56 mtinst/htinst 伪指令

- 规范原文：
  > For guest-page faults, the trap instruction register is written with a special pseudoinstruction value if: (a) the fault is caused by an implicit memory access for VS-stage address translation, and (b) a nonzero value (the faulting guest physical address) is written to mtval2 or htval. If both conditions are met, the value written to mtinst or htinst must be taken from Table 56; zero is not allowed.
  >
  > `0x00003000` — 64-bit read for VS-stage address translation (RV64)（Table 56，印刷页 186 / PDF 第 193 页）
- 规范要求：仅当故障由隐含 VS-stage 地址转换内存访问引起且 `mtval2`/`htval` 非零时，`mtinst`/`htinst` 必须为 Table 56 伪指令且不得为 0。
- 期望与实测：NEMU 的故障是新 `vsatp` 根页表项的隐含内存访问（GPA `0x0000008000000010`），条件 (a)(b) 成立，必须写 `0x00003000`；NEMU 快照确实为 `0x0000000000003000`（`emu.log:90-91`）。DUT 实际故障是旧 VS 映射得到最终 GPA `0x0000008000001000` 的 G-stage 转换失败，不是对 VS 页表项的隐含内存访问，条件 (a) 不成立，因此 DUT 的 `mtinst`/`htinst=0` 是允许值。
- 判定：`compliant`。difftest 的 `mtinst`/`htinst` right=`0x3000`/wrong=`0x0` 差异是 F4 所述合法故障点选择不同的结果，不单独构成 DUT 规范违规；issue 正文与 `case/attachments/issue-7165/gist/fix.diff` 也只修改 `mtval2`/`htval` 的 gating。

## 行为对比

- Issue/架构期望：对 RTL 实际旧映射故障 GPA `0x0000008000001000`，VAR=4 的 `mtval2`/`htval` 应为 `0` 或 `0x0000002000000400`；VAR=5 对照无 `csrw satp` 应写 `0x0000002000000400`。
- 实际 RTL 行为：VAR=4 M/HS 两用例分别写入 `mtval2`/`htval=0x3fffffe000000400`，difftest 因 `mtval2`/`htval`（以及合法故障点不同导致的 `mtinst`/`htinst`）不一致 ABORT；VAR=5 对照无差异并在波形中写入正确的 `0x0000002000000400`。
- 偏差与证据：`run/runs/hgpf_v4_m.bin-nemu/emu.log:184-186`、`run/runs/hgpf_v4_hs.bin-nemu/emu.log:184-186`、波形 `report/wave_analysis.json` 的 `R1.W2`/`R2.W2` 证明 DUT 写入 `0x3fffffe000000400`；`report/spec_analysis.json` 的 F1-F5 逐条给出规范原文与页码。

## 判定与推理

- 为什么构成规范违背：DUT 在 guest-page fault 时写入的 `mtval2`/`htval` 既不是 0，也不是其实际故障 GPA 的 2-bit-shifted 值，且高 24 位为符号扩展 1，超出任何合法 41 位 GPA>>2 的取值空间；WARL 的裁剪自由度只适用于合法的 2-bit-shifted GPA 子集，不能为带符号扩展高位的值开脱。
- 是否属于实现定义/未规定行为：故障点在旧映射与新根页表项之间的选择属于 §12.1.11/§12.2.1 允许的实现行为（F4）；但故障 GPA 的编码格式不是实现定义，§15.4.4/§15.2.8/§15.5.2 明确要求 0 或 GPA>>2。
- 替代解释或反例：是否可能是 NEMU 对故障 GPA 的选择不同导致误报？NEMU 的 right 值确实对应另一合法故障 GPA，故本报告不把 difftest right 与 issue expected 的数值差异当作违规依据；违规依据是 DUT 自身输出的非法符号扩展值，以及同一 EMU 在 VAR=5 正常路径能输出合法 `0x2000000400`。

## 覆盖范围与未确认项

- 已核对章节：§15.4.4、§15.2.8、§15.5/§15.5.2、§12.1.11、§12.2.1、§15.6.1 Table 50、§15.6.3 与 Table 56，均以 `v20260120 latest_verified` 手册为准。
- 未核对 / 待确认：未构建并运行应用 `gist/fix.diff` 的修复版 EMU；未重跑 issue 的 standalone `tb_trap_gpa.sv`；未穷举 `mtinst`/`htinst` 在所有 guest-page fault 路径上的行为；VAR=4 未添加 `sfence.vma`，因此不主张 NEMU right 与 issue expected 数值相同。

## 参考

- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=180（§15.4.4，印刷页 173）
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=168（§15.2.8，印刷页 161）
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=183（§15.5/§15.5.2，印刷页 176）
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=133（§12.1.11，印刷页 126）
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=135（§12.2.1，印刷页 128）
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=192（§15.6.3 与 Table 56，印刷页 185；续至 PDF 193）
- RTL 源（commit `120f25407b34454154b8ef8a5605784ceac908b0` 仓库相对路径）：`src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/TrapEntryMEvent.scala`、`TrapEntryHSEvent.scala`、`CSREvent.scala`
- `case/attachments/issue-7165/description.md`、`case/attachments/issue-7165/gist/hgpf.S`、`case/attachments/issue-7165/gist/fix.diff`
