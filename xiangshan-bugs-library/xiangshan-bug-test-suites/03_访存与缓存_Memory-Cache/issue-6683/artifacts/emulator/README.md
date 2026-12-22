# Emulator 信息：issue-6683

本文件记录 `issue-6683` 对应 emulator 二进制的版本与校验信息。emulator 二进制不进入 Git 仓库；本地使用时请将匹配文件放到下列目标路径。

## Issue

- 编号：`6683`
- 标题：PMA non-cacheable DRAM access is issued as a CHI Device transaction and aborts in the memory NCB
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6683>

## Emulator

### `emu-42f87803d10bc21bbc5df2807a2fc07db6c9dc89-KunminghuV2Config`

- 目标路径：`artifacts/emulator/emu-42f87803d10bc21bbc5df2807a2fc07db6c9dc89-KunminghuV2Config`
- Commit：`42f87803d10bc21bbc5df2807a2fc07db6c9dc89`
- 短 Commit：`42f87803d1`
- 内嵌 Commit：`42f87803d1`
- Config：`KunminghuV2Config`
- Cores：`1`
- Threads：`16`
- Trace：`vcd`
- Difftest：`1`
- ChiselDB：`0`
- Dirty：`false`
- 构建状态：`done`
- 状态：`matched`
- SHA256：`d5bb009a32bb1dfc29117135b1785f4d36f4fb9c217058809517d7b4a18a7381`
- 大小：`295174664 bytes (281.50 MiB)`
- 来源：isolated [private-path] build from shared read-only XiangShan git repository at commit 42f87803d10bc21bbc5df2807a2fc07db6c9dc89; binary and build log copied into package
- 说明：No verified KunminghuV2Config EMU existed in the shared artifacts/emu index for commit 42f87803 (the shared index contains DefaultConfig EMUs only). An isolated build was performed in [private-path] with make CONFIG=KunminghuV2Config emu NOOP_HOME=... NUM_CORES=1 EMU_TRACE=1 EMU_THREADS=16 WITH_CHISELDB=0 WITH_CONSTANTIN=0 USER_LDFLAGS=-static -j64; build.log records checkout 42f87803d10bc21bbc5df2807a2fc07db6c9dc89, --config KunminghuV2Config, --num-cores 1, enableCHI=true, CommitIDModule SHA=42f87803d1, build_exit=0; embedded marker matched; SHA256 verified.
