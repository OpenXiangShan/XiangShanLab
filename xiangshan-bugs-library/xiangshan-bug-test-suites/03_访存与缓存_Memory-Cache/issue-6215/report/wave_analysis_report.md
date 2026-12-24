# #6215 波形分析 · PASS

## 结论摘要

- 波形分析状态：`pass`
- `bug_consistency.verdict`：`consistent`
- `bug_consistency.confidence`：`high`
- 一致性结论：两次运行的波形证据与 issue 描述、程序自检结果及 RTL 源码链条一致，未发现矛盾项。
- 核心发现：带标签 load 在 TLB 输入端为 `fullva=0x0003000080004060`，TLB 的 `EffectiveVa`/`req_out` 已计算为掩码后的 `0x80004060`，但送往 PTW 的 VPN 使用了未掩码 raw vaddr，得到 `vpn=0x3000080004`；PageTableWalker 在 `onlyStage2` 路径直接将 raw VPN 作为 G-stage VPN/GPA，且 `hgatp=Sv48x4` 不触发高位检查；HPTW 因而以 `GPA[49:39]=0x600` 读取 `0x8000b000`（g_root+0x600×8）处的全零 PTE，返回 `gpf=1`，经 PTW/TLB 形成虚假 load guest-page fault（`mcause=0x15`，`mepc=0x80000164`）。未加标签的对照程序使用 `vpn=0x80004`，G-stage 翻译成功，最终到达 `spec_passed`。

## 方法与覆盖范围

- 工具：`wavekit` 0.8.3；采样时钟 `TOP.clock`，采样沿 `posedge`；全部信号使用显式完整层级名，未使用 `TOP.**` 通配。
- 分析对象：两次运行均采集了完整 VCD 波形（位于 `run/wave_full/`），先由 `scripts/wave_analyze.py` 生成基础窗口、事件文本和自动一致性检查，再按 07-wavekit-instruction-trace.md 对 TLB/PTW/HPTW/CSR 深度信号做人工定向复核。
- 时间窗口：tag 主程序 `8662..8940` cycle（`17324..17880` 时间单位）；untagged 对照程序 `8637..8886` cycle（`17274..17772` 时间单位）。
- 已读取/覆盖的信号类别（共 92 项）：
  - ROB commit PC（8 个 lane）、`TOP.clock`、UART 输出信号；
  - CSR/hCSR：`mcause`、`mepc`、`mtval`、`mtval2`、`mstatus`、`mtvec`、`privilegeMode`、`hgatp`、`vsatp`、`hstatus`、`vsstatus` 等；
  - DTLB 请求端与输出端：`io_requestor_2_req_valid`、`io_requestor_2_req_bits_fullva`、`req_out_1_fullva`、`io_csr_pmm_henvcfg`、`io_csr_vsatp_mode`、`io_csr_hgatp_mode`、`io_csr_hgatp_ppn`、`req_in_s2xlate_2` 等；
  - PTW：`io_req_valid/ready`、`io_req_bits_req_info_vpn/source/s2xlate`、`onlyS2xlate`、`full_gvpn`、`full_gvpn_reg`、`gpaddr`、`check_gpa_high_fail`、`first_gvpn_check_fail`、`io_hptw_req_*`、`io_hptw_resp_*`、`io_resp_*`；
  - HPTW：`io_req_valid/ready/gvpn`、`gpaddr`、`level`、`io_mem_req_valid/addr`、`io_mem_resp_valid/bits`、`pageFault`、`resp_valid`、`io_resp_bits_resp_gpf`、`io_resp_bits_resp_entry_ppn`、`finish`。
- 未覆盖/未证实项：未穷尽所有流水线内部状态（例如完整 store 路径、全部微架构队列）；UART 信号未产生可解析 RESULT 行，R1.C7/R2.C7 记为 `unknown`，自检结论由 marker PC、ROB 提交 PC 与 trap CSR 交叉确认；未在 FPGA、其他仿真器或其他 RTL 提交上验证；窗口 VCD 是 wavekit 派生信号窗口，不是完整文件的二进制截断。

## Tag 主程序（vs-onlys2-pm16-tag-selfcheck）关键波形证据

1. **CSR 配置生效**（cycles 8700–8886）：`tlb_csr_pmm_henvcfg=3`（PMLEN16）、`tlb_csr_vsatp_mode=0`（Bare）、`tlb_csr_hgatp_mode=9`（Sv48x4）、`tlb_csr_hgatp_ppn=0x80008`，`hcsr_hgatp=0x9000000000080008`、`hcsr_vsatp=0`、`hcsr_hstatus=0x200000000`；TLB 的 `tlb_pmm=3`、`tlb_reqin_s2xlate=2`（onlyStage2）。trap 后 cycle 8887 `tlb_pmm` 由 3 变为 0、`tlb_reqin_s2xlate` 由 2 变为 0。
2. **带标签请求与掩码分歧**：cycle 8799–8870 `io_requestor_2_req_bits_fullva=0x0003000080004060`，而 `req_out_1_fullva` 从 cycle 8806 起为 `0x80004060`（掩码后有效地址）；即 TLB 内部 `EffectiveVa` 已掩码，但送到 PTW 的 VPN 取自 raw vaddr。
3. **PTW 接受未掩码 VPN**：cycle 8808 `ptw.io_req_valid=1`、`io_req_ready=1`，`io_req_bits_req_info_vpn=0x3000080004`、`source=1`、`s2xlate=2`、`onlyS2xlate=1`。cycle 8809 `full_gvpn_reg=0x3000080004`、`full_gvpn=0x3000080004`、`gpaddr=0x3000080004000`、`check_gpa_high_fail=0`、`first_gvpn_check_fail=0`、`io_hptw_req_valid=1`、`io_hptw_req_bits_gvpn=0x3000080004`。
4. **HPTW 以被标签污染的根索引访问页表**：cycle 8812 `hptw.io_req_valid=1`、`gvpn=0x3000080004`；cycle 8813 `level=3`、`gpaddr=0x3000080004000`、`io_mem_req_bits_addr=0x8000b000`（Sv48x4 根索引 `GPA[49:39]=0x600`，`g_root 0x80008000 + 0x600×8 = 0x8000b000`）；cycle 8814 `io_mem_req_valid=1`。
5. **零 PTE 返回有效 gpf**：cycle 8865 `io_mem_resp_valid=1`；cycle 8866 `io_mem_resp_bits=0x0`、`resp_valid=1`、`io_resp_bits_resp_gpf=1`、`io_resp_bits_resp_entry_ppn=0x0`、`finish=1`、`pageFault=1`。cycles 8813–8865 的组合 `pageFault=1`/`resp_gpf=1` 早于有效响应，系 `pte` 组合逻辑尚未更新时的非有效状态（`resp_valid=0`），不能当作有效响应；有效响应以 cycle 8866 为准。
6. **PTW 与 TLB 传递故障**：cycle 8866 `ptw.io_hptw_resp_valid=1`、`io_hptw_resp_bits_h_resp_gpf=1`；cycle 8867 `ptw.io_resp_valid=1`、`io_resp_bits_h_resp_gpf=1`；cycle 8869 `tlb.io_ptw_resp_valid=1`、`io_ptw_resp_bits_s2_gpf=1`、响应 `s2xlate=2`。
7. **架构异常与自检标记**：cycle 8884 `mcause=0x15`（21，load guest-page fault）、`mepc=0x80000164`、`mtval=0x80004060`、`mtval2=0x20001018`、`mstatus=0x4ca00000800`、`mtvec=0x800001a8`、`privilegeMode=0x3`、`hgatp=0x9000000000080008`、`hstatus=0x200000000`。ROB commit 接口在 cycles 8812–8820 出现目标 PC `0x80000164`，与反汇编 `00053383 ld t2,0(a0)` 对应。日志 `run/runs/vs-onlys2-pm16-tag-selfcheck/emu.log` 显示 `Core 0: HIT GOOD TRAP at pc = 0x80000300`（`instrCnt=110, cycleCnt=8885`），即 `bug_triggered` marker。

## Untagged 对照程序（vs-onlys2-pm16-untagged-selfcheck）关键波形证据

1. 该程序执行相同的 PMP/G-stage/henvcfg/vsatp/hgatp/mstatus 配置，仅执行未加标签 load（a0=0x80004060）并 ecall。
2. cycle 8798 `ptw.io_req_bits_req_info_vpn=0x80004`、`source=1`、`s2xlate=2`（onlyStage2）；未出现 `0x3000080004` raw VPN。
3. cycle 8803 `io_requestor_1_req_valid=1`、`fullva=0x80004060`；cycle 8804 `io_requestor_1_resp_valid=1`、`gpaddr=0x80004060`、`excp_0_gpf_ld=0`，说明 G-stage 恒等映射翻译成功。
4. cycle 8826 合法 VS-mode ecall trap：`mcause=0xa`、`mepc=0x80000160`、`mstatus=0x48a00000800`、`mtvec=0x8000016c`、`privilegeMode=0x3`；`run/runs/vs-onlys2-pm16-untagged-selfcheck/emu.log` 显示 `Core 0: HIT GOOD TRAP at pc = 0x80000200`（`instrCnt=105, cycleCnt=8831`），即 `spec_passed` marker。

## Bug 一致性检查（C1–C7）

| 检查项 | 结果 | 说明 |
|---|---|---|
| R1.C1/R2.C1 reproduced_and_rtl_bug | pass | 两个 run 均满足 reproduced=true 且 is_rtl_bug=true，触发强制波形分析 |
| R1.C2/R2.C2 target_pc_resolved | pass | tag 目标 PC `0x80000164`、control 目标 PC `0x80000128` 均由 CLI `--target-pc` 指定并解析 |
| R1.C3/R2.C3 target_pc_in_disasm | pass | tag `0x80000164: 00053383 ld t2,0(a0)`；control `0x80000128: 00053283 ld t0,0(a0)` |
| R1.C4/R2.C4 target_pc_in_waveform | pass | tag ROB commit PC 在 9 个事件（cycles 8812–8820）观察到 `0x80000164`；control 在 16 个事件（cycles 8787–8798 等）观察到 `0x80000128` |
| R1.C5 trap_mepc_matches_target | pass | cycle 8884 `mcause=0x15`、`mepc=0x80000164`，与 tag 目标 load 一致 |
| R1.C6 reported_actual_matches_waveform | pass | issue/日志报告的 tag 实际行为（load guest-page fault，mcause=21，mepc=0x80000164）与波形 cycle 8884 一致 |
| R2.C5 trap_mepc_matches_target | pass | control 合法 trap 为 VS ecall（cycle 8826 `mcause=0xa`、`mepc=0x80000160`），不是目标 load PC `0x80000128`；0x80000128 正常执行 |
| R2.C6 reported_actual_matches_waveform | pass | control 日志到达 `spec_passed` 0x80000200，波形 cycle 8826 VS ecall 与返回 M-mode 一致；issue 的 mcause=21/mepc=0x80000164 属于 tag 主程序，已在 R1.C5/R1.C6 独立核对 |
| R1.C7/R2.C7 uart_matches_run_result | unknown | UART 信号无输出；selfcheck 程序不使用 UART，以 marker PC 与日志 `HIT GOOD TRAP` 交叉确认 |

自动脚本初版将 issue 主程序的 `failing_pc=0x80000164`/期望 `mcause=0x15` 套用到 untagged 对照运行，误报 R2.C5/R2.C6 为 fail；深度复核确认 control 的目标 load `0x80000128` 正常完成、合法 trap 是 cycle 8826 的 VS ecall，已将两项修正为 pass，清空矛盾列表，结论更新为 `consistent`/`high`。

## RTL 源码对应（RTL 提交 61c446f0be59c77e1954b8cef05ba2406f79b310）

- `src/main/scala/xiangshan/cache/mmu/TLB.scala:73,79,95-105,150,164-212,551`：`EffectiveVa` 在 onlyStage2 + vsatp=Bare 下对 PMLEN16 使用 `ZeroExt(req_in(i).bits.fullva(47,0), XLEN)`，`req_out(i).fullva := EffectiveVa(i)`；但 `:551` `io.ptw.req(idx).bits.vpn := get_pn(req_out(idx).vaddr)` 使用原始未掩码 vaddr。
- `src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala:365,373-394,1187-1304`：`onlyStage2` 路径 `:374` `full_gvpn_reg := io.req.bits.req_info.vpn`、`:375` `onlys2_gpaddr = Cat(io.req.bits.req_info.vpn, 0.U(offLen.W))`、`:376` `check_gpa_high_fail` 仅对 `hgatp.mode === Sv39x4` 生效，Sv48x4 恒为 false；HPTW `:1199-1225` 用 `gpa(GPAddrBits-1,offLen)` 及 `getGVpnn(vpn, 3.U, mode=Sv48)` 形成根索引，`:1250` `pageFault`、`:1266-1279` `resp.gpf`。
- `src/main/scala/xiangshan/cache/mmu/MMUConst.scala:326,331-351`：`getGVpnn` 对 level 3 取 `vpn(vpnnLen*4+1, vpnnLen*3)` = `GPA[49:39]`；`GPA[49:39]=0x600` 使根索引偏离 0。
- `src/main/scala/xiangshan/cache/mmu/MMUBundle.scala:784-804`：全零 PTE 的 `!perm.v` 使 `isGpf` 为真，HPTW 产生 guest-page fault。
- 上游修复 `b917418ef3892430151f08071d68787fbedacf0a`（PR #7140）引入 `PointerMasking.clearTag16`、`MaskedVaddr`、`pmTag16`，使翻译使用掩码后的地址，并在修复说明中列出 `Fixes #6215`。

## 完整波形与交付窗口

完整波形采集于 `run/wave_full/`：tag `vs-onlys2-pm16-tag-selfcheck.vcd`（1753360231 字节，SHA256 `b77795aaf753f05bb5bbb1cb97cdc5afde88f1df6ac1a966f11ac5f84f4b2ee2`）；untagged `vs-onlys2-pm16-untagged-selfcheck.vcd`（1744077963 字节，SHA256 `2b765a1497ab2e29e40d9d5838c661ffe0dc51a983230c9064ff0109c1d81484`）。分析/报告完成后清理 `run/wave_full/`，仅保留路径、字节数、SHA256、`complete` 与 `purged`/`purged_at`/`purge_reason` 元数据，不随交付包分发。交付的派生关键窗口位于 `run/wave/`：`vs-onlys2-pm16-tag-selfcheck_window.vcd` 与 `vs-onlys2-pm16-untagged-selfcheck_window.vcd`，并附 `run/wave/wave_manifest.json`。窗口 VCD 是 wavekit 从完整波形选取信号的派生结果，不是完整文件的二进制截断。

## 备注

- 本次波形分析使用 `wavekit` 0.8.3，报告与 `report/wave_analysis.json` 的结论同为 `consistent`/`high`，状态为 `pass`。
- 所有报告中的路径均为包内相对路径；完整波形清理后，`run/result.json`、`run/runs/*/result.json`、`run/wave/wave_manifest.json` 与 `report/wave_analysis.json` 中的 full 记录保留完整元数据并标记 `purged=true`。
