# Emulator 信息：issue-6057

本文件记录 `issue-6057` 对应 emulator 二进制的版本与校验信息。emulator 二进制不进入 Git 仓库；本地使用时请将匹配文件放到下列目标路径。

## Issue

- 编号：`6057`
- 标题：Illegal-instruction `mtval` uses a younger instruction encoding instead of the faulting instruction
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6057>

## Emulator

### `emu-b381818d9242cd587d9e9ebf8567ad62bfd1d15b`

- 目标路径：`artifacts/emulator/emu-b381818d9242cd587d9e9ebf8567ad62bfd1d15b`
- Commit：`b381818d9242cd587d9e9ebf8567ad62bfd1d15b`
- 短 Commit：`b381818d92`
- 内嵌 Commit：`b381818d92`
- Config：`DefaultConfig`
- Cores：`1`
- Dirty：`false`
- 状态：`matched`
- SHA256：`fd43ea69ea59746ec6466f92f089f84c7d9bfc1817565370d8be97a63e9f4cc8`
- 大小：`285652904 bytes (272.42 MiB)`
- 配置说明：issue 未显式指定 CONFIG/NUM_CORES；EMU 索引中与 b381818d 精确匹配的唯一 verified 构建为 DefaultConfig/NUM_CORES=1，构建日志同时记录 --config DefaultConfig、--num-cores 1 与 rc=0。
