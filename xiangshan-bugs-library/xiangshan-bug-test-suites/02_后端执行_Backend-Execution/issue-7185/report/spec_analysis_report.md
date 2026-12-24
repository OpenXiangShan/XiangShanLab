# #7185 RISC-V 规范分析：BranchUnit 越界目标故障时 sepc/stval/htval 高位零扩展截断

- Issue：`#7185`（https://github.com/OpenXiangShan/XiangShan/issues/7185）
- 规范版本核验：`/xs-riscv-manual` 于 2026-12-23 查询，`--check-update` 返回官方最新版 `v20260120`（Active edition v20260120，status up to date，来源 https://docs.riscv.org/reference/isa/）。以下页码均来自该版官方 PDF：RISC-V Privileged Architecture, Volume II, v20260120，https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf 。
- 总体判定：`overall_verdict = violation`，置信度 `high`
- 运行时证据：本包在精确匹配 kunminghu-v2 commit `be04022a013780b1c6d81b6dfff0cc9804aa7dd2` / DefaultConfig / 1 core 的 trace-enabled EMU 上实际运行 `case/programs/bin/branchunit_fault_selfcheck.bin`，Case 2 触发 `EX_IGPF`（scause=0x14）并记录 `sepc=0x3fffffffc00`、`stval=0x3fffffffc00`、`htval=0x1ffffffffff00`；issue 报告的完整目标为 `0xfffffffffffffc00`，对应 GPA 右移 2 位应为 `0x3fffffffffffff00`。运行日志与波形引用见 `run/runs/branchunit_fault_selfcheck-selfcheck/emu.log`、`run/result.json` 与 `report/wave_analysis.json`。

## 规范要求与命中条款

### F1：sepc 在 S-mode 异常时必须写入完整 64 位 faulting virtual address

- 卷/章：Volume II Privileged，§12.1.7 Supervisor Exception Program Counter (sepc) Register
- 印刷页 119 / PDF 第 126 页（https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=126）
- 规范原文要点：`sepc` 是 WARL 寄存器，必须能保存所有有效虚拟地址，不必能保存所有无效地址；实现可将非法的写入地址转换为另一个非法地址，但不得拒绝/改写合法虚拟地址；陷入 S-mode 时硬件将 `sepc` 写为被中断指令或发生异常的虚拟地址。
- 期望：Case 2 的 branch target `0xfffffffffffffc00` 在支持 Sv39x4/Sv48x4 的 64 位虚拟地址空间中是规范要求的 canonical（sign-extended）地址；trap 时 `sepc` 应为完整 64 位 `0xfffffffffffffc00`。
- 实际：`sepc=0x3fffffffc00`，高 10 位被零扩展截断为非 canonical 地址。
- 判定：`violation`。规范允许 WARL 对**无效**写入地址做转换，但这里完整目标本身是有效 canonical 虚拟地址，硬件却因 BranchUnit 未把完整 fullTarget 送到异常路径而截断，属于规范违反。

### F2：stval 在 instruction guest-page fault 时必须保存 faulting virtual address

- 卷/章：Volume II Privileged，§12.1.9 Supervisor Trap Value (stval) Register，以及 §15.5.2 Guest-Page Faults
- 印刷页：§12.1.9 印刷页 121–122 / PDF 第 128–129 页（https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=128）；§15.5.2 印刷页 176 / PDF 第 183 页（https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=183）
- 规范原文要点：取指断点、访问故障或页故障时 `stval` 写入 faulting virtual address；`stval` 是 WARL，必须能保存所有有效虚拟地址和 0，不必能保存所有无效地址，可将无效地址转换为另一个无效地址。§15.5.2 明确 guest-page fault 时 `stval` 按通常规则写入 faulting guest virtual address，非零 `htval` 对应的 GPA 应与 `stval` 中的精确虚拟地址匹配（隐式访问除外）。
- 期望：Case 2 指令 guest-page fault 的 faulting guest virtual address 为完整 64 位 `0xfffffffffffffc00`，因此 `stval` 应为 `0xfffffffffffffc00`。
- 实际：`stval=0x3fffffffc00`，与 `sepc` 一同被零扩展截断，且非 canonical。
- 判定：`violation`。同样是有效 canonical 地址被截断，而非规范允许的无效值归一化。

### F3：htval 在 instruction guest-page fault 时记录 faulting GPA 右移 2 位

- 卷/章：Volume II Privileged，§15.2.8 Hypervisor Trap Value (htval) Register，以及 §15.5.2 Guest-Page Faults、§15.6 Traps 异常 cause 表
- 印刷页：§15.2.8 印刷页 161 / PDF 第 168 页（https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=168）；§15.5.2 印刷页 176 / PDF 第 183 页（https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=183）；§15.6 cause 表印刷页 179 / PDF 第 186 页（https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=186）
- 规范原文要点：guest-page fault 陷入 HS-mode 时 `htval` 写入 0 或 faulting guest physical address 右移 2 位；对于 instruction guest-page fault，非零 `htval` 的 GPA 应与 `stval` 指示的 faulting 部分对应。cause 表中 20 为 Instruction guest-page fault，10 为 Environment call from VS-mode。
- 期望：完整目标 `0xfffffffffffffc00` 对应的 GPA 右移 2 位为 `0x3fffffffffffff00`（issue 与自检程序期望值），`scause=20`（0x14）。
- 实际：`scause=0x14` 正确，但 `htval=0x1ffffffffff00`，是截断地址 `0x3fffffffc00 >> 2` 的值，缺少高位。
- 判定：`violation`。`htval` 非零且必须与 `stval` 对应的精确 faulting GPA 匹配；截断后的 `stval`/`htval` 配对源于同一 truncated PC 缺陷，违反 §15.2.8/§15.5.2。

### F4：Sv39/Sv48 及相关扩展的 canonical 地址规则（支撑“完整目标为有效地址”结论）

- 卷/章：Volume II Privileged，§12.4.1 Addressing and Memory Protection Sv39、§12.5.1 Addressing and Memory Protection Sv48、§15.2.18 vsatp
- 印刷页：§12.4.1 印刷页 136 / PDF 第 143 页（https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=143）；§12.5.1 印刷页 137 / PDF 第 144 页（https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=144）；§15.2.18 印刷页 167 / PDF 第 174 页（https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=174）
- 规范原文要点：Sv39 有效地址 64 位中 bits 63–39 必须全等于 bit 38，否则 page fault；Sv48 要求 bits 63–48 全等于 bit 47；`vsatp` 控制 VS-stage 地址翻译，Bare 模式禁用 VS-stage。
- 期望：目标 `0xfffffffffffffc00` 在 Sv39x4 下 bits 63–39 全为 1 且 bit 38 为 1，在 Sv48x4 下 bits 63–48 全为 1 且 bit 47 为 1，是合法 canonical 地址（随后因 G-stage 映射缺失/越界而触发 guest-page fault）；被截断的 `0x3fffffffc00`/`0x7fffffffffff4` 高位为 0，属于不同且非 canonical 的地址，故不能用 WARL 允许转换无效地址来辩护。
- 判定：支撑 F1–F3 的 `violation` 结论。

## 归因与限定

- 规范违例的直接原因是硬件在异常路径保存了截断后的地址：`BranchUnit.scala:37-45,64` 按 `shouldBeSext` 构造/截断 `redirect.bits.pc`，`:65-67` 硬编码 `backendIAF/IPF/IGPF := false.B` 且 `:53` 仅以 `dataModule.io.mispredict` 门控 `redirect.valid`；warm-BPU Case 2 不产生 redirect，`TrapTvalMod.scala:27-48` 因 `hasBackendFault=false` 不更新 tval，最终 `CSREvent.scala:76-116` 对 Sv39x4/Sv48x4 做 `ZeroExt(addr.take(42)/addr.take(51),64)`，把高位清零。
- 规范分析仅覆盖上述已核验条款；未验证其他实现定义行为、其他特权配置或未运行修复版 RTL。规范引用来自官方最新版 v20260120，未使用离线缓存替代核验。
