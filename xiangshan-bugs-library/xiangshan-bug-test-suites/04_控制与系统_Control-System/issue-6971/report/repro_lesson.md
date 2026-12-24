# #6971 复现经验

- 关键触发点是 Debug Mode 中清除 `dcsr.CETRIG` 后 `NewCSR.scala:1516` 的 `io.status.criticalErrorState := criticalErrorState && !dcsr.regOut.CETRIG` 未排除 `debugMode`；`criticalErrorState` 是粘滞寄存器，因此 CETRIG 清 0 的同周期组合信号重新为 1。
- 该信号经 `wrapper/CSR.scala:185/402`、`Backend.scala:312/582`、`CtrlBlock.scala:801` 进入 `Rob.scala:769-785` 的 `blockCommit`；`io.commits.isCommit` 变 0，但 `commitValid_0` 仍为 1，ROB 队头 PC 停在 `0x80002204`。
- 构造触发程序需要满足合取条件：`mnstatus.NMIE=0`、`mstatus.MDT=1`、`dcsr.CETRIG=1`、critical-error Debug Mode（cause=7），并在 Debug Mode 执行 `csrrc zero,dcsr,t0`。由于 EMU boot ROM 会先将 `mnstatus.NMIE` 置 1，程序通过 `mtvec=ecall_insn` 让第一次 ECALL 进入 `TrapEntryMN` 清 NMIE 后重执行，第二次 ECALL 才进入 critical-error。
- 调试入口必须用 trace-enabled EMU 加 `--enable-jtag --remote-jtag-port 23334` 与 remote-bitbang 驱动；第一次会话写 `CETRIG=1` 与 `dpc`，第二次会话进入 cause=7 Debug Mode 后运行自检。
- 波形判据：目标 PC 在 `rob.io_commits_info_0_debug_pc` 命中；确认 `dcsr.w_wen=1`、`w_wdata=0x400001c3`、`CETRIG` 1→0；同周期 `rob.blockCommit=1`、`isCommit=0`、`rob.state=0`；补查 redirect/flush/dret 信号全 0 以排除替代解释。UART 停在 `BEFORE_CLEAR`，无 `AFTER_CLEAR`/`DRET_ATTEMPT`/`DRET_OK`。
- JTAG remote-bitbang 驱动按主机墙钟轮询/等待，周期上限处的终端 PC 会落在 UART putc 辅助例程的相邻指令间（原始运行 `0x800000b8`，隔离复跑 `0x800000b0`，`instrCnt` 14012 vs 14016）；复跑签名应使用实质自检标记（`RESULT: ... state=OK`、`CRIT_ENTRY`、`BEFORE_CLEAR`、无后续标记）与 `EXCEEDING CYCLE/INSTR LIMIT` 终端事件，不要绑定精确终端 PC 或 `instrCnt`。
