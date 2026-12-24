# #6215 RISC-V 规范分析

## 结论摘要

- 规范核验结果：`overall_verdict = violation`，`confidence = high`。
- 最新正式版核验：`RISC-V Instruction Set Manual, Volume II: Privileged Architecture`，edition `v20260120`，`edition_status = latest_verified`，来源 `https://docs.riscv.org/reference/isa/v20260120/`（经 `/xs-riscv-manual` 核验；本报告引用的页码与文本均取自该版本）。
- 核心判定：在 VS-mode、`vsatp.MODE = Bare`、`henvcfg.PMM = 11`（PMLEN=16）、`hgatp.MODE = Sv48x4` 时，RISC-V 规范要求 guest-physical address 在进入 G-stage 翻译前应用指针掩码的 “Ignore” 转换（高 16 位清零）。被复现的 RTL 翻译路径未对 G-stage 输入做该掩码，保留了标签位 49:48，导致 Sv48x4 根索引由 0 变为 0x600、读取未初始化零 PTE 并产生错误的 load guest-page fault。该行为违反 §15.5.4、§18.2.2、§18.2.6 与 §15.5.1/Figure 119 的要求；CSR 配置本身（§15.2.5、§15.2.10、§15.2.18、§18.2.7）符合规范。

## 规范依据

### F1 — §15.5.4 Interaction with Pointer Masking（violation）

- 卷/版本：Volume II（Privileged），v20260120，`latest_verified`
- 印刷页 177，PDF 页 184：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=184`
- 原文：

> Guest physical addresses (GPAs) are 2 bits wider than the corresponding virtual address translation modes, resulting in additional address translation schemes Sv32x4, Sv39x4, Sv48x4, and Sv57x4 for translating guest physical addresses to supervisor physical addresses. When running with virtualization in VS/VU mode with vsatp.MODE = Bare, this means that those two bits may be subject to pointer masking, depending on hgatp.MODE and senvcfg.PMM/henvcfg.PMM (for VU/VS mode). If vsatp.MODE != BARE, this issue does not apply.

该节同时明确列出 `PMLEN=16 and hgatp.MODE=sv48x4` 是需要在 `henvcfg.PMM` 改变时执行 `HFENCE.GVMA` 的情形，说明规范正是将高 2 位可能受指针掩码影响作为 Sv48x4 的有效行为。

### F2 — §18.2.2 The “Ignore” Transformation（violation）

- 印刷页 196，PDF 页 203：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=203`
- 原文：

> When applied to a physical address, including guest-physical addresses (i.e., all cases except when the active satp register’s MODE field != Bare), the ignore transformation replaces the upper PMLEN bits with 0. This includes both the case of running in M-mode and running in other privilege modes with Bare address translation mode.
>
> ```
> transformed_effective_address =
>   {{PMLEN{0}}, effective_address[XLEN-PMLEN-1:0]}
> ```

Listing 2 适用于 guest-physical address；本案例 active 翻译为 `vsatp=Bare`，因此带标签地址高 16 位应清零。

### F3 — §18.2.6 Memory Accesses Subject to Pointer Masking（violation）

- 印刷页 198，PDF 页 205：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=205`
- 原文：

> Pointer masking applies to all explicit memory accesses. Currently, in the Base and Privileged ISAs, these are:
>
> ⚫ Base Instruction Set: LB, LH, LW, LBU, LHU, LWU, LD, SB, SH, SW, SD.

`ld` 明确在列；本案例故障指令为 VS-mode 下的 `ld t2,0(a0)`（PC `0x80000164`）。

### F4 — §15.5.1 G-Stage Address Translation / Figure 119（violation）

- 印刷页 175，PDF 页 182：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=182`
- 原文：

> For Sv48x4, an incoming guest physical address is partitioned as shown in Figure 119. This partitioning is identical to that for an Sv48 virtual address as depicted in "Sv48 virtual address, except with 2 more bits at the high end in VPN[3]. Address bits 63:50 must all be zeros, or else a guest-page-fault exception occurs.

Figure 119 给出 Sv48x4 分区：VPN[3]=GPA[49:39]，VPN[2]=GPA[38:30]，VPN[1]=GPA[29:21]，VPN[0]=GPA[20:12]，offset=GPA[11:0]。

### F5 — §15.2.5 henvcfg（compliant）

- 印刷页 159，PDF 页 166：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=166`
- Table 47 规定 PMM 编码：`00` disabled (PMLEN=0)、`01` Reserved、`10` PMLEN=7 (RV64)、`11` PMLEN=16 (RV64)。程序写 `henvcfg=0x300000000`（bits 33:32=11）并回读一致。

### F6 — §15.2.10 hgatp（compliant）

- 印刷页 163，PDF 页 170：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=170`
- MODE=9 为 Sv48x4；Sv48x4 根表为 16 KiB 且 16 KiB 对齐，hgatp.PPN 低 2 位读为 0。程序写 `hgatp=0x9000000000080008`（PPN=0x80008）并使用 16 KiB 对齐的 `g_root=0x80008000`。

### F7 — §15.2.18 vsatp（compliant）

- 印刷页 167，PDF 页 174：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=174`
- vsatp 控制 VS-stage 地址翻译；程序写 `vsatp=0`（Bare），仅 G-stage 生效，波形中 `onlyStage2` 路径正确激活。

### F8 — §18.2.7 Pointer Masking Extensions（compliant）

- 印刷页 200，PDF 页 207：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=207`
- Ssnpm 在存在 H 扩展时为 VS-/VU-mode 提供指针掩码，由 henvcfg 控制；本案例 VS-mode + H 扩展 + `henvcfg.PMM=11` 属于其适用范围。

## 行为对比

| 项目 | 规范期望 | RTL 实际 | 证据 |
|---|---|---|---|
| 掩码后的 guest-physical address | `0x0000000080004060`（高 16 位清零） | PTW 收到 `vpn=0x3000080004`，`gpaddr=0x0003000080004000` | `report/wave_analysis.json`、`report/wave_analysis_report.md` |
| Sv48x4 根索引 VPN[3]=GPA[49:39] | 0（读取 `g_root[0]` @ `0x80008000`） | `0x600`（读取 `0x8000b000`，全零 PTE） | `report/wave_analysis_report.md` |
| 页表响应 | `g_root[0]`→`g_l2[2]` 1 GiB identity leaf，load 返回 `0x1122334455667788` | HPTW `resp_valid=1, resp_gpf=1`（cycle 8866）；`mcause=0x15`、`mepc=0x80000164` | `run/runs/vs-onlys2-pm16-tag-selfcheck/emu.log`、`report/wave_analysis.json` |
| 对照（未加标签） | 相同配置下 `0x80004060` 正常翻译 | PTW `vpn=0x80004`，G-stage 成功，最终 `spec_passed` `0x80000200` | `report/wave_analysis_report.md`、`run/runs/vs-onlys2-pm16-untagged-selfcheck/emu.log` |

关键 RTL 对应（提交 `61c446f0be59c77e1954b8cef05ba2406f79b310`）：

- `src/main/scala/xiangshan/cache/mmu/TLB.scala:182-212`：`EffectiveVa` 在 onlyStage2 + vsatp=Bare + PMLEN16 时计算掩码地址，`req_out` 也使用该地址；
- `src/main/scala/xiangshan/cache/mmu/TLB.scala:551`：`io.ptw.req(idx).bits.vpn` 使用 raw `req_out(idx).vaddr`，未取 `EffectiveVa`；
- `src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala:373-383`：onlyStage2 路径直接使用 `req_info.vpn` 构造 `gpaddr`，`check_gpa_high_fail` 对 Sv48x4 恒为 false；
- `src/main/scala/xiangshan/cache/mmu/MMUConst.scala:344-350`：`getGVpnn` 在 level 3 取 `vpn(vpnnLen*4+1, vpnnLen*3)` 即 GPA[49:39]，使标签位 49:48 污染根索引；
- `src/main/scala/xiangshan/cache/mmu/MMUBundle.scala:784-804`：全零 PTE 因 `!perm.v` 触发 `isGpf`，形成 guest-page fault。

## 判定与推理

1. 配置前提合规：Vs-mode 进入、`henvcfg.PMM=11`（PMLEN16）、`vsatp=0`（Bare）、`hgatp.MODE=9`（Sv48x4）均符合 §15.2.5、§15.2.10、§15.2.18 与 §18.2.7；因此 §15.5.4 的适用条件成立。
2. 地址转换要求：§18.2.2 Listing 2 要求对 guest-physical address 清除高 PMLEN 位，§18.2.6 明确 `ld` 属于显式访存；因此 `0x0003000080004060` 的翻译输入必须是 `0x0000000080004060`。
3. 实际行为：波形证明 TLB `EffectiveVa` 已得到 `0x80004060`，但 PTW/HPTW 使用 raw VPN `0x3000080004`；按 §15.5.1 Figure 119，Sv48x4 的 VPN[3]=GPA[49:39]=`0x600`，使 HPTW 读取错误根表项并返回全零 PTE。该页码偏移与规范的分区定义完全对应，说明根因确为指针掩码未作用于 G-stage 翻译输入，而非页表配置、PMP 或程序构造错误。
4. 对照证实：仅去掉地址标签的 untagged 程序使用 `vpn=0x80004` 并通过 G-stage 翻译到达 `spec_passed`；两次运行其余 CSR/页表配置一致，排除环境与程序偶发因素。
5. 综上，规范要求与 RTL 实现存在明确、可重复的差异，判定为 `violation`，置信度 `high`。上游修复提交 `b917418ef3892430151f08071d68787fbedacf0a`（PR #7140）新增 `PointerMasking.clearTag16` / `MaskedVaddr` 等并把翻译输入改为掩码地址，进一步佐证根因。

## 覆盖范围与未确认项

- 已核验章节：§15.5.4（p177/PDF184）、§18.2.2（p196/PDF203）、§18.2.6（p198/PDF205）、§15.5.1 与 Figure 119（p175/PDF182）、§15.2.5（p159/PDF166）、§15.2.10（p163/PDF170）、§15.2.18（p167/PDF174）、§18.2.7（p200/PDF207）；必要时还查阅了 §15.5（p174/PDF181）的两阶段翻译框架。
- 未验证：其他指针掩码组合（PMLEN=7、Sv57x4、VU-mode、store/atomic/向量访存）；FPGA/其他仿真器/其他提交上的行为；上游修复提交在 EMU 上的运行结果（仅用于根因对照）。这些不影响当前 issue 场景的 `violation` 判定。

## 参考

- 规范入口：`https://docs.riscv.org/reference/isa/v20260120/`
- §15.5.4（PDF p184）：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=184`
- §18.2.2（PDF p203）：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=203`
- §18.2.6（PDF p205）：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=205`
- §15.5.1 / Figure 119（PDF p182）：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=182`
- §15.2.5（PDF p166）：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=166`
- §15.2.10（PDF p170）：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=170`
- §15.2.18（PDF p174）：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=174`
- §18.2.7（PDF p207）：`https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=207`
- 结构化结果：`report/spec_analysis.json`
