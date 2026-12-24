# #5695 复现经验

- 核对 issue 引用的规范编号：issue 写 §3.6.1 Idempotency PMAs，但 v20260120 正式版实际为 §3.6.7（印刷页 69 / PDF 页 76，NOTE 级 `should`），规范报告必须记录手册版本、章节、印刷页和 PDF 页并说明推荐性而非强制条款。
- 该 issue 无程序和精确 commit：按创建时间在 kunminghu-v2 推断 `ea1c3d0e`，并逐个核对 `LoadUnit.scala:1331-1335`、`LoadMisalignBuffer.scala:515-522`、`StoreUnit.scala:403,492`、`SoC.scala:60-74` 的 RTL 逻辑；issue 行号与候选提交有偏移时应显式记录。
- 选择触发地址前先核对 DefaultConfig PMA：`[0x20000000,0x30010000)` 为 r=w=1、c=0（非幂等/uncache），且 `SoC.scala` 用 `!cfg.c` 标记 MMIO；`0x20000001` 同时满足非幂等区域与 4 字节访存非对齐。
- 自检程序需安装 M 模式 `mtvec` 处理程序，保存每次 trap 的 `mcause/mtval` 并推进 `mepc+4`，同时测试非对齐 `lw`（0x80000038）和非对齐 `sw`（0x80000054）；UART 辅助函数调用嵌套时须保存/恢复 `ra` 并预先设置合法栈指针，否则会挂死。
- EMU 运行耗时约 220 秒且完整 VCD 约 3.77GB：先用精确 commit 的 DefaultConfig/1 core/trace 构建证据与内嵌 marker 验证匹配，再保留完整波形用于 wave_analyze；分析生成 `run/wave/` 关键窗口与 `report/wave_analysis_report.md` 后按策略清理完整波形并保留 purged 元数据。
- 交付前确认：四件套重建 BIN/ELF/DISASM 逐字节一致且 ELF 标明 `reconstructed`；报告首个二级标题为 `## 触发条件合取式`，`case/issue.json:trigger_conditions` 与报告原子谓词逐项同序；`run/result.json`、`run/version.json`、`programs.json` 的 hash 与波形容忍字段一致；完整波形不进入交付包。
