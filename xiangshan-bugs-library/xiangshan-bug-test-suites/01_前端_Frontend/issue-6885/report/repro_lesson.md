# #6885 复用经验：隐式 VS-stage PTE 读取的 mtval2/htval 被取指偏移污染

## 复现要点
- 必须使用 issue 指定的 `KunminghuV2Config`、1 core、trace-enabled EMU（commit `1fd6f257469ba99a00004595c92a3e5d482e9619`）以及 NEMU `112f2fd1e68d1c8978f964f6a2846104dcd928e8`；固定 build 下同 commit 仅有 `DefaultConfig`，需要隔离构建精确配置。
- 必须显式传入 `--flash=case/programs/bin/boot.bin`。KMHV2 Native Difftest 默认内置 6 条指令 boot flash，而 NEMU `112f2fd1` 默认内置 3 条指令 boot flash；不传会立即产生非目标差异。
- 两条程序均以 `diff_mismatch` + `ABORT at pc = 0x8020000e` 结束：IGPFOFF01 首次差异为 `mtval2`，IGPFOFF06 首次差异为 `htval`，`right=0x2000fc00`、`wrong=0x2000fbf1`；`case/issue.json:mismatch_pc` 的 `0x8020000e` 是 difftest cursor PC，真实异常 `mepc/sepc` 为 `0x80200000`。

## 波形取证技巧
- 自动 analysis 的 PC/CSR 窗口只能证明 trap CSR 与报告值一致；要证明根因，需要在完整 VCD 中加载 `backend.inner_ctrlBlock.gpaMem`、`frontend.inner_ifu`、`frontend.inner_icache.prefetcher` 的有界显式信号。
- GPAMem 关键链路：`io_fromIFU_gpaddrMem_wdata_gpaddr`/`wdata_isForVSnonLeafPTE` 写入错误基址 `0x8003efc0`（正确 PTE GPA 为 `0x8003f000`），随后 `io_exceptionReadAddr_bits_ftqPtr_value` 与 `ftqOffset` 读取该项，`io_exceptionReadData_gpaddr` 变为 `0x8003efc4`，右移 2 位正是 `0x2000fbf1`。
- 本配置 `blockOffBits=6`、`instOffsetBits=1`：`0x8003f000 - (1 << 6) + (2 << 1) = 0x8003efc4`，与波形和 difftest `wrong` 值逐位一致。
- 窗口 VCD 是有限信号派生窗口，不包含上述 GPAMem/IFU/Prefetcher 深层信号；深层探测必须在 `run/wave_full/` 仍存在时读取完整 VCD，分析完成后再 purge。

## RTL 定位线索（commit 1fd6f257469ba99a00004595c92a3e5d482e9619）
- `src/main/scala/xiangshan/frontend/icache/IPrefetch.scala:238-250`：对所有 gpf 的 `s1_req_gpaddr` 统一执行 `s1_req_gpaddr_tmp(i) - (i << blockOffBits)`，未排除 `isForVSnonLeafPTE`。
- `src/main/scala/xiangshan/backend/GPAMem.scala:29-35`：`val gpa = gpabase + Cat(ftqOffset, 0.U(instOffsetBits.W))`，同样未排除 `isForVSnonLeafPTE`。
- `src/main/scala/xiangshan/Parameters.scala:866-867`：`instBytes = if (HasCExtension) 2 else 4`，`instOffsetBits = log2Ceil(instBytes)`。
- 规范结论：RISC-V Privileged v20260120 §15.2.8 / §15.4.4 要求 `htval/mtval2` 为 0 或故障 GPA 右移 2 位；隐式 VS-stage 访问必须报告隐式访问地址。DUT 写出的非零 `0x2000fbf1` 违反该要求（写 0 是允许的）。
