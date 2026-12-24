# Emulator 信息：issue-6602

本文件记录 `issue-6602` 对应 emulator 二进制的版本与校验信息。emulator 二进制不进入 Git 仓库；本地使用时请将匹配文件放到下列目标路径。

## Issue

- 编号：`6602`
- 标题：vl=0 unit-stride vector loads (vle8/16/32/64.v, masked and unmasked) wrongly set mstatus.VS to Dirty on kunminghu-v2 — residual load path of #6561
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6602>

## Emulator

### `emu-f86f50b834c26597426b5ede7c25afaff84d11ce-MinimalConfig`

- 目标路径：`artifacts/emulator/emu-f86f50b834c26597426b5ede7c25afaff84d11ce-MinimalConfig`
- Commit：`f86f50b834c26597426b5ede7c25afaff84d11ce`
- 短 Commit：`f86f50b834`
- 内嵌 Commit：`f86f50b834`
- Config：`MinimalConfig`
- Cores：`1`
- Threads：`16`
- Trace：`vcd`
- Difftest：`1`
- ChiselDB：`1`
- Dirty：`false`
- 构建状态：`done`
- 状态：`matched`
- SHA256：`0588f5b521a747681330b056cb37b2316c6b87e8fa7e2f53a3804378f8660aa2`
- 大小：`196795224 bytes (187.68 MiB)`
- 来源：build log/status verification of completed static build
- 说明：Build log records checkout f86f50b834, --config MinimalConfig, --num-cores 1, make complete and rc=0; binary embedded marker is Core 0's Commit SHA is: f86f50b834, dirty: 0; SHA256 verified.
- 配置说明：description.md Environment 明确给出 `NOOP_HOME=$(pwd) make emu CONFIG=MinimalConfig EMU_THREADS=4 -j112`；NUM_CORES 未显式给出，按 verified MinimalConfig/1-core EMU 索引行、构建日志 `--num-cores 1` 与单 Core 0 运行日志采用 1 core。
