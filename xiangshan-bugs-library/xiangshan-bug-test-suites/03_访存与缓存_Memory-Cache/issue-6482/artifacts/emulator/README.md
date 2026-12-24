# Emulator 信息：issue-6482

本文件记录 `issue-6482` 对应 emulator 二进制的版本与校验信息。emulator 二进制不进入 Git 仓库；本地使用时请将匹配文件放到下列目标路径。

## Issue

- 编号：`6482`
- 标题：Stale mtval after consecutive same-direction RVV memory access faults
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6482>

## Emulator

### `emu-5d393413277b3fab3043be145a1d48710586babf`

- 目标路径：`artifacts/emulator/emu-5d393413277b3fab3043be145a1d48710586babf`
- Commit：`5d393413277b3fab3043be145a1d48710586babf`
- 短 Commit：`5d39341327`
- 内嵌 Commit：`5d39341327`
- Config：`DefaultConfig`
- Cores：`1`
- Dirty：`false`
- 状态：`matched`
- SHA256：`489e237dc79e7e5db286f5859953ccc479c39cdffd9540f083859a3fb2499883`
- 大小：`284371176 bytes (271.20 MiB)`
- 配置说明：description.md Environment 明确给出 Config: DefaultConfig；NUM_CORES 未显式给出，按 Makefile 默认 NUM_CORES=1、verified DefaultConfig/1-core EMU 索引行、build.log `--num-cores 1` 与单 Core 0 运行日志采用 1 core。
