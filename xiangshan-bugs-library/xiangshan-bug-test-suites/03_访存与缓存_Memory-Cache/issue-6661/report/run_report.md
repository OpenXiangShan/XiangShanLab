# #6661 Invalid PTE with G=1 is cached as a global PTE · reproduced

原始 selfcheck 判定：`reproduced`（`selfcheck_signature_mismatch`）

RTL 提交 `09453ff8f44e9d2b526e6149c60e1dc3f08c7192` · Config `MinimalConfig`/`MinimalConfig` · EMU `matched` · `artifacts/emulator/emu-09453ff8f44e9d2b526e6149c60e1dc3f08c7192-MinimalConfig`（SHA256 `27e028b0f6fb70a872510afcdbaa2ac28989975075f7446a4f909aab5972e7a3`）
参考模型：`selfcheck`（并用离线 Spike 日志对照，期望 `RESULT: 01 5a`）

候选程序 2 个 · 实际运行 2 次
- `t47_pte_g_stale_fault.bin` 反汇编：`case/programs/disasm/t47_pte_g_stale_fault.disasm`
- `t49_pte_g_cross_asid.bin` 反汇编：`case/programs/disasm/t49_pte_g_cross_asid.disasm`

## 触发条件合取式

(XiangShan commit=09453ff8f44e9d2b526e6149c60e1dc3f08c7192)
∧ (CONFIG=MinimalConfig)
∧ (NUM_CORES=1)
∧ (PMP entry 0 覆盖全部物理地址)
∧ (PMP entry 0 权限为 RWX)
∧ (satp.MODE=Sv39)
∧ (执行前处于 S-mode)
∧ (satp 根页表物理地址=0x80002000)
∧ (satp.ASID=1)
∧ (目标虚拟地址=0x80200000)
∧ (pt_root[2] 为有效非叶 PTE)
∧ (pt_root[2] 的 G=0)
∧ (pt_l1[1] 为有效非叶 PTE)
∧ (pt_l1[1] 的 G=0)
∧ (目标地址对应叶 PTE 位于 pt_l0[0])
∧ (pt_l0[0] 初始值为 0x20)
∧ (pt_l0[0] 的 V 位=0)
∧ (pt_l0[0] 的 G 位=1)
∧ (物理页 0x80200000 初始字节值为 0x5a)
∧ (执行 0x80000248: lbu s6,0(s7))
∧ (s7=0x80200000)
∧ (首次访问 PageTableCache 未命中)
∧ (触发 l0 refill)
∧ (mtvec=0x80000250)
∧ (m_handler 将 pt_l0[0] 改写为 0x200800e7)
∧ (m_handler 设置 t0=1)
∧ (m_handler 执行 sfence.vma x0,t0)
∧ (m_handler 执行 mret 返回 mepc=0x80000248)
∧ (重试执行 0x80000248: lbu s6,0(s7))

完整规则：
(XiangShan commit=09453ff8f44e9d2b526e6149c60e1dc3f08c7192) ∧ (CONFIG=MinimalConfig) ∧ (NUM_CORES=1) ∧ (PMP entry 0 覆盖全部物理地址) ∧ (PMP entry 0 权限为 RWX) ∧ (satp.MODE=Sv39) ∧ (执行前处于 S-mode) ∧ (satp 根页表物理地址=0x80002000) ∧ (satp.ASID=1) ∧ (目标虚拟地址=0x80200000) ∧ (pt_root[2] 为有效非叶 PTE) ∧ (pt_root[2] 的 G=0) ∧ (pt_l1[1] 为有效非叶 PTE) ∧ (pt_l1[1] 的 G=0) ∧ (目标地址对应叶 PTE 位于 pt_l0[0]) ∧ (pt_l0[0] 初始值为 0x20) ∧ (pt_l0[0] 的 V 位=0) ∧ (pt_l0[0] 的 G 位=1) ∧ (物理页 0x80200000 初始字节值为 0x5a) ∧ (执行 0x80000248: lbu s6,0(s7)) ∧ (s7=0x80200000) ∧ (首次访问 PageTableCache 未命中) ∧ (触发 l0 refill) ∧ (mtvec=0x80000250) ∧ (m_handler 将 pt_l0[0] 改写为 0x200800e7) ∧ (m_handler 设置 t0=1) ∧ (m_handler 执行 sfence.vma x0,t0) ∧ (m_handler 执行 mret 返回 mepc=0x80000248) ∧ (重试执行 0x80000248: lbu s6,0(s7)) ⇒ 重试访问的旧 fault 缓存项应随 ASID 限定 sfence.vma 失效并重新遍历到有效 PTE，读取 0x5a 成功，全程仅 1 次 load page fault，UART 输出 RESULT: 01 5a

## 运行环境与配置

- RTL：`09453ff8f44e9d2b526e6149c60e1dc3f08c7192`（2026-09-28 19:35:48 +0200 `feat(sim): integrate bosc IOMMU with DMAC and IOPMP (#6560)`）。issue 分支文本写 `kunminghu-v2`，但 Environment 明确给出的精确 commit 实际位于 `origin/kunminghu-v3` 等分支；本次以 Environment 的精确 commit 为准，原 v2 分支参考 `e7bab53e66dfb3c4a1d11cf9519b0396f8576cae` 仅作记录。
- CONFIG / NUM_CORES：issue 构建命令为 `make emu CONFIG=MinimalConfig EMU_THREADS=8 -j60 OPT_FAST=-O3`（并提及 `CONFIG=DefaultConfig` 行为一致），未显式给出 core 数，按 1 core 复现。`artifacts/emulator/build.log` 记录 `--config MinimalConfig`、`--num-cores 1`、`--enable-difftest`、`rc=0`；EMU 内嵌 marker 为 `Core  0's Commit SHA is: 09453ff8f4, dirty: 0`；包内 `artifacts/emulator/local_index.json` 记录 `status=verified`、`trace=vcd`。
- 参考模型：issue 明确 bundled NEMU 与 RTL 行为一致（两次 page fault），difftest 会报 `HIT GOOD TRAP`；因此本次使用 `--no-diff` 自检运行读取 UART `RESULT:` 行，并以离线 Spike 日志和 issue 表格作为架构期望对照。Spike 对两程序均仅发生一次 `trap_load_page_fault`，随后成功读到 `x22=0x5a`，写入 `result[0]=0x01`、`result[1]=0x5a`。
- 运行参数：`--no-diff --ram-size=256MB -C 200000`；每次运行均由 `tools/run_emu.py` 强制生成完整 VCD 波形到 `run/wave_full/`。

## 运行结果

- `t47_pte_g_stale_fault.bin`（`raw`，`source/xs_invalide_g_pte.zip:workload/t47_pte_g_stale_fault.bin`）× `selfcheck` → `good_trap`（退出码 0，耗时 16.103s）
  - `run/runs/t47-selfcheck/emu.log` L3 输出 `RESULT: 02 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00`（issue/Spike 期望 `RESULT: 01 5a`）。
  - L22371 输出 `Core  0's Commit SHA is: 09453ff8f4, dirty: 0`；L22374 `HIT GOOD TRAP at pc = 0x800000be`；L22375 `instrCnt = 943, cycleCnt = 7,615`。
- `t49_pte_g_cross_asid.bin`（`raw`，`source/xs_invalide_g_pte.zip:workload/t49_pte_g_cross_asid.bin`）× `selfcheck` → `good_trap`（退出码 0，耗时 20.936s）
  - `run/runs/t49-selfcheck/emu.log` L3 输出 `RESULT: 02 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00`（issue/Spike 期望 `RESULT: 01 5a`）。
  - L22371 输出 `Core  0's Commit SHA is: 09453ff8f4, dirty: 0`；L22374 `HIT GOOD TRAP at pc = 0x800000be`；L22375 `instrCnt = 951, cycleCnt = 7,635`。
- 说明：两个程序结束时都执行 `common_xs.S` 的 `XSTrap`（`.word 0x0005006b`，位于 `0x800000be`），因此 `run_emu.py` 将进程末态分类为 `good_trap`。这不是自检通过的证明：程序在退出前已经通过 UART 打印 `RESULT: 02 00`，且 `s3` mismatch bitmap 指示自检失败。issue 已明确说明 NEMU/RTL 均发生两次 fault、difftest 报 `HIT GOOD TRAP`，而 harness self-check 与 Spike 显示差异；因此本次判定以 `RESULT: 02 00` 对 `RESULT: 01 5a` 的签名差异为依据，逐次运行的 `outcome` 保留 `good_trap`。

## 与 Spike / issue 表的签名对比

- Spike：`run/t47_pte_g_stale_fault.spike.log` L178-L179 在 `0x80000248: lbu s6,0(s7)` 首次触发 `trap_load_page_fault`（`tval=0x80200000`）；L210-L211 修复 PTE 后重试成功，`x22=0x5a`；L227/L229 写入 `0x80005030=0x01`、`0x80005031=0x5a`。`t49` 日志具有相同的首次 fault 与重试成功签名。
- RTL：两个程序均输出 `RESULT: 02 00`，即发生 2 次 page fault 且未读到测试页数据。这与 issue 表格中 `t47/t49` 在 kunminghu-v3 (Min, Def) 与 kunminghu-v2 上的 `02 00` 一致。
- 结论：RTL 复现了 issue 报告的“V=0,G=1 PTE 被当作 global 缓存”的现象；Spike 与规范期望 `01 5a`，RTL 实际为 `02 00`。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.97）；issue 有效性：`valid`；是否为真实 RTL bug：`true`
- Issue 期望：Sv39 下叶 PTE 为 V=0、G=1 时首次访问触发 page fault；软件修复 PTE 后，t47 执行 `sfence.vma x0, asid1` 应使缓存项失效并重试成功，t49 切换到 ASID 2 应重新遍历并成功；Spike 对两程序均只发生 1 次 page fault 并读到 `0x5a`，输出 `RESULT: 01 5a`。
- 实际观察：在精确匹配 commit `09453ff8f44e`、MinimalConfig、1 core 的 EMU 上，t47（instrCnt=943，cycleCnt=7615）与 t49（instrCnt=951，cycleCnt=7635）均输出 `RESULT: 02 00`；Spike 日志显示两个程序均只发生一次 `trap_load_page_fault` 后读到 `x22=0x5a`。
- 理由：RTL `PageTableCache.scala:1009` 在 l0 refill 时直接用 `memPtes.map(_.perm.g).andR` 生成 `l0g`，未按 PTE 有效性筛选；`PageTableCache.scala:1118,1130` 的 ASID 限定/address+ASID SFENCE.VMA 路径跳过 `l0g`；`MMUBundle.scala:950-954` 命中比较时用 `perm.get.g` 作为 `is_global` 并跳过 ASID 比较。三者共同解释 t47 的 ASID-qualified fence 未失效以及 t49 跨 ASID 命中旧 fault。规范 §12.2 允许缓存 V=0 PTE，但 §12.3/§12.4 明确 V=0 时其余位为 don't-care，G 位不能为无效映射赋予 global 语义；Spike 行为与 issue 期望一致，排除了程序错误。
- 替代解释：已排除程序与配置问题：程序来自 issue 原始附件，BIN/ELF 由附件源码重建并逐字节一致；EMU commit/config/cores 精确匹配且内嵌 marker 一致。difftest 因 bundled NEMU 与 RTL 同为两次 fault 而报 `HIT GOOD TRAP`，因此不能以 difftest 末态替代 UART 自检与 Spike 对照。手册未逐字规定 cached invalid PTE 的内部标签方式，本判定基于 V=0 时 G 为 don't-care 的规范含义，置信度标记为 medium。

## RTL 分析与最小复现

- 触发路径：两个程序在 M-mode 建立 Sv39 恒等映射页表，目标页为 `0x80200000`，其叶 PTE 初始 V=0、G=1，有效祖先 PTE 的 G=0；随后 `mret` 进入 S-mode 执行 `0x80000242` 起的代码并在 `0x80000248: lbu s6,0(s7)` 访问目标页。
  - t47 的 M-mode handler（`0x80000250`）在首次 fault 后把 PTE 改为有效 `0x200800e7`，执行 `sfence.vma x0, t0`（`t0=1`，ASID 1）并 `mret` 重试。
  - t49 的 handler 把 PTE 改为有效非 global 的 `0x200800c7`，修改 `satp` 到 ASID 2（同根页表）后 `mret` 重试，无 SFENCE.VMA。
- RTL 根因（commit `09453ff8f44e`）：
  - `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:1009`：`l0g` refill 使用 `Cat(memPtes.map(_.perm.g)).andR`，未按 PTE 有效性或祖先 global 语义筛选；V=0 PTE 的原始 G=1 使缓存 fault 被标为 global。
  - `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:1118`：SFENCE.VMA `rs1=x0, rs2!=x0`（ASID 限定）仅清除 `~(l0virthit & ~l0g & l0asidhit)`，跳过 `l0g` 条目。
  - `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:1130`：地址+ASID 限定的 SFENCE.VMA 同样跳过 `l0g` 条目。
  - `src/main/scala/xiangshan/cache/mmu/MMUBundle.scala:950-954`：`is_global := perm.get.g`，`asid_hit = Mux(need_asid_check, (this.asid === asid_value || is_global), true.B)`，因此 global 缓存项忽略 ASID 比较，跨 ASID 命中。
- 最小复现结论：附件原始 BIN/ELF 已是最小复现程序；本地重建验证见下文“程序重建验证”。

## RISC-V 规范依据

- 已进行规范分析，结论 `violation`（置信度 `medium`），详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- Volume II v20260120 §12.2（手册第 128 页 / PDF 第 135 页）：`SFENCE.VMA` `rs1=x0, rs2!=x0` 使匹配 ASID 的所有地址转换缓存项失效，但“entries containing global mappings”除外。
- Volume II §12.2（手册第 129 页 / PDF 第 136 页）：规范允许缓存 V=0 的 PTE。
- Volume II §12.3（手册第 131 页 / PDF 第 138 页）及 §12.4（手册第 137 页 / PDF 第 144 页）：V=0 时 PTE 其余位为 don't-care，可由软件自由使用；Sv39 的 bits 9-0 与 Sv32 同义。§12.3（手册第 132 页 / PDF 第 139 页）：G 位表示 global mapping，global mapping 存在于所有地址空间。
- Volume II §12.3（手册第 135 页 / PDF 第 142 页）：缓存项只有在 ASID 匹配或关联 global mapping 时才能满足后续转换读取。

## 波形分析

- 使用 wavekit 0.8.3 对两个完整波形 `run/wave_full/t47-selfcheck.vcd`（1,044,425,427 bytes，SHA256 `61da378ae05623d3ecefe4d2a9b901e6c14b889b98ec6230ca234f81e0549b40`）与 `run/wave_full/t49-selfcheck.vcd`（1,047,417,393 bytes，SHA256 `cfb356ae1952a83ac69cc4495f4694fe4a8723ae1a554d538f88a2766f3ebc8a`）进行分析，生成 `run/wave/t47-selfcheck_window.vcd`（cycles `2215..3149`）、`run/wave/t49-selfcheck_window.vcd`（cycles `2215..3154`）、`run/wave/text/t47-selfcheck_events.txt`、`run/wave/text/t49-selfcheck_events.txt`、`run/wave/wave_manifest.json`、`report/wave_analysis.json` 与 `report/wave_analysis_report.md`。
- 波形一致性判定：`consistent`（置信度 `high`）。两个 run 的 C1/C2/C3/C4/C5/C7 均 `pass`；C6 为 `unknown`（issue 未给出可映射的 CSR 实际值，需人工复核），不构成矛盾。
- 关键波形证据：目标指令 `0x80000248: 000bcb03 lbu s6,0(s7)` 在 t47 的 decode/rename 阶段于 cycle `2365..2382` 被观察到，在 t49 于 cycle `2365..2383` 被观察到；两个 run 均在 cycle `2703` 出现 trap CSR 快照 `mcause=0xd`（load page fault）、`mepc=0x80000248`、`mtval=0x80200000`、`privilegeMode=0x3`、`mtvec=0x80000250`；t47 在 cycle `7670`、t49 在 cycle `7690` 的波形 UART 输出均为 `RESULT: 02 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00`，与运行日志一致。
- `run/wave_full/` 中的两份完整波形在波形成因分析与报告完成后已按策略清理，运行记录保留路径、字节数、SHA256、`complete=true` 与 purge 元数据；deliver 仅包含派生关键窗口与事件文本。

## 程序重建验证

- 原始附件 `case/attachments/xs_invalide_g_pte.zip` 包含 `workload/t47_pte_g_stale_fault.bin`、`workload/t49_pte_g_cross_asid.bin`、同源 ELF 及 C/汇编源码；原始源码已保留在 `case/programs/src/`（含 `common_xs.S`、`paging.S`、`link.ld`、`build.sh`）。
- 为每个 BIN/ELF 保留可回编译汇编源 `case/programs/src/t47_pte_g_stale_fault.s`、`case/programs/src/t49_pte_g_cross_asid.s`；执行 `rebuild.sh` 后重建的 BIN/ELF 与附件原文件逐字节一致（`cmp -s` 与 SHA256 均匹配，见 `case/programs/rebuild.log`）。
  - `t47_pte_g_stale_fault.bin` SHA256：`e9f9b7db8bc7412519c00baf2bd18e9081efc67755a5c167bc842e4c13804438`
  - `t49_pte_g_cross_asid.bin` SHA256：`9e7eba6b4250bf1e1083367db7da82ae0e6455244f5237569dfe238de479254c`

## 结论

在 RTL commit `09453ff8f44e9d2b526e6149c60e1dc3f08c7192`、MinimalConfig 1-core EMU 上，issue #6661 的两个原始附件程序均稳定复现 `RESULT: 02 00`（而 Spike 与 issue 期望为 `RESULT: 01 5a`）；波形显示目标 load 在 `0x80000248` 触发 `mcause=0xd` 后重试仍受旧缓存影响，与 RTL 中 `PageTableCache` / `MMUBundle` 将 invalid PTE 的 G 位当作 global 的因果链一致。因此判定 `reproduced`、`is_rtl_bug=true`、`deliver=true`。

产物目录 `.` · [result.json](../run/result.json) · [wave_analysis.json](wave_analysis.json) · [spec_analysis.json](spec_analysis.json)
