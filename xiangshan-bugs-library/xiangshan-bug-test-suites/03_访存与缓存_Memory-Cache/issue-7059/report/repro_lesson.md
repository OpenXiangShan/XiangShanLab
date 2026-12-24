# #7059 复现经验

- 核心教训：在非对齐访存被拆分为内部对齐子访问时，触发器地址比较必须使用原始架构访问地址（或按规范重建最低架构访问地址/个体 SEW 访问），不能使用 StoreMisalignBuffer/VSegmentUnit 的内部对齐临时地址。本例中 StoreUnit 的 `s1_frm_mabuf` mux（`src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:349`）和 VSegmentUnit 的 `isMisalignReg` mux（`src/main/scala/xiangshan/mem/vector/VSegmentUnit.scala:540`）恰好把 `EA-5` 送入 `TaskTrigger` 比较，导致 `tdata2=EA-5` 误命中并产生 `mcause=3`、`mtval=tdata2`。
- 构造/验证探针时，地址选择应让架构访问字节集合与内部对齐地址明显不相交：把 `tdata2` 设为 `EA-5`（EA=buf+13），同时记录 `mepc`、`mtval` 和 `tdata2`，即可区分“按架构地址匹配”与“按内部拆分地址匹配”。issue 附件程序已经是最小复现，原样运行即可；无需重写。
- 使用匹配 commit 的 trace-enabled EMU（commit `5c94a1cc1074dfcde70c24bc5af746c9e7623d8b`、`KunminghuV2Config`、1 核、`EMU_THREADS=8`）并开启 `--no-diff` 时，两个探针的 UART 输出与 issue 报告逐项一致；`HIT GOOD TRAP` 是测试 trap handler 关闭 trigger 后继续 halt 的终止符，不能当作“没有误触发”的证据，应读取 `FALSE_HIT_COUNT` 与 trap CSR。
- 波形核对要点：目标 PC（`0x80000188`/`0x80000198`）在 rob commit 信号上可见；同一指令 trap 期间 CSR 出现 `mcause=0x3`、`mepc=目标 PC`、`mtval=tdata2`，与日志一致。完整波形体积大（约 2.7 GB / run），分析后按流程清理并保留部分哈希与清理元数据。
- 规范引用注意：Sdtrig 不在 RISC-V ISA Manual Volume I/II 中，需引用 issue 给出的官方 Debug Spec commit（`40e5c3546638279f6b7ca189b0bdcc0dcfe1c8b3`）的字段/章节行号锚点，不应虚构印刷页或 PDF 页。
- ELF 重建注意：issue 只提供 raw BIN 时，可用验证过的 `.s` 重建 ELF；务必验证重建 BIN 与原 BIN 逐字节一致并标记 `elf_kind=reconstructed`。本机 xPack GCC 15.2.0 + GNU ld 重建的两个 BIN 与原始 BIN SHA256 完全一致。
