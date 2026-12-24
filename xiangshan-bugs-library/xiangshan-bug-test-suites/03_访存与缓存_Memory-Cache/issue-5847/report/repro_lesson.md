# issue-5847 复现经验

- 触发入口：`case/programs/bin/cross16b_off44.bin`（主路径，`sd t0,44(s0)`，PC `0x8000103a`，有效地址 `0x8003002c`）与 `case/programs/bin/cross16b_off60.bin`（补充路径，`sd t0,60(s1)`，PC `0x80001076`，有效地址 `0x8002203c`）。
- 判定关键：在精确匹配的 kmhv3 `7a3e976da3` MinimalConfig 1 核 trace-enabled EMU 上，两个程序分别于 Guest cycle spent 1524/1689 触发 `NewStoreQueue.sv:14958` 断言与 `storeQueue: Why deqPtr > rdataPtr? something error!`，ABORT pc 为 `0x80001032`/`0x8000107a`，与 issue 描述完全一致。
- 波形因果链（`report/wave_analysis.json`）：跨 16 字节存储的两个拆分写请求同周期完成，同周期后继普通存储经写端口 0 写入 Sbuffer 触发 `cross16BDeqReg` 延迟清零；下一周期 `sbufferFireNum` 走普通两端口路径（=3），`io_sqDeqCnt=2` 使 `deqPtr` 比 `rdataPtr` 多推进 1，最终排水阶段出现 `deqPtrExt > rdataPtrExt`。
- RTL 根因位置：`NewStoreQueue.scala` L1088/L1140（全局单寄存器 `cross16BDeqReg`）与 L1232-L1255（`sbufferFireNum`/`deqCount`/`sqDeqCnt`/`deqPtrExtNext`）；修复提交 `a03ddb8a47cf6395b40b2d53c204a47bb3c13c28`（#5855）改为按请求 `deqPtrMove` 记账。
- 注意：issue 运行命令显式 `--no-diff`，参考模型为 `selfcheck`；归档仅含 raw BIN，四件套中 ELF/disasm/src 为逐字节重建；本案例为内部断言缺陷，不做 RISC-V 规范分析。
- 复跑与校验：完整波形清理后保留窗口与元数据，最终由 `scripts/finalize_repro.py` 执行严格校验、`/dev/shm` 隔离复跑与交付同步。
