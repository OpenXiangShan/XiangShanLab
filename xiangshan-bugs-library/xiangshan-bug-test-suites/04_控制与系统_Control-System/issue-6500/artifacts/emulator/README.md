# Emulator 信息：issue-6500

本文件记录 `issue-6500` 对应 emulator 二进制的版本与校验信息。emulator 二进制不进入 Git 仓库；本地使用时请将匹配文件放到下列目标路径。

## Issue

- 编号：`6500`
- 标题：WFI woken by an interrupt: if the next instruction is a load/store/CSR/fence it executes before the trap is taken (mepc = wfi+6/+8 instead of wfi+4)
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6500>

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
