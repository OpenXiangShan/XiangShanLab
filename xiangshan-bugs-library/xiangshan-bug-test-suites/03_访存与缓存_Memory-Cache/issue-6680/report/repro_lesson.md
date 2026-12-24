# 复用经验

- 本 issue 的标题/评论附件与正文描述不一致时，以正文公布的程序/EMU/NEMU SHA256、程序内容与日志签名确定真正待复现的缺陷，并在 `case/attachments/*/manifest.json`、`case/issue.json`、`run/result.json` warnings、`report/run_report.md`、`README.md` 与 `report/spec_analysis.json:not_verified` 中同步记录异常与来源，不静默改写 issue。
- 复现程序为 G-stage `hfence.gvma` 失效缺陷：`run/runs/gvma_addr_sel-nemu/emu.log:11-21,69,197-199` 同时提供 REF/DUT PPN 分歧（`0x8000e` vs `0x8000d`）、目标 load 提交值（`s2=0x2222222222222222`）与 difftest 判据；波形须追踪目标 PC `0x800000d0` 的 commit 与 ROB writeback/Regfile 写读值，而不仅是“程序运行过”。
- 汇编含 `hfence.gvma` 的程序需使用 `-march=rv64gcvh`；重建 BIN 必须与原始 BIN 逐字节一致，ELF 需明确标为 `reconstructed`。
- issue 报告的 cycleCnt 可能与本机构建不同（本包 5024 vs 9097）；只要 instrCnt、mismatch 寄存器/值、ABORT PC 一致，应记录为警告而不改变复现结论。
- difftest mismatch 类 issue 的波形 C5（trap CSR）与 C7（UART RESULT）通常为 `unknown`，需要人工追踪目标指令提交链路来支撑 `consistent`，并在报告中说明证据边界。
