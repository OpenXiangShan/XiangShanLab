# Emulator 信息：issue-6852

本文件记录 `issue-6852` 对应 emulator 二进制的版本与校验信息。emulator 二进制不进入 Git 仓库；本地使用时请将匹配文件放到下列目标路径。

## Issue

- 编号：`6852`
- 标题：[Bug] csrr of minstret/instret is not ordered after older instructions (counters missing from waitForwardInOrderCsrReadList)
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6852>

## Emulator

### `emu-e7bab53e66dfb3c4a1d11cf9519b0396f8576cae-KunminghuV2Config`

- 目标路径：`artifacts/emulator/emu-e7bab53e66dfb3c4a1d11cf9519b0396f8576cae-KunminghuV2Config`
- Commit：`e7bab53e66dfb3c4a1d11cf9519b0396f8576cae`
- 短 Commit：`e7bab53e66`
- 内嵌 Commit：`e7bab53e66`
- Config：`KunminghuV2Config`
- Cores：`1`
- Threads：`16`
- Trace：`vcd`
- Difftest：`1`
- ChiselDB：`1`
- Dirty：`false`
- 构建状态：`done`
- 状态：`matched`
- SHA256：`772b62d05e9d9e3a5458d571ba8d24d9e9c1bcfd97fe907e4d645ff87dc14120`
- 大小：`295773544 bytes (282.07 MiB)`
- 来源：shared artifacts/legacy-build build emu-e7bab53e66dfb3c4a1d11cf9519b0396f8576cae-KunminghuV2Config with build log copied into package; shared emulator index and legacy build directory were not modified
- 说明：Trace-enabled VerilatedVcdC EMU for exact commit e7bab53e66dfb3c4a1d11cf9519b0396f8576cae, KunminghuV2Config, 1 core; embedded marker verified.
- 配置说明：description.md Environment 明确给出 XiangShan e7bab53e66、KunminghuV2Config；build.log 记录 --config KunminghuV2Config、--num-cores 1，运行日志为单 Core 0。
