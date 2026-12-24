# #7252 带程序复现 · reproduced

核心bug:LoadUnit 的 mcontrol6 load 地址触发比较无条件使用 TLB 最近一次请求遗留的 `resp.triggerVa`，而 fast replay 路径（`s0_tlb_valid=0`）不重新请求 TLB；victim_ld（pc=0x800000a4，VA=0x80090000）因 dcache bank conflict 重放时复用了更年轻 load 的 triggerVa=0x80091000，被误判命中地址比较并提交 Breakpoint（mepc=0x800000a4、mtval=0x80090000），破坏 mcontrol6 地址匹配及 xepc/tval 语义。

原始 difftest 判定：`reproduced`（`mcontrol6_spurious_victim_ld-nemu` 的 NEMU difftest 报告 mcause=3/mepc=0x800000a4/mtval=0x80090000；`mcontrol6_spurious_victim_ld-nodiff` 进入 fail_victim_spurious 路径并在 pc=0x800000f8 结束）

RTL 提交 `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` · Config `DefaultConfig`/`DefaultConfig` · EMU `matched` · `artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-DefaultConfig-c1-tvcd-th16`
参考模型：nemu `75ef4aed42da43fe6da78e020398c072d3e4a3c5`（`artifacts/references/ready-nemu.so`，provenance_verified=true，commit_verified=false）

候选程序 2 个 · 实际运行 4 次
- `case/programs/bin/mcontrol6_spurious_victim_ld.bin` 反汇编：`case/programs/disasm/mcontrol6_spurious_victim_ld.disasm`
- `case/programs/bin/ctrl_no_trigger_match.bin` 反汇编：`case/programs/disasm/ctrl_no_trigger_match.disasm`

## 运行结果

- `mcontrol6_spurious_victim_ld.bin`（built，issue `case/attachments/issue-7252/source/program-03.S`）× nemu → `diff_mismatch`（退出码 1，instrCnt 47，cycleCnt 8535）
  - `run/runs/mcontrol6_spurious_victim_ld-nemu/emu.log` L60：`exception pc 00000000800000a4 inst 0007b303 cause 0000000000000003 <--`
  - `mstatus` different at pc=0x1afbc756c591b：right=0x0000000a0000000a，wrong=0x0000040a00001882
  - `mepc` different at pc=0x1afbc756c591b：right=0x0000000000000000，wrong=0x00000000800000a4
  - `mtval` different at pc=0x1afbc756c591b：right=0x0000000000000000，wrong=0x0000000080090000
  - `mcause` different at pc=0x1afbc756c591b：right=0x0000000000000000，wrong=0x0000000000000003
  - L188：`Core 0: ABORT at pc = 0x1afbc756c591b`
- `mcontrol6_spurious_victim_ld.bin`（built，同上）× selfcheck（`--no-diff`）→ `good_trap`（退出码 0，instrCnt 56，cycleCnt 8581）
  - `run/runs/mcontrol6_spurious_victim_ld-nodiff/emu.log` L29898：`Core 0: HIT GOOD TRAP at pc = 0x800000f8`
  - 0x800000f8 是程序自检的 `fail_victim_spurious+4` 路径，说明 RTL 在 `victim_ld` 处提前触发并进入失败分支；预期通过路径为 `pass_expected`（0x800000fc → 0x80000100）。
- `ctrl_no_trigger_match.bin`（built，由 issue program-03.S 单点改动 `a6=0x80092000` 派生）× nemu → `good_trap`（退出码 0，instrCnt 53，cycleCnt 8582，diffs 为空）
  - `run/runs/ctrl_no_trigger_match-nemu/emu.log` L29900：`Core 0: HIT GOOD TRAP at pc = 0x800000bc`
- `ctrl_no_trigger_match.bin`（built，同上）× selfcheck（`--no-diff`）→ `good_trap`（退出码 0，instrCnt 53，cycleCnt 8582，diffs 为空）
  - `run/runs/ctrl_no_trigger_match-nodiff/emu.log` L29898：`Core 0: HIT GOOD TRAP at pc = 0x800000bc`

## RTL 分析与最小复现

- 触发条件（合取）：M-mode、`satp=0`、可缓存 RAM；mcontrol6 slot0 `tdata1=0x6000000000000059`（`match=EQ`、`load=1`、`m/s/u=1`、`action=0`）、`tdata2=0x80091000`；先执行访问非匹配地址 0x80090000 的 `victim_ld`，紧随其后执行访问匹配地址 0x80091000 的 `younger_ld`。`victim_ld` 在 S2 遇到 dcache bank conflict（`s2_bank_conflict=1`）而走 fast replay，是复用陈旧 `triggerVa` 的微架构触发条件。
- issue RTL commit f2145ad6dd8cd2568711123c28ea5859ef1a60f6 源码证据：
  - `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:361-369`：`s0_tlb_valid` 排除 `fast_rep_idx`，注释明确 “if is hardware prefetch or fast replay, don't send valid to tlb”。
  - `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1160`：`loadTrigger.io.fromLoadStore.vaddr := Mux(s1_in.isFrmMisAlignBuf, s1_in.vaddr, io.tlb.resp.bits.triggerVa)`，非 misalign 路径无条件使用 TLB 的 `triggerVa`，未检查该响应是否有效/属于当前 S1 load。
  - `src/main/scala/xiangshan/cache/mmu/TLB.scala:263`：`resp(i).bits.triggerVa := RegEnable(EffectiveVa(i), req(i).valid)`，`triggerVa` 随最近一次 TLB 请求更新，与 S1 指令进度无关。
  - `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1165-1169`：由 `s1_trigger_action`/`s1_trigger_breakpoint` 驱动 `s1_out.uop.exceptionVec(breakPoint)`。
- 波形因果链（`report/wave_analysis.json`，TOP.clock posedge）：
  - cycle 8571：更年轻 load（pc=0x800000b0，VA=0x80091000）进入 S0 并发出 TLB 请求，TLB `triggerVa` 更新为 0x80091000。
  - cycle 8572：`victim_ld`（pc=0x800000a4，rob=38，lq=3）在 S2 观察到 `s2_bank_conflict=1`、`s2_dcache_miss=0`，触发 fast replay。
  - cycle 8573：`victim_ld` 经 `io_fast_rep_in_valid=1` 重入 LU1 S0，`s0_sel_src_fast_rep=1`、`s0_out_tlbNoQuery=1`、`s0_tlb_valid=0`、`s0_va=0x80090000`；此时 TLB `triggerVa` 仍为 0x80091000。
  - cycle 8574：`victim_ld` 在 S1 出现 `s1_trigger_breakpoint=1`（错误比较 TLB 遗留 triggerVa）。
  - cycle 8576：LU1 `io_ldout_valid=1`，`lo_rob=38`、`lo_lq=3`、`lo_va=0x80090000`、`lo_ex3=1`。
  - cycle 8581：ROB `io_exception_valid=1`，指令 `0x7b303`（`victim_ld`）的 `exceptionVec_3=1`。
  - cycle 8585：CSR 快照 `mcause=0x3, mepc=0x800000a4, mtval=0x80090000`，与 NEMU difftest wrong 值一致。
- 程序生成与重建：
  - 主程序 `case/programs/src/mcontrol6_spurious_victim_ld.s` 为 issue `case/attachments/issue-7252/source/program-03.S` 的精确副本；链接脚本 `case/programs/src/link.ld` 为 issue `source/program-02.txt` 的精确副本。
  - 控制程序 `case/programs/src/ctrl_no_trigger_match.s` 由 `program-03.S` 仅将 `li a6, 0x80091000` 改为 `li a6, 0x80092000` 派生（issue 未单独提供控制程序源文件）。
  - 编译命令：`case/programs/src/build.sh <output-dir>`；工具链 `riscv64-unknown-elf-gcc 15.2.0 (xPack)`，flags `-march=rv64gcvh_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d -nostdlib -nostartfiles`。两个程序在隔离临时目录重建后 BIN 与包内 BIN 逐字节一致（`cmp_s_bin=true`）；因原始 issue 未提供预编译 ELF/BIN，包内 ELF 标为 `reconstructed`，不声称 ELF 逐字节一致。
  - 主程序关键地址：`victim_ld` 0x800000a4（`ld t1,0(a5)`）、`younger_ld` 0x800000a8（`ld t2,0(a6)`）、`fail_victim_spurious` 0x800000f4（终止于 0x800000f8）、`pass_expected` 0x800000fc（终止于 0x80000100）、trap handler 0x800000c0。

## 波形分析

- 完整波形在每次 EMU 运行时采集于 `run/wave_full/`（4 个 VCD，每个约 1.68 GB），分析/报告完成后清理并保留路径、字节数、SHA256、`complete` 与清理元数据；不进入交付包。
- 交付关键窗口：`run/wave/mcontrol6_spurious_victim_ld-nemu_window.vcd`、`run/wave/mcontrol6_spurious_victim_ld-nodiff_window.vcd`、`run/wave/ctrl_no_trigger_match-nemu_window.vcd`、`run/wave/ctrl_no_trigger_match-nodiff_window.vcd`；清单 `run/wave/wave_manifest.json`。
- 波形一致性：`bug_consistency.verdict = consistent`，置信度 `high`；R1/R2（主程序两个 run）的 C5/C6 均核对 `mcause=0x3`、`mepc=0x800000a4`、`mtval=0x80090000` 与日志/issue 一致；R3/R4 控制程序无 trap、目标 PC 0x800000bc 在波形中观察到。详见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

## RISC-V 规范分析

- 判定：`violation`（高置信度）。依据 RISC-V Debug Specification v1.0（官方最新版；通过 `/xs-riscv-manual` 核验 ISA Manual 最新版为 v20260120，Sdtrig 位于独立 Debug Spec）：mcontrol6 `match=0 (equal)` 要求比较值等于 `tdata2`（手册第 83 页 / PDF 第 88 页）；`load=1` 在 load 虚拟地址/数据上触发（第 84 页 / PDF 第 89 页）；`action=0` 的 `xepc` 必须指向匹配指令（第 60 页 / PDF 第 65 页；timing before 第 74 页 / PDF 第 79 页）；`mtval` 应为导致触发的访问地址（第 78 页 / PDF 第 83 页）。`victim_ld` 访问 0x80090000 != tdata2 0x80091000，不应匹配，实际却产生 mcause=3、mepc=0x800000a4、mtval=0x80090000。详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## AI 语义复核

- 结论：`matches_issue`（置信度 high）
- 是否为真实 RTL bug：`true`（依据：精确匹配 RTL commit/config/cores 的 trace-enabled EMU 上，程序实际执行并触发错误 Breakpoint；NEMU difftest 与程序自检均指向 victim_ld 误触发；控制程序无 trap；波形与 issue RTL 源码确认 fast replay 复用陈旧 `triggerVa` 的运行时机制）
- Issue 期望：victim_ld（VA=0x80090000）不匹配 tdata2=0x80091000，不应 trap；只在 younger_ld（pc=0x800000a8，VA=0x80091000）触发，mcause=3、mepc=0x800000a8、mtval=0x80091000；控制程序 0 trap。
- 实际观察：主程序在 victim_ld 处产生 mcause=3、mepc=0x800000a4、mtval=0x80090000，--no-diff 走 fail_victim_spurious 路径（0x800000f8）；控制程序 0 diff、0 trap、在 0x800000bc 结束。
- 理由：NEMU 参考模型行为与程序 trap handler 期望一致；同一 ELF 在 RTL 上提前触发；RTL 波形显示 victim_ld 在 fast replay 后 S1 使用 TLB 中更年轻 load 的 triggerVa=0x80091000；控制程序排除全局误触发。
- 替代解释：程序错误、参考模型错误、环境配置错误均已排除（控制程序无差异；NEMU right 值符合规范；EMU 的 commit/config/cores 与 issue 精确匹配）。自定义 trap 指令 `.4byte 0x0000006b` 以 rs1=x0 结束，emu 报告 HIT GOOD TRAP 不代表程序通过，需以终止 PC 和 difftest 差异判定；本包据此判定主程序进入失败路径。

## 结论

`reproduced`：issue #7252 在 RTL commit f2145ad6dd8cd2568711123c28ea5859ef1a60f6 / DefaultConfig / 1 core 上真实复现，属于运行时 RTL bug，可交付。根因是 LoadUnit 在 fast replay 路径复用 TLB 最近一次 `triggerVa`，导致 mcontrol6 地址比较错配到更老的 `victim_ld`，并错误提交 Breakpoint、mepc 与 mtval。完整波形已采集并分析，一致性判定 `consistent`；收尾将按策略清理完整波形并保留元数据。

产物目录 `deliver/issue-7252` · [result.json](../run/result.json)
