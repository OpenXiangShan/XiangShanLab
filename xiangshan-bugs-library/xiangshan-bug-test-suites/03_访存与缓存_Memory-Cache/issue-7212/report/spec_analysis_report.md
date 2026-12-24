# #7212 RISC-V 规范分析

## 结论摘要

- 规范判定：`violation`
- 置信度：`high`
- 对应运行证据：`run/runs/repro-misaligned-pbmt-selfcheck/emu.log`、`run/result.json`、`case/programs/disasm/repro_misaligned_pbmt.disasm`、`report/wave_analysis_report.md`

## 规范依据

- 手册版本：RISC-V Privileged Architecture, v20260120 Official Release（最新正式版已在线核验，`latest_verified`）
- 卷/章节：Volume II §3.1.15 Machine Cause (mcause) Register；§3.1.16 Machine Trap Value (mtval) Register；§12.1.9 Supervisor Trap Value (stval) Register
- 页码：
  - §3.1.15 表：手册第 50 页 / PDF 第 57 页
  - §3.1.16：手册第 52 页 / PDF 第 59 页
  - §12.1.9：手册第 121 页 / PDF 第 128 页
- 规范原文：
  > If mtval is written with a nonzero value when a breakpoint, address-misaligned, access-fault, page-fault, or hardware-error exception occurs on an instruction fetch, load, or store, then mtval will contain the faulting virtual address.
  >
  > If mtval is written with a nonzero value when a misaligned load or store causes an access-fault, page-fault, or hardware-error exception, then mtval will contain the virtual address of the portion of the access that caused the fault.
  >
  > If stval is written with a nonzero value when a breakpoint, address-misaligned, access-fault, page-fault, or hardware-error exception occurs on an instruction fetch, load, or store, then stval will contain the faulting virtual address.
  >
  > If stval is written with a nonzero value when a misaligned load or store causes an access-fault, page-fault, or hardware-error exception, then stval will contain the virtual address of the portion of the access that caused the fault.
- 规范要求：
  1. `mcause` 的异常码 4 表示 Load address misaligned，6 表示 Store/AMO address misaligned，13 表示 Load page fault，15 表示 Store/AMO page fault。
  2. 当 address-misaligned 异常报告非零 `mtval`（同样规则适用于 `stval`）时，`mtval` 必须包含**触发异常的虚拟地址**（faulting virtual address）；对于 load/store 即该指令访问的有效虚拟地址。
  3. 只有 misaligned load/store 导致 access-fault、page-fault 或 hardware-error 时，才允许/要求 `mtval` 填写引发 fault 的那一部分访问的虚拟地址（例如跨页尾页地址）。
  4. 上述地址异常包括跨 4 KiB 页边界的非对齐访问；规范并未允许在 address-misaligned 异常下把 `mtval` 写成页对齐的尾页起始地址。

## 行为对比

### C1–C4：跨页 PMA 页 + PBMT=NC 的非对齐 load/store 地址不对齐异常

- 程序构造：Sv39 下 VA `0x1ffd`/`0x1fff` 位于 PMA 页，跨页 4 KiB 后的尾页 VA `0x2000` 为 PBMT=NC 页；`ld/sd` 于 `0x1ffd`、`lh/sh` 于 `0x1fff`。反汇编见 `case/programs/disasm/repro_misaligned_pbmt.disasm`（`0x8000015c ld`、`0x80000188 sd`、`0x80000194 lh`、`0x800001a0 sh`）。
- Issue/架构期望：`(mcause=4 或 6, mtval=0x1ffd 或 0x1fff)`，即指令的非对齐有效虚拟地址。
- 实际 RTL 行为：实际运行与波形均记录 `C1 (4,0x2000)`、`C2 (6,0x2000)`、`C3 (4,0x2000)`、`C4 (6,0x2000)`；`run/runs/repro-misaligned-pbmt-selfcheck/emu.log` 的 UART 行与 `report/wave_analysis_report.md` 中 CSR 事件 `cycle=8857/8939/9020/9102` 的 `mtval=0x2000` 一致。
- 偏差与证据：异常类型（cause 4/6）与零/非零约定本身没有错误，但 `mtval` 被报告为跨页尾页的页对齐地址 `0x2000`，而非触发异常的指令有效 VA `0x1ffd`/`0x1fff`。RTL 机制与波形因果链显示：非对齐访问被拆成 head（无异常）与 4 KiB 对齐 tail（因 NC 页触发 `loadAddrMisaligned`/`storeAddrMisaligned`），LoadUnit/StoreUnit 的异常地址选择逻辑只在 head 自身有异常时选择 head.fullva，否则选择 tail 的 `in.fullva=0x2000`，导致 `mtval` 使用 tail 地址（见 `report/wave_analysis_report.md` C1–C4 深层追踪及 RTL `NewLoadUnit.scala:1449`、`NewStoreUnit.scala:768`）。

### C5：跨页 PMA 页到 PMA 页的非对齐 load 对照

- 期望：`(4,0x2ffd)`。
- 实际：`(4,0x2ffd)`（`cycle=9183 mcause=0x4 mepc=0x800001ac mtval=0x2ffd`）。
- 结论：当 head 本身为 NC 页且带异常时，选择 head.fullva 的分支给出正确有效 VA；该对照支持问题定位在“head 无异常而 tail 异常时的选择条件”。

### C6/C7：跨页非对齐 load/store 页故障对照

- 期望：尾页未映射导致 Load page fault (13/0xd) / Store page fault (15/0xf)，`mtval=0x4000`（引发 fault 的尾页部分 VA）。
- 实际：C6 `(0xd,0x4000)`，C7 `(0xf,0x4000)`（`cycle=9264/9346`）。
- 结论：page-fault 部分地址行为符合 §3.1.16 第二段与 §12.1.9 第二段的“引发 fault 的部分访问虚拟地址”规则；这不是本 issue 的缺陷点，但反证同一选择路径在 page fault 上是合规的。

### C8：跨页 PMA→PMA 非对齐 store/load 及显式 NC 对齐 load 对照

- 期望：0 次 trap，跨页拼接结果 `s1=0xdeadbeefcafebabe`（issue 和 gist 仅断言该值及无 trap）。
- 实际：UART `C8 deadbeefcafebabe 0000000000000000`；波形在 `cycle=9398..9538` 之间 `ecall` 前无额外 trap，`s1` 正确。第二个输出 `s2=0` 为诊断观察（初始值为 `0x5566778899aabbcc`），issue/上游程序未断言 `s2`，不据此扩大缺陷结论。

## 判定与推理

- C1–C4 的 `mtval=0x2000` 明确违反 §3.1.16（以及对应 supervisor 规则 §12.1.9）关于 address-misaligned 异常 `mtval`/`stval` 必须为 faulting virtual address 的要求。该异常是 address-misaligned（cause 4/6），不是 access-fault/page-fault/hardware-error，因此规范不允许用“引发 fault 的部分访问 VA（尾页 0x2000）”替代指令有效 VA。
- cause 4/6 编码和 C6/C7 page-fault 的 `0x4000` 行为均与规范一致；缺陷严格定位为 address-misaligned 场景下硬件报告了错误的 `mtval` 值，属于架构可见的 trap 上下文污染（软件 trap handler 无法从 `mtval` 恢复正确的故障有效地址）。
- 规范没有把该值定义为 implementation-defined 或可选；`If mtval is written with a nonzero value ... then mtval will contain the faulting virtual address` 为规范性要求。实际硬件确实写了非零值 `0x2000`，故不适用“可不写 mtval”或“允许为零”的余地。
- 替代解释检查：head 页是 PMA 无异常、tail 页是 NC 带异常，不能解释为 page-fault portion；因为 cause 是 4/6 且没有访问 fault/page fault 原因。内部信号 `exceptionInfo.vaddr`、`exceptionFullva` 与最终 CSR `mtval` 的逐周期一致性排除了 CSR 写入侧二次改写。
- 未在 RTL 中直接实测 supervisor 委派路径的 `stval`；但代码中 `exceptionInfo.vaddr` 是 `mtval`/`stval` 共用的异常虚拟地址来源，且 §12.1.9 规范性文字与 §3.1.16 对应，因此本报告将 `stval` 同类影响列为规范性结论推断，并明确未做委派场景实测（见未确认项）。

## 覆盖范围与未确认项

- 已核对章节：Volume II §3.1.15（mcause 表，p50/PDF57）、§3.1.16（mtval，p52/PDF59）、§12.1.9（stval，p121/PDF128），版本 v20260120。
- 已实测：M-mode trap 记录下 Sv39 PMA/NC 跨页非对齐 load/store（C1–C4）、PMA/PMA 对照（C5）、page-fault 对照（C6/C7）、无 trap 对照（C8）、RTL 波形因果链。
- 未核对 / 待确认：
  - 未实测 S-mode/VS-mode trap delegation 后 `stval`/`vstval` 的直接 CSR 值；结论基于共用 `exceptionInfo.vaddr` 路径和规范对应条款。
  - 未覆盖 Sv48/Sv57、AMO、原子/向量非对齐访问、PMP 不可访问导致 access-fault 的组合情形。
  - 未测试超页边界/不同 PBMT 编码组合；issue 仅报告 PMA→NC 场景。
  - C8 的 `s2=0` 诊断值与初始内存值不一致的原因未调查，因 issue/程序未断言，未纳入规范判定。
  - 内部 `uop_pc` 信号观察到与架构 `mepc` 存在固定偏移（例如内部 `0x8000015e` 对应 `mepc=0x8000015c`），未在本报告作为漏洞；指令定位一律以 `mepc`/反汇编为准。

## 参考

- 最新正式版核验来源：<https://docs.riscv.org/reference/isa/>
- Volume II v20260120 mcause 表：<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=57>
- Volume II v20260120 mtval：<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=59>
- Volume II v20260120 stval：<https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf#page=128>
- 包内证据：`case/attachments/issue-7212/description.md`、`case/programs/disasm/repro_misaligned_pbmt.disasm`、`run/runs/repro-misaligned-pbmt-selfcheck/emu.log`、`run/runs/repro-misaligned-pbmt-selfcheck/result.json`、`report/wave_analysis_report.md`、`report/wave_analysis.json`。
- XiangShan RTL（commit `47611becf66bebe8e48856b1accb5993ba71ff23`）：`src/main/scala/xiangshan/mem/pipeline/NewLoadUnit.scala:1431,1449,1456`；`src/main/scala/xiangshan/mem/pipeline/NewStoreUnit.scala:762,768,773`。
