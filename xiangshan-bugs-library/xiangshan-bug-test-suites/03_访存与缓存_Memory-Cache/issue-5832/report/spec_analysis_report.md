# #5832 RISC-V 规范分析

- 规范来源：The RISC-V Instruction Set Manual, Volume I: Unprivileged Architecture，v20260120 Official Release（`edition_status=latest_verified`，https://docs.riscv.org/reference/isa/v20260120/ ）
- 总体判定：`violation`（置信度 `high`）
- 说明：`/xs-riscv-manual` 在该版本官方 PDF 中核对章节、印刷页与 PDF 页；离线缓存用于复核引用，不替代官方版本来源。

## 规范要求与执行结果对照

### F1 `vl8re64.v v8,(a0)` 整寄存器向量加载（Volume I §31.7.9，印刷页 313-314，PDF 页 332-333）

- 规范要求摘录：These instructions load and store whole vector register groups. The instructions operate with an effective vector length, evl=NFIELDS*VLEN/EEW, regardless of current settings in vtype and vl. ... The instructions operate similarly to unmasked unit-stride load and store instructions, with the base address passed in the scalar x register specified by rs1. Because in-register byte layouts are identical to in-memory byte layouts, the same data is written to the destination register group regardless of EEW.
- 本例参数：`vl8re64.v v8,(a0)` 位于 PC `0x800002fa`，`a0=0x8fffffb8`，`NFIELDS=8`、`EEW=64`、`VLEN=128` 得 `evl=16`，未掩码，且 `vstart=0`（issue/运行路径初始化后执行）。基址 8 字节对齐。
- 期望：v8 的 128 位应完整对应内存 `0x8fffffb8..0x8fffffc7`，`v8_low=0x0000000000010000`，`v8_high=0x741d51bb851a03db`。
- 观察：RTL EMU 在 PC `0x00800002fa` 报 `v8_high different at pc = 0x00800002fa, right = 0x741d51bb851a03db, wrong = 0x741d000000000000`；派生窗口 cycles 8483/8484 的 LoadUnit_1/0 `vecldout` 在 `vaddr=0x8fffffc0` 读出 `0x741d000000000000`。
- 判定：`violation`（程序执行后的架构可见 v8 结果违反规范）。波形与 RTL 表明 `vl8re64.v` 本身按硬件内存内容搬运；内存高 6 字节是被前序未对齐 SD 的错误拆分提前清零，见 F2。

### F2 `sd a1, 16(sp)` 存储宽度（Volume I §4.3，印刷页 42-43，PDF 页 61-62）

- 规范要求摘录：The SD, SW, SH, and SB instructions store 64-bit, 32-bit, 16-bit, and 8-bit values from the low bits of register rs2 to memory respectively.
- 本例参数：`sd a1, 16(sp)` 位于 PC `0x800002ea`，`sp=0x8fffffbe`，`a1=0`，有效地址 `0x8fffffce`，存储宽度为 8 字节零值。
- 期望：只写 `0x8fffffce..0x8fffffd5`；地址 `0x8fffffc0..0x8fffffc7` 保持 `0x741d51bb851a03db`。跨内部 16 字节块拆分时应为低块掩码 `0xc000` 与高块掩码 `0x003f`。
- 观察：`run/wave/text/program_events.txt` cycle 8460 显示 Sbuffer 端口 0 写 `0x8fffffc0` 掩码 `0xc03f`、端口 1 写 `0x8fffffd0` 掩码 `0xc03f`；端口 0 额外清零 `0x8fffffc0..0x8fffffc5`，把 qword 变为 `0x741d000000000000`。
- 判定：`violation`。RTL `src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala:1094-1119` 中 `unalignMask` 以全 false 向量右移构造恒为 0，且端口 0 的 `if(i == 0)` 分支被后续 `if(i == 1) ... else` 覆盖，直接解释该错误掩码。

### F3 小端内存布局（Volume I Preface，印刷页 11，PDF 页 30）

- 摘录：The base ISA has been defined to have a little-endian memory system, with big-endian or bi-endian as non-standard variants.
- 判定：`compliant`。结合 §31.7.9 的寄存器/内存字节布局一致规则，issue 与 Spike 的 `right=0x741d51bb851a03db` 与程序常量的小端字节顺序一致；该条用于解释高低 64 位对应关系。

### F4 向量内存对齐约束（Volume I §31.8，印刷页 315，PDF 页 334）

- 摘录：An implementation may support misaligned vector memory accesses in one of two ways: either the hardware can support misaligned vector memory accesses, or an address-misaligned exception is raised.
- 判定：`not_applicable`。`vl8re64.v` 基址 `0x8fffffb8` 对 EEW=64 为 8 字节对齐，且 `vstart=0`，指令编码合法，不存在向量基址未对齐的规范歧义；本次缺陷不依赖向量未对齐支持策略。

## 未验证项

- 未运行完整 RISC-V 架构合规测试套件；仅核验与 #5832 直接相关的 SD 宽度、§31.7.9 整寄存器加载、端序与向量对齐条款。
- 未单独核对标量未对齐访问的 EEI 策略；本复现观察该 SD 未报对齐异常并执行完成，按 §4.3 其架构写入范围仍是 8 字节，波形证明越界修改。
- ABORT pc 在原始 issue 与本包运行不同，属于中止路径不稳定 trap event；未将 trap CSR/mepc 对齐作为规范判定依据。
- 修复提交 d5e8c274682882b03348a73995497cfe7eb07922 仅作历史旁证读取，未在修复后 EMU 上对照运行。

## 参考资料

- RISC-V 官方 ISA 文档索引：https://docs.riscv.org/reference/isa/v20260120/
- Volume I §31.7.9：https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=332 与 #page=333
- Volume I §4.3：https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=61 与 #page=62
- Volume I Preface：https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=30
- Volume I §31.8：https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-unprivileged.pdf#page=334
- Issue #5832：https://github.com/OpenXiangShan/XiangShan/issues/5832
