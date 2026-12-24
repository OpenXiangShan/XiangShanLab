# #5654 复现经验

- 构造自检程序时，trap handler 先把 `mcause/mepc/mtval` 读入寄存器，再调用打印/十六进制转换例程；若被调用例程使用同一寄存器保存临时值（本次 `puthex64` 曾用 `t2` 存十进制阈值 10），会覆盖待打印 CSR 值。打印前需明确 clobber 列表并用不同寄存器或在保存后再调用；修正后日志 `mtval=0` 与波形 CSR 一致。参考 `case/programs/src/repro.s:60-90,117-136`。
- 当 trap 的 `mepc` 经过 Sv39 `genTrapVA` 低 39 位符号扩展时，自动按 `mepc` 字面值搜索流水线 PC 会漏报：本缺陷实际取指/提交的是完整非规范 VA `0x10040001000`，而 trap CSR `mepc=0x40001000` 是其低 39 位符号扩展结果。需同时搜索原始非规范 VA 并在波形报告中说明两者关系（`report/wave_analysis_report.md` W2-W3）。
- 对 `ifuWbPtr`/`backendExceptionPtr` 这类被综合优化或在波形中不可见的内部指针，单靠顶层信号无法直接观察；可用 RTL 源码确认未赋值路径，再结合 `backendException` 为有效异常类型时 `isBackendException` 恒 0、`ifuPtr` 指向新 FTQ 表项等可观测输出联合论证（`report/wave_analysis.json` W1）。
