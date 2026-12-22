# Emulator 信息：issue-6885

本文件记录 `issue-6885` 对应 emulator 二进制的版本与校验信息。emulator 二进制不进入 Git 仓库；本地使用时请将匹配文件放到下列目标路径。

## Issue

- 编号：`6885`
- 标题：[Bug] Kunminghu-v2: Incorrect mtval2/htval for implicit VS PTE fetch faults due to instruction-fetch offsets
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6885>

## Emulator

### `emu-1fd6f257469ba99a00004595c92a3e5d482e9619-kmhv2`

- 目标路径：`artifacts/emulator/emu-1fd6f257469ba99a00004595c92a3e5d482e9619-kmhv2`
- Commit：`1fd6f257469ba99a00004595c92a3e5d482e9619`
- 短 Commit：`1fd6f25746`
- 内嵌 Commit：`1fd6f25746`
- Config：`KunminghuV2Config`
- Cores：`1`
- Threads：`16`
- Trace：`vcd`
- Difftest：`1`
- ChiselDB：`1`
- Dirty：`false`
- 构建状态：`done`
- 状态：`matched`
- SHA256：`8a1e9e10d79aa45270c852d5d6f9777ac1b9f83169599edd07fda40d634b19e0`
- 大小：`295657344 bytes (281.96 MiB)`
- 来源：shared build emu-1fd6f257469ba99a00004595c92a3e5d482e9619-KunminghuV2Config with build log from artifacts/legacy-build/logs/static-emu-1fd6f257469ba99a00004595c92a3e5d482e9619-KunminghuV2Config.log; binary and log copied into package
- 说明：Trace-enabled EMU (VerilatedVcdC) at exact commit 1fd6f257469ba99a00004595c92a3e5d482e9619 and KunminghuV2Config, 1 core. Build log records trace=1/EMU_TRACE=1, --config KunminghuV2Config, --num-cores 1, enableCHI: true, CommitIDModule SHA=1fd6f25746, make complete and unshare/make rc=0.
