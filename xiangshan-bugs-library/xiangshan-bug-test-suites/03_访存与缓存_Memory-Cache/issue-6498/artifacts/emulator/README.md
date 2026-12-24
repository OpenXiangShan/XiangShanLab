# Emulator 信息：issue-6498

本文件记录 `issue-6498` 对应 emulator 二进制的版本与校验信息。emulator 二进制不进入 Git 仓库；本地使用时请将匹配文件放到下列目标路径。

## Issue

- 编号：`6498`
- 标题：Misaligned load/store whose second half crosses into the non-canonical Sv39/Sv48 hole is not page-faulted; the high half aliases to the upper-half mapping
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6498>

## Emulator

### `emu-2e148b41d52307bb90d0e7812462dacd90bc8b33`

- 目标路径：`artifacts/emulator/emu-2e148b41d52307bb90d0e7812462dacd90bc8b33`
- Commit：`2e148b41d52307bb90d0e7812462dacd90bc8b33`
- 短 Commit：`2e148b41d5`
- 内嵌 Commit：`2e148b41d5`
- Config：`DefaultConfig`
- Cores：`1`
- Dirty：`false`
- 状态：`matched`
- SHA256：`a3b90572eae792981dbf62a65cd1ef21bffbec8d641002e868af75d17e8baed2`
- 大小：`284135448 bytes (270.97 MiB)`
