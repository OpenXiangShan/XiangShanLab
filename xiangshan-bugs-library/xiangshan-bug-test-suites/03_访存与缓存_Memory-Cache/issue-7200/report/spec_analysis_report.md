# #7200 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/probe-min-selfcheck/emu.log`（`OBS done fails=0 g1bug=2 g0ok=1 c3ok=3`，实际运行 probe-min 三个 trial）、`report/wave_analysis.json`（cycle 14963 ASID1 故障、15169 切 ASID2、15250 同 PC 再次故障）、`case/attachments/issue-7200/attachment/v3_repro/logs/parsed.json`（原 probe 12 场景：G=1 六例 klass=2，G=0 六例 klass=1）、`spike-summary.txt`
- 结论：按 RISC-V Privileged Architecture v20260120，faulting PTE（reserved W-without-R、level 0 non-leaf、misaligned superpage）按 §12.3.2 步骤 3/4/5 只产生 page fault，不建立合法 translation，更不是 global mapping；将其按 `G=1` 缓存为 global 条目后，`SFENCE.VMA x0, asid1` 不使其失效、切换到 ASID2 仍命中并产生 spurious `mcause=13`，违反 §12.2.1 的 ASID 定向 fence 失效规则与 §12.3.1/§12.3.2 的 global mapping / 地址翻译缓存匹配条件。

## 规范依据

- 手册版本：The RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release（`edition_status=latest_verified`，由 `/xs-riscv-manual` 于 2026-12-23 核验为最新正式版）
- 卷/章节与页码：
  - §12.2.1 Supervisor Memory-Management Fence Instruction，手册第 128 页 / PDF 第 135 页
  - §12.2.1（satp.ASID 立即生效与 invalid PTE 缓存），手册第 129 页 / PDF 第 136 页
  - §12.3.1 Addressing and Memory Protection（PTE G 位定义），手册第 132 页 / PDF 第 139 页
  - §12.3.2 Virtual Address Translation Process（步骤 1-10），手册第 134 页 / PDF 第 141 页
  - §12.3.2（地址翻译缓存命中与刷新条件），手册第 135 页 / PDF 第 142 页
  - §12.4.1 Addressing and Memory Protection（Sv39 使用同一翻译算法），手册第 137 页 / PDF 第 144 页
- 官方 PDF：https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf

### §12.2.1 Supervisor Memory-Management Fence Instruction（手册第 128 页 / PDF 第 135 页）

- 规范原文：
  > If rs1=x0 and rs2≠x0, the fence orders all reads and writes made to any level of the page tables, but only for the address space identified by integer register rs2. Accesses to global mappings (see Section 12.3.1) are not ordered. The fence also invalidates all address-translation cache entries matching the address space identified by integer register rs2, except for entries containing global mappings.
- 规范要求：`rs1=x0, rs2≠x0` 的 `SFENCE.VMA` 必须使 rs2 指定 ASID 的所有地址翻译缓存条目失效，只允许真正的 global mapping 条目幸存。

### §12.2.1（手册第 129 页 / PDF 第 136 页）

- 规范原文：
  > Changes to the sstatus fields SUM and MXR take effect immediately, without the need to execute an SFENCE.VMA instruction. Changing satp.MODE from Bare to other modes and vice versa also takes effect immediately, without the need to execute an SFENCE.VMA instruction. Likewise, changes to satp.ASID take effect immediately.
  >
  > This specification permits the caching of PTEs whose V (Valid) bit is clear. Operating systems must be written to cope with this possibility, but implementers are reminded that eagerly caching invalid PTEs will reduce performance by causing additional page faults.
- 规范要求：ASID 切换立即生效；允许缓存无效 PTE 并不意味着可将其当作跨 ASID 的 global 映射，缓存仍受 ASID/global 匹配与 fence 约束。

### §12.3.1 Addressing and Memory Protection（手册第 132 页 / PDF 第 139 页）

- 规范原文：
  > The G bit designates a global mapping. Global mappings are those that exist in all address spaces. For non-leaf PTEs, the global setting implies that all mappings in the subsequent levels of the page table are global. Note that failing to mark a global mapping as global merely reduces performance, whereas marking a non-global mapping as global is a software bug that, after switching to an address space with a different non-global mapping for that address range, can unpredictably result in either mapping being used.
  >
  > Global mappings need not be stored redundantly in address-translation caches for multiple ASIDs. Additionally, they need not be flushed from local address-translation caches when an SFENCE.VMA instruction is executed with rs2≠x0.
- 规范要求：G 位只描述存在于所有地址空间的合法 global mapping；故障响应不是合法 mapping，不满足 global mapping 语义。

### §12.3.2 Virtual Address Translation Process（手册第 134 页 / PDF 第 141 页）

- 规范原文：
  > 3. If pte.v=0, or if pte.r=0 and pte.w=1, or if any bits or encodings that are reserved for future standard use are set within pte, stop and raise a page-fault exception corresponding to the original access type.
  > 4. Otherwise, the PTE is valid. If pte.r=1 or pte.x=1, go to step 5. Otherwise, this PTE is a pointer to the next level of the page table. Let i=i-1. If i<0, stop and raise a page-fault exception corresponding to the original access type.
  > 5. A leaf PTE has been reached. If i>0 and pte.ppn[i-1:0] ≠ 0, this is a misaligned superpage; stop and raise a page-fault exception corresponding to the original access type.
- 规范要求：三类 faulting PTE 都在步骤 3/4/5 终止并抛出 page-fault，不产生 translation。Sv39 §12.4.1（手册第 137 页 / PDF 第 144 页）明确采用相同的翻译算法。

### §12.3.2 地址翻译缓存（手册第 135 页 / PDF 第 142 页）

- 规范原文：
  > The results of implicit address-translation reads in step 2 may be held in a read-only, incoherent address-translation cache but not shared with other harts. ... Entries in the address-translation cache may then satisfy subsequent step 2 reads if the ASID associated with the entry matches the ASID loaded in step 0 or if the entry is associated with a global mapping. To ensure that implicit reads observe writes to the same memory locations, an SFENCE.VMA instruction must be executed after the writes to flush the relevant cached translations.
- 规范要求：缓存条目仅在 ASID 匹配或条目确属合法 global mapping 时可满足后续翻译；页表写后必须由 SFENCE.VMA 刷新相关缓存项。

## 行为对比

- Issue/架构期望：ASID1 首次访问 faulting PTE 得到 `mcause=13`；随后（a）把 PTE 修复为合法 `G=0` leaf 并执行 `SFENCE.VMA x0, asid1`，或（b）切 `satp` 到 ASID2（其页表映射同一 VA 为合法非 global leaf），第二次 load 都应成功返回 `0xC0045AFE00000001`，与 Spike 02b1dc1 的 24 个 b/c load 全部成功一致。
- 实际 RTL 行为：在精确匹配 commit `9a65d57ba2a7b3dab3152485bdfb28a62542f54b`、`DefaultConfig`、1-core、trace-enabled EMU 上实际运行 `probe-min.bin`，输出 `OBS done fails=0 g1bug=2 g0ok=1 c3ok=3`：`xas-a-g1`（跨 ASID）与 `rev-a-g1`（修复 ASID1 + `SFENCE.VMA x0,ASID1`）第二次 load 仍为 `mcause=13/klass=2`（g1bug=2），G=0 对照 `xas-a-g0` 第二次 load 成功（g0ok=1），完整 `SFENCE.VMA x0,x0` 后三次均恢复（c3ok=3）。原附件 `probe.bin` 的 12 场景报告亦为六个 G=1 场景 `c2=13, t2=0x100000000, ok2=0, klass=2`、六个 G=0 对照 `klass=1`。
- 偏差与证据：
  - Issue 附件 signal-notes：cycle 71343 L1 `TLBFA` refill 写入 `perm_g=1, perm_pf=1, asid=1, level=1`（对应 misaligned superpage）；cycle 71568 `satp.ASID` 1→2；cycle 71780 ASID2 访问命中 `hit=1, perm_pf=1` 并产生 `pf.ld=1`；cycle 72010 完整 fence 后才清除。
  - RTL 基线：`MMUBundle.scala:840-850` 的 `PteBundle.getPerm()` 计算 `pm.g := perm.g && perm.v`，未排除 faulting（`pf=1`）PTE；`PageTableCache.scala:1009,1048` 的 `l0g`/`spg` 同样仅看 `pte.perm.g && pte.perm.v`；`MMUBundle.scala:155-157` 的 L1 匹配按 `this.asid === asid || perm.g`；`TLBStorage.scala:122-146` 的 ASID 定向 SFENCE 跳过 `g(i)==1` 条目。该实现与规范期望直接冲突。

## 判定与推理

- 为什么构成规范违背：故障 PTE 按 §12.3.2 步骤 3/4/5 只产生 page fault，不形成任何 translation，也不满足 §12.3.1 对 global mapping 的定义。RTL 却把该故障响应标成 `perm.g=1` 并作为 global 条目缓存：（1）使 `SFENCE.VMA x0, asid1` 因跳过 `g=1` 条目而未使该 ASID 的故障缓存失效，违反 §12.2.1；（2）使 ASID2 的合法非 global 映射被缓存条目按 global 命中屏蔽，违反 §12.3.2 的 ASID/global 匹配条件。两者共同造成重复 spurious `mcause=13`。
- 是否属于实现定义、未规定、扩展或 draft 行为：不属于。上述匹配与失效规则由已发布 v20260120 Privileged Architecture 规范性文本明确规定；Spike 02b1dc1 行为与规范期望一致；issue 所指 `pm.g := perm.g && perm.v` 即错误地让 V=1 但 faulting 的 PTE 传播 global 位。
- 替代解释或反例：G=0 的六个对照场景在相同流程下第二次 load 全部成功，排除了页表构造、权限位、ASID 切换或 fence 顺序错误；所有首次 load 均为预期的 `mcause=13`，`setup_fails=0, custom_csr_accesses=0`；完整 fence 后所有场景恢复，说明问题确为定向 fence / ASID 隔离下的全局标志保留。

## 覆盖范围与未确认项

- 已核对章节：Privileged v20260120 §12.2.1、§12.3.1、§12.3.2、§12.4.1。
- 已核对证据：issue 元数据/描述/附件（probe.c、parsed.json、signal-notes.txt、spike-summary.txt）、包内实际 EMU 运行日志 `run/runs/probe-min-selfcheck/emu.log` 与 `result.json`、波形分析 `report/wave_analysis.json`（cycle 14963/15169/15250）、程序反汇编、RTL 基线源码行、Spike 对照摘要。
- 未核对 / 待确认：未运行完整 RISC-V 架构合规测试套件；未测试 Svvptc 等可选扩展；issue 无评论（has_comments=false）。

## 参考

- The RISC-V Instruction Set Manual, Volume II: Privileged Architecture, v20260120 Official Release
  - https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf
  - 页码：§12.2.1 手册第 127-129 页 / PDF 第 134-136 页；§12.3.1 手册第 132 页 / PDF 第 139 页；§12.3.2 手册第 134-135 页 / PDF 第 141-142 页；§12.4.1 手册第 137 页 / PDF 第 144 页
- Issue：https://github.com/OpenXiangShan/XiangShan/issues/7200
