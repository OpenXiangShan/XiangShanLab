# #7215 复现经验

- 现象定位：`repro.bin` 中 `0x80000044` 的 `lh t6,-240(ra)` 指向 PA `0x24689de`（未映射），期望 loadAccessFault trap；实际在 `MemRegCache readPorts 4 read a invalid entry`（`RegCacheDataModule.scala:64`）断言中止。断言端口号 `readPorts 4` 可直接作为波形追踪锚点。
- 最小依赖链：`lh` 的 faulting 响应（`rfWen=0`、`exceptionVec_5=1`）不会写冷 MemRegCache；根据 `RegCacheTagTable.scala:81` 的写使能条件，无 `rfWen` 即无写。后续可压缩消费者共享 ROB 项（`CompressUnit.scala`），其中 `subw` 的 `dataSources=6`（`DataSource.regcache`）在取消/刷新门控之外仍由 `DataPath.scala:451` 驱动 `r.ren`，经 `RegCache.scala:64-66` 寄存一拍后读 `MemRegCache` 表项，表项 `v=0` 触发断言。
- 波形关键时点：8480 `subw` 发射（`rcIdx=27, dataSources=6`），8481 `MemRegCache readPorts 4 addr=11 v=0`；整次运行 MemRegCache 写事件为 0。8480 同时 `rob21 needFlush=1`，但 `exception/redirect/flushOut` 仍为 0，说明断言发生在异常/刷新传播之前。
- 易误读点：8429 存在 `ld2Cancel=1` 与残留 `data/pa`，但 `io_ldout_valid=0`，不是有效响应；真实 fault 响应在 8478。对照程序 `control_valid_ram.bin` 的 `lh` 在 `0x8000004c`（因增加地址构造指令），自动追踪的 `0x80000044` 在对照中为 `addi`，不可直接按 PC 比较两边 `lh`。
- 复现构造要点：保持 `lh` 对齐且目标 PA 不可映射；后续消费者必须依赖 load 目标寄存器并从 RegCache 读取，且需与 load 同时出现在压缩/投机路径以触发取消后的读请求；仅改基址为有效 RAM 的对照会写 MemRegCache 并 GOOD TRAP，可排除程序错误。
- 验证方式：同一程序在 `--no-diff` 与 `--diff ready-nemu.so` 均断言，排除参考模型原因；`--diff` 日志确认 difftest 已启用但未发生分叉即断言。完整波形用于确认整次运行无 MemRegCache 写、8480/8481 端口与地址对应关系。
