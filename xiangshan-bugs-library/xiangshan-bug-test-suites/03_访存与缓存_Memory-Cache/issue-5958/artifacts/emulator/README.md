# Emulator 信息：issue-5958

本文件记录 `issue-5958` 对应 emulator 二进制的版本与校验信息。emulator 二进制不进入 Git 仓库；本地使用时请将匹配文件放到下列目标路径。

## Issue

- 编号：`5958`
- 标题：Kunminghu-v2: LoadQueueReplay assertion on translated cross-page vector byte load/store
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/5958>

## Emulator

### `emu-4d1d56db9374d8163c1475e0ebf41265ec85d240`

- 目标路径：`artifacts/emulator/emu-4d1d56db9374d8163c1475e0ebf41265ec85d240`
- Commit：`4d1d56db9374d8163c1475e0ebf41265ec85d240`
- 短 Commit：`4d1d56db93`
- 内嵌 Commit：`4d1d56db93`
- Config：`KunminghuV2Config`
- Cores：`1`
- Dirty：`false`
- 状态：`matched`
- SHA256：`750e105f1c5fe64f450efa435765ea9068962e1d794f1012194179ce8050cb8f`
- 大小：`295913840 bytes (282.21 MiB)`
- 说明：共享 build/ 仅有同 commit 4d1d56db93 的 DefaultConfig EMU，不满足 issue 评论要求的 CONFIG=KunminghuV2Config NUM_CORES=1。已在隔离 [private-path] 工作区按精确 commit + KunminghuV2Config + NUM_CORES=1 重建 EMU（共享 build/ 未改动），构建退出码 0；build.log 与 difftest_profile.json 记录 --config KunminghuV2Config、--num-cores 1，运行日志内嵌 marker 为 4d1d56db93, dirty: 0。
