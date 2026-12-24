# #7030 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/repro_st.bin-selfcheck/emu.log`（`normal page and super page both hit`，ERROR time=6520，`ABORT at pc = 0x80000030`，instrCnt=6,351，cycleCnt=6,516）、`run/runs/repro_ld.bin-selfcheck/emu.log`（同断言，ERROR time=6501，`ABORT at pc = 0x80000038`，instrCnt=6,349，cycleCnt=6,497）、`run/runs/control.bin-selfcheck/emu.log`（无断言，`HIT BAD TRAP at pc = 0x80000394`，instrCnt=6,419，cycleCnt=6,660）；RTL 证据 `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:808-835`、`src/main/scala/xiangshan/cache/mmu/L2TLB.scala:714-715,830-832`、`src/main/scala/xiangshan/cache/mmu/MMUBundle.scala:227,371-373,397-399` @ `9c53db086a3b5bfe7a95a57e18de0e9662d64a38`
- 核心判断：Sv39 页表中 page 0 为普通 4 KiB leaf（P=0x80315000），pages 1-15 为 NAPOT leaf（N=1，PPN=0x80308，Q=0x80300000）。PtwCache 在 l0 与 sp 同时命中时把 l0 的 PPN/权限与 sp 的 n=1 混入同一响应，L1 TLB 按 64 KiB NAPOT 项形成错误映射，使 page 0 得到 0x80310000、page 3 得到 0x80313000，既非重叠 PTE 的任一合法翻译（P 或 Q，以及 Q+0x3000），也在默认配置触发内部断言。这违反 Svnapot §12.7 对 N=1 PTE 隐式读取/翻译缓存项以及不一致重叠 PTE 只能选择现有翻译的规定。

## 规范依据

- 手册版本：*The RISC-V Instruction Set Manual, Volume II: Privileged Architecture*，`v20260120`，`latest_verified`（2026-12-23 经 `/xs-riscv-manual` 核验为最新正式版）
- 官方入口：`https://docs.riscv.org/reference/isa/v20260120/`
- 卷/章节：Volume II §12.7 `"Svnapot" Extension for NAPOT Translation Contiguity, Version 1.0`
- 页码：手册第 139–140 页 / PDF 第 146–147 页
- 规范原文：
  > In Sv39, Sv48, and Sv57, when a PTE has N=1, the PTE represents a translation that is part of a range of contiguous virtual-to-physical translations with the same values for PTE bits 5–0. Such ranges must be of a naturally aligned power-of-2 (NAPOT) granularity larger than the base page size.
  >
  > If the encoding in pte is valid according to Table 42, then instead of returning the original value of pte, implicit reads of a NAPOT PTE return a copy of pte in which pte.ppn[i][pte.napot_bits-1:0] is replaced by vpn[i][pte.napot_bits-1:0].
  >
  > Implicit reads of NAPOT page table entries may create address-translation cache entries mapping a + j×PTESIZE to a copy of pte in which pte.ppn[i][pte.napot_bits-1:0] is replaced by vpn[i][pte.napot_bits-1:0], for any or all j such that j >> napot_bits = vpn[i] >> napot_bits
  >
  > It is the responsibility of the OS and/or hypervisor to configure the page tables in such a way that there are no inconsistencies between NAPOT PTEs and other NAPOT or non-NAPOT PTEs that overlap the same address range. If any inconsistencies do exist, then the effect is the same as when SFENCE.VMA is used incorrectly: one of the translations will be chosen, but the choice is unpredictable.
- 规范要求：有效的 N=1 PTE（§12.7 表 42：`64 KiB contiguous region napot_bits 4`）必须通过把 `pte.ppn[0][3:0]` 替换为 `vpn[0][3:0]` 得到每个 4 KiB 子页的翻译；翻译缓存项也必须来自该修补后的 PTE。对同一区域中不一致的重叠 PTE，硬件只能在重叠的现有翻译中任选一个（选择不可预测），不能合成不属于任何 PTE 的地址。

### F1 NAPOT PTE 隐式读取与翻译缓存项被混用字段破坏（`violation`）

- 卷/章节：Volume II §12.7 `"Svnapot" Extension for NAPOT Translation Contiguity, Version 1.0`
- 页码：手册第 139 页 / PDF 第 146 页
- 规范原文：
  > If the encoding in pte is valid according to Table 42, then instead of returning the original value of pte, implicit reads of a NAPOT PTE return a copy of pte in which pte.ppn[i][pte.napot_bits-1:0] is replaced by vpn[i][pte.napot_bits-1:0].
  >
  > Implicit reads of NAPOT page table entries may create address-translation cache entries mapping a + j×PTESIZE to a copy of pte in which pte.ppn[i][pte.napot_bits-1:0] is replaced by vpn[i][pte.napot_bits-1:0], for any or all j such that j >> napot_bits = vpn[i] >> napot_bits
- 行为对比：页表中 page 0（VA 0x80600000 起 4 KiB）是普通 leaf，PA P=0x80315000；pages 1-15 是 NAPOT leaf（N=1、PPN=0x80308），按规范修补后 page 0..15 的 NAPOT 翻译为 Q=0x80300000 起连续 64 KiB（page 3 为 Q+0x3000=0x80303000）。`repro_st.bin` 先 load page 0 建立 l0 项，再 load page 8 建立匹配全区域的 sp NAPOT 项，随后 page-0 store 使 PtwCache l0 与 sp 同时命中；`PageTableCache.scala:808-835` 的响应把 ppn/ppn_low/perm 取 l0，却把 `n` 取 sp 的 `sp.n=1`，并触发 `XSError(..., "normal page and super page both hit")`。响应经 `L2TLB.scala:714-715,830-832` 传给 L1 TLB 后，`MMUBundle.scala:227,371-373,397-399` 按 NAPOT 64 KiB 项处理：tag 忽略 VPN[3:0]，PPN 由项的高 PPN 位与 VPN[3:0] 拼接，得到 page 0 PPN 0x80310（PA 0x80310000）、page 3 PPN 0x80313（PA 0x80313000）。默认 emu 上 `repro_st.bin` 与 `repro_ld.bin` 均在断言处停止（`run/runs/repro_st.bin-selfcheck/emu.log` L8/L14，`run/runs/repro_ld.bin-selfcheck/emu.log` L8/L14）；issue 描述的同 emu STOP_COND=0 结果（写/读 0x80310000 与 0x80313000）与该混用推导一致。对照 `control.bin` 去掉 page-8 load 后不建立 sp 项，无断言并以 `HIT BAD TRAP at pc = 0x80000394` 退出，确认了 l0+sp 双命中的必要条件。
- 判定与推理：混合 l0 的 PPN/权限与 sp 的 n 生成的缓存项不对应任何单一 PTE 的隐式读取结果（既不是 page 0 的 P，也不是 NAPOT 的 Q），违反规范对 N=1 PTE 隐式读取及翻译缓存项内容的明确规定；默认配置下的内部断言也说明响应字段组合超出实现自身不变量。因此判定 `violation`。

### F2 不一致重叠 PTE 下返回了不属于任一现有翻译的物理地址（`violation`）

- 卷/章节：Volume II §12.7 `"Svnapot" Extension for NAPOT Translation Contiguity, Version 1.0`
- 页码：手册第 140 页 / PDF 第 147 页
- 规范原文：
  > It is the responsibility of the OS and/or hypervisor to configure the page tables in such a way that there are no inconsistencies between NAPOT PTEs and other NAPOT or non-NAPOT PTEs that overlap the same address range. If any inconsistencies do exist, then the effect is the same as when SFENCE.VMA is used incorrectly: one of the translations will be chosen, but the choice is unpredictable.
- 行为对比：page 0 存在两个重叠翻译：普通 PTE 的 P=0x80315000 与 NAPOT 修补后的 Q=0x80300000；规范允许硬件不可预测地选择其中之一。page 3 的重叠翻译为 NAPOT 修补后的 Q+0x3000=0x80303000（普通 PTE 仅定义 page 0）。实际 RTL 在双命中路径返回 page 0=0x80310000、page 3=0x80313000（issue 描述 STOP_COND=0；默认 emu 直接断言停止），与两个候选都不匹配；`repro_st.bin` 的 store 与 `repro_ld.bin` 的 load 都在同一路径触发 `normal page and super page both hit`。
- 判定与推理：即便把 page 表的 NAPOT/普通项混用视为软件配置不一致，规范也只允许选择“现有翻译之一”；返回 0x80310000/0x80313000 是第三/第四种映射，不能由“选择不可预测”解释，构成 `violation`。`control.bin` 证明无不一致时 page 0 正确走 P、page 3 正确走 Q+0x3000，进一步排除页表本身或测试程序问题。

## 行为对比

- Issue/架构期望：page 0 访问 P=0x80315000 或 Q=0x80300000 之一；page 3 访问 Q+0x3000=0x80303000；不应出现 PtwCache 内部断言。`control.bin` 无 page-8 load 时应无断言，page 0 到 P、page 3 到 Q+0x3000，退出 code 1（trap PC 0x80000394）。
- 实际 RTL 行为：`repro_st.bin` 与 `repro_ld.bin` 在默认 emu 上都出现 `Assertion failed at .../build/rtl/PtwCache.sv:6405.` 与 `[ERROR] ... normal page and super page both hit` 并 ABORT（ERROR time 6520/6501，cycleCnt 6516/6497）；`control.bin` 无断言，HIT BAD TRAP at pc=0x80000394（cycleCnt 6660）。issue 描述的 STOP_COND=0 变体继续执行后 page 0/3 写到/读到 0x80310000/0x80313000。
- 偏差与证据：`PageTableCache.scala:808-835` 的 ppn/perm 与 n 来源不一致；`L2TLB.scala:714-715,830-832` 把请求 lane 的 ppn/n 下发到 L1 TLB；`MMUBundle.scala:227,371-373,397-399` 的 NAPOT 64 KiB 解释产生混合 PPN。运行日志见 `run/runs/{repro_st,repro_ld,control}.bin-selfcheck/emu.log`，指令地址见 `case/programs/disasm/{repro_st,repro_ld,control}.disasm`。

## 判定与推理

- 为什么构成规范违背：规范对 N=1 有效 PTE 给出了具体的隐式读取修补公式（`pte.ppn[i][napot_bits-1:0] := vpn[i][napot_bits-1:0]`），并允许将其结果用于翻译缓存；RTL 缓存项却把 l0 的 PPN（0x80315）与 sp 的 n 混合，产生的 page 0/3 PA 既不满足该公式也不满足任一重叠 PTE 的翻译。对不一致页表，规范也只允许在现有翻译中任选其一，不能合成新地址。
- 是否属于实现定义/未规定：Sv39 中 N=1 的有效编码语义由 §12.7 明确定义；本 issue 的 NAPOT PTE 使用合法编码（N=1、PPN=0x80308，napot_bits=4），不属于保留编码或未实现扩展的场景。PtwCache 同时命中 l0 与 sp 时如何选择属于实现微架构行为，但最终架构可见物理地址必须服从 Svnapot 规范；规范的“选择不可预测”仅适用于重叠 PTE 之间的二选一，不适用于混合字段产生的任意地址。
- 替代解释或反例：若缺陷仅来自软件构造的不一致页表，control.bin 应同样失败；实际 control.bin 无断言且 page 0=P、page 3=Q+0x3000，说明页表基线正确，触发条件确为 l0 与 sp 同时存在并双命中。另一个替代解释是断言本身只是仿真检查、不影响架构行为；issue STOP_COND=0 结果与 RTL 传播路径表明关闭断言后仍输出错误 PA 0x80310000/0x80313000，故非纯断言问题。

## 覆盖范围与未确认项

- 已核对章节：Volume II §12.7 `"Svnapot" Extension for NAPOT Translation Contiguity, Version 1.0`（手册第 139–140 页 / PDF 第 146–147 页），包括 N=1 编码表 42、有效 NAPOT PTE 的隐式读取修补、翻译缓存项规则及不一致重叠 PTE 的选择规则。
- 未核对 / 待确认：本包未重建 STOP_COND=0 EMU，0x80310000/0x80313000 的量化结果来自 issue 描述并在 RTL 分析中对应；未覆盖 hypervisor G-stage Svnapot 场景。PtwCache l0/sp 双命中与混合字段响应已在完整波形中逐 cycle 确认：`repro_st` cycle 6569、`repro_ld` cycle 6550 同时命中并输出 lane0 `n=1` + `ppn=0x10062/ppn_low=5`（PPN=0x80315），`control` 整个窗口无同时命中；详见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`（R1.C8/R1.C9、R2.C8/R2.C9、R3.C8）。

## 参考

- https://docs.riscv.org/reference/isa/v20260120/
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=146
- https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=147
- `report/spec_analysis.json`
- `run/runs/repro_st.bin-selfcheck/emu.log`
- `run/runs/repro_ld.bin-selfcheck/emu.log`
- `run/runs/control.bin-selfcheck/emu.log`
- `case/programs/disasm/repro_st.disasm`
- `case/programs/disasm/repro_ld.disasm`
- `case/programs/disasm/control.disasm`
- `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala`
- `src/main/scala/xiangshan/cache/mmu/L2TLB.scala`
- `src/main/scala/xiangshan/cache/mmu/MMUBundle.scala`
