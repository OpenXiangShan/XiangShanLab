# Emulator 信息：issue-6399

本文件记录 `issue-6399` 对应 emulator 二进制的版本与校验信息。emulator 二进制不进入 Git 仓库；本地使用时请将匹配文件放到下列目标路径。

## Issue

- 编号：`6399`
- 标题：`mtval` mismatch on scalar store access fault after a vector store access fault
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6399>

## Emulator

### `emu-e12436c7cba86b195deec24981976d78bc263661`

- 目标路径：`artifacts/emulator/emu-e12436c7cba86b195deec24981976d78bc263661`
- Commit：`e12436c7cba86b195deec24981976d78bc263661`
- 短 Commit：`e12436c7c`
- 内嵌 Commit：`e12436c7cb`
- Config：`DefaultConfig`
- Cores：`1`
- Dirty：`false`
- 状态：`matched`
- SHA256：`94bbacdba9cd5d11b3eae3570a4d10a5a6e9845ed587757946a8d1991546da65`
- 大小：`284582792 bytes (271.40 MiB)`
- 配置说明：description.md Environment 明确给出 Config: DefaultConfig；NUM_CORES 未显式给出，按 Makefile 默认 NUM_CORES=1、verified DefaultConfig/1-core EMU 索引行、构建日志与单 Core 0 运行日志采用 1 core。
