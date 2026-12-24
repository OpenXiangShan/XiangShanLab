# #5792 复现经验

## 有效做法

- 当 issue 的输入只有作者用于说明微架构场景的 Python DUT 测试代码（`case/attachments/test_MemBlock_replay.py`）而没有可运行 RISC-V 程序时，先读 RTL 源码确定缺陷的精确信号条件，再构造最小架构程序。本 issue 的缺陷条件是 `matchInvalid` 回滚与非零 `lqWriteCause` 在 NewLoadUnit s3 同周期出现；据此用 Sv39 两个虚拟页别名映射同一物理地址，使 StoreQueue 物理地址匹配但 vaddr 不匹配（屏蔽 forwarding，触发 `matchInvalid`），同时让目标缓存行未命中产生 `C_DM/C_BC`。
- 内部流水线契约/断言类缺陷可能不影响架构输出：稳定复现程序应同时观察程序正常完成（`RESULT: PASS`）与波形中的内部违例（cycle 8896 `matchInvalid=1`、`rollbackValid_probe=1`、`lqWriteValid=1`、`lqWriteCauseOH_enc=0x40`、同周期 `loadQueueReplay.io_enq_0_valid=1`）。只跑日志无法判定此类 bug。
- 查找对照周期（正常 replay cycle 8892、仅 `matchInvalid` 且 cause 为 0 的 cycle 8956）能排除“所有 replay 行为一致”的替代解释；rollback redirect 晚 3 周期到达（cycle 8899）解释了后续 flush 如何掩盖架构结果。
- 共享只读 `artifacts/legacy-build` 中存在 commit+CONFIG+NUM_CORES+trace 精确匹配的 EMU 时，直接只读复用并原样复制到包内，避免重复构建。build.log 中核对 rc=0、`trace=1` 与内嵌 `Commit SHA is:` 标记。

## 陷阱与注意事项

- wavekit 周期编号与运行日志 `cycleCnt` 存在约 54 周期偏移（日志 9612 对应波形终止约 9666），定位周期时应以同一次运行的 UART/终止事件对齐，不要直接把日志计数当波形 cycle。
- 本波形 `uop_pc` 字段取值与反汇编不一致，报告不应引用；改用反汇编地址 `0x8000029c`、`robIdx=68`、`vaddr=0x40400000`、`paddr=0x88000000` 与信号时序交叉确认。
- `wave_analyze.py` 的 `analyze_package` 不转发 `--extra-signal`/`--window-start`/`--window-end`，需要自定义窗口与内部信号时用 `--_single-worker --keep-full-wave --run <name>` 直接调用；注意脚本对 venv python 符号链接 `resolve()` 后可能丢失 venv，需直接以 `$HOME/.claude/tools/wavekit-venv/bin/python` 启动脚本。
- 自动分析 C5 `trap_mepc_matches_target` 在 issue 文本回避 trap/异常词后为 `unknown`，本 issue 为内部契约类而非 ISA trap 类，不要为了 pass C5 而引入与事实不符的 trap 描述；C4 目标 PC 命中即可支撑 `consistent`/`high`。
- 生成关键窗口与报告后先写 `report/run_report.md`，再执行 `purge_full_waves.py` 清理 1.7GB 完整波形，并确认 `run/result.json`、`run/runs/repro-selfcheck/result.json`、`run/wave/wave_manifest.json`、`report/wave_analysis.json` 的 purged 元数据同步。
- 触发条件左侧只写执行前前提：避免写入“StoreQueue 转发掩码不匹配”这类根因机制；只写 older store 与 load 物理地址相同而虚拟地址不同、STA/STD 与缓存行前置状态。
