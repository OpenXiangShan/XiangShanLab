# Emulator 信息：issue-6502

本文件记录 `issue-6502` 对应 emulator 二进制的版本与校验信息。emulator 二进制不进入 Git 仓库；本地使用时请将匹配文件放到下列目标路径。

## Issue

- 编号：`6502`
- 标题：[Bug] With mnstatus.NMIE=0, a delegated S/U-mode exception becomes a critical error (hart stops) instead of trapping to stvec
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6502>

## Emulator

### `emu-2acbf327cf7fb514593acc00d4c41117ec499e08`

- 目标路径：`artifacts/emulator/emu-2acbf327cf7fb514593acc00d4c41117ec499e08`
- Commit：`2acbf327cf7fb514593acc00d4c41117ec499e08`
- 短 Commit：`2acbf327cf`
- 内嵌 Commit：`2acbf327cf`
- Config：`DefaultConfig`
- Cores：`1`
- Dirty：`false`
- 状态：`matched`
- SHA256：`646257d6364c4ea9ddc7386f4a2e69bb7087eb3d6af1d0df62bc78f47c5ba6fb`
- 大小：`284704056 bytes (271.51 MiB)`
- 配置说明：description.md Environment 明确给出 DefaultConfig (`--issue E.b`)；NUM_CORES 未显式给出，按 verified DefaultConfig/1-core EMU 索引行、build.log `--num-cores 1` 与单 Core 0 运行日志采用 1 core。
