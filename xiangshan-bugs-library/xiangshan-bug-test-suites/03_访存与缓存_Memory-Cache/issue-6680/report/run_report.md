# #6680 Cross-page HLV.D reports the upper half guest-page fault as a load page fault at the starting address · reproduced

核心bug:地址限定的 `hfence.gvma` 分支只清除 `l0v`/`spv` 而未清除 `l1v`/`l2v`，导致同 GPA/VMID 的 G-stage 非叶页表缓存继续命中旧页表，后续加载错误返回 `0x2222222222222222` 并在 difftest 分叉。

原始 difftest 判定：`reproduced`（`difftest_mismatch`）

RTL 提交 `42f87803d10bc21bbc5df2807a2fc07db6c9dc89` · Config `DefaultConfig`/`DefaultConfig` · EMU `matched` · `artifacts/emulator/emu-42f87803d10bc21bbc5df2807a2fc07db6c9dc89`（SHA256 `8a897e670fbdf4b0cc83bba70b0fe5b1364cf16c799405454680a066b8d4e638`）
参考模型：`nemu`（`artifacts/references/ready-nemu.so`，SHA256 `a7c3c3e3ac927085d951a7499bdade019642968b69ef5f8d02fce3363609cfc7`，commit `38f4687bbf26f24045458bfac68b1620ead5bf48`，commit 标记 `user_supplied_unverified`）

候选程序 1 个 · 实际运行 1 次
- `gvma_addr_sel.bin` 反汇编：`case/programs/disasm/gvma_addr_sel.disasm`

## 触发条件合取式

(Config=DefaultConfig)
∧ (NUM_CORES=1)
∧ (RTL commit=42f87803d10bc21bbc5df2807a2fc07db6c9dc89)
∧ (在 M-mode 执行 gvma_addr_sel.bin)
∧ (satp=0)
∧ (vsatp=0)
∧ (hgatp.mode=8（Sv39x4）)
∧ (hgatp.vmid=1)
∧ (hgatp.ppn=0x80004)
∧ (mstatus.MPRV=1)
∧ (mstatus.MPV=1)
∧ (mstatus.MPP=01)
∧ (pmpcfg0=0x1f)
∧ (pmpaddr0=0xffffffffffffffff)
∧ (g_root=0x80004000 的 L2 非叶项初始指向 g_l1)
∧ (g_l1 的 L1 非叶项初始指向 g_l0)
∧ (g_l0 的叶 PTE 初始指向 page_old（0x8000c000，值 0x1111111111111111）)
∧ (此前已对 GPA=0x8000c000 完成 G-stage 转换并缓存 non-leaf 项)
∧ (update_leaf 将 g_l0 叶 PTE 改为指向 page_new（0x8000d000，值 0x2222222222222222）)
∧ (第一次执行地址限定 hfence.gvma)
∧ (retarget_root 将 g_root 的 L2 非叶项改指向 g_l1b)
∧ (g_l1b 的 L1 非叶项改指向 g_l0b)
∧ (g_l0b 的叶 PTE 指向 page_third（0x8000e000，值 0x3333333333333333）)
∧ (第二次执行地址限定 hfence.gvma a2,a1)
∧ (rs1(a2)=0x20003000（page_old>>2）)
∧ (rs2(a1)=1)
∧ (a0=0x8000c000)
∧ (执行 ld s2,0(a0)（pc=0x800000d0）)
∧ (该 load 走 onlyStage2 转换路径（s2xlate=2）)

完整规则：
(Config=DefaultConfig) ∧ (NUM_CORES=1) ∧ (RTL commit=42f87803d10bc21bbc5df2807a2fc07db6c9dc89) ∧ (在 M-mode 执行 gvma_addr_sel.bin) ∧ (satp=0) ∧ (vsatp=0) ∧ (hgatp.mode=8（Sv39x4）) ∧ (hgatp.vmid=1) ∧ (hgatp.ppn=0x80004) ∧ (mstatus.MPRV=1) ∧ (mstatus.MPV=1) ∧ (mstatus.MPP=01) ∧ (pmpcfg0=0x1f) ∧ (pmpaddr0=0xffffffffffffffff) ∧ (g_root=0x80004000 的 L2 非叶项初始指向 g_l1) ∧ (g_l1 的 L1 非叶项初始指向 g_l0) ∧ (g_l0 的叶 PTE 初始指向 page_old（0x8000c000，值 0x1111111111111111）) ∧ (此前已对 GPA=0x8000c000 完成 G-stage 转换并缓存 non-leaf 项) ∧ (update_leaf 将 g_l0 叶 PTE 改为指向 page_new（0x8000d000，值 0x2222222222222222）) ∧ (第一次执行地址限定 hfence.gvma) ∧ (retarget_root 将 g_root 的 L2 非叶项改指向 g_l1b) ∧ (g_l1b 的 L1 非叶项改指向 g_l0b) ∧ (g_l0b 的叶 PTE 指向 page_third（0x8000e000，值 0x3333333333333333）) ∧ (第二次执行地址限定 hfence.gvma a2,a1) ∧ (rs1(a2)=0x20003000（page_old>>2）) ∧ (rs2(a1)=1) ∧ (a0=0x8000c000) ∧ (执行 ld s2,0(a0)（pc=0x800000d0）) ∧ (该 load 走 onlyStage2 转换路径（s2xlate=2）) ⇒ 匹配 GPA=0x8000c000 与 VMID=1 的 G-stage L1/L2 non-leaf 缓存被失效，ld s2,0(a0) 读到 0x3333333333333333（s2'=0x3333333333333333），difftest 不报 s2 different 且程序到达 HIT GOOD TRAP

## issue 元数据异常说明

- issue-6680 的 GitHub 标题与评论（nyh1，2026-10-08T06:13:43Z，附件 `https://github.com/user-attachments/files/33189726/xs-rt-017-hlv.zip`）指向“跨页 HLV.D 将上半页 guest-page fault 报成起始地址 load page fault”的 HLV.D 问题；但 issue 正文、`case/programs/src/gvma_addr_sel.S`、正文列出的程序/EMU/NEMU SHA256 以及日志签名全部对应地址限定 `hfence.gvma` 的 G-stage 非叶页表缓存缺陷（与 open duplicate #6681 相同）。
- 正文引用的附件链接 `files/33189607` 已失效；本地按正文 SHA256 从同批 issue-6681 附件 `xs-rt-018-gvma.zip`（SHA256 `d6efca61a2277a5251ae4fae6ad49eac3e9aa989092f00191388e65c7ee9631d`）恢复出同名 gvma 程序并存入 `case/attachments/issue-6680/recovered-xs-rt-018-gvma.zip`，对应关系记录在 `case/attachments/manifest.json`。
- issue 创建约 6 分钟后由作者关闭（state=`closed`，更新时间 2026-10-08T06:18:35Z），同期存在 open duplicate #6681。按正文与可真实验证的原始程序证据，本包判定为可复现的真实运行时 RTL bug 并记录以上异常；未把 HLV.D 标题当作本次复现目标。

## 运行环境与配置

- RTL：`42f87803d10bc21bbc5df2807a2fc07db6c9dc89`（2026-09-23 18:44:18 +0800 `fix(CSR): flush pipeline on nonzero vstart write`）。从 `emulators` 索引匹配到本地 verified trace-enabled EMU；EMU 内嵌 marker 为 `Core  0's Commit SHA is: 42f87803d1, dirty: 0`；`artifacts/emulator/build.log` 记录 `--config DefaultConfig`、`--num-cores 1`、`--enable-difftest`、`EMU_TRACE=1` 且 `rc=0`；`artifacts/emulator/local_index.json` 记录 `status=verified`、`trace=vcd`。
- CONFIG / NUM_CORES：`DefaultConfig` / 1 core，与 issue 报告环境一致。
- 参考模型：使用包内 `ready-nemu.so`（从同批 issue-6681 交付包复制），其 SHA256 与 issue published NEMU 不同（见“已知限制”），但在目标指令给出与 issue 一致的 `right=0x3333333333333333`。
- 运行参数：`-i case/programs/bin/gvma_addr_sel.bin --diff artifacts/references/ready-nemu.so --ram-size=256MB -I 200000 -C 200000 -s 0`；由 `tools/run_emu.py` 强制生成完整 VCD 波形到 `run/wave_full/gvma_addr_sel-nemu.vcd`（无 `--extra-arg` 波形覆盖）。

## 运行结果

- `gvma_addr_sel.bin`（`raw`，`case/attachments/issue-6680/recovered-xs-rt-018-gvma.zip:xs-rt-018-gvma/case.bin`）× `nemu` → `diff_mismatch`（退出码 1，未超时，duration 32.343s）
  - `run/runs/gvma_addr_sel-nemu/emu.log` L6：`Core  0's Commit SHA is: 42f87803d1, dirty: 0`
  - L11-L21：L1 TLB refill probe 显示 `vpn=0x8000c, ppn=0x8000d`、`hgatp=0x8000100000080004 (mode=8, vmid=0x1, ppn=0x80004)`、`s2xlate=2 (onlyStage2)`，REF `pte.val=0x200038df`、`ppn=0x8000e`，`Mismatch: REF ppn 0x8000e != DUT ppn 0x8000d (diff = 0x3)`。
  - L69：`[27] commit pc 00000000800000d0 inst 00053903 wen 1 dst 18 data 2222222222222222 idx 063 (02)`
  - L197：`s2 different at pc = 0x0080000112, right = 0x3333333333333333, wrong = 0x2222222222222222`
  - L198：`Core 0: ABORT at pc = 0x80000112`
  - L199：`Core-0 instrCnt = 147, cycleCnt = 9,097, IPC = 0.016159`

## AI 语义复核

- 结论：`matches_issue`（置信度 0.96）；issue 有效性：`valid`（记录标题/正文异常与 closed duplicate 说明）；是否为真实 RTL bug：`true`
- Issue 期望：地址限定 `hfence.gvma`（rs1=GPA>>2、rs2=匹配 VMID）之后，所有仍可用于该 GPA 的 G-stage 转换缓存（包括 non-leaf 条目）都必须失效；NEMU 应读到 `0x3333333333333333`，difftest 不应出现 `s2 different`，并应达到 `HIT GOOD TRAP`。
- 实际观察：在 `42f87803` / `DefaultConfig` / 1-core EMU 上运行 `gvma_addr_sel.bin`，目标加载 `0x800000d0: ld s2,0(a0)` 提交 `s2=0x2222222222222222`；随后 difftest 在 `0x80000112` 报 `s2 different`（right=`0x3333333333333333`，wrong=`0x2222222222222222`），Core 0 ABORT，instrCnt=147、cycleCnt=9097。与 issue 正文记录的 `s2 different at pc = 0x0080000112`、`right`, `wrong`, `ABORT at pc = 0x80000112`、instrCnt=147 一致。
- 理由：运行签名与 issue 正文完全一致；日志 L11-L21 的 REF/DUT PPN 差异与 `s2xlate=2 (onlyStage2)` 直接指明 L1 TLB refill 使用了旧的 G-stage non-leaf 缓存。RTL `PageTableCache.scala:1215-1256` 的地址限定 `hfence.gvma` 分支只更新 `l0v` 与 `spv`，未更新 `l1v`/`l2v`，与上述行为一致。波形进一步确认该值从提交/写回路径进入架构寄存器（见“波形分析”）。
- 替代解释：已排除程序错误或配置不一致：`case.bin` 是正文 SHA256 匹配的原始附件，重建 BIN 逐字节一致；EMU commit、DefaultConfig、1 core 与正文记录一致；NEMU 在该 PC 明确给出 `right=0x3333333333333333`。issue 报告的 cycleCnt=5024 与本地 9097 不同，但其余签名一致，属于构建/流水线时序计数差异。标题与评论附件指向 HLV.D 问题与正文不符，已作为 issue 异常透明记录；本次复现与规范分析仅对应正文可验证的 gvma 缺陷。

## RTL 分析与最小复现

- 触发路径：程序在 M-mode 建立 Sv39x4 G-stage 页表并设置 `hgatp=0x8000100000080004`（mode=8、VMID=1），进入 onlyStage2 后先读取 `page_old`（首次值为 `0x1111...`），再原地更新叶 PTE 并执行地址限定 `hfence.gvma a2,a1`（`a2=page_old>>2`、`a1=1`）读取 `page_new`（`0x2222...`）；随后在 `retarget_root` 把 root non-leaf 指向新表，再次执行同一 `hfence.gvma a2,a1`，期望读到 `0x3333...`（对应 `case/programs/src/gvma_addr_sel.s:55-62,124-149`）。
- 观测：第二次 fence 之后，`0x800000d0: ld s2,0(a0)` 仍读到 `0x2222...`；`0x80000112: bne s1,t1,8000011a` 在 `s1=0x2222...` 与期望 `t1=0x3333...` 不等时进入错误分支并触发 ABORT。日志 L11-L21 的 L1 TLB refill 显示 DUT PPN `0x8000d`、REF PPN `0x8000e`，说明 refill 通过旧 non-leaf 走到了旧叶页。
- RTL 根因（commit `42f87803d10bc21bbc5df2807a2fc07db6c9dc89`）：
  - `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:1215-1219`：地址限定路径只计算 `hfenceg_gvpn`、`l0hashVpn`、`l0vpnhit` 与 `l0flushMask`，没有生成 `l1v`/`l2v` 的失效掩码。
  - `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:1221-1232`：`rs1=x0` 路径按 `rs2` 是否为 x0 清除全部或按 VMID 清除 `l0v/l1v/l2v/spv`。
  - `src/main/scala/xiangshan/backend/fu/Fence.scala:71-72` 将地址限定 `hfence.gvma` 导向上述分支；`PageTableCache.scala:1233-1256` 在 `rs1!=x0` 分支只更新 `l0v` 与 `spv`，未更新 `l1v`/`l2v`，因此 L1 TLB refill 仍命中旧 L1/L2 non-leaf。
- 最小复现结论：附件 `gvma_addr_sel.bin` 已是最小复现程序；本次未构造额外程序。

## RISC-V 规范分析

- 规范判定：`violation`（置信度 `high`）；详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
- 已通过 `/xs-riscv-manual` 核验最新正式版：RISC-V Instruction Set Manual Volume II, v20260120 Official Release。
- Volume II §15.3.2（手册第 170 页 / PDF 第 177 页）：地址限定的 `HFENCE.GVMA`（`rs1≠x0` 指定 GPA>>2，`rs2≠x0` 指定 VMID）必须失效与该地址和 VMID 匹配的 G-stage 转换缓存项；允许更宽的全局/按 VMID 清除，但不能保留匹配项。
- Volume II §15.5.1（手册第 175 页 / PDF 第 182 页）：Sv39x4 使用与 Sv39 相同的页表遍历算法，G-stage 的隐式中间层读取属于该转换过程。
- Volume II §12.3（手册第 135 页 / PDF 第 142 页）：step 2 的隐式地址转换读取可以缓存并满足后续读取，但软件写页表后必须由 fence 清除相关缓存；G-stage 对应的失效指令为 §15.3.2 规定的 `HFENCE.GVMA`。
- 本包观察到第二次地址限定 `hfence.gvma` 后，RTL 仍从旧 L1/L2 non-leaf 缓存读取 `0x2222...`，而 NEMU 按新根/新下一级指针遍历得到 `0x3333...`；RTL `PageTableCache.scala:1215-1256` 的地址限定 onlyStage2 分支只更新 `l0v`/`spv`，未清 `l1v`/`l2v`，与规范要求不符。

## 程序重建验证

- 原始附件 `case/attachments/issue-6680/recovered-xs-rt-018-gvma.zip` 包含 `case.bin`、`gvma_addr_sel.S`、`link.ld`、`ISSUE.md`；源码与脚本已保留在 `case/programs/src/`。原始 BIN SHA256 `205f2281afde4a5ac57cf71ccba27104254b94702de77ebc2f0fc35e7e144341` 与 issue 正文公布值一致，源码 SHA256 `fb903147df373c7ae8d402e5a7a2bd8aca0c3faa0ec70b944d8f06508bda4f3e` 也一致。
- 使用本地 `riscv64-unknown-linux-gnu-gcc 13.3.0` 与 `-march=rv64gcvh -mabi=lp64d -nostdlib -nostartfiles -static -fno-pic -fno-pie -no-pie -mcmodel=medany -Wl,--build-id=none -T link.ld` 重建：
  - `gvma_addr_sel.bin` SHA256 `205f2281afde4a5ac57cf71ccba27104254b94702de77ebc2f0fc35e7e144341` —— 与原附件**逐字节一致**（`cmp -s` 退出 0，SHA256 相同）。
  - `gvma_addr_sel.elf` 为本地重建 ELF，标记 `elf_kind: "reconstructed"`，SHA256 `a56514bbc27e34dc17fe62d461a3f7da8f6252ecebf0835892812a47b8144baa`；因本地 GCC 13.3.0 与 issue GCC 12.0.1 的工具链/路径元数据差异而不逐字节等同上游 ELF；提取的 `.text` 镜像与 BIN 一致，反汇编指令流一致。详见 `case/programs/rebuild.log`。

## 波形分析

- 使用 wavekit 0.8.3 对完整波形 `run/wave_full/gvma_addr_sel-nemu.vcd`（1,803,794,501 bytes，SHA256 `8d63b12a8d2a4eb2e3bd80590fecde774aa5ebf2b86566b19d77fcf7e8d52d38`）按 `TOP.clock` posedge 采样，生成关键窗口 `run/wave/gvma_addr_sel_window.vcd`（25,122 bytes，SHA256 `3ad0ba5165a50592ad4c713ed260b3d241512684a3b14ab4666d52f7a8adca05`，cycles `8956..9151`，72 个显式信号）、`run/wave/text/gvma_addr_sel_events.txt`、`run/wave/wave_manifest.json`、`report/wave_analysis.json` 与 `report/wave_analysis_report.md`。
- 波形一致性判定：`consistent`（置信度 `high`）。C1/C2/C3/C4/C6 为 `pass`；C5（trap CSR）与 C7（自检 UART RESULT 行）因本 issue 是 difftest mismatch 而不适用，保留 `unknown`，不构成矛盾。
- 关键波形证据：
  - 目标 PC `0x800000d0` 在 ROB commit item 信号 `io_commits_info_0_debug_pc` 中于 cycles `9106..9113` 持续可见。
  - cycle `9146`：`io_commits_commitValid_0=1`、`io_commits_info_0_commit_w=1`、`difftest_commit_valid=1`，`difftest_commit_pc=0x800000d0`、`difftest_commit_instr=0x00053903`、`difftest_commit_rfwen=1`、`difftest_commit_wdest=18`（`s2`）、`difftest_commit_robIdx=99`、`difftest_commit_isLoad=1`，证明目标加载正式提交。
  - cycle `9145`：ROB writeback port 22 `valid=1, intWen=1, pdest=107, robIdx=99, data_0=0x2222222222222222`；同周期 `intRegFilePart0..3.io_writePorts_7_wen=1, addr=107, data=0x2222`，拼成物理寄存器 107 的 64 位值 `0x2222222222222222`。
  - cycle `9146`：`intRegFilePart0..3.io_debug_all_rdata_107=0x2222`，物理寄存器 107 读出 `0x2222222222222222`，与 `emu.log` L69 的 `dst 18 data 2222222222222222` 以及 L197 的 `wrong=0x2222222222222222` 完全一致。
- 完整波形在波形分析与报告完成后按策略清理，运行记录保留路径、字节数、SHA256、`complete=true` 与 purge 元数据；deliver 只包含派生关键窗口与事件文本。

## 已知限制

- issue 标题/评论附件指向 HLV.D 跨页问题，但正文、程序 SHA256 和日志签名对应 hfence.gvma 缺陷；正文附件链接失效，使用同 SHA256 的 sibling issue-6681 附件恢复；issue 已由作者关闭且存在 open duplicate #6681。
- issue published Hunt Verilator EMU 的 SHA256（`9f402402...`）本地不可得；本次使用本地 verified 的 `42f87803` + `DefaultConfig` + 1-core EMU（SHA256 `8a897e67...`）。
- issue published NEMU 的 SHA256（`848dc936...`）本地不可得；本次 `ready-nemu.so` 的 commit `38f4687b...` 标记为 `user_supplied_unverified`，但其在目标 PC 给出与 issue 一致的 `right=0x3333333333333333`。
- issue 的 `program-01.txt` 报告 cycleCnt=5024，本地为 9097；instrCnt=147、mismatch 签名与 ABORT PC 一致。
- 本地 GCC 13.3.0 重建 BIN 逐字节一致，ELF 标为 `reconstructed`，ELF/disasm 存在工具链/路径元数据差异；汇编 `hfence.gvma` 需 `-march=rv64gcvh`。
- 波形 C5/C7 因本 issue 为 difftest mismatch 而不适用，保留 `unknown`；波形未直接观测 `PageTableCache` 内部 `l1v/l2v` 寄存器，根因由 RTL 源码、日志 PPN 差异与提交值交叉确认。

## 结论

在 RTL commit `42f87803d10bc21bbc5df2807a2fc07db6c9dc89`、`DefaultConfig` 1-core trace-enabled EMU 上，issue #6680 正文对应的原始附件程序稳定复现 `s2 different`（right=`0x3333333333333333`、wrong=`0x2222222222222222`、ABORT at `0x80000112`、instrCnt=147），波形直接确认目标加载 `0x800000d0: ld s2,0(a0)` 提交并写回 `0x2222222222222222`。RTL `PageTableCache.scala:1215-1256` 的地址限定 `hfence.gvma` 未清除 G-stage non-leaf 缓存，与观测一致。因此判定 `reproduced`、`is_rtl_bug=true`、`deliver=true`（附带标题/评论异常与 closed duplicate 警告）。

产物目录 `.` · [result.json](../run/result.json) · [spec_analysis.json](spec_analysis.json) · [wave_analysis.json](wave_analysis.json) · [wave_analysis_report.md](wave_analysis_report.md)
