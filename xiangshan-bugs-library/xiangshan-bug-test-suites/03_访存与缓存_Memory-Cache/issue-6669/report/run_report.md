# #6669 Leaf PTE high PPN bits used truncated without access fault · reproduced

原始 difftest 判定：`reproduced`（`diff_mismatch`）

RTL 提交 `09453ff8f44e9d2b526e6149c60e1dc3f08c7192` · Config `DefaultConfig`/`DefaultConfig` · EMU `matched` · `artifacts/emulator/emu-09453ff8f44e9d2b526e6149c60e1dc3f08c7192-DefaultConfig`（SHA256 `4b35e80c5c31b6be86dc2133a30cf8b7bd1e4c67ed9c9bed0a42a25ab0fb09d0`）
参考模型：`nemu`（bundled ready-to-run NEMU interpreter，commit `4cf9983`，源码 commit 未独立验证；记录 `user_supplied_unverified`）

候选程序 1 个 · 实际运行 1 次
- `xs_ppn_high_seq_g.bin` 反汇编：`case/programs/disasm/xs_ppn_high_seq_g.disasm`（目标 `0x8000213a: ld t4,0(a4)`）

## 触发条件合取式

(DefaultConfig)
∧ (1 core)
∧ (RTL commit 09453ff8f44e9d2b526e6149c60e1dc3f08c7192)
∧ (pmpaddr0=0xffffffffffffffff)
∧ (pmpcfg0=0x1f)
∧ (satp=0x8000000000080003 启用 Sv39)
∧ (mret 后处于 S-mode)
∧ (l0[0..6] 为指向 PPN=0x80006 的合法叶 PTE)
∧ (此前通过 l0[0..6] 依次访问 0x40000000..0x40006000)
∧ (该访问使 L0 页表缓存缓存了同一 8-PTE 块)
∧ (l0[7] 的 PTE=0x00100000200018cf)
∧ (l0[7] 的 PTE bit 52 置位)
∧ (l0[7] 的完整 PPN=0x40000080006)
∧ (虚拟地址 0x40007000 的 vpn=0x40007)
∧ (在 0x8000213a 执行 ld t4,0(a4))
∧ (a4=0x40007000)
∧ (l0[7] 命中 L0 页表缓存)
∧ (L0 页表缓存条目仅保存 38 位 PPN)
∧ (L0 页表缓存条目未保存 ppn_af 状态)
∧ (L0 页表缓存命中路径返回截断 PPN=0x80006)
∧ (L0 页表缓存命中路径返回 af=false)
∧ (未命中更高优先级 page fault)

完整规则：
(DefaultConfig) ∧ (1 core) ∧ (RTL commit 09453ff8f44e9d2b526e6149c60e1dc3f08c7192) ∧ (pmpaddr0=0xffffffffffffffff) ∧ (pmpcfg0=0x1f) ∧ (satp=0x8000000000080003 启用 Sv39) ∧ (mret 后处于 S-mode) ∧ (l0[0..6] 为指向 PPN=0x80006 的合法叶 PTE) ∧ (此前通过 l0[0..6] 依次访问 0x40000000..0x40006000) ∧ (该访问使 L0 页表缓存缓存了同一 8-PTE 块) ∧ (l0[7] 的 PTE=0x00100000200018cf) ∧ (l0[7] 的 PTE bit 52 置位) ∧ (l0[7] 的完整 PPN=0x40000080006) ∧ (虚拟地址 0x40007000 的 vpn=0x40007) ∧ (在 0x8000213a 执行 ld t4,0(a4)) ∧ (a4=0x40007000) ∧ (l0[7] 命中 L0 页表缓存) ∧ (L0 页表缓存条目仅保存 38 位 PPN) ∧ (L0 页表缓存条目未保存 ppn_af 状态) ∧ (L0 页表缓存命中路径返回截断 PPN=0x80006) ∧ (L0 页表缓存命中路径返回 af=false) ∧ (未命中更高优先级 page fault) ⇒ 在 0x8000213a 触发 load access fault，mcause=5，mepc=0x8000213a，mtval=0x40007000

## 运行环境与配置

- RTL：`09453ff8f44e9d2b526e6149c60e1dc3f08c7192`（2026-09-28 19:35:48 +0200 `feat(sim): integrate bosc IOMMU with DMAC and IOPMP (#6560)`）。issue 分支文本写 `kunminghu-v2`，但 Environment 明确给出的精确 commit 实际包含于 `origin/kunminghu-v3` 等分支；本次以 Environment 的精确 commit 为准，原 v2 分支参考 `e7bab53e66dfb3c4a1d11cf9519b0396f8576cae` 仅作记录。
- CONFIG / NUM_CORES：issue 构建命令为 `make emu CONFIG=DefaultConfig OPT_FAST="-O3 -fno-tree-slp-vectorize"`，未显式给出 core 数，按 1 core 复现。`artifacts/emulator/build.log` 最终段记录 `wavefix-open15-w0`、`config=DefaultConfig`、`trace=1`、`difftest=1`、`--num-cores 1`、`make complete` 与 `unshare/make rc=0`；EMU 内嵌 marker 为 `Core  0's Commit SHA is: 09453ff8f4, dirty: 0`；包内 `artifacts/emulator/local_index.json` 记录 `status=verified`、`trace=vcd`。
- 参考模型：issue 使用 bundled ready-to-run NEMU interpreter（`4cf9983`）作为 difftest 参考。包内 `artifacts/references/ready-nemu-4cf9983.so` 的 SHA256 已核对（`9188e7dda30709962f0bfbc1dd87cea73d88a18c92c30892f93ed529c22def43`），但其源码 commit 无法仅由二进制独立证明，故记录 `commit_verified=false`。
- 运行参数：`-i case/programs/bin/xs_ppn_high_seq_g.bin --diff artifacts/references/ready-nemu-4cf9983.so --ram-size=256MB -I 1000 -C 200000`；由 `tools/run_emu.py` 强制生成完整 VCD 波形到 workplace 的 `run/wave_full/`。

## 运行结果

- `xs_ppn_high_seq_g.bin`（`raw`，`case/attachments/xs_ppn_high_seq_g.elf.zip:xs_ppn_high_seq_g.elf`） × `nemu` → `diff_mismatch`（退出码 1）
  - `run/runs/xs_ppn_high_seq_g-nemu/emu.log` L10-L20：`Warning: l1tlb resp test of core 0 failed! vpn = 0x40007`，DUT `ppn = 0x80006`，REF `ppn = 0x40000080006`（`diff = 0x40000000000`），`pte.val = 0x00100000200018cf`。
  - L632：`[30] commit pc 000000008000213a inst 00073e83 wen 1 dst 29 data 1122334455667788`（RTL 让目标 load 提交数据）。
  - L636：NEMU `check_paddr` 报 `isa pmp check failed, vaddr=0x0000000040007000, paddr=0x0040000080006000, len=0x8, type=0x1, mode=0x1`；L660 REF 状态 `mcause=5, mepc=0x8000213a, mtval=0x40007000`。
  - L758-L764：`t0`、`s2`、`mode`、`mstatus`、`mepc`（right `0x8000213a` / wrong `0x800020ec`）、`mtval`（right `0x40007000` / wrong `0`）、`mcause`（right `5` / wrong `0`）均不同；L766 `instrCnt = 127, cycleCnt = 9,616`。
- 结果与 issue 完全对应：RTL 在 `0x8000213a` 未触发 load access fault，而是把完整 PPN `0x40000080006` 截断为 `0x80006` 后成功访问。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.95）；issue 有效性：`valid`；是否为真实 RTL bug：`true`
- Issue 期望：Sv39 下叶 PTE 的 PPN 高于物理地址宽度（PTE bit 52 = PPN bit 42）时，访问须触发 load access fault（`mcause=5`、`mepc=0x8000213a`、`mtval=0x40007000`），与此前是否访问同 8-PTE 块其他 PTE 无关。
- 实际观察：在精确匹配 commit `09453ff8f44e`、DefaultConfig、1 core 的 EMU 上，difftest 报告 DUT PPN 被截断为 `0x80006`（REF 为 `0x40000080006`），目标 `ld` 提交 `t4=0x1122334455667788`，最终状态 `mcause=0, mepc=0x800020ec, mtval=0`（REF 为 `mcause=5, mepc=0x8000213a, mtval=0x40007000`）。
- 理由：RTL 源码中 `PtwEntries` 的 PPN 宽度为 `gvpnLen`（38 位），不保存 PPN 高位及 `ppn_af` 状态，L0 页表缓存命中路径返回截断 PPN 且 `af=false`；当 `l0[0..6]` 预热了同一 8-PTE 块后，`l0[7]` 命中 L0 缓存并错误地使用截断地址访问。首次遍历路径（`PteBundle.isAf()` 与 `L2TLB` 合并逻辑）保留高位 PPN 和 `isAf`，与运行中的访问历史敏感性一致。规范 §12.4.1 明确不允许忽略高位 PPN，NEMU 参考保留完整 PPN 并报 load access fault。
- 替代解释：已排除程序与配置问题：附件 ELF/BIN 与本地重建源逐字节一致；EMU commit/config/cores 精确匹配且内嵌 marker 一致；NEMU 与 RISC-V 规范行为一致。NEMU `.so` 的源码 commit 未独立验证，但仅作为参考行为记录，不影响对该 RTL 缺陷的判定。

## RTL 分析与最小复现

- 触发路径：程序在 M-mode 建立 Sv39 页表，使 `l0[0..6]` 指向同一目标页（合法 PPN），`l0[7]` 指向同一叶 PTE 但其 PTE bit 52（PPN bit 42）置位；随后 `mret` 进入 S-mode，依次对 `0x40000000..0x40005000` 执行 load+store，再在 `0x8000213a` 对 `0x40007000` 执行 `ld t4,0(a4)`。
- RTL 根因（commit `09453ff8f44e`，源码依据 + 行为推断）：
  - `src/main/scala/xiangshan/cache/mmu/MMUConst.scala:144-172`：`ppnLen = PAddrBits - 12 = 41`，`ptePPNLen = 44`，`gvpnLen = GPAddrBits - 12 = 38`。
  - `src/main/scala/xiangshan/cache/mmu/MMUBundle.scala:851-852`：`PteBundle.isAf() = !(ppn_high === 0.U) && perm.v`，说明首轮遍历可判定高位 PPN 的 access fault。
  - `src/main/scala/xiangshan/cache/mmu/MMUBundle.scala:1031-1044,1066-1075,1086-1092`：L0 页表缓存 `PtwEntries` 以 `gvpnLen`（38 位）保存 PPN，`hit` 只比较 tag/asid/vmid/vs，`genEntries` 仅保存截断后的 `getPPN()`，不保存 `ppn_af` 状态。
  - `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:837-843,989-1009`：L0 refill 一次缓存对齐的 8 个 PTE；`PageTableCache.scala:769-809` 的 L0 命中路径返回缓存 PPN 且 `af := false.B`。
  - `src/main/scala/xiangshan/cache/mmu/L2TLB.scala:916-983`：首次遍历合并路径保留 `pte_in.getPPN()(ptePPNLen-1, sectortlbwidth)` 并计算 `isAf`，说明高位 PPN 的 fault 语义在 L2TLB 首轮遍历存在，但在 L0 页缓存命中时丢失。
- 最小复现：附件 `xs_ppn_high_seq_g.elf` 已是最小复现程序；其可回编译源为 `case/programs/src/startup.s`、`xs_ppn_high_seq_g.s`、`link.ld`、`build.sh`，重建后的 ELF/BIN 与原附件逐字节一致（见 `case/programs/rebuild.log`）。
- 说明：该 RTL 因果链由源码、difftest 截断 PPN/CSR 差异和波形中目标 PC 与 RTL 实际 CSR 状态共同支撑；波形未直接读取内部页表缓存信号，精确到行的修复方案需由 RTL owner 进一步确认。

## RISC-V 规范依据

- 已进行规范分析，结论 `violation`（置信度 `high`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- Volume II v20260120 §12.4.1（手册第 136 页 / PDF 第 143 页）：`The algorithm does not admit the possibility of ignoring high-order PPN bits for implementations with narrower physical addresses.`
- Volume II §12.3.2 step 10（手册第 134 页 / PDF 第 141 页）与 §12.4（手册第 137 页 / PDF 第 144 页）：翻译成功时 `pa.ppn[LEVELS-1:i] = pte.ppn[LEVELS-1:i]`；Sv39 沿用该算法（LEVELS=3、PTESIZE=8）。
- Volume II §3.6（手册第 64 页 / PDF 第 71 页）：精确捕获的 PMA 违规定义为 instruction/load/store access fault，与 page fault 相区分；§3.1 Table 16（手册第 50 页 / PDF 第 57 页）中 `mcause=5` 为 Load access fault。

## 波形分析

- 使用 wavekit 0.8.3 对完整波形 `run/wave_full/xs_ppn_high_seq_g-nemu.vcd`（1,462,770,495 bytes，SHA256 `9bc10ae4844f6288792a4e942e0a00d525c73afc1ab17dd0c076b5957e062be9`）进行分析，生成 `run/wave/xs_ppn_high_seq_g-nemu_window.vcd`（cycles `8324..9670`）、`run/wave/text/xs_ppn_high_seq_g-nemu_events.txt`、`run/wave/wave_manifest.json`、`report/wave_analysis.json` 与 `report/wave_analysis_report.md`；完整波形在分析/报告完成后已清理并保留摘要元数据。
- 波形一致性判定：`consistent`（置信度 `high`）。C1/C2/C3/C4/C6 均 `pass`；C5（trap mepc 对应目标 PC）为 `unknown`，因为缺陷 RTL 未进入 trap；C7（UART RESULT 行）为 `unknown`，因为该程序无自检 RESULT 输出。两者为 unknown 不构成矛盾。
- 关键波形证据：目标 PC `0x8000213a` 在 cycle `8474..8566` 被 decode/rename 观察到，反汇编为 `00073e83 ld t4,0(a4)`；CSR 快照为 `mcause=0x0, mepc=0x800020ec, mtval=0x0, mstatus=0xa00000080`，与 difftest 报告的 RTL 实际状态一致；未观察到预期的 `mcause=5` trap，符合缺陷行为。
- `run/wave_full/` 中的完整波形在分析/报告完成后清理，不进入交付包；deliver 仅包含派生关键窗口与事件文本。

## 程序重建验证

- 原始附件 `case/attachments/xs_ppn_high_seq_g.elf.zip` 包含原始 ELF；从中提取 `case/programs/elf/xs_ppn_high_seq_g.elf` 并经 `riscv64-linux-gnu-objcopy -O binary` 生成 `case/programs/bin/xs_ppn_high_seq_g.bin`。
- 可回编译源 `case/programs/src/startup.s`、`case/programs/src/xs_ppn_high_seq_g.s`、`case/programs/src/link.ld`、`case/programs/src/build.sh` 重建出的 ELF/BIN 与原文件逐字节一致（`cmp -s` 与 SHA256 均匹配，见 `case/programs/rebuild.log`）。
  - `xs_ppn_high_seq_g.bin` SHA256：`55aa0c8c6a3c59d30aa0de8cb183ec4ec8ed8fa9647a923f97051310a601cd65`
  - `xs_ppn_high_seq_g.elf` SHA256：`bd89e0927bcd85f6a6cdc1cdc1b558c7193e13bc43e7110408be4497055e34d3`

## 结论

在 RTL commit `09453ff8f44e9d2b526e6149c60e1dc3f08c7192`、DefaultConfig 1-core EMU 上，原始附件程序 `xs_ppn_high_seq_g.bin` 稳定复现 issue #6669：同 8-PTE 块预热后，`l0[7]` 的高 PPN 叶 PTE 被 L0 页表缓存截断为 `0x80006` 并成功访问，而不是在 `0x8000213a` 触发 load access fault。NEMU/规范期望与 RTL 实际状态的差异明确，波形一致性为 `consistent`，因此判定 `reproduced`、`is_rtl_bug=true`、`deliver=true`。

产物目录 `.` · [result.json](../run/result.json) · [wave_analysis.json](wave_analysis.json) · [spec_analysis.json](spec_analysis.json)
