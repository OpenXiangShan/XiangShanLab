# Emulator 信息：issue-7016

本文件记录 `issue-7016` 对应 emulator 二进制的版本与校验信息。emulator 二进制不进入 Git 仓库；本地使用时请将匹配文件放到下列目标路径。

## Issue

- 编号：`7016`
- 标题：[kunminghu-v2] vle8ff.v incorrectly modifies vl when element 0 raises a page fault
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/7016>

## Emulator

### `emu-e520652de55eb6823bc0d419207f32391cb3d89b`

- 目标路径：`artifacts/emulator/emu-e520652de55eb6823bc0d419207f32391cb3d89b`
- Commit：`e520652de55eb6823bc0d419207f32391cb3d89b`
- 短 Commit：`e520652de5`
- 内嵌 Commit：`e520652de5`
- Config：`DefaultConfig`
- Cores：`1`
- Threads：`16`
- Trace：`vcd`
- Difftest：`1`
- ChiselDB：`1`
- Dirty：`false`
- 构建状态：`done`
- 状态：`matched`
- SHA256：`7e48a6dd6c164050aefc03734d807c3378398172544897830e726ef3ea981e23`
- 大小：`286007040 bytes (272.76 MiB)`
- 来源：shared artifacts/legacy-build build emu-e520652de55eb6823bc0d419207f32391cb3d89b with build log copied into package; shared emulator index and legacy build directory were not modified
- 说明：Trace-enabled VerilatedVcdC EMU for exact commit e520652de55eb6823bc0d419207f32391cb3d89b, DefaultConfig, 1 core; embedded marker verified.
