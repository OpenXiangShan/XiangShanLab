# Emulator 信息：issue-6264

本文件记录 `issue-6264` 对应 emulator 二进制的版本与校验信息。emulator 二进制不进入 Git 仓库；本地使用时请将匹配文件放到下列目标路径。

## Issue

- 编号：`6264`
- 标题：Sequential fetch fall-through across Sv39 canonical boundary does not raise instruction page fault
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6264>

## Emulator

### `emu-7be121c71ff0534982ee0521e0b7fe8f2605a67c`

- 目标路径：`artifacts/emulator/emu-7be121c71ff0534982ee0521e0b7fe8f2605a67c`
- Commit：`7be121c71ff0534982ee0521e0b7fe8f2605a67c`
- 短 Commit：`7be121c71f`
- 内嵌 Commit：`7be121c71f`
- Config：`DefaultConfig`
- Cores：`1`
- Dirty：`false`
- 状态：`matched`
- SHA256：`440c23b59a7057a29f1bb98c98ce29f29d73aabbaa4c267e8d0d88011e4d1b18`
- 大小：`284821400 bytes (271.63 MiB)`
- 配置说明：issue 未显式指定 CONFIG；同 commit 索引中 DefaultConfig 与 MinimalConfig 均为 1-core verified EMU。主记录选用 DefaultConfig（kmh2 默认配置）。
