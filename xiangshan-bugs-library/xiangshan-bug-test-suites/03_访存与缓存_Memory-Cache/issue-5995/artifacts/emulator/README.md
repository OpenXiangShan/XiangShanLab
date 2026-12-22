# Emulator 信息：issue-5995

本文件记录 `issue-5995` 对应 emulator 二进制的版本与校验信息。emulator 二进制不进入 Git 仓库；本地使用时请将匹配文件放到下列目标路径。

## Issue

- 编号：`5995`
- 标题：[BUG]kunminghu-v2 HLVX does not check final PMA/PMP execute permission
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/5995>

## Emulator

### `emu-4d1d56db9374d8163c1475e0ebf41265ec85d240`

- 目标路径：`artifacts/emulator/emu-4d1d56db9374d8163c1475e0ebf41265ec85d240`
- Commit：`4d1d56db9374d8163c1475e0ebf41265ec85d240`
- 短 Commit：`4d1d56db93`
- 内嵌 Commit：`4d1d56db93`
- Config：`XSNoCTopConfig`
- Cores：`1`
- Threads：`16`
- Trace：`true`
- Difftest：`true`
- ChiselDB：`true`
- Dirty：`false`
- 状态：`matched`
- SHA256：`590ed1b2a56a9cbc9f42503d0d0090796bbeb062ee89b02009b5d9226aa30cc8`
- 大小：`296045656 bytes (282.33 MiB)`
- 配置说明：Verified from artifacts/emulator/build.log: CONFIG=XSNoCTopConfig, NUM_CORES=1, EMU_TRACE=1, WITH_CHISELDB=1, difftest enabled, linked with -static.
