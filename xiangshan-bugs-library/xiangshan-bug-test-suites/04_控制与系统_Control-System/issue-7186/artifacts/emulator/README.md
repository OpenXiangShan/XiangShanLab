# Emulator 信息：issue-7186

本文件记录 `issue-7186` 对应 emulator 二进制的版本与校验信息。emulator 二进制不进入 Git 仓库；本地使用时请将匹配文件放到下列目标路径。

## Issue

- 编号：`7186`
- 标题：[BUG] TrapTvalMod: clearFromFlush checks only strict isBeforeSlot(robIdx) and ignores same-slot flushItself redirects, leaking stale speculative targets into epc and tval
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/7186>

## Emulator

### `emu-3c75c53c90d86bcff671db46bfe981d3d2845c6f`

- 目标路径：`artifacts/emulator/emu-3c75c53c90d86bcff671db46bfe981d3d2845c6f`
- Commit：`3c75c53c90d86bcff671db46bfe981d3d2845c6f`
- 短 Commit：`3c75c53c90`
- 内嵌 Commit：`3c75c53c90`
- Config：`DefaultConfig`
- Cores：`1`
- Threads：`16`
- Trace：`vcd`
- Difftest：`1`
- ChiselDB：`1`
- Dirty：`false`
- 构建状态：`done`
- 状态：`matched`
- SHA256：`75c521c49743062774a365ab32824b3586175a5095c7442c0fd6a8ba60150029`
- 大小：`353009672 bytes (336.66 MiB)`
- 来源：artifacts/emu/index.tsv verified row; copied build binary and build log into package
- 说明：共享 artifacts/emu/index.tsv verified 行与包内 local_index.json 均记录 3c75c53c90 / DefaultConfig / 1 core / trace=vcd；build.log 记录 --config DefaultConfig、--num-cores 1、[CommitIDModule] SHA=3c75c53c90 dirty=0、make complete 与 rc=0；运行 marker 匹配；SHA256 已验证。
