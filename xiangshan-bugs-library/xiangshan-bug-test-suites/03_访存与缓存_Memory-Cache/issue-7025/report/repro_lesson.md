# #7025 复现经验

- 关键触发点是 `StoreQueue.scala:1203-1205` 的第二出队端口异常继承：仅当相邻条目完整 `robIdx` 相等时，前一条目的 `hasException` 被并入当前条目的 `exceptionValid`；`StoreQueue.scala:1250` 的 `toSbufferVecValid` 由 `!exceptionValid && !vecHasExceptionFlagValid` 门控，最终使 `vecValid=0` 并跳过 Sbuffer 写入。
- 故障向量指令（`vsse32.v`，元素 16 访问 `0x80300000` 触发 store access fault）在异常后其最后一个 flow 仍以 `isVec=1`、`hasException=1` 留在 StoreQueue；trap 入口首条标量指令 `fsd ft0,0(sp)` 为 `isVec=0`、`hasException=0`。当 trap 后的指令、ROB tag 分配与 StoreQueue 槽位对齐使两者完整 `robIdx` 相同并同时被双出队端口选中时，标量 FSD 被静默丢弃，后续检查 load 读回旧哨兵 `0x8877665544332211`。
- 原始附件 ELF `SQ6976D01.elf` 在匹配的独立上游 EMU 命令（`--no-diff -I 4000 -C 50000 --seed=1`）下未复现，到达成功循环 `0x80002538`；原因是原始程序的 StoreQueue 槽位对齐未形成上述同周期双出队配对。最小变体 `SQ6976D01_repro` 仅在 `0x80000198` 将 `addi` 立即数由 `512` 改为 `464`，并在 `0x800001d0` 插入一条写到未使用地址 `0x80040008` 的 `sd s0,8(t2)`、`0x800001d4` 跳回原路径，从而偏移槽位对齐，在相同 EMU 上稳定到达失败循环 `0x80002578`。
- 波形判据：目标 faulting 指令 PC `0x80000228` 在 ROB commit 信号中命中，trap CSR 观测到 `scause=0x7`、`sepc=0x80000228`；在完整波形中核对双出队槽位 34/35 的地址、`isVec`、`hasException`、`robIdx` 以及 FSD 条目的 `vecValid=0`，并确认 Sbuffer 无写入与检查 load 读回旧哨兵。
- 复现程序无 UART `RESULT` 行，程序以成功/失败循环 PC（`0x80002534`/`0x80002578`）作为自检判据；`-I 4000 -C 50000 --seed=1` 下变体到达 limit 于 `0x80002578`，`instrCnt=4000`、`cycleCnt=9245`。上游修复 commit `86dbad9bf4306449ae9069baff3c58a47af0b8e4`（`#7061`，`Fixes #7025`）通过区分同/不同向量指令及 `vecExceptionFlagCancel` 隔离异常传播。
