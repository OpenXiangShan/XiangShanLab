# #7309 复现经验

- 关键机制：iTLB blocked port 2 的 `handle_block` 在 `TLB.scala:639` 用 `RegEnable(miss_req_s2xlate, io.ptw.req(idx).fire)` 锁存 `miss_req_s2xlate_reg`，`TLB.scala:640` 的 `hit` 比较该寄存器与 `io.ptw.resp.bits.s2xlate`。当 VS 态 `allStage=3` 的 port 2 请求与 PTW 响应在同一周期到达（触发波形 cycle 40906）时，寄存器仍为上一笔 HS 请求的 0，`hit=false` 丢弃合法响应；`miss_req_v` 清零而 `miss_v` 保持 1，IFU 的 `mmio_state` 停在 5（`m_tlbResp`），前端死锁。对照程序通过等长 `addi` 使响应晚一拍（cycle 40789），寄存器已更新为 3，`hit=true`，流程恢复。
- ABORT PC 不等于实际停住取指 PC：日志 `ABORT at pc = 0x80001234` 来自 `Rob.scala:1645-1660` 的 `PriorityMux(wpc.zip(trapVec))`，当所有 `trapVec` 为 false 时返回默认/末槽位 PC；波形显示实际等待 iTLB 响应的取指 PC 为 `0x100010006`（PA `0x80007006`，PBMT=2）。
- 波形提交判定必须按 `rob.io_commits_info_i_commit_v` 门控；`io_commits_isCommit` 与未门控的 `debug_pc` lane 会保留历史值。自动 anchor 曾在 cycle 32218..32225 的 lane 5 `debug_pc` 命中 0x80001234 但所有 `commit_v` 为 0；真实提交在 cycle 32230..32233（lane 7）。触发 run 最后提交周期为 40858，40900 之后无任何提交。
- 周期偏移：issue 表格周期与波形周期固定偏移 +54（触发 40851/40852/40853 ↔ 40905/40906/40907）；日志 `cycleCnt` 与波形最后周期偏移触发 +54、对照 +55，比较时需统一基准。
- 对照排他性：两次运行使用同一 EMU/参考模型/启动配置，仅 `FETCH_BUBBLE` 宏不同；对照 UART 输出 `OK\n`（波形 cycles 41069/41134/41199），最终提交 0x800012e4，排除环境问题。
- 工程注意：原始附件仅提供 raw BIN 与宏参数化 `.S`，需用 xPack `riscv64-unknown-elf-gcc 15.2.0` + Simular `objcopy` 重建并确认 BIN 逐字节一致；`run/wave_full/` 完整波形约 13.7 GB/11.3 GB，分析后及时清理并保留元数据。
