# #7016 复现经验

- 对 fault-only-first load，element 0 异常与后到达 element 异常可能在同一 `VMergeBuffer` entry 的生命周期内先后出现；只有 element > 0 异常才允许裁剪 `vl`，element 0 异常路径必须恢复 `originVl`。
- 该类缺陷的架构影响体现在 `vl` CSR，而常见有限信号波形窗口（PC/CSR/UART）可能未包含 `vl`；需要程序在 trap handler 与 `mret` 后分别读取 `vl` 并通过自检输出/断言对比，同时保留同配置对照程序。
- `u_inv15` 与 `ctl_u_ok` 的唯一关键差异是第二页 PTE：前者触发后到达 element 异常导致 `vl` 被裁剪为 15，后者保持 16；对照运行是排除测试程序与平台配置问题的有效证据。
- 包内无 NEMU 参考库时，可保留原始附件 difftest 日志作为交叉证据，并在 `--no-diff` 运行中用自检断言固定预期输出签名。
- 原始附件只含 raw BIN 与宏参数化源码时，应把宏展开后的 `.s`、重建 ELF/disasm 与逐字节 BIN 重建校验一起写入 `case/programs/` 和 `programs.json`，并明确 ELF 为 reconstructed。
