# #6851 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/vtrig-selfcheck/emu.log:3-10,27872,27875-27876`、`case/programs/disasm/vtrig.disasm`、`report/wave_analysis.json`

## 规范依据

- 手册版本：RISC-V Instruction Set Manual, Volume II: Privileged Architecture，`v20260120 Official Release`（`latest_verified`，<https://docs.riscv.org/reference/isa/v20260120/>）
- 卷/章节：Volume II §3.1.16 Machine Trap Value (mtval) Register
- 页码：印刷页 52 / PDF 页 59
- 规范原文：
  > If mtval is written with a nonzero value when a breakpoint, address-misaligned, access-fault, page-fault, or hardware-error exception occurs on an instruction fetch, load, or store, then mtval will contain the faulting virtual address.
- 规范要求：当 load/store 上的 breakpoint 等异常发生且 `mtval` 被写为非零值时，`mtval` 必须包含 faulting virtual address。对于按元素访问的向量 load/store，真正触发 trigger 的是发生命中的元素，而不是包含该元素的 flow 首地址。

## 行为对比

- Issue/架构期望：向量 load/store 的地址 trigger（`mcontrol6 action=0`）命中非首元素时，`mcause=3`、`vstart` 为命中元素索引，`mtval` 必须等于实际命中元素的虚拟地址（`tdata2=buf+OFF`）。控制项 A（元素 0）与 G（scalar `lb`）也应正确。
- 实际 RTL 行为：在精确匹配 commit `e7bab53e66dfb3c4a1d11cf9519b0396f8576cae`、`KunminghuV2Config`、1 core 的 RTL EMU 上，`vtrig.bin` 的 A/G 通过，B/C/D/E/F 均为 `WRONG`：B 期望 `buf+0x8` 实际 `buf+0x0`，C 期望 `buf+0x18` 实际 `buf+0x10`，D 期望 `buf+0x8` 实际 `buf+0x4`，E/F 期望 `buf+0x8` 实际 `buf+0x0`；所有失败的向量案例中 `mcause=0x3` 且 `vstart` 正确。程序最终打印 `FAIL`，`HIT BAD TRAP at pc=0x80000302`（`instrCnt=9823`、`cycleCnt=71770`）。
- 偏差与证据：C 的错误值 `buf+0x10` 是第二个 flow 的起始地址，D 的 `buf+0x4` 是 flow 的第一个 active byte（elements 0-3 inactive），二者分别隔离出 flow 偏移和 mask 首字节路径；标量 case G 正确，说明异常上报路径只在向量 flow 汇聚地址上取错。波形在 cycles `7487/16847/26256/37329/46691` 观察到 `mcause=0x3` 的 trap CSR 更新，与日志的五个向量失败案例一致。

## 判定与推理

- 为什么构成规范违背：规范要求 `mtval` 保存 faulting virtual address。DUT 已通过 `mcause=3` 与正确的 `vstart` 表明 trap 落在命中元素上，却在 `mtval` 上报 flow 首地址，导致软件无法从 `mtval` 得到实际触发访问的虚拟地址。RTL 中 `LoadUnit.scala:1150-1154,1431`（以及 `StoreUnit.scala:405-409`）已经算出用于 `vstart` 的 trigger offset，但 `LoadUnit.scala:1864` 把异常地址设回 `s3_in.fullva`，`VMergeBuffer.scala:123,285-287,299` 又使用 `selVaddr + genVFirstUnmask(mask)`，正好解释 B/C/D/E/F 的不同错误值。
- 是否属于实现定义、未规定、扩展或 draft 行为：不属于。`mtval` 写入 faulting virtual address 是规范要求；本 case 的 `vstart` 与 `mcause` 已由硬件正确给出，错误仅是异常地址选择。需要保留的限定是：Sdtrig/mcontrol6 的逐条扩展文本未在本轮独立复核，因此结论主要依赖 §3.1.16 与程序/硬件的元素命中断言。
- 替代解释或反例：未发现程序或环境错误。A（元素 0）与 G（scalar load）均正确，说明 trigger 配置、匹配逻辑和通用 `mtval` 写入路径正常；B/C/D/E/F 的 `vstart` 全部正确，排除了“trigger 命中判定错误”或“异常发生在首个元素”的解释。

## 覆盖范围与未确认项

- 已核对章节：Volume II §3.1.16 Machine Trap Value (mtval) Register（`v20260120 Official Release`，印刷页 52 / PDF 页 59）。
- 未核对 / 待确认：Sdtrig/mcontrol6 的细项未逐条独立复核；未重新运行 Sail 模拟器；未运行完整架构合规测试套件；未在修复后的 RTL 上回归；波形不包含可用 UART，C5/C7 为 unknown。

## 参考

- <https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=59>
- `run/runs/vtrig-selfcheck/emu.log`
- `case/programs/disasm/vtrig.disasm`
- `report/wave_analysis.json`
- <https://github.com/OpenXiangShan/XiangShan/issues/6851>
