# Emulator 信息：issue-5943

本文件记录 `issue-5943` 对应 emulator 二进制的版本与校验信息。emulator 二进制不进入 Git 仓库；本地使用时请将匹配文件放到下列目标路径。

## Issue

- 编号：`5943`
- 标题：Incorrect `mtval` for faulting `vsse16.v` on kunminghu-v2
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/5943>

## Emulator

### `emu-f3cc750109cc2a0ff6c12a920221f1a5a324bc75`

- 目标路径：`artifacts/emulator/emu-f3cc750109cc2a0ff6c12a920221f1a5a324bc75`
- Commit：`f3cc750109cc2a0ff6c12a920221f1a5a324bc75`
- 短 Commit：`f3cc750109`
- 内嵌 Commit：`f3cc750109`
- Config：`MinimalConfig`
- Cores：`1`
- Threads：`0`
- Trace：`vcd`
- Difftest：`1`
- ChiselDB：`1`
- Dirty：`false`
- 构建状态：`done`
- 状态：`matched`
- SHA256：`be249681a901c8bef7d1a691f2e3d75792b4a705daf1c7300e2d3aa9de46bfce`
- 大小：`193475352 bytes (184.51 MiB)`
- 来源：trace-enabled MinimalConfig build verified by binary marker, SHA256 and VCD trace support
- 说明：Package build.log records commit f3cc750109 dirty=0, --config MinimalConfig, --num-cores 1; trace-enabled binary embedded marker matched and SHA256 verified. Trace support verified directly in the binary (VerilatedVcdC).
