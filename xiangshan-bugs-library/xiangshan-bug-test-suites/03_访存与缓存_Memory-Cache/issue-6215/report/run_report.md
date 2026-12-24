# #6215 带程序复现 · reproduced

核心bug:VS-mode 且 vsatp.MODE=Bare（onlyStage2）时，TLB.EffectiveVa 已按 PMLEN=16 计算出指针掩码地址，但 PTW 请求仍使用未掩码 raw vaddr，PageTableWalker 的 onlyStage2 路径将带标签的 raw VPN/GPA 直接送入 HPTW，使 Sv48x4 的根索引 GPA[49:39] 被标签位 49:48 污染为 0x600 并读取零 PTE，产生虚假的 load guest-page fault。

原始 difftest 判定：`reproduced`（`selfcheck_assertion`）

RTL 提交 `61c446f0be59c77e1954b8cef05ba2406f79b310` · Config `DefaultConfig`/`DefaultConfig` · EMU `matched` · `artifacts/emulator/emu-61c446f0be59c77e1954b8cef05ba2406f79b310-DefaultConfig`
参考模型：`selfcheck (--no-diff)`

候选程序 2 个 · 实际运行 2 次
- `vs-onlys2-pm16-tag` 反汇编：`case/programs/disasm/vs-onlys2-pm16-tag.disasm`
- `vs-onlys2-pm16-untagged` 反汇编：`case/programs/disasm/vs-onlys2-pm16-untagged.disasm`

## 触发条件合取式

(EMU 为 RTL 提交 61c446f0be59c77e1954b8cef05ba2406f79b310 的 DefaultConfig 1 核 VCD trace 构建)
∧ (PMP 允许全部访问（pmpaddr0=0x3fffffff、pmpcfg0=0x1f）)
∧ (G-stage 根页表 g_root=0x80008000 按 16 KiB 对齐且 g_root[0]=0x20003001 指向 g_l2=0x8000c000)
∧ (G-stage 页表项 g_l2[2]=0x200000df 将 0x80000000..0xbfffffff 恒等映射为 1 GiB 页)
∧ (henvcfg.PMM 置为 PMLEN16（henvcfg=0x300000000，bits 33:32=0b11）)
∧ (vsatp=Bare（vsatp=0，仅启用 G-stage 翻译）)
∧ (hgatp 配置为 Sv48x4（hgatp.MODE=9，hgatp=0x9000000000080008）)
∧ (mstatus.MPV=1 且 mstatus.MPP=S，mret 进入 VS-mode)
∧ (VS-mode 下未加标签地址 0x80004060 的校验 load 可经 G-stage 恒等映射读回 0x1122334455667788)
∧ (程序在 0x80000164 执行 ld t2,0(a0))
∧ (a0=0x0003000080004060（带标签的 &cell，PMLEN16 掩码后有效地址为 0x80004060）)

完整规则：
(EMU 为 RTL 提交 61c446f0be59c77e1954b8cef05ba2406f79b310 的 DefaultConfig 1 核 VCD trace 构建) ∧ (PMP 允许全部访问（pmpaddr0=0x3fffffff、pmpcfg0=0x1f）) ∧ (G-stage 根页表 g_root=0x80008000 按 16 KiB 对齐且 g_root[0]=0x20003001 指向 g_l2=0x8000c000) ∧ (G-stage 页表项 g_l2[2]=0x200000df 将 0x80000000..0xbfffffff 恒等映射为 1 GiB 页) ∧ (henvcfg.PMM 置为 PMLEN16（henvcfg=0x300000000，bits 33:32=0b11）) ∧ (vsatp=Bare（vsatp=0，仅启用 G-stage 翻译）) ∧ (hgatp 配置为 Sv48x4（hgatp.MODE=9，hgatp=0x9000000000080008）) ∧ (mstatus.MPV=1 且 mstatus.MPP=S，mret 进入 VS-mode) ∧ (VS-mode 下未加标签地址 0x80004060 的校验 load 可经 G-stage 恒等映射读回 0x1122334455667788) ∧ (程序在 0x80000164 执行 ld t2,0(a0)) ∧ (a0=0x0003000080004060（带标签的 &cell，PMLEN16 掩码后有效地址为 0x80004060）) ⇒ 掩码后的 guest-physical address 为 0x0000000080004060（高 16 位标签清零），Sv48x4 root index VPN[3]=GPA[49:39]=0 选中 g_root[0]=0x20003001，经 g_l2[2]=0x200000df 的 1 GiB 叶 PTE 恒等映射后 load 读回 0x1122334455667788，不产生 guest-page fault，最终到达 spec_passed 0x80000200

## 运行结果

两次运行均使用精确匹配 commit 61c446f0be59c77e1954b8cef05ba2406f79b310 的 DefaultConfig 1 核、16 线程、VCD trace-enabled EMU（SHA256 `86ff2bc7a38aebcd6030a80126a3a4c7f2162f519549fac20deb98d65b6236d5`），命令位于 `case/issue.json:configuration`，各运行目录为 `run/runs/<run-id>/`。参考模型为程序自检（`--no-diff`），无 difftest 比较；自检结果由程序 marker PC、`HIT GOOD TRAP` 日志与波形中的 ROB 提交 PC / trap CSR 交叉确认。

- `vs-onlys2-pm16-tag.bin`（kind `built`，origin `constructed/issue-6215 main reproducer`）× `selfcheck` → `good_trap`（退出码 0，持续 31.412 秒）
  - 日志：`run/runs/vs-onlys2-pm16-tag-selfcheck/emu.log` 显示 `Core 0: HIT GOOD TRAP at pc = 0x80000300`，`instrCnt=110, cycleCnt=8885`。
  - 架构行为：VS-mode 在 `0x80000164` 执行 `ld t2,0(a0)`（`a0=0x0003000080004060`）时产生 load guest-page fault，`mcause=0x15`（21）、`mepc=0x80000164`、`mtval=0x80004060`；trap handler 判定 `mcause=21` 且 `mepc` 等于 `test_load` 后到达 `bug_triggered` marker `0x80000300`。
  - 运行记录：`run/runs/vs-onlys2-pm16-tag-selfcheck/result.json`；完整波形记录为 `run/wave_full/vs-onlys2-pm16-tag-selfcheck.vcd`（1753360231 字节，SHA256 `b77795aaf753f05bb5bbb1cb97cdc5afde88f1df6ac1a966f11ac5f84f4b2ee2`，分析后已清理并保留元数据）。
- `vs-onlys2-pm16-untagged.bin`（kind `built`，origin `constructed/issue-6215 control`）× `selfcheck` → `good_trap`（退出码 0，持续 28.391 秒）
  - 日志：`run/runs/vs-onlys2-pm16-untagged-selfcheck/emu.log` 显示 `Core 0: HIT GOOD TRAP at pc = 0x80000200`，`instrCnt=105, cycleCnt=8831`。
  - 架构行为：相同 henvcfg/vsatp/hgatp/G-stage 配置下执行未加标签 load `0x80000128: ld t0,0(a0)`（`a0=0x80004060`）读回 `0x1122334455667788`，随后 VS-mode `ecall`（`mcause=0xa`、`mepc=0x80000160`）由 trap handler 判定合法并到达 `spec_passed` marker `0x80000200`。
  - 运行记录：`run/runs/vs-onlys2-pm16-untagged-selfcheck/result.json`；完整波形记录为 `run/wave_full/vs-onlys2-pm16-untagged-selfcheck.vcd`（1744077963 字节，SHA256 `2b765a1497ab2e29e40d9d5838c661ffe0dc51a983230c9064ff0109c1d81484`，分析后已清理并保留元数据）。

## RTL 分析与最小复现

### Issue 与 RTL 根因（提交 61c446f0be59c77e1954b8cef05ba2406f79b310）

Issue #6215 指出在 `vsatp=Bare`（`onlyStage2`）+ `hgatp=Sv48x4` 下，PMLEN=16 指针掩码未作用于 G-stage 翻译输入。基于该精确 RTL 提交的源码核对如下：

- `src/main/scala/xiangshan/cache/mmu/TLB.scala:73,79,150,164-180`：TLB 有 `EffectiveVa` 与 `req_out(i).fullva := EffectiveVa(i)`；PMM 选择在 VS-mode 加载（virt=1、premode=S）时使用 `csr.pmm.henvcfg`（`src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:1472` 驱动 `io.tlb.pmm.henvcfg`）。`:95-105` 在 `vsatp.mode===0` 时标记 `s2xlate=onlyStage2`。
- `src/main/scala/xiangshan/cache/mmu/TLB.scala:182-198`：`EffectiveVa` 在 `onlyStage2` + `vsatp=Bare` + PMLEN16 时使用 `ZeroExt(req_in(i).bits.fullva(47,0), XLEN)` 得到掩码地址 `0x80004060`；`:200-212` 的 `pf48`/`pf39`/`gpf48` 基于 `EffectiveVa` 高位计算，`onlyStage2+Svf48x4` 的 `pregpf` 取 `gpf48`，因此标签位 49:48 不在其高位检查范围。
- `src/main/scala/xiangshan/cache/mmu/TLB.scala:551`：`io.ptw.req(idx).bits.vpn := get_pn(req_out(idx).vaddr)` 取的是未掩码的 raw vaddr；TLB lookup `:240` 也使用 raw `req_in.vaddr`。因此送出的 VPN 为 `0x3000080004` 而非掩码后的 `0x80004`。
- `src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala:365,373-383`：onlyStage2 分支中 `full_gvpn_reg := io.req.bits.req_info.vpn`（`:374`），`onlys2_gpaddr = Cat(io.req.bits.req_info.vpn, 0.U(offLen.W))`（`:375`），`check_gpa_high_fail` 仅在 `hgatp.mode===Sv39x4` 时检查（`:376`），Sv48x4 恒为 `false`；allStage 分支（`:384-394`）本场景不走。
- `src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala:1187-1304`：`HPTW` 使用 `hgatp`（`:1189`）、mode（`:1193`）、`level` 初始为 3（`:1199`）、`gpaddr`（`:1201`），`vpn = gpaddr(GPAddrBits-1, offLen)`（`:1203`），`pg_base := MakeGPAddr(hgatp.ppn, getGVpnn(vpn, 3.U, mode=Sv48))`（`:1224`），`pageFault = pte.isGpf(level, mpbmte) || (!pte.isLeaf() && level === 0.U)`（`:1250`），响应 `resp.gpf = pageFault && !accessFault`（`:1266-1279`）。`pte` 组合逻辑取自 `io.mem.resp.bits`（`:1213`），即使 `resp_valid=0` 也可能保留旧 PTE，因此只有 `resp_valid=1` 时的 `pageFault`/`gpf` 才是有效响应。
- `src/main/scala/xiangshan/cache/mmu/MMUConst.scala:326,331-351`：`getGVpnn`（`:344-350`）在 level 3 取 `vpn(vpnnLen*4+1, vpnnLen*3)`，即 Sv48x4 的 `GPA[49:39]`。标签位 49:48=`0b11` 使根索引变为 `0x600`，HPTW 读取 `g_root 0x80008000 + 0x600*8 = 0x8000b000` 的全零 PTE。
- `src/main/scala/xiangshan/cache/mmu/MMUBundle.scala:746-752,784-804`：全零 PTE 因 `!perm.v` 使 `isGpf` 为真，产生 guest-page fault；`pageFault && !accessFault` 经 HPTW→PTW→TLB 返回，最终形成 `mcause=0x15`。
- 上游修复 `b917418ef3892430151f08071d68787fbedacf0a`（PR #7140，2026-12-08，提交说明包含 `Fixes #6215`）新增 `PointerMasking.clearTag16`、`MaskedVaddr`、`pmTag16`，并将指针掩码后的地址用于翻译路径、split-fault tval 与 segment triggers，佐证上述根因。

### 最小复现程序构造与重建

Issue 输入未提供可执行 POC（`source/program-01.txt` 仅为问题引用的 RTL 片段），因此构造两个独立自检程序（`MARCH=rv64im_zicsr_zifencei_h`、`MABI=lp64`，链接脚本 `case/programs/src/link.ld`，基址 `0x80000000`，`.data` 按 0x1000 对齐）：

| 程序 | 作用 | 关键路径与地址 | 四件套 SHA256（bin / elf / disasm / src） |
|---|---|---|---|
| `vs-onlys2-pm16-tag` | 主复现 | `0x8000001c..2c` 设置 PMP 全允许；`0x8000003c..70` 建立 `g_root=0x80008000`（`g_root[0]=0x20003001`→`g_l2=0x8000c000`）与 `g_l2[2]=0x200000df`（1 GiB identity leaf）; `0x800000a4..a8` 写/回读 `henvcfg=0x300000000`; `0x800000b4` 写 `vsatp=0`; `0x800000dc` 写 `hgatp=0x9000000000080008`; `0x800000ec` `hfence.gvma`; `0x800000f0..11c` 设置 `mstatus=0x8000000800`（MPV=1、MPP=S）并 `mret` 到 VS-mode `0x80000120`; `0x80000128` 未加标签 sanity load；`0x80000150..160` 构造 `a0=0x0003000080004060`；`0x80000164 ld t2,0(a0)` 目标 load；trap handler `0x800001a8`，marker `0x80000200/0x80000300/0x80000400` | bin `c2dc8ad955618c7affe17c799d138fce721dab1ea5401fe6b9e0ca5e27048372`；elf `05bca7acd25ccbacaadb4db06794ecca117e4982eb28f35ca77b284ad82d4a99`；disasm `c9f4b8aa276d902c56ffc8bd1cddd2963dc90a1b1c8ea4e934d775a424741f4f`；src `255e0b70f63a938bcde729451a7daa08dba264da9110bcd6b06444e9a617f7d3` |
| `vs-onlys2-pm16-untagged` | 对照/证伪 | 相同 M-mode/G-stage/PMM/Sv48x4 配置与 VS-mode 进入；仅执行未加标签 `0x80000128 ld t0,0(a0)`（`a0=0x80004060`），比较 `0x1122334455667788` 后 `0x80000160 ecall`（`a7=1`）；trap handler `0x8000016c`，marker `0x80000128/0x80000160/0x80000200/0x80000300/0x80000400` | bin `e21e44cf34aab2a154dbf393ac57e4aff819ecacc5547f9aa7883dcd15ac39ed`；elf `6c617e15f9affae4f3f378a5fd9233804f0479f57d123ae715bfa6055a4673d2`；disasm `bc453d23505698387b17b60efb144f4cb1676e4748d656fca365aace3ba3912d`；src `2b31ad6b06ad5af270d21888c3c7ac6d53d93ffa34206b4cf4f67ff86b54c650` |

- 编译/链接命令：`case/programs/src/build.sh <output-dir>`，脚本循环两个 stem，使用 `riscv64-unknown-elf-as`（`MARCH=rv64im_zicsr_zifencei_h`、`MABI=lp64`）、`riscv64-unknown-elf-ld -m elf64lriscv -n --strip-all -T link.ld`、`objcopy -O binary`、`objdump -d`；完整参数见 `case/programs/src/build.sh`。
- 重建验证：在独立输出目录重新执行 `build.sh`，生成的两个 `.bin`、`.elf`、`.disasm` 与包内文件逐字节一致（`cmp -s` 为 true；bin/elf/disasm SHA256 均与上表一致）。由于原始 issue 未提供 ELF，两程序的 ELF 均标记为 `elf_kind: "reconstructed"`，记录 `elf_origin`、note/warnings 与 rebuild 元数据，未宣称与不可得的原始 ELF 匹配。
- 程序行为关键地址核对见 `case/programs/disasm/vs-onlys2-pm16-tag.disasm`（`80000164: 00053383 ld t2,0(a0)`）与 `case/programs/disasm/vs-onlys2-pm16-untagged.disasm`（`80000128: 00053283 ld t0,0(a0)`）；完整地址映射见 `case/programs/programs.json:key_addresses`。

## 波形分析与证据

- 分析工具：wavekit 0.8.3；采样时钟 `TOP.clock`，`posedge` 采样；全部使用显式完整层级信号名（92 项），未使用 `TOP.**`。
- 波形采集：每次运行均使用 trace-enabled EMU 并生成完整波形于 `run/wave_full/`；分析/报告完成后已清理，`run/result.json`、`run/runs/*/result.json`、`run/wave/wave_manifest.json` 与 `report/wave_analysis.json` 中保留路径、字节数、SHA256、`complete` 及 `purged`/`purged_at`/`purge_reason` 元数据。
- 交付窗口：`run/wave/vs-onlys2-pm16-tag-selfcheck_window.vcd`、`run/wave/vs-onlys2-pm16-untagged-selfcheck_window.vcd`、`run/wave/text/` 事件摘录以及 `run/wave/wave_manifest.json`。
- 一致性判定：`bug_consistency.verdict = consistent`，`confidence = high`，`status = pass`；详见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。
- 关键波形因果链（tag 主程序）：
  1. cycles 8700–8886：`tlb_csr_pmm_henvcfg=3`、`tlb_pmm=3`、`tlb_csr_vsatp_mode=0`、`tlb_csr_hgatp_mode=9`、`tlb_csr_hgatp_ppn=0x80008`、`tlb_reqin_s2xlate=2`（onlyStage2），`hcsr_hgatp=0x9000000000080008`、`hcsr_hstatus=0x200000000`。
  2. cycles 8799–8870：`io_requestor_2_req_bits_fullva=0x0003000080004060`；从 cycle 8806 起 `req_out_1_fullva=0x80004060`（掩码后地址），证明 `EffectiveVa` 与送 PTW 的 raw vaddr 发生分歧。cycle 8808 PTW 接受 `io_req_valid=1, ready=1, vpn=0x3000080004, source=1, s2xlate=2, onlyS2xlate=1`。
  3. cycle 8809：`full_gvpn=full_gvpn_reg=0x3000080004`、`gpaddr=0x0003000080004000`、`check_gpa_high_fail=0`、`first_gvpn_check_fail=0`、`io_hptw_req_valid=1`、`io_hptw_req_bits_gvpn=0x3000080004`。
  4. cycles 8812–8814：HPTW 接受请求，`level=3`、`gpaddr=0x0003000080004000`、`io_mem_req_bits_addr=0x8000b000`（根索引 `GPA[49:39]=0x600`），随后 `io_mem_req_valid=1`。
  5. cycle 8865 `io_mem_resp_valid=1`；cycle 8866 `io_mem_resp_bits=0x0`、`resp_valid=1`、`io_resp_bits_resp_gpf=1`、`io_resp_bits_resp_entry_ppn=0x0`、`finish=1`、`pageFault=1`。cycles 8813–8865 的组合 `pageFault=1`/`resp_gpf=1` 出现在 `resp_valid=0` 期间，是旧 PTE 组合逻辑的非有效状态，不作为有效响应证据。
  6. cycles 8866–8869：PTW `io_hptw_resp_valid=1, io_hptw_resp_bits_h_resp_gpf=1` → cycle 8867 PTW `io_resp_valid=1, io_resp_bits_h_resp_gpf=1` → cycle 8869 TLB `io_ptw_resp_valid=1, io_ptw_resp_bits_s2_gpf=1, s2xlate=2`。
  7. cycle 8884：`mcause=0x15`、`mepc=0x80000164`、`mtval=0x80004060`、`mtval2=0x20001018`、`mstatus=0x4ca00000800`、`mtvec=0x800001a8`、`privilegeMode=0x3`；ROB commit 在 cycles 8812–8820 观察到 `0x80000164`。cycle 8887 `tlb_pmm` 3→0、`tlb_reqin_s2xlate` 2→0。日志到达 `bug_triggered` `0x80000300`。
- 对照证据（untagged）：cycle 8798 PTW `vpn=0x80004, source=1, s2xlate=2`；cycle 8803 `io_requestor_1_req_valid=1, fullva=0x80004060`；cycle 8804 `io_requestor_1_resp_valid=1, gpaddr=0x80004060, excp_0_gpf_ld=0`；cycle 8826 合法 VS-mode ecall `mcause=0xa, mepc=0x80000160, mstatus=0x48a00000800, mtvec=0x8000016c`；日志到达 `spec_passed` `0x80000200`。

## RISC-V 规范分析

- 已通过 `/xs-riscv-manual` 核验最新正式版：`The RISC-V Instruction Set Manual, Volume II: Privileged Architecture`，edition `v20260120`（`latest_verified`），来源 `https://docs.riscv.org/reference/isa/v20260120/`。
- 核心依据：
  - §15.5.4 Interaction with Pointer Masking（printed p177 / PDF p184）：`vsatp.MODE = Bare` 且在 VS/VU-mode 时，GPA 多出的 2 位可能受指针掩码影响，取决于 `hgatp.MODE` 与 `henvcfg.PMM`；原文明确列出 PMLEN=16 + `hgatp.MODE=sv48x4`。
  - §18.2.2 The “Ignore” Transformation（printed p196 / PDF p203）：对 guest-physical address 使用 Listing 2，`transformed_effective_address = {{PMLEN{0}}, effective_address[XLEN-PMLEN-1:0]}`，高 PMLEN 位清零。
  - §18.2.6 Memory Accesses Subject to Pointer Masking（printed p198 / PDF p205）：指针掩码适用于所有显式内存访问，包括 `LD`。
  - §15.5.1 / Figure 119（printed p175 / PDF p182）：Sv48x4 的 `VPN[3]=GPA[49:39]`，地址位 63:50 必须全 0；标签位 49:48 落入 VPN[3] 导致根索引错误。
- 结构化判定：`overall_verdict = violation`，`confidence = high`；详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## AI 语义复核

- 结论：`matches_issue`（置信度 high）
- 是否为真实 RTL bug：`true`（在精确 commit 的 RTL EMU 上实际执行构造程序并触发运行时 RTL 缺陷；非构建期、配置类、无效 issue、无程序或参考模型不匹配）
- Issue 期望：在 `vsatp=Bare`（onlyStage2）+ `hgatp=Sv48x4` + `henvcfg.PMM=PMLEN16` 下，指针掩码应作用于 G-stage 翻译输入，使带标签地址 `0x0003000080004060` 的 G-stage 翻译使用掩码后的 `0x80004060`，根索引 `VPN[3]=0`，load 成功返回 `0x1122334455667788`。
- 实际观察：RTL 的 TLB `EffectiveVa` 已算出掩码地址，但 PTW/HPTW 使用 raw VPN `0x3000080004` / GPA `0x0003000080004000`，Sv48x4 根索引为 `0x600`，读取 `0x8000b000` 零 PTE 并触发 guest-page fault（`mcause=21`、`mepc=0x80000164`）；trap handler 识别后到达 `bug_triggered` `0x80000300`。
- 理由：程序、RTL 源码行号、波形周期证据与规范要求一一对应；未加标签对照程序在完全相同的 G-stage/PMM/权限配置下成功读回数据并到达 `spec_passed`，证明问题由带标签地址在 onlyStage2 翻译路径未掩码导致。
- 替代解释及排除：
  - 配置/CSR 写入失败：排除。程序在 `0x800000a8`、`0x800000b8`、`0x800000e8` 回读校验 `henvcfg=0x300000000`、`vsatp=0`、`hgatp=0x9000000000080008`；波形显示 `tlb_csr_*` 与 `hcsr_*` 与配置一致，未走 unexpected_trap。
  - G-stage 页表或对齐错误：排除。`g_root=0x80008000` 16 KiB 对齐，`g_root[0]=0x20003001`、`g_l2[2]=0x200000df` 正确；对照程序经同一页表 `vpn=0x80004` 成功翻译并读回 `0x1122334455667788`。
  - 程序逻辑/编译错误：排除。反汇编确认目标指令与 trap handler 判定，clean rebuild 的 bin/elf/disasm 与包内逐字节一致；对照程序和主程序共享全部配置代码。
  - 参考模型/difftest 不匹配：排除。两次运行均为 `--no-diff` 自检，不依赖参考模型比较；结论来自 RTL EMU 的 marker PC、日志与波形 trap CSR。
  - 波形自动检查误报：已人工复核并排除。自动脚本曾把 issue 主程序预期套用到 untagged 对照运行（R2.C5/R2.C6 误报为 fail）；深度波形复核确认对照的合法 trap 是 cycle 8826 的 VS-mode ecall，目标 load `0x80000128` 正常完成，已修正为 pass，矛盾列表为空。
- 无 comments（`metadata.json has_comments=false`，GitHub API 抓取超时），未引入未经验证的评论信息。

## 结论

- 判定：`reproduced`；`reproduced=true`；`is_rtl_bug=true`；`deliver=true`。
- 复现结论：在 RTL 提交 `61c446f0be59c77e1954b8cef05ba2406f79b310` 的 DefaultConfig 1 核 trace-enabled EMU 上，constructed 自检程序稳定触发 onlyStage2 路径指针掩码未应用于 G-stage 翻译输入的运行时 RTL 缺陷；规范判定为 violation，波形分析一致性为 consistent。
- 已满足交付门禁：精确匹配 EMU、程序实际执行、完整波形采集并分析、隔离复跑与严格校验由收尾流程执行并记录于 `validation/reproduce.json` / `validation/integrity.json` / `validation/portability.json`。
- 产物与记录：`run/result.json`、`run/version.json`、`run/runs/*/emu.log`、`report/run_report.md`、`report/wave_analysis_report.md`、`report/spec_analysis_report.md`、`report/repro_lesson.md`。
- 交付说明见 `README.md`；结构化结果见 [result.json](../run/result.json)。
