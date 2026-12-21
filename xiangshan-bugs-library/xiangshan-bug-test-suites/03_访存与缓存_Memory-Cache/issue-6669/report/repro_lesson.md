# #6669 复现经验

- 触发条件：Sv39 页表中目标叶 PTE 的 PPN 含高于 XiangShan 物理地址宽度（DefaultConfig `PAddrBits=53`，合法 PPN 为 41 位；目标 PTE bit 52 即 PPN bit 42）的位，且程序先访问同一对齐 8-PTE 块中的其他 PTE（`l0[0..6]` 执行 load+store），再访问该高 PPN 叶 PTE（`l0[7]`）。
- 判别签名：difftest 报 `Warning: l1tlb resp test of core 0 failed! vpn = 0x40007`，随后 `Mismatch: REF ppn 0x40000080006 != DUT ppn 0x80006 (diff = 0x40000000000)`；目标 `0x8000213a: ld t4,0(a4)` 提交 `t4=0x1122334455667788`，RTL 最终 `mcause=0, mepc=0x800020ec, mtval=0`，而 NEMU 期望 `mcause=5, mepc=0x8000213a, mtval=0x40007000`。
- 访问历史敏感性：同一条高 PPN PTE 在未填充同 8-PTE 块 L0 缓存时能通过首轮遍历触发 access fault；只有在其他 PTE 已把该 8-PTE 块缓存进 L0 page-table cache 后才出现截断 PPN 与漏 fault。复现程序必须保留 `l0[0..6]` 的预热访问。
- 源码线索：`MMUBundle.scala` 中 `PtwEntries.ppns` 宽度为 `gvpnLen`（38 位），`PteBundle.isAf()` 依赖 `ppn_high`，但 `PtwEntries.hit/genEntries` 未保存/检查 `ppn_af`；`PageTableCache.scala` 的 L0 refill 一次缓存 8 个 PTE，L0 命中路径返回截断 PPN 且 `af=false`。首轮 L2TLB 路径（`L2TLB.scala` `contiguous_pte_to_merge_ptwResp`）保留完整高位 PPN 与 `isAf`，可作为对比。
- 观测注意：issue 描述伪代码写 `ld t3,0(a4)`，实际附件 ELF/BIN、反汇编与运行日志为 `ld t4,0(a4)`（dst 29）；目标 PC 为 `0x8000213a`。
- 波形要点：完整波形 `run/wave_full/xs_ppn_high_seq_g-nemu.vcd` 在 cycles `8474..8566` 观察到目标 PC `0x8000213a`，CSR 快照为 `mcause=0x0, mepc=0x800020ec, mtval=0x0, mstatus=0xa00000080`；因缺陷 RTL 未进入 trap，C5 为 unknown，C6 的 RTL 实际 CSR 核对为 pass。C1/C2/C3/C4/C6/C7 中 C7 因程序无自检 RESULT 行为 unknown；整体一致性 `consistent`。
- 参考模型注意：该 issue 的 bundled NEMU 与规范一致（保留完整 PPN 并报 load access fault），与 RTL 不同，因此可直接以 difftest mismatch 作为复现证据；包内 NEMU `.so` 的源码 commit（4cf9983）无法仅由二进制独立验证，记录为 `user_supplied_unverified`。
