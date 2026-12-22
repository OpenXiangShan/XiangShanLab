# Emulator 信息：issue-6561

本文件记录 `issue-6561` 对应 emulator 二进制的版本与校验信息。emulator 二进制不进入 Git 仓库；本地使用时请将匹配文件放到下列目标路径。

## Issue

- 编号：`6561`
- 标题：Incorrect `mstatus.VS` Dirty update for `vl=0` vector memory instructions
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6561>

## Emulator

### `emu-b36a1a2a575b4a531e98c89b734c7f5bbbe5e81b`

- 目标路径：`artifacts/emulator/emu-b36a1a2a575b4a531e98c89b734c7f5bbbe5e81b`
- Commit：`b36a1a2a575b4a531e98c89b734c7f5bbbe5e81b`
- 短 Commit：`b36a1a2a57`
- 内嵌 Commit：`b36a1a2a57`
- Config：`DefaultConfig`
- Cores：`1`
- Dirty：`false`
- 状态：`matched`
- SHA256：`aa293e90082dd273c98a6b69aaeb46da6bc6645322a8617191c7805b7e5f3725`
- 大小：`284371176 bytes (271.20 MiB)`
- 配置说明：description.md Environment 明确给出 `Config: DefaultConfig`；NUM_CORES 未显式给出，按 verified DefaultConfig/1-core EMU 索引行、构建日志 `--num-cores 1` 与单 Core 0 运行日志采用 1 core。
