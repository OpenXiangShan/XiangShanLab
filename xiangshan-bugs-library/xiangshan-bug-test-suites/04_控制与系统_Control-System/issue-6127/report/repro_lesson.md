# #6127 复现经验

- 缺陷模式：CSR 可写字段（mhpmevent EVENT0..3，10-bit 普通 RW，无 WARL legalValues）直接作为动态索引访问固定长度事件 Vec（DefaultConfig 下 `numPCntHc=17`、`L2NBanks=4` → 68 项），Chisel/CIRCT 截断为低 7 位并对越界槽补零，导致越界 selector 142 静默别名到槽 14（`l2_cache_access_rd`），100/196 等价 noEvent，且 CSR 回读仍保留原写入值。
- 最小复现方法：同一程序并行配置多个 mhpmevent selector（合法 14、越界 128+14、越界 100、noEvent 0、越界 128+68），先回读确认写入值，再清零计数器并执行对固定 L2 bank/slice 的相同负载（stride 256B 由 BankBinder 位 `[7:6]` 映射到 slice 0），最后比较计数器是否相同/归零；通过 UART RESULT 行与 good-trap 形成自检。
- 波形与证据：目标 PC 设为读取关键计数器的 `csrr mhpmcounter28`（`0x800000d8`）；规范核验结论为 `implementation_defined`（v20260120 Privileged Vol II §3.1.10/§2.3.3/§14.1），不违反强制条款但属于实现未文档化处理越界选择器的静默错误计数；完整波形分析 `bug_consistency=consistent` 后按策略清理，仅交付 `run/wave/` 关键窗口与清理元数据。
