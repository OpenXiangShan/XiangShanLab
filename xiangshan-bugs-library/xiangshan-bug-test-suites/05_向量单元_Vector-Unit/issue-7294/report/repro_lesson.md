# #7294 复现经验

- 现象定位：单元步长向量 `vle32.v`/`vse32.v` 以单个 16 字节 beat 承载多个元素时，若同一 beat 内更早活动元素触发 PMP Access Fault 或 Sv39 Page Fault、后一活动元素命中 Sdtrig `mcontrol6` 数据地址 trigger（`action=0, match=EQ`），DUT 会报 `mcause=3`、`mtval=0x80201004`、`vstart=e_trig`，并跳过真正出错的 `e_fault`；load 还会破坏 `vstart` 之前的 `vd` 元素。
- 有效判据：NEMU difftest 的 right 值必须与程序 trap handler 期望一致（PMP store/load mcause=7/5，Sv39 store/load mcause=15/13，mtval=0x80201000，vstart=0/0/1/1）；`--no-diff` 自检在 `bad` 标签 `HIT BAD TRAP` 可独立排除参考模型问题。load 用例的 `v8_low` 差异是稳定附加签名（PMP 低 32 位、Sv39 高 32 位）。
- 波形证据：在目标 beat 的 StoreUnit/LoadUnit S1/S2 及输出上直接观察 `vecVaddrOffset`/`vecTriggerMask`/`vstart` 按 trigger 元素生成，`exceptionVec_3` 与 `7/5/15` 同时置位；TrapHandle `trapVec` 同时含 bit3 与故障位，`highestPrioEXVec_3=1` 选出 `mcause=3`；Sv39 load 中更早元素 TLB miss 仍挂起但 trapVec 只含 bit3。
- 复现要点：PMP 用例需 locked NAPOT entry（`L=1,A=NAPOT,RWX=0`）拒绝 `[0x80201000,0x80202000)`；Sv39 用例需 `0x80200ffc` 起跨页使 Beat 1 元素 1 落在未映射页、元素 2 命中 trigger；trigger 需在进入被测指令前写完并留 `nop` 间隔。
- 规范依据：Unprivileged v20260120 §31.17/§31.17.1 要求精确向量陷阱 `vstart` 为实际陷阱元素索引且之前元素结果已提交；§31.7.7 只允许 load 改写陷阱索引之后的元素；Debug Spec 1.0 Table 13 的 breakpoint 优先级不定义同一向量指令跨元素顺序。
