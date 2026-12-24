# #7028 复现经验

## 核心触发模式

- 缺陷属于“跨页微架构状态 + ROB 环形指针比较”组合：跨 4KiB 页 misaligned store 在 SMB `s_block` 等待 StoreQueue 出队，期间已经提交且 ROB 指针推进超过 `RobSize=160`；后续 redirect 的 robIdx 与已提交 store 的 8-bit `CircularQueuePtr.>` 比较误判，使 `needFlush` 对已提交请求误真。
- flush 清空 SMB 后，StoreQueue 在真正出队时丢失 `crossPageWithHit` 高页译文，走 `paddrLow+8` fallback，把高半写成物理相邻页地址（`0x80049000`）而不是高页翻译地址（`0x8004a000`）。

## 构造与验证要点

- 必须让目标跨页 store 已提交但 SQ 尚未出队：程序使用 32 个 PBMT=NC 旧 store 拉长 StoreQueue 排水，再用循环 taken forward branch 产生大量后续 redirect，使 robIdx 跨过 8-bit flag 回绕点。
- 只靠自检不够定位；`--no-diff` 自检可确认架构可见错误 `q/r` 读回，NEMU difftest 可确认 REF/DUT 地址差异（REF `0x8004a000` vs DUT `0x80049000`）。
- 波形分析时不能只看 PC 命中：`io_commits_info_*_debug_pc` 的同 PC 早先命中可能 `commitValid=0`；必须结合 `io_commits_commitValid_*`、`commit_v`、`isCommit` 和 robIdx 才确认 cycle 5079 为真实提交。
- 验证 fallback 地址可用等式核对：`Cat(0x80048ffc[47:3],0)+8 = 0x80048ff8 + 8 = 0x80049000`，与 sbuffer 高半写地址、difftest DUT 地址及自检 `q` 读回完全一致。
- 相关证据：`run/runs/smbs2_ncbr-nemu/emu.log`、`run/runs/smbs2_ncbr-selfcheck/emu.log`、`report/wave_analysis_report.md`、`report/wave_analysis.json`、`report/spec_analysis_report.md`。
