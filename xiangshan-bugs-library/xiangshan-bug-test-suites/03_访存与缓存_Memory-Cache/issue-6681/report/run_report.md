# #6681 Address-specific hfence.gvma leaves the G-stage non-leaf page-table cache valid · reproduced

原始 difftest 判定：`reproduced`（`difftest_mismatch`）

RTL 提交 `42f87803d10bc21bbc5df2807a2fc07db6c9dc89` · Config `DefaultConfig`/`DefaultConfig` · EMU `matched` · `artifacts/emulator/emu-42f87803d10bc21bbc5df2807a2fc07db6c9dc89`（SHA256 `8a897e670fbdf4b0cc83bba70b0fe5b1364cf16c799405454680a066b8d4e638`）
参考模型：`nemu`（`artifacts/references/ready-nemu.so`，SHA256 `a7c3c3e3ac927085d951a7499bdade019642968b69ef5f8d02fce3363609cfc7`，commit `38f4687bbf26f24045458bfac68b1620ead5bf48`，commit 标记 `user_supplied_unverified`）

候选程序 1 个 · 实际运行 1 次
- `gvma_addr_sel.bin` 反汇编：`case/programs/disasm/gvma_addr_sel.disasm`

## 触发条件合取式

(RTL 提交 42f87803d10bc21bbc5df2807a2fc07db6c9dc89)
∧ (DefaultConfig)
∧ (NUM_CORES=1)
∧ (执行于 M 模式)
∧ (difftest 参考模型为 nemu)
∧ (satp=0)
∧ (vsatp=0)
∧ (pmpaddr0=0xffffffffffffffff)
∧ (pmpcfg0=0x1f)
∧ (g_root[2] non-leaf PTE 指向 g_l1=0x80008000)
∧ (g_l1[0] non-leaf PTE 指向 g_l0=0x80009000)
∧ (g_l0[12] 叶子 PTE 初始为 0x200030df（PPN=0x8000c，指向 page_old）)
∧ (page_old 首 8 字节为 0x1111111111111111)
∧ (hgatp.mode=8（Sv39x4）)
∧ (hgatp.VMID=1)
∧ (hgatp.PPN=0x80004（指向 g_root=0x80004000）)
∧ (数据访问仅经过 G-stage 翻译（s2xlate=2 onlyStage2）)
∧ (执行 hfence.gvma zero,zero 全局失效 G-stage 转换缓存)
∧ (设置 mstatus.MPP=01（S-mode）)
∧ (设置 mstatus.MPRV=1)
∧ (设置 mstatus.MPV=1)
∧ (在 PC 0x8000007c 执行 ld s0,0(a0)（a0=0x8000c000）首次遍历 GPA 0x8000c000 并填充 G-stage non-leaf 与叶子页表缓存)
∧ (清除 mstatus.MPRV 后将 g_l0[12] 叶子 PTE 原地改写为 0x200034df（PPN=0x8000d，指向 page_new）)
∧ (page_new 首 8 字节为 0x2222222222222222)
∧ (a2=0x20003000（page_old>>2，指定 GPA 0x8000c000）)
∧ (a1=1（匹配 hgatp.VMID=1）)
∧ (执行 PC 0x8000009e 的地址限定 hfence.gvma a2,a1)
∧ (再次设置 mstatus.MPRV=1 后在 PC 0x800000aa 执行 ld s1,0(a0) 访问 GPA 0x8000c000)
∧ (清除 mstatus.MPRV 后将 g_l1b[0] 条目指向 g_l0b=0x8000b000)
∧ (将 g_l0b[12] 叶子 PTE 改写为 0x200038df（PPN=0x8000e，指向 page_third）)
∧ (page_third 首 8 字节为 0x3333333333333333)
∧ (将 g_root[2] 根 non-leaf PTE 由指向 g_l1 改指向 g_l1b=0x8000a000)
∧ (再次执行 PC 0x800000c4 的地址限定 hfence.gvma a2,a1（a2=0x20003000，a1=1）)
∧ (地址限定 hfence.gvma 的 onlyStage2 分支仅更新 l0v 与 spv，未更新 l1v 与 l2v)
∧ (再次设置 mstatus.MPRV=1 后在 PC 0x800000d0 执行 ld s2,0(a0) 访问 GPA 0x8000c000)

完整规则：
(RTL 提交 42f87803d10bc21bbc5df2807a2fc07db6c9dc89) ∧ (DefaultConfig) ∧ (NUM_CORES=1) ∧ (执行于 M 模式) ∧ (difftest 参考模型为 nemu) ∧ (satp=0) ∧ (vsatp=0) ∧ (pmpaddr0=0xffffffffffffffff) ∧ (pmpcfg0=0x1f) ∧ (g_root[2] non-leaf PTE 指向 g_l1=0x80008000) ∧ (g_l1[0] non-leaf PTE 指向 g_l0=0x80009000) ∧ (g_l0[12] 叶子 PTE 初始为 0x200030df（PPN=0x8000c，指向 page_old）) ∧ (page_old 首 8 字节为 0x1111111111111111) ∧ (hgatp.mode=8（Sv39x4）) ∧ (hgatp.VMID=1) ∧ (hgatp.PPN=0x80004（指向 g_root=0x80004000）) ∧ (数据访问仅经过 G-stage 翻译（s2xlate=2 onlyStage2）) ∧ (执行 hfence.gvma zero,zero 全局失效 G-stage 转换缓存) ∧ (设置 mstatus.MPP=01（S-mode）) ∧ (设置 mstatus.MPRV=1) ∧ (设置 mstatus.MPV=1) ∧ (在 PC 0x8000007c 执行 ld s0,0(a0)（a0=0x8000c000）首次遍历 GPA 0x8000c000 并填充 G-stage non-leaf 与叶子页表缓存) ∧ (清除 mstatus.MPRV 后将 g_l0[12] 叶子 PTE 原地改写为 0x200034df（PPN=0x8000d，指向 page_new）) ∧ (page_new 首 8 字节为 0x2222222222222222) ∧ (a2=0x20003000（page_old>>2，指定 GPA 0x8000c000）) ∧ (a1=1（匹配 hgatp.VMID=1）) ∧ (执行 PC 0x8000009e 的地址限定 hfence.gvma a2,a1) ∧ (再次设置 mstatus.MPRV=1 后在 PC 0x800000aa 执行 ld s1,0(a0) 访问 GPA 0x8000c000) ∧ (清除 mstatus.MPRV 后将 g_l1b[0] 条目指向 g_l0b=0x8000b000) ∧ (将 g_l0b[12] 叶子 PTE 改写为 0x200038df（PPN=0x8000e，指向 page_third）) ∧ (page_third 首 8 字节为 0x3333333333333333) ∧ (将 g_root[2] 根 non-leaf PTE 由指向 g_l1 改指向 g_l1b=0x8000a000) ∧ (再次执行 PC 0x800000c4 的地址限定 hfence.gvma a2,a1（a2=0x20003000，a1=1）) ∧ (地址限定 hfence.gvma 的 onlyStage2 分支仅更新 l0v 与 spv，未更新 l1v 与 l2v) ∧ (再次设置 mstatus.MPRV=1 后在 PC 0x800000d0 执行 ld s2,0(a0) 访问 GPA 0x8000c000) ⇒ 第二次地址限定 hfence.gvma 后 ld s2 应读到 page_third 的 0x3333333333333333，difftest 无 s2 差异且程序到达 HIT GOOD TRAP；RTL 缺陷表现为 L1 TLB refill 仍沿旧 L1/L2 non-leaf 缓存读到 0x2222222222222222，difftest 在 pc=0x80000112 报 s2 different（right=0x3333333333333333，wrong=0x2222222222222222）并 Core 0 ABORT

## 运行环境与配置

- RTL：`42f87803d10bc21bbc5df2807a2fc07db6c9dc89`（2026-09-23 18:44:18 +0800 `fix(CSR): flush pipeline on nonzero vstart write`）。附件 `ISSUE.md` 明确记录复现环境为 Hunt release v2-42f87803-df72f83a922f、source `42f87803d10bc21bbc5df2807a2fc07db6c9dc89` (clean)；`description.md` 的 Possible cause 另提 `f86f50b834` 作为代码阅读线索，未用于本次运行。
- CONFIG / NUM_CORES：`DefaultConfig` / 1 core。`artifacts/emulator/build.log` 记录 `--config DefaultConfig`、`--num-cores 1`、`--enable-difftest`、`EMU_TRACE=1` 且 `rc=0`；EMU 内嵌 marker 为 `Core  0's Commit SHA is: 42f87803d1, dirty: 0`；`artifacts/emulator/local_index.json` 记录 `status=verified`、`trace=vcd`。
- 参考模型：issue 使用 `--diff=<nemu>`。本次使用包内 `ready-nemu.so`，其 SHA256 与 issue published NEMU 不同（见“已知限制”），但在目标指令给出与 issue 一致的 `right=0x3333333333333333`。
- 运行参数：`-i case/programs/bin/gvma_addr_sel.bin --diff artifacts/references/ready-nemu.so --ram-size=256MB -I 200000 -C 200000 -s 0`；由 `tools/run_emu.py` 强制生成完整 VCD 波形到 `run/wave_full/gvma_addr_sel-nemu.vcd`。

## 运行结果

- `gvma_addr_sel.bin`（`raw`，`case/attachments/issue-6681/xs-rt-018-gvma.zip:xs-rt-018-gvma/case.bin`）× `nemu` → `diff_mismatch`（退出码 1，未超时）
  - `run/runs/gvma_addr_sel-nemu/emu.log` L6：`Core  0's Commit SHA is: 42f87803d1, dirty: 0`
  - L17-L30：L1 TLB refill probe 显示 `vpn=0x8000c, DUT ppn=0x8000d, REF ppn=0x8000e, s2xlate=2 (onlyStage2)`，`Mismatch: REF ppn 0x8000e != DUT ppn 0x8000d (diff = 0x3)`。
  - L69：`[27] commit pc 00000000800000d0 inst 00053903 wen 1 dst 18 data 2222222222222222 idx 063 (02)`
  - L197：`s2 different at pc = 0x0080000112, right = 0x3333333333333333, wrong = 0x2222222222222222`
  - L198：`Core 0: ABORT at pc = 0x80000112`
  - L199：`Core-0 instrCnt = 147, cycleCnt = 9,097, IPC = 0.016159`

## AI 语义复核

- 结论：`matches_issue`（置信度 0.97）；issue 有效性：`valid`；是否为真实 RTL bug：`true`
- Issue 期望：地址限定 `hfence.gvma`（rs1=GPA>>2、rs2=匹配 VMID）之后，所有仍可用于该 GPA 的 G-stage 转换缓存（包括 non-leaf 条目）都必须失效；NEMU 应读到 `0x3333333333333333`，difftest 不应出现 `s2 different`，并应达到 `HIT GOOD TRAP`。
- 实际观察：在 `42f87803` / `DefaultConfig` / 1-core EMU 上运行 `gvma_addr_sel.bin`，目标加载 `0x800000d0: ld s2,0(a0)` 提交 `s2=0x2222222222222222`；随后 difftest 在 `0x80000112` 报 `s2 different`（right=`0x3333333333333333`，wrong=`0x2222222222222222`），Core 0 ABORT，instrCnt=147、cycleCnt=9097。
- 理由：运行签名与 issue 完全一致（mismatch 寄存器 `s2`、right/wrong 值、ABORT PC、instrCnt）；日志 L17-L30 的 REF/DUT PPN 差异与 `s2xlate=2 (onlyStage2)` 直接指明 L1 TLB refill 使用了旧的 G-stage non-leaf 缓存。RTL `PageTableCache.scala:1215-1256` 的地址限定 `hfence.gvma` 分支只更新 `l0v` 与 `spv`，未更新 `l1v`/`l2v`，与上述行为一致。
- 替代解释：已排除程序错误或配置不一致：`case.bin` 是 issue 原始附件，重建 BIN 逐字节一致；EMU commit、DefaultConfig、1 core 与附件 `ISSUE.md` 及 `build.log` 一致；NEMU 在该 PC 明确给出 `right=0x3333333333333333`。issue 报告的 cycleCnt=5024 与本地 9097 不同，但其余签名一致，属于构建/流水线时序计数差异。

## RTL 分析与最小复现

- 触发路径：程序在 M-mode 建立 Sv39x4 G-stage 页表并设置 `hgatp=0x8000100000080004`（mode=8、VMID=1），进入 onlyStage2 后先读取 `page_old`（首次值为 `0x1111...`），再原地更新叶 PTE 并执行地址限定 `hfence.gvma a2,a1`（`a2=page_old>>2`、`a1=1`）读取 `page_new`（`0x2222...`）；随后把 root non-leaf 指向新表，再次执行同一 `hfence.gvma a2,a1`，期望读到 `0x3333...`。
- 观测：第二次 fence 之后，`0x800000d0: ld s2,0(a0)` 仍读到 `0x2222...`；`0x80000112: bne s1,t1,8000011a` 在 `s1=0x2222...` 与期望 `t1=0x3333...` 不等时进入错误分支并触发 ABORT。日志 L17-L30 的 L1 TLB refill 显示 DUT PPN `0x8000d`、REF PPN `0x8000e`，说明 refill 通过旧 non-leaf 走到了旧叶页。
- RTL 根因（commit `42f87803d10bc21bbc5df2807a2fc07db6c9dc89`）：
  - `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:1215-1219`：地址限定路径只计算 `hfenceg_gvpn`、`l0hashVpn`、`l0vpnhit` 与 `l0flushMask`，没有生成 `l1v`/`l2v` 的失效掩码。
  - `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:1221-1232`：`sfence_dup(0).bits.rs1` 为高（由 `Fence.scala:71` 的 `imm(4,0)===0.U` 可知表示 `rs1=x0`）时，若 `rs2=x0` 清除全部 `l0v/l1v/l2v/spv`，若 `rs2!=x0` 则按 VMID 清除 `l0v/l1v/l2v/spv`。
  - `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:1233-1256`：当 `rs1` 指定地址（`bits.rs1` 为低）时，`rs2=x0` 的地址限定分支与 `rs2!=x0` 的地址 + VMID 分支都只更新 `l0v` 与 `spv`，没有更新 `l1v`/`l2v`。因此 L1 TLB refill 仍命中旧 L1/L2 non-leaf。
- 最小复现结论：附件 `gvma_addr_sel.bin` 已是最小复现程序；本次未构造额外程序。

## RISC-V 规范分析

- 规范判定：`violation`（置信度 `high`）；详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- Volume II §15.3.2（手册第 170 页 / PDF 第 177 页）：地址限定的 `HFENCE.GVMA`（`rs1≠x0` 指定 GPA>>2，`rs2≠x0` 指定 VMID）必须失效与该地址和 VMID 匹配的 G-stage 转换缓存项；允许更宽的全局/按 VMID 清除，但不能保留匹配项。
- Volume II §15.5.1（手册第 175 页 / PDF 第 182 页）：Sv39x4 使用与 Sv39 相同的页表遍历算法，G-stage 的隐式中间层读取属于该转换过程。
- Volume II §12.3（手册第 135 页 / PDF 第 142 页）：step 2 的隐式地址转换读取可以缓存并满足后续读取，但软件写页表后必须由 fence 清除相关缓存；G-stage 对应的失效指令为 §15.3.2 规定的 `HFENCE.GVMA`。
- 本包观察到第二次地址限定 `hfence.gvma` 后，RTL 仍从旧 L1/L2 non-leaf 缓存读取 `0x2222...`，而 NEMU 按新根/新下一级指针遍历得到 `0x3333...`；RTL `PageTableCache.scala:1215-1256` 的地址限定 onlyStage2 分支只更新 `l0v`/`spv`，未清 `l1v`/`l2v`，与规范要求不符。

## 程序重建验证

- 原始附件 `case/attachments/issue-6681/xs-rt-018-gvma.zip` 包含 `case.bin`、`gvma_addr_sel.S`、`link.ld`、`ISSUE.md`；源码与脚本已保留在 `case/programs/src/`。
- 使用本地 `riscv64-unknown-linux-gnu-gcc 13.3.0` 与 `-march=rv64gcvh -mabi=lp64d -nostdlib -nostartfiles -static -fno-pic -fno-pie -no-pie -mcmodel=medany -Wl,--build-id=none -T link.ld` 重建：
  - `gvma_addr_sel.bin` SHA256 `205f2281afde4a5ac57cf71ccba27104254b94702de77ebc2f0fc35e7e144341` —— 与原附件**逐字节一致**（`cmp -s` 退出 0，SHA256 相同）。
  - `gvma_addr_sel.elf` 与 `gvma_addr_sel.disasm` 因本地 GCC 13.3.0 与 issue GCC 12.0.1 的工具链/路径元数据差异而不逐字节一致；提取的 `.text` 镜像与 BIN 一致，反汇编指令流一致。详见 `case/programs/rebuild.log`。

## 波形分析

- 使用 wavekit 0.8.3 对完整波形 `run/wave_full/gvma_addr_sel-nemu.vcd`（1,803,802,377 bytes，SHA256 `d8a63685c9e267d82ae211971faf89241aac17d0a1b08fd89bfcb26426636a9f`）按 `TOP.clock` posedge 采样，生成关键窗口 `run/wave/gvma_addr_sel_window.vcd`（26,088 bytes，cycles `8956..9151`，76 个显式信号）、`run/wave/text/gvma_addr_sel_events.txt`、`run/wave/wave_manifest.json`、`report/wave_analysis.json` 与 `report/wave_analysis_report.md`。
- 波形一致性判定：`consistent`（置信度 `high`）。C1/C2/C3/C4/C6 为 `pass`；C5（trap CSR）与 C7（自检 UART RESULT 行）因本 issue 是 difftest mismatch 而不适用，保留 `unknown`，不构成矛盾。
- 关键波形证据：
  - 目标 PC `0x800000d0` 在 ROB commit item 信号 `io_commits_info_0_debug_pc` 中于 cycles `9106..9113` 持续可见。
  - cycle `9146`：`io_commits_commitValid_0=1`、`io_commits_info_0_commit_w=1`、`difftest_commit_valid=1`，`difftest_commit_pc=0x800000d0`、`difftest_commit_instr=0x00053903`、`difftest_commit_rfwen=1`、`difftest_commit_wdest=18`（`s2`）、`difftest_commit_robIdx=99`、`difftest_commit_isLoad=1`，证明目标加载正式提交。
  - cycle `9145`：ROB writeback port 22 `valid=1, intWen=1, pdest=107, robIdx=99, data_0=0x2222222222222222`；同周期 `intRegFilePart0..3.io_writePorts_7_wen=1, addr=107, data=0x2222`，拼成物理寄存器 107 的 64 位值 `0x2222222222222222`。
  - cycle `9146`：`intRegFilePart0..3.io_debug_all_rdata_107=0x2222`，物理寄存器 107 读出 `0x2222222222222222`，与 `emu.log` L69 的 `dst 18 data 2222222222222222` 以及 L197 的 `wrong=0x2222222222222222` 完全一致。
- 完整波形在波形分析与报告完成后按策略清理，运行记录保留路径、字节数、SHA256、`complete=true` 与 purge 元数据；deliver 只包含派生关键窗口与事件文本。

## 已知限制

- issue published Hunt Verilator EMU 的 SHA256（`9f402402...`）本地不可得；本次使用本地 verified 的 `42f87803` + `DefaultConfig` + 1-core EMU（SHA256 `8a897e67...`），源码 commit 由附件 `ISSUE.md` 明确给出。
- issue published NEMU 的 SHA256（`848dc936...`）本地不可得；本次 `ready-nemu.so` 的 commit `38f4687b...` 标记为 `user_supplied_unverified`，但其在目标 PC 给出与 issue 一致的 right 值。
- issue 的 `program-01.txt` 报告 cycleCnt=5024，本地为 9097；instrCnt=147、mismatch 签名与 ABORT PC 一致。
- 本地 GCC 13.3.0 重建 BIN 逐字节一致，ELF/disasm 存在工具链/路径元数据差异；汇编 `hfence.gvma` 需 `-march=rv64gcvh`。
- 波形 C5/C7 因本 issue 为 difftest mismatch 而不适用，保留 `unknown`。

## 结论

在 RTL commit `42f87803d10bc21bbc5df2807a2fc07db6c9dc89`、`DefaultConfig` 1-core trace-enabled EMU 上，issue #6681 的原始附件程序稳定复现 `s2 different`（right=`0x3333333333333333`、wrong=`0x2222222222222222`、ABORT at `0x80000112`、instrCnt=147），波形直接确认目标加载 `0x800000d0: ld s2,0(a0)` 提交了 `0x2222222222222222`。RTL `PageTableCache.scala:1215-1256` 的地址限定 `hfence.gvma` 未清除 G-stage non-leaf 缓存，与观测一致。因此判定 `reproduced`、`is_rtl_bug=true`、`deliver=true`。

产物目录 `.` · [result.json](../run/result.json) · [spec_analysis.json](spec_analysis.json) · [wave_analysis.json](wave_analysis.json) · [wave_analysis_report.md](wave_analysis_report.md)
