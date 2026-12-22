# Emulator 信息：issue-6669

本文件记录 `issue-6669` 对应 emulator 二进制的版本与校验信息。emulator 二进制不进入 Git 仓库；本地使用时请将匹配文件放到下列目标路径。

## Issue

- 编号：`6669`
- 标题：Leaf PTE with PPN bits above the physical address width is used at the truncated address, without an access fault, after accesses through the other PTEs of its 8-PTE block
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6669>

## Emulator

### `emu-09453ff8f44e9d2b526e6149c60e1dc3f08c7192-DefaultConfig`

- 目标路径：`artifacts/emulator/emu-09453ff8f44e9d2b526e6149c60e1dc3f08c7192-DefaultConfig`
- Commit：`09453ff8f44e9d2b526e6149c60e1dc3f08c7192`
- 短 Commit：`09453ff8f4`
- 内嵌 Commit：`09453ff8f4`
- Config：`DefaultConfig`
- Cores：`1`
- Threads：`16`
- Trace：`vcd`
- Difftest：`1`
- ChiselDB：`1`
- Dirty：`false`
- 构建状态：`done`
- 状态：`matched`
- SHA256：`4b35e80c5c31b6be86dc2133a30cf8b7bd1e4c67ed9c9bed0a42a25ab0fb09d0`
- 大小：`356425136 bytes (339.91 MiB)`
- 来源：build log/status verification of completed static build
- 说明：Final build log section records start on wavefix-open15-w0 with config=DefaultConfig threads=16 trace=1 difftest=1 chisel=1, --config DefaultConfig, --num-cores 1, make complete, and unshare/make rc=0 at L20437-L20438. Binary embedded marker is Core 0's Commit SHA is: 09453ff8f4, dirty: 0; SHA256 verified.
