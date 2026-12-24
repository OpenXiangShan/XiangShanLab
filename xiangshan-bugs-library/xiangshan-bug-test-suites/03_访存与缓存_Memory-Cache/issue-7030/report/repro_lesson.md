# #7030 复现经验

- 触发结构：Sv39 64 KiB 区域内 page 0 使用普通 4 KiB leaf，pages 1-15 使用合法 NAPOT leaf（N=1、PPN=0x80308）。依次访问 page 0、page 8 后，再访问 page 0（store 或 load），PtwCache 的 l0 与 sp 同时命中。
- 必要对照：去掉 page-8 load 的 `control.bin` 不建立 sp NAPOT 项，不产生同时命中，也不触发 `normal page and super page both hit`，exit trap PC 为 0x80000394；该对照用于排除页表/启动问题。
- 默认 EMU（9c53db086a、KunminghuV2Config、1 core、`--no-diff`）：`repro_st.bin` 在 ERROR time=6520 断言 ABORT（pc 0x80000030，cycleCnt 6516）；`repro_ld.bin` 在 ERROR time=6501 断言 ABORT（pc 0x80000038，cycleCnt 6497）。
- 波形追踪：PtwCache 实例路径为 `TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_ptw.ptw.cache`；直接读取 `resp_res_l0_hit`、`resp_res_sp_hit`、`resp_res_sp_n`、`resp_res_sp_ppn` 与 `io_resp_bits_stage1_entry_{i}_{v,n,ppn,ppn_low,level,perm_w}`。`repro_st` cycle 6569、`repro_ld` cycle 6550 同时 l0+sp 命中，`resp_res_sp_n=1` 且 lane0 `n=1`、`ppn=0x10062`、`ppn_low=5`（组合 PPN=(0x10062<<3)|5=0x80315）。
- 常见陷阱：完整 VCD cycle 相对 emu `cycleCnt` 有约 54 周期偏移，按日志时间直接截取会错过双命中；`repro_st` 目标指令 0x8000029c 在断言 ABORT 前未提交，不能用“未看到目标 PC commit”否定触发；PtwCache `io_req/io_resp_valid` 在早期周期可能为未初始化/复位值，应限定在 satp 建立后的关键窗口。
- 规范：Sv\* 有效 N=1 PTE 的隐式读取/翻译缓存项必须把低 `napot_bits` PPN 位替换为对应 VPN 位；不一致重叠 PTE 只允许在现有翻译中不可预测选择，不能返回混合字段产生的新地址。依据《The RISC-V Instruction Set Manual, Volume II: Privileged Architecture》v20260120 §12.7（印刷页 139–140 / PDF 页 146–147）。
