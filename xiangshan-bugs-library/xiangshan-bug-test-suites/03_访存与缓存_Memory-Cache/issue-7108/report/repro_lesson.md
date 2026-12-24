# #7108 复现经验

- 触发结构（合取）：可缓存 load 在 L1 miss 且 refill 数据经 D-channel/MSHR 转发，同一 s2 周期同时满足转发带 `corrupt`（硬件错误注入 cause 19，且未被 denied）和同地址较旧 store 解析产生的 `nuke`，且转发有效掩掉 miss/nack 异常。三者合取时 `s2_real_exceptionVec(19)=1` 而 `s2_exception=0`，`s2_safe_writeback` 与 `s2_fast_rep` 同时成立。
- 必要对照：`min-control-noerr.bin`（`#define NOINJ 1`，无 corrupt 只有 nuke）只触发 fast replay，随后单次正常写回并提交（`E 000 000`，good trap 0x800001a8）；`min-control-nonuke.bin`（`#define NONUKE 1`，corrupt 无 nuke）只单次异常写回并走 cause 19 trap 后完成（`tE 001 000`，good trap 0x800001d8）。分别破坏合取条件之一即不出现双写回/挂起。
- 默认 EMU（3624cdcaa6、KunminghuV2Config、1 core、`--no-diff`）：`min-fwd-err.bin` 打印 `A 04 0017d3` 后无 trap/`E`，10,000 周期上限（pc 0x800000f0，instrCnt=395）；目标 load 为尝试 4 的 `ld a2,0(t2)`（pc 0x80000254，robIdx 101）。
- 波形追踪：目标 LoadUnit 在 `TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_LoadUnit_2`，其余 `inner_LoadUnit_0/1` 也要扫描定位。`min-fwd-err` cycle 6693 `s2_fwd_frm_d_chan=1, s2_d_corrupt=1, s2_nuke=1, s2_exception=0, s2_real_exception=1, s2_real_exceptionVec_19=1`；cycle 6694 同周期 `io_ldout_valid=1`（exceptionVec_19=1）与 `io_fast_rep_out_valid=1`；cycle 6696 重放 uop 携带 `exceptionVec_19=1`；cycle 6697 第二次 `io_ldout_valid=1`。
- ROB 证据：`inner_ctrlBlock.rob` 表项 101 `uopNum` 从 1→0（cycle 6696）→127（cycle 6699）后保持 valid=1/needFlush=1 至 10055，`deqPtrVec_0_value` 停在 101；提交必须用 `io_commits_commitValid_0..7` 脉冲与 `deqPtrVec_0_value` 判定，`io_commits_isCommit` 恒为 1、`io_commits_info_*_commit_v/walk_v` 只是调试字段。最后 commitValid 脉冲 cycle 6870，之后无提交。
- 常见陷阱：构造最小程序时地址需与原 `fwd-err.S` 的 `Y_4=0x80500100`（尝试 4 访问 `Y_4+256`）和 `Z_4=0x80602100` 一致，地址错位会导致不触发；检验输出中的 `tE` 必须锚定行首（`^tE `），否则会误匹配 PERF 的 `intExuBlock`。
- 波形成本与清理：`-C 10000` 的完整 VCD 约 1.5–1.9 GB/run，单次 EMU 约 150–170 秒；原始附件三个程序周期规模对应约 50–180 GB，故用最小构造+控制复现，原始三个程序保留且不运行。分析后清理 `run/wave_full/`，只交付 `run/wave/` 关键窗口和元数据。
