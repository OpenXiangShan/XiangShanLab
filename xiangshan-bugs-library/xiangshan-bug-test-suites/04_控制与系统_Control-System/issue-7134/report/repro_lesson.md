# #7134 复现经验

- issue 只给代码片段（`case/attachments/issue-7134/source/program-02.S`）而无 BIN/ELF 时，构造 bare-metal 自检程序并把 R0/R1/R2 的期望（Ssdbltrp 下 DTE=0 窗口写 `vsstatus.SDT` 应被忽略，使能 DTE 后应为 `0x2`）、实际非法值（`0x01000002`）和分类结论编码进 UART `RESULT` 行，可让 `--no-diff` EMU 运行可判定且可重复。
- `menvcfg.DTE`/`henvcfg.DTE` 是组合条件：只在 DTE=0 窗口写一次 vsstatus、再打开 DTE 才暴露底层 latch。程序必须按 R0（henvcfg.DTE=0）、R2（双 DTE=0）分别复现，并通过 HS/VS 切换在 live VS-mode 用 `csrr sstatus` 验证别名读取，否则仅测正常路径会误判为通过。
- 自动波形脚本的 C5 假定 trap PC 等于目标 PC；本次目标 `0x80000074` 是非 trap 的 `csrw`，窗口内 trap 是故意 `vs_ecall`（`0x80000140`）。按真实语义把 C5 记为 `unknown`，不能伪造失败；同时从完整 VCD 加读 `csrMod/vsstatus` 内部 `w_wen/reg_SDT/reg_SIE/regOut_SDT/henvcfg_DTE/menvcfg_DTE` 等 28 个信号（`run/wave/repro_vsstatus_sdt.bin-selfcheck_window.vcd`），直接证明“组合读输出被掩零但底层同时锁存 SDT=1、SIE=1，DTE 恢复后暴露”，人工新增 C8-C11 后一致性判 `consistent`。
- 交付前确认 `run/wave_full/` 的完整波形只在分析阶段存在，报告完成后清理并保留路径、字节数、SHA256、`complete`、`purged` 元数据；交付包只带 `run/wave/` 下的派生关键窗口与文本摘录。
