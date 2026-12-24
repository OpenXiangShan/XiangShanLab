# Emulator 信息：issue-6848

本文件记录 `issue-6848` 对应 emulator 二进制的版本与校验信息。emulator 二进制不进入 Git 仓库；本地使用时请将匹配文件放到下列目标路径。

## Issue

- 编号：`6848`
- 标题：PTW stage1Hit reuses stale fault state and lets an out-of-range GPA read an unrelated page
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6848>

## Emulator

### `emu-fe2288cb09361b65afa26be3f403520c4b496dbf`

- 目标路径：`artifacts/emulator/emu-fe2288cb09361b65afa26be3f403520c4b496dbf`
- Commit：`fe2288cb09361b65afa26be3f403520c4b496dbf`
- 短 Commit：`fe2288cb09`
- 内嵌 Commit：`fe2288cb09`
- Config：`DefaultConfig`
- Cores：`1`
- Threads：`0`
- Trace：`vcd`
- Difftest：`1`
- ChiselDB：`1`
- Dirty：`false`
- 构建状态：`done`
- 状态：`matched`
- SHA256：`6812f6c2df70398b4e50a1d4d291e308c651024571c22c7c694b0cb6a4c39913`
- 大小：`284336440 bytes (271.16 MiB)`
- 来源：shared artifacts/legacy-build build emu-fe2288cb09361b65afa26be3f403520c4b496dbf with build log copied into package; shared emulator index and legacy build directory were not modified
- 说明：Trace-enabled VerilatedVcdC EMU for exact commit fe2288cb09361b65afa26be3f403520c4b496dbf, DefaultConfig, 1 core; embedded marker verified.
- 配置说明：description.md Environment 明确给出 kunminghu-v2、DefaultConfig、1 core；build.log 记录 --config DefaultConfig、--num-cores 1，运行日志为单 Core 0。
