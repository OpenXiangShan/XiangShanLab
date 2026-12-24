# #5779 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/gvma_vmid_bits-nemu/emu.log:10-13,38,51,60-64,189`、`case/programs/disasm/gvma_vmid_bits.disasm:43,50,61,64`、`report/wave_analysis.json`
- RTL 证据：`src/main/scala/xiangshan/backend/fu/Fence.scala:68-74`、`src/main/scala/xiangshan/Bundle.scala:594-604`、`src/main/scala/xiangshan/common/Parameters.scala:81-82`、`src/main/scala/xiangshan/cache/mmu/TLBStorage.scala:268-276`、`src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:1201-1238`（commit `54944b0202f43034465e3609872cbd7f971eba96`）
- 手册版本：RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release（edition_status=`latest_verified`）

## 规范依据

### 1. `HFENCE.GVMA` 必须忽略 rs2 中高于 VMIDMAX 的保留位

- 手册版本：RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release（https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf）
- 卷/章节：Volume II §15.3.2 Hypervisor Memory-Management Fence Instructions
- 页码：§15.3.2 正文位于手册第 170 页 / PDF 第 177 页
- 规范原文：
  > When rs2≠x0, bits XLEN-1:VMIDMAX of the value held in rs2 are reserved for future standard use. Until their use is defined by a standard extension, they should be zeroed by software and ignored by current implementations. Furthermore, if VMIDLEN < VMIDMAX, the implementation shall ignore bits VMIDMAX-1:VMIDLEN of the value held in rs2.
- 规范要求：`rs2≠x0` 时，rs2 的 `XLEN-1:VMIDMAX` 位保留，当前实现必须忽略；若 `VMIDLEN < VMIDMAX`，还必须忽略 `VMIDMAX-1:VMIDLEN` 位。因此这些位的取值不能改变 `HFENCE.GVMA` 的失效语义或参与 VMID 匹配。

### 2. Sv39x4 的 VMIDMAX 为 14

- 卷/章节：Volume II §15.2.10 Hypervisor Guest Address Translation and Protection (hgatp) Register
- 页码：§15.2.10 正文位于手册第 163 页 / PDF 第 170 页
- 规范原文：
  > The maximal value of VMIDLEN, termed VMIDMAX, is 7 for Sv32x4 or 14 for Sv39x4, Sv48x4, and Sv57x4.
- 规范要求：在 Sv39x4 下 `VMIDMAX=14`，有效 VMID 位为 `[13:0]`；对 XLEN=64，rs2 的 bit14 及以上均属于 §15.3.2 要求忽略的范围。XiangShan 自身也定义 `VmidLength=14`、`AsidLength=16`。

### 3. 匹配 VMID 的 G-stage 转换缓存项必须被清除

- 卷/章节：Volume II §15.3.2 Hypervisor Memory-Management Fence Instructions
- 页码：§15.3.2 正文位于手册第 170 页 / PDF 第 177 页
- 规范原文：
  > HFENCE.GVMA need not flush the former cache, but it must flush entries from the latter cache that match the HFENCE.GVMA’s address and VMID arguments.
  >
  > Simpler implementations of HFENCE.GVMA can ignore the guest physical address in rs1 and the VMID value in rs2 and always perform a global fence for the guest-physical memory management of all virtual machines, or even a global fence for all memory-management data structures.
- 规范要求：忽略 rs2 保留位后，`rs2` 指定 VMID 的 `HFENCE.GVMA` 必须清除与地址/VMID 参数匹配的 G-stage 转换缓存项；实现可以选择更宽的清除（按 VMID 全清或全局清除），但不能保留匹配项。

## 行为对比

复现程序 `case/programs/src/gvma_vmid_bits.s`（`case/programs/bin/gvma_vmid_bits.bin`）仅启用 G-stage（`vsatp=0`、`hgatp=Sv39x4`、VMID=1、M 模式 load 使用 `MPV=1` 与 `MPRV=1`），分两阶段执行：

1. **对照阶段**：先以旧页 `page_old -> 0x1111...` 填充 G-stage TLB，改为 `page_new -> 0x2222...`，执行 `hfence.gvma zero,a1`（`a1=1`，保留位为 0），再加载目标地址，得到 `s1=0x2222222222222222`（`emu.log:51`），说明更新和干净 fence 路径工作正常。
2. **问题阶段**：将叶 PTE 改为 `page_third -> 0x3333...`，设置 `a1=0x4001`（bit14 置位，VMID 字段仍为 1，见 `emu.log:60`），执行同一 `hfence.gvma zero,a1`（`0x800000ba`，指令位 `62b00073`，`emu.log:61`），随后执行 `ld s2,0(a0)`（`0x800000c6`，指令位 `00053903`，`case/programs/disasm/gvma_vmid_bits.disasm:64`）。

| 项目 | 规范 / NEMU 期望 | RTL 实际 | 证据 |
| --- | --- | --- | --- |
| rs2=0x4001 的语义 | 忽略 bit14 及更高位，等效 VMID=1；匹配项必须失效 | `SfenceBundle.id` 为 16 位，`Fence.scala:74` 转发 `rs2[15:0]` 未按 `VmidLength=14` 掩码，保留 bit14 | `src/main/scala/xiangshan/backend/fu/Fence.scala:68-74`；`src/main/scala/xiangshan/Bundle.scala:594-604`；`src/main/scala/xiangshan/common/Parameters.scala:81-82` |
| VMID 匹配/清除 | 按有效 14-bit VMID=1 匹配并清除旧映射 | `TLBStorage.scala:274` 用 `entries(i).vmid === sfence.bits.id` 比较 14-bit 的 `1` 与 16-bit 的 `0x4001`，不匹配；`PageTableCache.scala:1203-1208` 的 hash/直接比较同样不匹配，条目保留 | `src/main/scala/xiangshan/cache/mmu/TLBStorage.scala:268-276`；`src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:1201-1238` |
| 目标加载结果 | 读取 `page_third`，`s2=0x3333333333333333` | `0x800000c6` 提交 `dst 18 data 2222222222222222`（旧页值） | `run/runs/gvma_vmid_bits-nemu/emu.log:64`；`report/wave_analysis.json` |
| TLB 探针 | DUT 应与 REF 一致 | `REF commits ppn 0x8000c, DUT commits ppn 0x8000b` | `run/runs/gvma_vmid_bits-nemu/emu.log:10-13` |
| difftest | 不应出现该差异 | `s2 different at pc = 0x00800000c6, right = 0x3333333333333333, wrong = 0x2222222222222222`，Core 0 ABORT | `run/runs/gvma_vmid_bits-nemu/emu.log:189` |

说明：issue 正文引用的是 `Section 5.3.2`；在已核验的最新正式版 v20260120 中，对应规则位于 Volume II §15.3.2，规范文字与 issue 引用一致。上述页码均为 v20260120 正式版的印刷页与 PDF 页，未跨版本沿用页码。

## 判定与推理

- **违反 §15.3.2 的保留位忽略要求**：Sv39x4 下 `VMIDMAX=14`，`rs2=0x4001` 的 bit14 属于必须忽略的保留位。RTL 将 rs2 截断/转发为 16-bit `id` 而未按 `VmidLength=14` 屏蔽，使 bit14 参与 TLBStorage/PageTableCache 的 VMID 比较与哈希，导致 `HFENCE.GVMA` 的失效行为取决于软件是否清零保留位。这正是规范明确禁止的实现相关行为。
- **违反 §15.2.10 定义的 VMIDMAX 边界**：手册规定 Sv39x4 的 `VMIDMAX=14`；实现内部 `VmidLength=14` 却让 16-bit fence ID 的 bit14 参与匹配，相当于将 VMID 比较扩展到 16 位，与规范定义的 14-bit 边界不一致。
- **违反 §15.3.2 的匹配项失效义务**：忽略保留位后该 fence 等效 VMID=1，本应清除匹配的旧 G-stage 转换项（或作更宽清除）。实际旧 `page_new` 映射仍被加载命中，目标 load 得到 `0x2222...` 而非 `0x3333...`，并有 TLB 探针 REF/DUT PPN 分歧与 difftest 差异直接佐证。更宽的清除策略虽然允许，但保留匹配项本身不满足规范。
- **替代解释排除**：对照阶段使用 `rs2=1` 时同一程序能正确观察到更新后的 `page_new`（`s1=0x2222...`），说明页表更新、`hgatp` 配置、权限位与 `MPV/MPRV` 设置本身正确；问题阶段唯一变化是 `rs2` 的保留位 bit14，且 `emu.log:60` 记录了 `a1=0x4001`。RTL 源码中 `SfenceBundle.id` 16 位与 `VmidLength=14` 的不一致，以及比较逻辑未匹配 0x4001 与 1，正好解释该结果。修复提交 `ad21e8099e`（PR #5788）在 `Fence.scala` 中对 `HFENCE.GVMA` 的 VMID 做掩码，也印证该机制。
- **是否实现定义/未规定**：§15.3.2 允许实现选择更宽的清除范围，但“必须忽略 rs2 保留位”是明确的强制要求；保留位改变清除是否命中并非实现定义选项。

## 覆盖范围与未确认项

- 已核对章节：Volume II §15.3.2（印刷页 170 / PDF 页 177）、§15.2.10（印刷页 163 / PDF 页 170），基于 v20260120 Official Release 正式版 PDF。
- issue 是代码审计报告，无原始可运行附件；本次复现程序 `case/programs/src/gvma_vmid_bits.s` 是根据 `case/description.md`、`case/comments.md` 与 RTL 证据构造的最小 Sv39x4 G-stage-only 程序，重建 BIN 与包内 BIN 逐字节一致（见 `case/programs/programs.json`）。
- issue 未指定 RTL commit、CONFIG 或 NUM_CORES；运行使用推断 commit `54944b0202f43034465e3609872cbd7f971eba96` 与本地精确匹配的 DefaultConfig/1-core trace-enabled EMU（构建日志见 `artifacts/emulator/build.log`）。
- 参考模型 `artifacts/references/ready-nemu.so` 为用户提供，其 commit 未独立验证（`commit_verified=false`）；期望值 `0x3333333333333333` 同时由程序 `page_third` 数据与规范分析支撑。
- 波形未直接采样 TLBStorage/PageTableCache 内部条目匹配/失效信号；该机制由 RTL 源码、`emu.log:10-13` 的 TLB 告警及目标指令提交值交叉支持，完整波形分析见 `report/wave_analysis_report.md`。
- 未运行完整 RISC-V 架构合规测试套件。

## 参考

- [RISC-V Instruction Set Manual Volume II v20260120 PDF §15.3.2 (PDF p.177)](https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=177)
- [RISC-V Instruction Set Manual Volume II v20260120 PDF §15.2.10 (PDF p.170)](https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=170)
- [XiangShan issue #5779](https://github.com/OpenXiangShan/XiangShan/issues/5779)
- [XiangShan PR #5788](https://github.com/OpenXiangShan/XiangShan/pull/5788)
- XiangShan commit `54944b0202f43034465e3609872cbd7f971eba96`：`src/main/scala/xiangshan/backend/fu/Fence.scala`、`src/main/scala/xiangshan/Bundle.scala`、`src/main/scala/xiangshan/common/Parameters.scala`、`src/main/scala/xiangshan/cache/mmu/TLBStorage.scala`、`src/main/scala/xiangshan/cache/mmu/PageTableCache.scala`
- 结构化结果：`report/spec_analysis.json`
