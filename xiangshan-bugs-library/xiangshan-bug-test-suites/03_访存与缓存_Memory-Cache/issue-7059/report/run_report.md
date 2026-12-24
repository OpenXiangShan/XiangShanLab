# #7059 带程序复现 · reproduced

核心bug:StoreUnit 与 VSegmentUnit 把非对齐访存拆分后的内部对齐地址（StoreMisalignBuffer 对 EA=buf+13 产生的低半地址 EA-5，或 VSegmentUnit 对向量段访存下取整的 8 字节对齐地址 EA-5）送入 mcontrol6 触发比较并与 tdata2 相等匹配，导致 tdata2 落在架构实际访问字节之外时仍误报断点异常（mcause=3），并非法规地以 tdata2 填充 mtval。

原始 difftest 判定：`not_applicable`（`--no-diff`；程序自检 selfcheck，issue 明确未使用 NEMU/Spike）

RTL 提交 `5c94a1cc1074dfcde70c24bc5af746c9e7623d8b` · Config `KunminghuV2Config`/`KunminghuV2Config` · EMU `matched` · `artifacts/emulator/emu`
参考模型：`selfcheck`（无参考模型；`--no-diff`，原始 UART 与 HIT GOOD TRAP 自检）

候选程序 2 个 · 实际运行 2 次
- `store_misalign_trigger` 反汇编：`case/programs/disasm/store_misalign_trigger.disasm`
- `vector_misalign_trigger` 反汇编：`case/programs/disasm/vector_misalign_trigger.disasm`

## 运行结果

- `store_misalign_trigger`（raw-bin-standalone-rv64-assembly，issue-7059/source/trigger-misalign-repro.zip）× selfcheck → `good_trap`（退出码 0）
  - 指令数 1296，周期数 14263，终止点 `HIT GOOD TRAP at pc = 0x80000294`
  - UART 输出：
    - `STORE_FALSE_HIT_COUNT=0000000000000001`
    - `TRAP_MCAUSE=0000000000000003`
    - `TRAP_MEPC=0000000080000188`
    - `TRAP_MTVAL=00000000800003B8`
    - `TDATA2_READ=00000000800003B8`
  - 触发路径：`probe_store` 处 `sd zero, 13(s0)`（PC `0x80000188`，EA=buf+13=`0x800003bd`）误触发 mcontrol6 断点；`tdata2=buf+8=0x800003b8`，低于并完全不在架构访问字节区间 `[0x800003bd, 0x800003c5)` 内；`mtval` 等于 `tdata2` 而非访问地址。
  - 日志：`run/runs/store_misalign_trigger-selfcheck/emu.log`；结果：`run/runs/store_misalign_trigger-selfcheck/result.json`
- `vector_misalign_trigger`（raw-bin-standalone-rv64-assembly，issue-7059/source/trigger-misalign-repro.zip）× selfcheck → `good_trap`（退出码 0）
  - 指令数 1305，周期数 14411，终止点 `HIT GOOD TRAP at pc = 0x800002a4`
  - UART 输出：
    - `VECTOR_FALSE_HIT_COUNT=0000000000000001`
    - `TRAP_MCAUSE=0000000000000003`
    - `TRAP_MEPC=0000000080000198`
    - `TRAP_MTVAL=00000000800003C8`
    - `TDATA2_READ=00000000800003C8`
  - 触发路径：`probe_vector` 处 `vlseg2e32.v v2, (s0)`（PC `0x80000198`，EA=buf+13=`0x800003cd`，vl=1, EEW=32, LMUL=1, nf=2）按 Sdtrig Combined Accesses 拆为两个 4 字节访问 `[0x800003cd,0x800003d1)` 与 `[0x800003d1,0x800003d5)`；`tdata2=buf+8=0x800003c8` 不在任一段内，仍误触发断点且 `mtval=tdata2`。
  - 日志：`run/runs/vector_misalign_trigger-selfcheck/emu.log`；结果：`run/runs/vector_misalign_trigger-selfcheck/result.json`

两次运行均使用与 issue 完全匹配的带 trace 的 RTL EMU（commit `5c94a1cc1074dfcde70c24bc5af746c9e7623d8b`，嵌入式标记 `5c94a1cc10, dirty: 0`，`KunminghuV2Config`，1 核，`EMU_THREADS=8`，`EMU_TRACE=1`/vcd），匹配证据见 `run/version.json` 与 `artifacts/emulator/`。程序的 HIT GOOD TRAP 是自检终止符（trap handler 在记录 CSR 后关闭 `tdata1` 并跳过 probe 继续执行），不否定误命中计数与断点陷阱。

## AI 语义复核

- 结论：`matches_issue`（置信度 `high`）
- 是否为真实 RTL bug：`true`（依据：匹配的 RTL EMU 上实际执行 issue 程序，复现出 issue 报告的 mcontrol6 误触发；RTL 中将内部拆分/对齐子地址送入触发比较，违反 Debug Spec 的架构访问地址匹配规则）
- Issue 期望：`mcontrol6.select=0` 时，比较值须包含架构访问的最低虚拟地址；`tdata2=buf+8=EA-5` 在访问字节集合之外，两个探针都应输出 `FALSE_HIT_COUNT=0`，不进入断点异常。
- 实际观察：两个探针均输出 `FALSE_HIT_COUNT=0000000000000001`，并在 probe 指令 PC 处进入 `mcause=3` 断点异常，`mtval` 等于 `tdata2`（`0x800003b8` / `0x800003c8`）。
- 理由：输出签名与 issue 描述逐项一致，且由匹配 EMU 的提交/配置证据支撑；RTL 代码显示 StoreMisalignBuffer/StoreUnit 与 VSegmentUnit 分别把拆分低半地址和 8 字节对齐的 misalignVaddr 送入 MemTrigger/VSegmentTrigger 的 `TriggerCmp`；规范要求按架构实际访问地址匹配（向量组合访问按单个 SEW 访问匹配），内部对齐地址 `EA-5` 并非任何架构访问地址。
- 替代解释：
  - 非测试程序误写：`case/programs/src/` 与反汇编确认 `tdata2=buf+8`、probe 指令分别在 `0x80000188`（`sd zero,13(s0)`）和 `0x80000198`（`vlseg2e32.v v2,(s0)`），EA=buf+13；UART 打印与 trap handler 保存架构 CSR 一致。
  - 非禁用/配置错误：store 探针 `tdata1=0x6000000000000042`（mcontrol6/M/STORE/EQ/action=breakpoint），vector 探针 `tdata1=0x6000000000000041`（mcontrol6/M/LOAD/EQ/action=breakpoint）；trap 的 mepc 恰为 probe PC，mtval 等于 tdata2 而非架构 EA。
  - 非参考模型或环境失配：使用 `--no-diff` 与 issue 一致，EMU 配置与提交经静态与运行时标记双重核对（`run/version.json`）。
  - 非 v3 差异：issue 称 v3 commit `120f2540` 标量不误触发且未测向量；本次只针对 v2 commit `5c94a1cc1074` 审计，未以 v3 结论替代。
  - 证据：`run/runs/store_misalign_trigger-selfcheck/emu.log`、`run/runs/vector_misalign_trigger-selfcheck/emu.log`、`case/programs/disasm/`、`report/spec_analysis_report.md`、`report/wave_analysis_report.md`。

## RTL 分析与复现验证

issue 提供的原始程序即为最小复现，本次原样运行，未另写构造程序；保留的 `.bin` 与 issue 附件逐字节一致，ELF 为从验证过的 `.s` 重建并明确标记 `elf_kind=reconstructed`。

根因代码（XiangShan 仓库相对路径，commit `5c94a1cc1074dfcde70c24bc5af746c9e7623d8b`）：
- `src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:488-498`：非对齐 SD 在 `req.vaddr(2,0)==b101` 时拆分，产生 `lowAddrStore.vaddr := req.vaddr - 5.U`（EA=buf+13 时低半地址为 `0x800003b8=buf+8=tdata2`）和 `highAddrStore.vaddr := req.vaddr + 3.U`；`354-530` 为完整拆分逻辑。
- `src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:349`：`storeTrigger.io.fromLoadStore.vaddr := Mux(s1_frm_mabuf, s1_out.vaddr, io.tlb.resp.bits.triggerVa)`。来自 `StoreMisalignBuffer` 的回放子 store（`s1_frm_mabuf`）使用内部拆分 vaddr 而非原始架构 VA 比较；`401-410` 将触发异常与 `triggerVaddr` 写入异常/trap 路径。
- `src/main/scala/xiangshan/mem/vector/VSegmentUnit.scala:431-440,470-483`：非对齐向量段路径定义 `misalignLowVaddr = Cat(latchVaddr(XLEN-1,3), 0)`（EA=buf+13 时下取整为 `0x800003c8=tdata2`）、`misalignHighVaddr`；`540` 使用 `segmentTrigger.io.fromLoadStore.vaddr := Mux(isMisalignReg, misalignVaddr, latchVaddr)`；`556-558` 将 `triggerBreakpoint` 转为 `exceptionVec(breakPoint)`。
- `src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala:234-268,277-298,328-347`：`MemTrigger`/`VSegmentTrigger` 用 `TriggerCmp(vaddr, tdata2, matchType, enable)` 比较传入地址与 `tdata2`；命中时 `triggerVaddr` 取 `tdata2`（line 268）。
- `src/main/scala/xiangshan/cache/mmu/TLB.scala:254-259`：TLB 正常以 `EffectiveVa` 驱动 `triggerVa`，但上述两条拆分/对齐路径通过 mux 绕过该架构地址。
- `src/main/scala/xiangshan/backend/fu/util/Trigger.scala:82-110`：`TriggerCmp` 的 EQUAL 比较直接比较传入地址与 `tdata2`，从而把内部对齐地址暴露为误匹配。

触发条件（合取）：`mcontrol6.select=0`、`MATCH=EQUAL`、M 态、对应 `LOAD`（向量）或 `STORE`（标量）、`action=breakpoint`，且 `tdata2` 等于内部拆分/对齐子地址（本例 EA=buf+13 时均为 `buf+8=EA-5`）而架构访问字节不含 `tdata2`。

源文件与重建：
- `case/programs/src/store_misalign_trigger.s`（`assembly_sha256=99c6c581e909c117faef1f57cb093a32f7149f0827ae7d35a00186106264d890`）
- `case/programs/src/vector_misalign_trigger.s`（`assembly_sha256=6c330c6d1e66fead543392921b706e6cbe36191250cd01f462850ad29ad0ce7b`）
- 编译/链接命令（在 `case/programs/src` 下，使用 xPack `riscv64-unknown-elf-gcc` 15.2.0 + GNU ld，LLVM objcopy/objdump）：
  `riscv64-unknown-elf-gcc -march=rv64imafdcv_zicsr -mabi=lp64d -nostdlib -static -Wl,--no-relax -T link.ld <stem>.s -o build/<stem>.elf`
  `llvm-objcopy -O binary build/<stem>.elf build/<stem>.bin`
  `llvm-objdump -d build/<stem>.elf > build/<stem>.disasm`
- 重建校验：两个重建 BIN 与保留的 issue 原始 BIN 逐字节一致（`cmp -s`，SHA256 分别 `6f0341b5ec512f455cdbfa6b0e4d18988fbd6c687e20027fe828beba282ee005` 与 `3e994078c82053dbcc3ce2170f026c3f89c91b267abbef74bff4c939b61c6a9e`），反汇编一致；原 issue 附件仅含 raw BIN，无原始 ELF，ELF 哈希见 `case/programs/programs.json` 且明确为重建容器。

## RISC-V 规范分析

Debug Spec（issue 引用 commit `40e5c3546638279f6b7ca189b0bdcc0dcfe1c8b3`）`mcontrol6.select=0` 要求比较值包含架构访问的最低虚拟地址；`Sdtrig.adoc` Combined Accesses 要求向量 load/store 按个体 SEW 访问匹配。两个探针的 `tdata2` 均不满足该要求却触发断点，判定为规范违背。详见 `report/spec_analysis_report.md`（结构化 `report/spec_analysis.json`）。

## 结论

`reproduced`：两个 issue 探针在精确匹配的 trace-enabled RTL EMU（`5c94a1cc1074dfcde70c24bc5af746c9e7623d8b` / `KunminghuV2Config` / 1 核 / `EMU_THREADS=8` / vcd）上原样复现出 issue 报告的 mcontrol6 误触发签名，波形一致性与 RTL/规范分析均支持这是运行时 RTL 缺陷，满足交付门禁。

产物目录 `2026_issue_kmhv2/deliver/issue-7059`（workplace：`2026_issue_kmhv2/workplace/issue-7059`）· [result.json](../run/result.json)
