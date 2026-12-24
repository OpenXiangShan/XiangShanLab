# #7115 RISC-V 规范判定报告

- Issue：`#7115 LLPTW does not range-check a cached VS-stage pointer (l1Hit): GPA 2^41 + x is walked as GPA x, no guest-page fault`
- 规范来源：RISC-V International 官方最新正式版 `https://docs.riscv.org/reference/isa/`，2026-12-23T11:27:27+08:00 校验为最新；实际检索版本 `v20260120`。
- 手册：RISC-V Instruction Set Manual, Volume II: Privileged Architecture，`v20260120 Official Release`，官方 PDF `https://docs.riscv.org/reference/isa/v20260120/_attachments/riscv-privileged.pdf`。
- 总判定：`violation`（硬件违反规范，置信度 `high`）。
- 说明：软件 fence 义务与硬件 G-stage 范围检查在本报告中分开判定；`h5_0` 的 `hfence.gvma` 不满足对 `hgatp.MODE` 变更的完整 fence 要求，但硬件在 `Sv39x4` 生效后仍必须对非零 GPA 位 63:41 报 guest-page fault，DUT 的实际结果既不是旧 Bare 行为也不是合法 Sv39x4 翻译。

## 条款逐项分析

### F1｜§15.5.1 Guest Physical Address Translation（手册第 175 页 / PDF 第 182 页）

- 原文引用：`Address bits 63:41 must all be zeros, or else a guest-page-fault exception occurs.`
- 规范要求：在 Sv39x4 下，guest physical address 的位 63:41 必须全 0，否则必须产生 guest-page-fault 异常（cause 21）。
- 期望行为：`hgatp=Sv39x4`（VMID 0）时，缓存 VS-stage L1 pointer 的 PPN `0x20000000` 对应 GPA `0x20000000000`（2^41）+ 偏移。第二次 `HLV.D`（`h5_0` PC `0x800008ce`）必须报 guest-page fault：`mcause=0x15`、`mtval2=0x8000000200`。NEMU 给出该结果（`run/runs/h5_0-nemu/emu.log:234-235`）。
- DUT 实际行为：
  - 波形 cycle 2690：`llptw.io_in_bits_ppn=0x20000000`；cycle 2691 `llptw.io_hptw_req_bits_gvpn=0x20000000`；cycle 2696 `hptw.gpaddr=0x20000000000`，但 `hptw.io_mem_req_bits_addr=0x80100000`（G-stage 根索引 0，高位 GPA/gvpn 被丢弃）。
  - cycle 2723：`hptw.io_resp_valid=1, ppn=0x80000, level=2, gpf=0`；cycle 2725/2737 LLPTW 读 HPA `0x80000800` 得到预置叶 PTE `0x200800cf`；cycle 2739 再请求 `gvpn=0x80200`；cycle 2757 `gpf=0`，cycle 2758 `llptw` 输出 `ppn=0x80000, level=2, gpf=0`。
  - 第二次 `HLV.D` 无 cause 21 trap，返回 `0x5a5a5a5a5a5a5a5a`；difftest 报 `mcause right=0x15 wrong=0xd`、`mtval2 right=0x8000000200 wrong=0x0`（`run/runs/h5_0-nemu/emu.log:231-238`）。
- 判定：`violation`。一旦 G-stage 使用新的 `Sv39x4`，非零 GPA 位 63:41 必须报 guest-page fault；RTL 丢弃高位并按 GPA 0x800 遍历成功返回数据，违反 §15.5.1 的强制检查规则。完整 fence 对照 `h5_1/h5_2` 在同路径正确产生 cause 21，证明该翻译在正确失效后确实应报 guest-page fault。
- 证据：`report/wave_analysis_report.md`、`report/wave_analysis.json`、`run/runs/h5_0-nemu/emu.log:231-238`、`src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:709-710`、`L2TLB.scala:348-357`、`PageTableWalker.scala:973,1249,1260,1420,1432,1437` @ `0485f906d9441563db81a77dd4cfcefdedcd3636`。

### F2｜§15.3.2 Hypervisor Memory-Management Fence Instructions（手册第 170 页 / PDF 第 177 页）

- 原文引用：`If hgatp.MODE is changed for a given VMID, an HFENCE.GVMA with rs1=x0 (and rs2 set to either x0 or the VMID) must be executed to order subsequent guest translations with the MODE change—even if the old MODE or new MODE is Bare.`
- 操作数语义引用：`HFENCE.GVMA is valid only in HS-mode when mstatus.TVM=0, or in M-mode (irrespective of mstatus.TVM). ... If operand rs1≠x0, it specifies a single guest physical address, shifted right by 2 bits, and if operand rs2≠x0, it specifies a single virtual machine identifier (VMID).`
- 规范要求：`hgatp.MODE` 变更后，软件必须先执行 `rs1=x0` 的 `HFENCE.GVMA`（`rs2` 为 `x0` 或该 VMID），即使变更前后 MODE 有 `Bare`；`rs1≠x0` 的地址限定 fence 只指定单个 GPA>>2（以及可选的单个 VMID）。
- 程序行为：`h5_0` 在写 `hgatp`（PC `0x800008c2`）后执行 `hfence.gvma t0`（PC `0x800008ca`，编码 `0x62028073`，`t0=0x80300000>>2`，`rs2=x0`），只覆盖无关 guest page `0x80300000`，未满足 `rs1=x0` 的 MODE 变更 fence 要求。对照 `h5_1` 执行 `hfence.gvma x0,x0`（`0x62000073`），`h5_2` 执行 `hfence.gvma x0,t0`（`t0=0` 即 VMID 0，`0x62500073`），两者均满足 `rs1=x0`。
- 判定：`software_obligation`（软件 fence 义务）。这是解释缓存旧翻译为何可存活的原因，也是 issue 程序本身的前置条件；它不是硬件免责条款。即使软件 under-fenced，DUT 返回 `0x5a5a...` 仍不符合任何合法架构状态：不是旧 Bare 翻译，也不是合法 `Sv39x4` 翻译，硬件仍违反 F1 的强制 guest-page fault 规则。控制组 `h5_1/h5_2` 在满足 fence 要求后均正确得到 cause 13、21 并 `HIT GOOD TRAP`，支持该结论。
- 证据：`case/programs/disasm/h5_0.disasm`、`case/programs/src/h5_0.s`、`run/runs/h5_0-nemu/emu.log:43,231-238`、`run/runs/h5_1-nemu/emu.log:43,54`、`run/runs/h5_2-nemu/emu.log:43,55`。

### F3｜§15.2.10 hgatp（手册第 162 页 / PDF 第 169 页）

- 原文引用：`writing hgatp does not imply any ordering constraints ... If new VM's guest physical page tables modified, or VMID reused, it may be necessary to execute HFENCE.GVMA before or after writing hgatp.`
- 规范要求：写 `hgatp` 本身不保证对后续 guest 翻译排序；修改 `hgatp` 或复用 VMID 时软件可能需要在写 `hgatp` 前后执行 `HFENCE.GVMA`。
- 程序行为：三个程序均设置 16 KiB 对齐的 G-stage 根页表 HPA `0x80100000`，写入 `hgatp=Sv39x4` 后分别执行地址限定或完整 fence（见 F2）；`hgatp` 写入本身不替代 fence。
- 判定：`context`（背景条款）。本条用于区分软件 fence 义务（F2）与硬件范围检查义务（F1），不单独构成另一项硬件违规；总判定依据 F1 的强制 guest-page fault 要求。
- 证据：`case/programs/disasm/h5_0.disasm`、`h5_1.disasm`、`h5_2.disasm`、`report/wave_analysis_report.md`。

## 结论

- 硬件总判定：`violation`（置信度 `high`）。`h5_0` 的 under-fenced 序列说明软件未完成 §15.3.2 的完整 MODE 变更 fence；但硬件在新 `Sv39x4` 翻译中对非零 GPA 位 63:41 必须按 §15.5.1 报 guest-page fault。DUT 却丢弃 GPA 高位并按 GPA 0x800 成功遍历、返回 `0x5a5a...`，违反规范。完整 fence 对照 `h5_1/h5_2` 正确产生 cause 21，进一步确认缺陷位于缓存 pointer 的 l1Hit 路径缺少范围检查。
- 详细规范结构化记录：`report/spec_analysis.json`。

## 未验证项

- 仅运行 M-mode 下 `HLV.D` 访问 VS-stage 的 `h5_0/h5_1/h5_2`；未覆盖 VS-mode 取指/访存、VU-mode、Sv48x4/Sv57x4 或其它 `hgatp.MODE` 组合。
- 未做修复版本 EMU 对照；issue 未提供修复 commit/PR，RTL 结论基于匹配 commit `0485f906d9441563db81a77dd4cfcefdedcd3636` 的源码与波形。
- issue 提到的 kunminghu-v2 `3624cdcaa` 与首次发现 commit `45f62db40` 未运行。
- 未直接探测 `PageTableCache` 内部命中寄存器；缓存 pointer 复用机制由 LLPTW/HPTW 端口波形、日志和匹配 commit 源码交叉确认。
- 未运行外部 RISC-V 架构合规套件；仅使用 issue 附件程序与本包波形/日志进行规范条款对照。
- `h5_0/h5_1/h5_2` 无自检 UART RESULT 行，波形 C7 检查保持 `unknown`。
