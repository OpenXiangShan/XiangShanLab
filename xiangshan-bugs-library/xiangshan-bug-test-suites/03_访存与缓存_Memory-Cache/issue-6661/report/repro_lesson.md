# #6661 复现经验

- 触发条件：Sv39 页表中目标叶 PTE 为 `V=0,G=1`，且有效祖先 PTE 的 `G=0`；程序先触发一次 page fault，再由 M-mode 修复 PTE。
- 判别差异：t47 使用 `sfence.vma x0, asid1`（ASID 限定失效），t49 修复为非 global PTE 后仅切换 `satp` 到 ASID 2（无 SFENCE.VMA）。若 V=0 PTE 的原始 G 位被缓存在页表缓存中当作 global，则 t47 的 fence 不会清除它、t49 会跨 ASID 命中它，两者重试均再次 fault。
- 观测签名：Spike/规范期望 `RESULT: 01 5a`（1 次 page fault 且读到 `0x5a`）；RTL 09453ff8f44e 在两个程序上均输出 `RESULT: 02 00`（2 次 page fault、读到 0）。
- 判据陷阱：bundled NEMU 与 RTL 同样发生两次 fault，difftest 会报告 `HIT GOOD TRAP`；同时程序通过 `common_xs.S` 的 `XSTrap`（`0x800000be`）退出，`run_emu.py` 末态也是 `good_trap`。因此不能用 difftest 或末态 good trap 判定该 issue 是否复现，必须以 UART `RESULT:` 行与 Spike/issue 期望对照。
- 波形要点：在 `0x80000248: lbu s6,0(s7)` 上观察到首次 trap（cycle 2703，`mcause=0xd`, `mepc=0x80000248`, `mtval=0x80200000`）及最终 UART `RESULT: 02 00`；注意 issue 派生 JSON 中的 PC 若写作 `0x8000248` 会少一个十六进制 0，实际地址应为 `0x80000248`。
