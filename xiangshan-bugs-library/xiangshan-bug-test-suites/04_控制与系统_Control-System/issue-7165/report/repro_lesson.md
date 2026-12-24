# #7165 复现经验

- 先区分“故障点选择”与“CSR 编码”两层规范问题：`csrw satp` 后没有 `sfence.vma`，按 §12.1.11/§12.2.1 旧 VS 映射和新 `vsatp` 根页表项都是合法翻译来源。本 issue 中 DUT 选旧映射 GPA `0x0000008000001000`，NEMU 选新根页表项 GPA `0x0000008000000010`，因此 difftest right `0x0000002000000004` 与 issue 表 expected `0x0000002000000400` 不同，但不是任一方算错。违规点是 DUT 把合法 41 位 GPA 按 40 位有符号 `SignExt` 后 >>2 写入 `mtval2`/`htval`（`0x3fffffe000000400`），必须以“是否为 0 或任意合法 GPA>>2”判定，而不是只和参考模型逐值比对。
- 用 VAR=5（不写 `satp`，不触发 `satpFlushFirstFetchFault`）作同一 EMU/参考库对照，可把缺陷定位于该 flush 路径；对照波形显示 0x80031000 处 cause 20 写入正确 `0x0000002000000400`，程序进入 trap 循环后受指令限制结束属预期，不应误判为复现失败。
- `mtinst`/`htinst` 差异要按故障点分别核对 §15.6.3 条件：NEMU 隐含 VS PTE 访问要求 `0x3000`，DUT 最终 GPA G-stage 转换失败条件 (a) 不成立故 0 合法；不能把 difftest 的第二个差异项自动当作独立规范违背。
- 由 gist 重建 ELF 时，BIN 可逐字节确定，但 GCC 临时 `cc*.o` STT_FILE 符号名会让 ELF 哈希随临时文件名变化；保留原始 ELF 并记录 6 字节差异位置，避免把非确定性当复现失败。
- 规范引用需核对印刷页与 PDF 页偏移并用 `/xs-riscv-manual` 核验版本（本包 `v20260120 latest_verified`）；issue 描述中的期望值应与规范条款和实际故障 GPA 三者交叉验证后再写入报告。
