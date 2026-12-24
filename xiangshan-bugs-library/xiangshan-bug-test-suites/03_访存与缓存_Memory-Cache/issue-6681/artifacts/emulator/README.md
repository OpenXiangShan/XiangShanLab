# Emulator 信息：issue-6681

本文件记录 `issue-6681` 对应 emulator 二进制的版本与校验信息。emulator 二进制不进入 Git 仓库；本地使用时请将匹配文件放到下列目标路径。

## Issue

- 编号：`6681`
- 标题：Address-specific hfence.gvma leaves the G-stage non-leaf page-table cache valid
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6681>

## Emulator

### `emu-42f87803d10bc21bbc5df2807a2fc07db6c9dc89`

- 目标路径：`artifacts/emulator/emu-42f87803d10bc21bbc5df2807a2fc07db6c9dc89`
- Commit：`42f87803d10bc21bbc5df2807a2fc07db6c9dc89`
- 短 Commit：`42f87803d1`
- 内嵌 Commit：`42f87803d1`
- Config：`DefaultConfig`
- Cores：`1`
- Threads：`16`
- Trace：`vcd`
- Difftest：`1`
- ChiselDB：`1`
- Dirty：`false`
- 构建状态：`done`
- 状态：`matched`
- SHA256：`8a897e670fbdf4b0cc83bba70b0fe5b1364cf16c799405454680a066b8d4e638`
- 大小：`287233272 bytes (273.93 MiB)`
- 来源：artifacts/emu/index.tsv verified row; copied build binary and build log
- 说明：Shared index row is verified; build log records checkout 42f87803d10bc21bbc5df2807a2fc07db6c9dc89, --config DefaultConfig, --num-cores 1, CommitIDModule SHA 42f87803d1, make complete and rc=0; embedded marker matched; SHA256 verified.
