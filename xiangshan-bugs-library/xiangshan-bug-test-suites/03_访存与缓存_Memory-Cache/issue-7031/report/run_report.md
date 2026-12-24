# #7031 带程序复现 · reproduced

核心bug:PtwCache 对 L0 hit 的 stage1 响应直接使用当前 check 级请求的实时 `l0cfs` 而非随响应锁存的 bitmap 检查结果，MBMC bitmap 检查下 L2TLB 以 `cf_equal` 把被拒绝的 sibling lane 5 标为有效，L1 DTLB 命中后绕过 access fault，使被 bitmap 拒绝的 PA 0x80305000 / 0x8030d000 可被访问。

## 基本信息

- Issue：#7031（XiangShan kmhv2）
- 判定：`verdict=reproduced`，`reproduced=true`，`is_rtl_bug=true`，`program_reproduced=true`，`deliver=true`
- 原始 difftest 判定：reproduced（`diff_mismatch`）
- RTL commit：`9c53db086a3b5bfe7a95a57e18de0e9662d64a38`（`2026-11-20 09:48:02 +0800`，`fix(MMU): drain L2 TLB requests on one-sided stalls (#7018)`）
- 配置 / 核数：`KunminghuV2Config` / `NUM_CORES=1`
- EMU：`artifacts/emulator/emu-9c53db086a3b5bfe7a95a57e18de0e9662d64a38-KunminghuV2Config-c1-tvcd-th16-db1`（trace=vcd，difftest=1，EMU_THREADS=16）
- 参考模型：NEMU `artifacts/references/ready-nemu.so`，源码 commit `de1cb67b1a1d1c946ac0e985b869e04470d1719e`，`riscv64-xs-ref_defconfig` + `CONFIG_RV_MBMC=y`
- 程序：3 个候选（`repro_ld.bin`、`repro_st.bin`、`control.bin`），6 次运行（每个程序各跑 `--no-diff` 与 `--diff`）
- 版本与环境证据：`run/version.json`、`run/result.json`、`case/programs/programs.json`

## 运行结果

| 运行 | 模型 | 结果 | 终止位置 / 关键日志 | instrCnt / cycleCnt |
|---|---|---|---|---|
| `repro_ld.bin-nodiff` | selfcheck（`--no-diff`） | HIT BAD TRAP（exit 1） | `pc=0x800002ac`（code 1，load 目标未触发 fault） | 6457 / 7017 |
| `repro_st.bin-nodiff` | selfcheck（`--no-diff`） | ABORT（exit 1，无断言） | `pc=0x800002c8`（code 2，store 目标未触发 fault） | 6455 / 7055 |
| `control.bin-nodiff` | selfcheck（`--no-diff`） | HIT GOOD TRAP（exit 0） | `pc=0x8000029c`（code 0，两个目标访问均正确 fault） | 6463 / 7159 |
| `repro_ld.bin-nemu` | nemu（`--diff`） | `diff_mismatch`（exit 1） | NEMU 在 S1 load 报 `isa mbmc check failed, vaddr=0x8060d000, paddr=0x8030d000`；difftest 报 `a3`、`mode`、`mstatus`、`mepc`、`mtval`、`mcause` 差异，`ABORT at pc = 0x80000094` | 6438 / 6935 |
| `repro_st.bin-nemu` | nemu（`--diff`） | `Mismatch for store commits`（exit 1） | REF 提交 `pc=0x80000234`、DUT 提交 `pc=0x80000240`，均为 `addr=0x80305000`；`ABORT at pc = 0x8000005c` | 6424 / 6796 |
| `control.bin-nemu` | nemu（`--diff`） | HIT GOOD TRAP（exit 0） | `pc=0x8000029c`，无 difftest 差异 | 6463 / 7159 |

- `repro_ld.bin-nemu` 的完整差异：`a3` right=0x0 / wrong=0x5a5a00008030d000；`mode` right=0x3 / wrong=0x1；`mstatus` right=0x0000040a00000800 / wrong=0x0000000a00000080；`mepc` right=0x80000244 / wrong=0x8000023c；`mtval` right=0x8060d000 / wrong=0x80605000；`mcause` right=0x5 / wrong=0x7。
- `repro_ld.bin-nodiff` 与 `repro_st.bin-nodiff` 分别对应 issue 中 load 与 store 两种触发时序；`control.bin` 在 pair 的 store 与 load 之间插入 fence，两个目标访问都进入 trap 路径并返回 code 0。
- 三次 NEMU difftest 运行使用与 EMU 匹配的 MBMC 参考库；`repro_ld`/`repro_st` 在缺陷 RTL 上分叉，`control` 通过，证明差异来自缺陷触发而非参考模型或程序本身。

## RTL 分析

### 缺陷机制

1. `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:528` 从 `l0BitmapCheckResult` 取出 L0 bitmap 检查结果；`:553`/`:566` 将 `hitVec` 与 `l0bitmapreg` 用 `RegEnable` 随响应锁存；`:598` 按 `hitWay` 取回锁存的 `l0bitmapreg`。
2. `PageTableCache.scala:605` 的 `val l0cfs = WireInit(...)` 来自当前 check 级组合结果，`:610` 将 `l0cfs(i) := !l0BitmapCheckResult(i)`；`:692` 在构造 `check_res` 时把 `cfs = l0cfs` 填入 stage1 响应；`:696` 在 `stageCheck(1).fire` 时锁存 `resp_res := check_res`。
3. 问题在 `PageTableCache.scala:829`：L0 hit 的 stage1 响应直接输出 `Mux(resp_res.l0.hit, l0cfs(i), false.B)`，使用的是当前请求的实时 `l0cfs`，而不是锁存在 `resp_res.l0.bitmapCheck.cfs` 中的检查结果；`PageTableCache.scala:739` 的 `io.resp.bits.toFsm.bitmapCheck.get.cfs` 则读取锁存后的 `resp_res.l0.bitmapCheck.get.cfs`。当后续请求覆盖当前 check 级 bitmap 结果时，stage1 响应中的 `cf` 被串用。
4. `src/main/scala/xiangshan/cache/mmu/L2TLB.scala:713` 定义 `bitmap_enable = mbmc.BME === 1.U && mbmc.CMODE === 0.U`；`:719` 做 stage1 转换；`:848`/`:880` 计算 `cf_equal`；`:881` 用 `cf_equal` 参与 `valididx(i)`（与 `ppn_equal`、`pbmt_equal`、`perm_equal`、`v_equal`、`af_equal`、`pf_equal` 合并）。于是被 bitmap 拒绝的 lane 5 因 `cf` 串用被标记为有效，`src/main/scala/xiangshan/cache/mmu/MMUBundle.scala:220` 的 `addr_low_hit = valididx(vpn(2, 0))` 命中该 lane。
5. 正确的 bitmap 拒绝路径在 `src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala:166-167`（`pte_isAf = Mux(bitmap_enable, pte.isAf() || bitmap_checkfailed, pte.isAf())`）与 `:1257-1259`（`ppn_af` 并入 `bitmap_checkfailed`），本应在目标访问上报告 access fault；L1 DTLB 接收被错误标为有效的 lane 5 后不再走 walker 的 fault 路径，目标访问被放行。

### 程序与地址对应

- 程序页表：S0 `VA 0x80600000+i*0x1000 -> PA 0x80300000+i*0x1000`，S1 `VA 0x80608000+i*0x1000 -> PA 0x80308000+i*0x1000`（i=0..7）。bitmap 基址 `0x1_0000_0000`，拒绝两个扇区的 page 5：PA `0x80305000` 与 `0x8030d000`；`mbmc` CSR 0xbc2 = `0x100000004`（BME=1，CMODE=0）。
- `repro_ld.bin`：pair 的 `sd`/`ld` 位于 `0x8000022c`/`0x80000230`，`tgt_st` 位于 `0x80000238`，`tgt_ld` 位于 `0x80000244`。S0 page 5 store 正确触发 mcause=7、mepc=0x80000238；S1 page 5 load 因 `cf` 串用未触发 mcause=5，`a3` 读到 `0x5a5a00008030d000`，退出 trap `0x800002ac` 报 code 1。
- `repro_st.bin`：`tgt_st` 位于 `0x80000240`，`tgt_ld` 位于 `0x8000024c`。目标 store 未触发 access fault，在 difftest 中因 REF 预期 trap 而 DUT 提交 store 产生 store commit mismatch。
- `control.bin`：pair 的 `sd` 与 `ld` 之间插入 fence，`tgt_st` 位于 `0x8000023c`，`tgt_ld` 位于 `0x80000248`；两个目标访问均正确 fault，最终 HIT GOOD TRAP code 0。

## RISC-V 规范分析

- 使用 `/xs-riscv-manual` 核验最新正式版：`The RISC-V Instruction Set Manual, Volume II: Privileged Architecture`，edition `v20260120`（`latest_verified`）。
- 标准手册检索 `mbmc` 为 0 页；`mbmc` CSR 0xbc2 位于标准划定的 custom read/write CSR 段（§2.1，手册第 15 页 / PDF 第 22 页），标准未定义 MBMC/bitmap check 语义，因此本 issue 的规范性判定为 `not_covered`（置信度 high）。
- 标准对照结论：已发生的 access fault 使用 mcause 5/7（§3.1，手册第 50 页 / PDF 第 57 页）、mtval 写 faulting VA（§3.1.16，手册第 52 页 / PDF 第 59 页）、PMP/PMA 检查失败归类为 access-fault（§3.7，手册第 72 页 / PDF 第 79 页；§3.6，手册第 64 页 / PDF 第 71 页）均符合标准；缺陷是“本应发生的 bitmap access fault 未发生”。
- 详细条目 F1–F6、引文与页号见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## AI 语义复核

- 语义判定：`matches_issue`，`issue_validity=valid`，置信度 0.99。
- Issue 预期：`repro_ld` 的 S1 page 5 load 与 `repro_st` 的 S0 page 5 store 都应因 bitmap 拒绝触发 access fault，`a0` 为 0 并 HIT GOOD TRAP；`control` 两个目标访问都 fault。
- 实际观察：`repro_ld` 的 `--no-diff` 在 `0x800002ac` 报 HIT BAD TRAP code 1，`--diff` 中 NEMU 对 `vaddr=0x8060d000, paddr=0x8030d000` 报 `isa mbmc check failed` 并产生 mcause=5 差异，DUT 则保留 S0 的 mcause=7/mepc=0x8000023c 状态；`repro_st` 的 `--no-diff` 在 `0x800002c8` ABORT code 2，`--diff` 报 store commit mismatch；`control` 两种模式均 HIT GOOD TRAP code 0。行为与 issue 描述一致，且由 RTL 缺陷机制直接解释。
- 证据行：`run/runs/repro_ld.bin-nemu/emu.log` 第 44、64、88、187–194 行；`run/runs/repro_st.bin-nemu/emu.log` 第 12–17 行；`run/runs/repro_ld.bin-nodiff/emu.log` 第 27926–27927 行；`run/runs/repro_st.bin-nodiff/emu.log` 第 8–9 行；`run/runs/control.bin-nodiff/emu.log` 第 27926–27927 行。

## 波形与规范产物

- 波形分析由 `wave_analyze.py`（wavekit）完成，完整波形位于 `run/wave_full/`，分析后已清理并在 `run/wave/wave_manifest.json`、`report/wave_analysis.json`、`run/result.json` 中保留路径、字节数、SHA256、`complete` 与清理元数据；派生的关键窗口 VCD 与事件摘录位于 `run/wave/`。
- 一致性判定：`bug_consistency.verdict=consistent`（置信度 `high`），6 次运行中 5 次自动判定为 `consistent`（`repro_st.bin-nemu` 为 `partially_consistent`，因其在 store commit mismatch 后立即 ABORT，窗口内未产生 trap CSR 快照；其余 C1–C4 通过）。
- 人工复核：`repro_ld.bin-nemu` 的自动 C6 检查只比较 trap 入口快照，未包含 mret 后的 CSR 快照。窗口波形 `run/wave/repro_ld.bin-nemu_window.vcd`（cycles 6688..6989）显示：cycle 6870（trap 入口）`mstatus=0x40a00000800`、`mepc=0x80000238`、`mcause=0x7`、`mtval=0x80605000`、`privilegeMode=0x3`；cycle 6930 `mepc=0x8000023c`；cycle 6938（mret 返回 S-mode）`mstatus=0x0a00000080`、`privilegeMode=0x1`。difftest 报告的 wrong `mstatus=0x0a00000080` 与波形 cycle 6938 一致，right `0x40a00000800` 是 REF 在 `tgt_ld` 再次 trap 入口的状态；该矛盾项经人工复核改为通过，并在 `report/wave_analysis.json` 的 M1 finding 与 notes 中记录。
- 波形报告见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

## 结论

- `reproduced=true`：RTL EMU 与 NEMU 参考在 `repro_ld`/`repro_st` 上出现与 issue 一致的架构/提交差异，`control` 作为对照通过。
- `is_rtl_bug=true`：缺陷位于 `PageTableCache.scala:829` 的 stage1 响应 `cf` 选择逻辑，属于运行时 RTL 缺陷，非构建期或配置问题。
- `deliver=true`：程序四件套、匹配的 trace-enabled EMU、参考模型 provenance、规范分析与一致性波形分析均齐备；完整波形已清理且不进入交付包。

产物目录 `workplace/issue-7031` · [result.json](../run/result.json) · [version.json](../run/version.json) · [wave_analysis.json](wave_analysis.json)
