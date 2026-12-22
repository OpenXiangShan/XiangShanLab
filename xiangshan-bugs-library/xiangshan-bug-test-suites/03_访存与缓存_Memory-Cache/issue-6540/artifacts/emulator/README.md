# Emulator 信息：issue-6540

本文件记录 `issue-6540` 对应 emulator 二进制的版本与校验信息。emulator 二进制不进入 Git 仓库；本地使用时请将匹配文件放到下列目标路径。

## Issue

- 编号：`6540`
- 标题：`stval` mismatch on a scalar store **page** fault after a vector store **page** fault (S-mode) — kunminghu-v2
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6540>

## Emulator

### `emu-5d393413277b3fab3043be145a1d48710586babf`

- 目标路径：`artifacts/emulator/emu-5d393413277b3fab3043be145a1d48710586babf`
- Commit：`5d393413277b3fab3043be145a1d48710586babf`
- 短 Commit：`5d39341327`
- 内嵌 Commit：`5d39341327`
- Config：`DefaultConfig`
- Cores：`1`
- Threads：`0`
- Trace：`vcd`
- Difftest：`1`
- ChiselDB：`1`
- Dirty：`false`
- 构建状态：`done`
- 状态：`matched`
- SHA256：`489e237dc79e7e5db286f5859953ccc479c39cdffd9540f083859a3fb2499883`
- 大小：`284371176 bytes (271.20 MiB)`
- 来源：build log/status verification of completed static build
- 说明：Build log records commit 5d39341327 dirty=0, --config DefaultConfig, --num-cores 1, make complete and rc=0; binary embedded marker matched; SHA256 verified.
- 配置说明：description.md 说明使用 stock `make emu`（未显式写出 CONFIG/NUM_CORES）；按 XiangShan 默认 CONFIG=DefaultConfig、Makefile 默认 NUM_CORES=1、verified DefaultConfig/1-core EMU 索引行、build.log `--num-cores 1` 与单 Core 0 运行日志采用 DefaultConfig / 1 core。
