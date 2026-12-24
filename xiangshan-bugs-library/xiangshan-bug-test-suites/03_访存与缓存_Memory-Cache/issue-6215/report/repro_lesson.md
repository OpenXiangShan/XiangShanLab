# #6215 复现经验总结

## 根因要点

- 场景：VS-mode、`vsatp.MODE=Bare`（onlyStage2）、`hgatp.MODE=Sv48x4`、`henvcfg.PMM=11`（PMLEN=16）。
- 缺陷：`TLB.EffectiveVa` 已按 PMLEN=16 生成掩码后的有效地址 `0x80004060`，但 `src/main/scala/xiangshan/cache/mmu/TLB.scala:551` 送往 PTW 的 `vpn` 取自 raw `req_out(idx).vaddr`，`PageTableWalker.scala:374-376` 在 onlyStage2 路径将 raw VPN/GPA（`0x3000080004` / `0x0003000080004000`）直接送入 HPTW，且 `check_gpa_high_fail` 只对 Sv39x4 生效。
- 后果：Sv48x4 根索引 `VPN[3]=GPA[49:39]` 被标签位 49:48 污染为 `0x600`，HPTW 读取 `g_root+0x3000=0x8000b000` 处的全零 PTE，返回 guest-page fault（`mcause=0x15`、`mepc=0x80000164`）。同一程序去掉标签位后经同一 G-stage 页表成功读回数据并到达 `spec_passed`。

## 复用方法

1. 构造自检程序时，M-mode 建立正确的 Sv48x4 G-stage 恒等映射并回读校验 `henvcfg`/`vsatp`/`hgatp`，进入 VS-mode 后先做一次未加标签 sanity load，再做带标签目标 load；marker 使用 `bug_triggered` / `spec_passed` / `unexpected_trap` 区分结果。
2. 使用精确匹配 RTL 提交、CONFIG、NUM_CORES 的 trace-enabled EMU，强制采集完整波形；除检查程序 marker 与日志外，在波形中同时核对 `req_in/req_out/EffectiveVa`、PTW `vpn/full_gvpn/gpaddr`、HPTW `level/gpaddr/io_mem_req_bits_addr/mem_resp_bits/resp_valid/gpf` 以及 trap CSR。
3. 注意 `PageTableWalker`/`HPTW` 的 `pte` 由 `io.mem.resp.bits` 组合得到，`resp_valid=0` 时可能出现旧 PTE 导致的组合 `pageFault=1`/`gpf=1`；只采用 `resp_valid=1`（本案例 cycle 8866）的有效响应作为证据。
4. untagged 对照运行用于排除 CSR、页表、PMP 与程序构造问题；自动波形检查若把 issue 主程序预期套到对照程序上会误报，需要按对照目标逐项核对并记录修正。
5. 规范判定先核验最新正式版 Privileged Spec（本案例 v20260120 §15.5.4、§18.2.2、§18.2.6 与 §15.5.1/Figure 119），再核对 RTL 精确提交源码行号。

## 证据索引

- 复现报告：`report/run_report.md`
- 波形分析：`report/wave_analysis_report.md`、`report/wave_analysis.json`
- 规范分析：`report/spec_analysis_report.md`、`report/spec_analysis.json`
- 主程序/对照程序源码：`case/programs/src/vs-onlys2-pm16-tag.s`、`case/programs/src/vs-onlys2-pm16-untagged.s`
- 运行日志：`run/runs/vs-onlys2-pm16-tag-selfcheck/emu.log`、`run/runs/vs-onlys2-pm16-untagged-selfcheck/emu.log`
