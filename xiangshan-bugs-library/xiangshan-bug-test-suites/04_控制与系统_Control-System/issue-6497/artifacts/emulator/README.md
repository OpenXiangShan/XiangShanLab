# Emulator 信息：issue-6497

本文件记录 `issue-6497` 对应 emulator 二进制的版本与校验信息。emulator 二进制不进入 Git 仓库；本地使用时请将匹配文件放到下列目标路径。

## Issue

- 编号：`6497`
- 标题：mip.LCOFIP counter-overflow request is dropped when it coincides with a CSR write to mip/sip (mhpmevent.OF=1 but LCOFIP never set)
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6497>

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
- 配置说明：description.md Environment 明确给出 XiangShan config: DefaultConfig；NUM_CORES 未显式给出，按 verified DefaultConfig/1-core EMU 索引行、构建日志 --num-cores 1 与单 Core 0 运行日志采用 1 core。
