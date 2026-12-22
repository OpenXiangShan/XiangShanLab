# Emulator 信息：issue-6661

本文件记录 `issue-6661` 对应 emulator 二进制的版本与校验信息。emulator 二进制不进入 Git 仓库；本地使用时请将匹配文件放到下列目标路径。

## Issue

- 编号：`6661`
- 标题：Invalid PTE with G=1 is cached as a global PTE
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6661>

## Emulator

### `emu-09453ff8f44e9d2b526e6149c60e1dc3f08c7192-MinimalConfig`

- 目标路径：`artifacts/emulator/emu-09453ff8f44e9d2b526e6149c60e1dc3f08c7192-MinimalConfig`
- Commit：`09453ff8f44e9d2b526e6149c60e1dc3f08c7192`
- 短 Commit：`09453ff8f4`
- 内嵌 Commit：`09453ff8f4`
- Config：`MinimalConfig`
- Cores：`1`
- Threads：`16`
- Trace：`vcd`
- Difftest：`1`
- ChiselDB：`1`
- Dirty：`false`
- 构建状态：`done`
- 状态：`matched`
- SHA256：`27e028b0f6fb70a872510afcdbaa2ac28989975075f7446a4f909aab5972e7a3`
- 大小：`223685376 bytes (213.32 MiB)`
- 来源：build log/status verification of completed static build
- 说明：Build log records checkout 09453ff8f44e, --config MinimalConfig, --num-cores 1, make complete and rc=0; binary embedded marker is Core 0's Commit SHA is: 09453ff8f4, dirty: 0; SHA256 verified.
