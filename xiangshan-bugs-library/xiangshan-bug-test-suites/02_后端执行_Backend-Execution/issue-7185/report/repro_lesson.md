# #7185 复现经验：BranchUnit 越界目标故障的零截断

- 根因要点：kmhv2 `BranchUnit.scala:53,65-67` 将 `redirect.valid` 仅绑定 `mispredict` 并把 `backendIAF/IPF/IGPF` 硬编码为 false；目标越界时 BPU 若预测命中低 target，就不会产生携带完整 `fullTarget` 的 redirect，`TrapTvalMod` 不更新 tval，前端截断 PC 经 `CSREvent.genTrapVA` 零扩展写入 sepc/stval/htval。对照 `JumpUnit.scala:35-49` 可见正确做法是在目标上做 check*Fault 并以 `(needRedirect || hasBackendFault)` 门控。
- 版本差异：kmhv2 commit `be04022a0137` 的 `RedirectGenerator.scala:36-44` 会对 EXU redirect 按 `fullTarget` 重算 backend flags，因此 mispredict 的 Case 1/3 在该 commit 被修正，只有 warm-BPU Case 2 失败；v3 `266718a7` 缺该重算块，与 issue 的 v3 Case1/3 失败一致。审计时不要因 exact kmhv2 与 issue 表格不完全一致而误判程序错误。
- 程序适配：gist 只有 `.S`，tohost 退出在 XiangShan EMU 上不能可靠停止；改用 XiangShan decode TRAP `.word 0x0005006b`，把 5 个 case 的失败位累积到 s2，pass 用 a0=0，失败用 a0=s2+8（>=9，避免 2 撞 difftest ABORT 码），确保在固定失败分支 PC `0x80000320`/通过分支 `0x80000328` 明确区分。
- 运行与波形：使用 commit/DefaultConfig/NUM_CORES 全匹配的 trace-enabled EMU（VCD），`--no-diff` selfcheck；Case2 的架构 CSR 值必须从完整波形的 trap snapshot 核对（sepc/stval 完整 64 位与 htval），结合 `emu.log` BAD TRAP PC、instrCnt/cycleCnt 与自检 s2 掩码；完整波形约 2.2 GB，分析后按流程清理并保留元数据。
- 规范：sepc/stval 的 WARL 例外只允许转换无效地址，完整 branch target 在 Sv39x4/Sv48x4 是有效 canonical 地址，因此零扩展截断仍是 violation；htval 应为完整 faulting GPA>>2。
