# #7115 波形分析 · PASS

本分析使用 wavekit 0.8.3 解析完整波形（VCD），按 `TOP.clock` 上升沿采样；自动核对后对 `h5_0` 的 LLPTW/HPTW/PTW/TLB 端口信号做了人工深度追踪。

## 结论摘要

- 波形分析状态：`pass`
- bug 一致性判定：`consistent`（置信度 `high`）
- 目标 PC：`h5_0-nemu` `0x800008ce`；`h5_1-nemu` `0x800008ca`；`h5_2-nemu` `0x800008cc`
- 时钟 / 采样沿：`TOP.clock` / `posedge`
- 反汇编目标指令：`case/programs/disasm/h5_0.disasm`、`h5_1.disasm`、`h5_2.disasm` 中的 `.word 0x6c0645f3`（`HLV.D`）
- 关键窗口波形：
  - `run/wave/h5_0-nemu_window.vcd`（cycles `2128..2770`，106101 bytes，SHA256 `94dc56bcf5b2a6b1704d1fee201999bae56204985add5103c9a7d70778e306d7`）
  - `run/wave/h5_1-nemu_window.vcd`（cycles `2128..3004`，161978 bytes，SHA256 `355904cecff370bfd2eab31c6abde05d205de598b74f6b8010b51fe02c46bca6`）
  - `run/wave/h5_2-nemu_window.vcd`（cycles `2128..3009`，163693 bytes，SHA256 `c083e8810cddc81bde11c2460b428c37c082a212a2379976942463779e31408d`）
- 完整波形：
  - `run/wave_full/h5_0-nemu.vcd`（396189520 bytes，SHA256 `a5ae91f807498f4238dbcf732362f3727ae7daa3a0ee32f9679b5d1df4225f7c`，`complete=true`）
  - `run/wave_full/h5_1-nemu.vcd`（426004174 bytes，SHA256 `11d76b1a88d50d55d82662bd769b5a05216e9cbd2fc0420f0c0c75d4c1b5c1dc`，`complete=true`）
  - `run/wave_full/h5_2-nemu.vcd`（426634863 bytes，SHA256 `8458cba2489f804c955554ede43231884722b351aebb0e9f1aff2579e8d79b93`，`complete=true`）
  - 完整波形仅用于分析；分析/报告完成后按策略清理，仅保留路径、字节数、SHA256、`complete` 与 purge 元数据，不进入 deliver、`manifest.json` 或 `SHA256SUMS`。

## 覆盖范围

- 程序：`h5_0.bin`（缺陷运行，under-fenced `hfence.gvma`）、`h5_1.bin`（交付对照，`hfence.gvma x0,x0`）、`h5_2.bin`（交付对照，`hfence.gvma x0,t0` VMID 0）。
- 自动核对信号：64 个窗口信号（PC、CSR/HCSR、UART 相关信号），覆盖目标 PC 解码/提交与 trap CSR 更新。
- 人工深度采样：对 `h5_0` 完整 VCD 的全部 2771 个采样周期（cycles `0..2770`）读取 LLPTW/HPTW/PTW/TLB 端口信号，包括：
  - `llptw.io_in_valid`、`io_in_bits_ppn`、`io_in_bits_req_info_vpn`、`io_hptw_req_valid/bits_gvpn`、`io_hptw_resp_*`、`io_mem_req_valid/bits_addr`、`io_mem_resp_valid/bits_value`、`io_out_valid/.../gpf`；
  - `hptw.io_req_valid/bits_gvpn/bits_ppn`、`hptw.io_resp_valid/bits_resp_entry_ppn/level/gpf`、`hptw.gpaddr`、`hptw.io_mem_req_valid/bits_addr`、`hptw.io_mem_resp_valid/bits`；
  - `ptw.io_tlb_0_req_0_valid/bits_vpn`、`ptw.io_tlb_0_resp_valid/bits_s1_entry_ppn/level`、`ptw.io_tlb_0_resp_bits_s2_entry_ppn/level/s2_gpf/s2_gaf`。
- 深度信号路径前缀：`TOP.SimTop.cpu.l_soc.core_with_l2.core.memBlock.inner_ptw.ptw`；完整信号清单见 `report/wave_analysis.json:covered.signals`。
- 覆盖程序均为单核 `h5_0/h5_1/h5_2`，运行日志位于 `run/runs/*/emu.log`。

## 未覆盖 / 未验证项

- 未直接探测 `PageTableCache` 内部命中寄存器与 `PageTableWalker` 每个内部信号的全部细项；缓存 L1 pointer 的请求/返回与高位丢弃由 L2TLB/LLPTW/HPTW 端口波形、匹配 commit 源码及日志交叉核对。
- C7（自检 RESULT 行 / 波形 UART 信号）在三个 run 中均为 `unknown`：程序无自检 RESULT 行，UART 未用于交叉核对。
- 只分析本次实际运行的 `h5_0/h5_1/h5_2`；issue 提到的其它 commit（kunminghu-v2 `3624cdcaa`、首次发现 `45f62db40`）未运行，未纳入波形分析。
- 关键窗口为选定信号的派生 VCD，不声称通过二进制截断工具从完整 VCD 直接裁剪；完整波形按策略清理。

## 关键事件

### h5_0：第一次 HLV.D 取预期 load page fault 并缓存 VS-stage L1 pointer（GPA 2^41）

- cycle 2468：`llptw.io_in_valid=1`，`io_in_bits_ppn=0x20000000`（即 GPA `0x20000000000` = 2^41 的 PPN），`io_in_bits_req_info_vpn=0x40100`，source=1。
- cycle 2470：`llptw.io_mem_req_valid=1`，`io_mem_req_bits_addr=0x20000000800`（此时 `hgatp=Bare`，按 GPA 2^41 直接访存）。
- cycle 2521：`llptw.io_mem_resp_valid=1`，返回低 64 位为 `0x0`；cycle 2522：`llptw.io_out_valid=1, vpn=0x40100, ppn=0x0, level=0, gpf=0`。
- cycle 2536：M-mode trap `mcause=0xd`（load page fault）、`mepc=0x800008b0`、`mtval=0x40100000`、`mstatus=0x44a00001800`、`mtvec=0x8000091c`；cycle 2586 trap handler 将 `mepc` 推进到 `0x800008b4`。这次预期 fault 与 issue 描述一致，并使 VS-stage L1 pointer（GPA 2^41）进入页缓存。

### h5_0：第二次 HLV.D（under-fenced `hfence.gvma` 后）缺失 guest-page fault，高位 GPA 被折叠为 GPA 0x800

- cycle 2690：第二次 HLV.D 发起，`llptw.io_in_valid=1`、`io_in_bits_ppn=0x20000000`、`io_in_bits_req_info_vpn=0x40100`、source=1，说明缓存命中的 VS-stage L1 pointer 原样作为 GPA 2^41 的 PPN 送入 LLPTW。
- cycle 2691：`llptw.io_hptw_req_valid=1`，`io_hptw_req_bits_gvpn=0x20000000`（44 位 GPA VPN，占位 41 及以上）。
- cycle 2694：`hptw.io_req_valid=1, ready=1, io_req_bits_gvpn=0x20000000`。
- cycle 2696：`hptw.gpaddr=0x20000000000`（GPA 2^41），但 `hptw.io_mem_req_valid=1` 且 `io_mem_req_bits_addr=0x80100000`，即 G-stage 根页表索引为 0，GPA 高位（bit 41 / gvpn 高位）被丢弃，未触发 guest-page fault。
- cycle 2722：`hptw.io_mem_resp_valid=1`，根 PTE 返回 `0x200000df`（映射 GPA 0..1GiB 到 HPA `0x80000000..0xBFFFFFFF`）；cycle 2723：`hptw.io_resp_valid=1, io_resp_bits_resp_entry_ppn=0x80000, level=2, gpf=0, gaf=0`，LLPTW 同步收到 `io_hptw_resp_valid=1, ppn=0x80000, level=2, gpf=0`。
- cycle 2725：`llptw.io_mem_req_valid=1, io_mem_req_bits_addr=0x80000800`；cycle 2737：`io_mem_resp_valid=1`，返回低 64 位 `0x200800cf`（镜像在 GPA 0x800 / HPA `0x80000800` 预置的叶 PTE，映射到 GPA `0x80200000`）。
- cycle 2739：`llptw.io_hptw_req_valid=1, io_hptw_req_bits_gvpn=0x80200`（对折叠后的叶 PPN 再做 G-stage 翻译）；cycle 2744：`hptw.io_mem_req_bits_addr=0x80100010`（根索引 2）；cycle 2756 响应；cycle 2757：`hptw.io_resp_valid=1, ppn=0x80000, level=2, gpf=0`。
- cycle 2758：`llptw.io_out_valid=1, req_info_vpn=0x40100, h_resp_entry_ppn=0x80000, level=2, gpf=0, gaf=0`；`ptw.io_tlb_0_resp_valid=1`，s1_ppn=`0x10040`（level 0），s2_ppn=`0x80000`（level 2），s2_gpf=0、s2_gaf=0。
- 全周期未观察到 `mcause=0x15`（guest-page fault）或 `mtval2=0x8000000200` 的 trap；`mcause` 保持在第一次预期 fault 的 `0xd`。随后第二次 HLV.D 提交并读到数据页 `0x5a5a5a5a5a5a5a5a`，与 `run/runs/h5_0-nemu/emu.log:231-238` 的 difftest 差异（a1 NEMU 0 vs DUT `0x5a5a...`，mcause NEMU `0x15` vs DUT `0xd`，mtval2 NEMU `0x8000000200` vs DUT 0）及 ABORT 一致。

### h5_1：完整 `hfence.gvma x0,x0` 对照按要求得到 cause 13 与 21

- 目标 PC `0x800008ca` 在 decode 阶段 cycle 2279 可见（`.word 0x6c0645f3`）。
- cycle 2536：第一次 HLV.D 取 `mcause=0xd, mepc=0x800008b0`；cycle 2586 `mepc=0x800008b4`。
- cycle 2768：第二次 HLV.D trap，`mcause=0x15, mepc=0x800008ca, mtval2=0x8000000200, mtinst=0x3000, hgatp=0x8000000000080100, mstatus=0x44a00001800, mtvec=0x80000918`；cycle 2804 `mepc=0x800008ce`。
- 运行日志 `run/runs/h5_1-nemu/emu.log:22762` 为 `HIT GOOD TRAP at pc = 0x800008f6`，`diffs=[]`、`assertions=[]`，91 条指令 / 2949 cycles。

### h5_2：`hfence.gvma x0,t0`（VMID 0）对照按要求得到 cause 13 与 21

- 目标 PC `0x800008cc` 在 decode 阶段 cycle 2279 可见（`.word 0x6c0645f3`）。
- cycle 2536：第一次 HLV.D 取 `mcause=0xd, mepc=0x800008b0`；cycle 2586 `mepc=0x800008b4`。
- cycle 2773：第二次 HLV.D trap，`mcause=0x15, mepc=0x800008cc, mtval2=0x8000000200, mtinst=0x3000, mstatus=0x44a00001800, mtvec=0x8000091c`；cycle 2809 `mepc=0x800008d0`。
- 运行日志 `run/runs/h5_2-nemu/emu.log:22763` 为 `HIT GOOD TRAP at pc = 0x800008f8`，`diffs=[]`、`assertions=[]`，92 条指令 / 2954 cycles。

## RTL 机制核对

匹配 commit `0485f906d9441563db81a77dd4cfcefdedcd3636` 中：

- `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:709-710`：页缓存命中时把缓存的 VS-stage L1 pointer 作为 `toFsm.ppn` 返回；`src/main/scala/xiangshan/cache/mmu/L2TLB.scala:348-357` 在 `l1Hit` 且非 `stage1Hit` 时将该指针送入 LLPTW。
- `src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala:973`、`1249`、`1260`：LLPTW 的 `ppn` 直接成为 `io.hptw.req.bits.gvpn`；LLPTW 路径没有 PTW 请求路径在 `:403`/`:414` 的 `check_gpa_high_fail` 范围检查。
- `PageTableWalker.scala:1420/1422` HPTW 使用请求 `ppn`；`:1432/:1437` 的 `pg_base := MakeGPAddr(hgatp.ppn, getGVpnn(vpn, 2.U, mode = Sv39))` 对 44 位 gvpn 只取低位索引（Sv39 层级 VPN 位数），高位 GPA 位被忽略，因此 GPA 2^41 的 gvpn `0x20000000` 被按 GPA 0x800 访存；`getGVpnn` 的索引计算解释了 cycle 2696 的根表访问地址 `0x80100000`。
- 结果与波形完全对应：LLPTW 读镜像中预置的叶 PTE `0x200800cf`（cycle 2737），再以 `gvpn=0x80200` 做第二次 G-stage 翻译成功（cycle 2757），最终 `gpf=0` 输出 `ppn=0x80000`（cycle 2758），未产生 guest-page fault cause 21，HLV.D 返回 `0x5a5a...`。完整 fence 对照 `h5_1/h5_2` 在同路径上正确给出 cause 21。

## Bug 一致性检查

- 判定：`consistent`
- 置信度：`high`

| 检查 | 状态 | 说明 |
| --- | --- | --- |
| R1.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R1.C2 target_pc_resolved | `pass` | 目标 PC 0x800008ce 来源 cli:--target-pc |
| R1.C3 target_pc_in_disasm | `pass` | `case/programs/disasm/h5_0.disasm`: `800008ce: .word 0x6c0645f3` |
| R1.C4 target_pc_in_waveform | `pass` | 波形中 cycle 2279 decode 及后续共 60 个事件观察到 0x800008ce |
| R1.C5 trap_mepc_matches_target | `unknown` | h5_0 的第二次 HLV.D 在缺陷硬件上不发生 trap（缺陷本身即缺失 cause 21）；波形仅见前置第一次 HLV.D 的预期 trap mcause=0xd、mepc=0x800008b0，无 cause 0x15 或 mepc=0x800008ce trap |
| R1.C6 reported_actual_matches_waveform | `pass` | 波形确认无 cause 0x15 trap、mcause 保持 0xd；LLPTW/HPTW 将缓存 GPA 2^41 折叠为 GPA 0x800 并读出 `0x5a5a...`，与 issue/日志 DUT 实际行为一致；difftest 打印的 mstatus 是 NEMU 期望值，不是波形 CSR 矛盾 |
| R1.C7 uart_matches_run_result | `unknown` | 程序无自检 RESULT 行，UART 信号未用于核对 |
| R2.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R2.C2 target_pc_resolved | `pass` | 目标 PC 0x800008ca 来源 cli:--target-pc |
| R2.C3 target_pc_in_disasm | `pass` | `case/programs/disasm/h5_1.disasm`: `800008ca: .word 0x6c0645f3` |
| R2.C4 target_pc_in_waveform | `pass` | 波形中 cycle 2279 decode 及后续事件观察到 0x800008ca |
| R2.C5 trap_mepc_matches_target | `pass` | cycle 2768 观察到 mcause=0x15, mepc=0x800008ca, mtval2=0x8000000200, mtinst=0x3000 |
| R2.C6 reported_actual_matches_waveform | `pass` | 波形 trap CSR 值与日志/issue 对照行为一致（cause 13 后 cause 21，随后 HIT GOOD TRAP） |
| R2.C7 uart_matches_run_result | `unknown` | 程序无自检 RESULT 行，UART 信号未用于核对 |
| R3.C1 reproduced_and_rtl_bug | `pass` | reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R3.C2 target_pc_resolved | `pass` | 目标 PC 0x800008cc 来源 cli:--target-pc |
| R3.C3 target_pc_in_disasm | `pass` | `case/programs/disasm/h5_2.disasm`: `800008cc: .word 0x6c0645f3` |
| R3.C4 target_pc_in_waveform | `pass` | 波形中 cycle 2279 decode 及后续事件观察到 0x800008cc |
| R3.C5 trap_mepc_matches_target | `pass` | cycle 2773 观察到 mcause=0x15, mepc=0x800008cc, mtval2=0x8000000200, mtinst=0x3000 |
| R3.C6 reported_actual_matches_waveform | `pass` | 波形 trap CSR 值与日志/issue 对照行为一致（cause 13 后 cause 21，随后 HIT GOOD TRAP） |
| R3.C7 uart_matches_run_result | `unknown` | 程序无自检 RESULT 行，UART 信号未用于核对 |

### 自动检查调整说明

- wave_analyze 自动启发式在 h5_0 将 R1.C5 记为 fail（把“目标 PC 未出现在 trap mepc”当矛盾），将 R1.C6 记为 fail（把 difftest 的 NEMU 期望 mstatus 与 DUT 波形 CSR 直接比较）。人工复核完整波形与 issue 语义后：h5_0 正是期望 trap 而未 trap 的缺陷运行，故 R1.C5 为 `unknown`；实际 DUT 行为（无 cause 21、读取 GPA 0x800 预置叶 PTE 返回 `0x5a5a...`）与日志/issue 实际行为一致，故 R1.C6 为 `pass`。判定依据为波形证据本身，未伪造 trap。

### 未验证项

- R1.C5：h5_0 目标 HLV.D 未 trap 是缺陷表现；无法用 trap CSR 命中目标 PC 来验证，保持 `unknown`。
- R1.C7/R2.C7/R3.C7：程序无自检 RESULT 行，UART 信号未用于核对。
- 未直接采样 PageTableCache 内部命中缓存寄存器；其机制由端口波形与 commit 源码交叉确认。

## 完整波形与交付窗口

- `run/wave_full/` 生成完整波形用于分析；分析/报告完成后按策略清理，仅保留路径、字节数、SHA256、`complete`、`purged`/`purged_at`/`purge_reason` 元数据；完整波形不进入交付包、`manifest.json` 或 `SHA256SUMS`。
- `run/wave/` 保存由完整波形派生的关键窗口 VCD 与事件文本，随 deliver 交付；清单见 `run/wave/wave_manifest.json`。
- 关键窗口为所选信号的派生窗口，不声称通过二进制截断工具从完整 VCD 直接裁剪。

## 备注

- 自动核对与人工深度分析均使用 wavekit 0.8.3；完整波形按 `TOP.clock` posedge 采样。`h5_0` 深度追踪覆盖全部 2771 个采样周期，`h5_1/h5_2` 复核目标 trap 窗口（cycles `2128..3004` / `2128..3009`）。
- 本 issue 规范依据（Sv39x4 GPA 位 63:41 必须全 0 否则 guest-page fault）见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。
