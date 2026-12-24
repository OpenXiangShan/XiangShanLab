# #7307 带程序复现 · reproduced

核心bug:连续 `prefetch.i` 在 G-stage `X=0` 的 V_gpf 页触发 `need_gpa` 后，`SINVAL.VMA` 只产生 `flush_mmu=1` 而不置 `flushPipe`，iTLB 无法清除 `need_gpa`/`resp_gpa_refill` 状态，使后续正常取指 miss 永久 replay 而不发 PTW 请求，核心在 sled 后停止提交并死锁。

## 基本信息

- Issue：#7307（XiangShan kmhv2，`Frontend: sinval.vma after prefetch.i G-stage fault leaves iTLB stuck and deadlocks`）
- 判定：`verdict=reproduced`，`reproduced=true`，`program_reproduced=true`，`is_rtl_bug=true`，`deliver=true`
- 原始判定：`deterministic_verdict=reproduced`，`semantic_verdict=matches_issue`，`issue_validity=valid`
- RTL commit：`f2145ad6dd8cd2568711123c28ea5859ef1a60f6`（`2026-12-10 17:06:02 +0800`，`fix(MainPipe): do not replay an AMO refill on BtoT grow-permission failure (#7169)`）
- 配置 / 核数：`KunminghuV2Config` / `NUM_CORES=1`
- EMU：`artifacts/emulator/emu-f2145ad6dd8cd2568711123c28ea5859ef1a60f6-KunminghuV2Config-c1-tvcd-th0`（trace=vcd，difftest=1，EMU_THREADS=0；SHA256 `a753b1818a720461098ccc2916c4f8204311b8d06a2ab801c67f4f870ac63346`）
- 参考模型：NEMU `artifacts/references/ready-nemu.so`，commit `75ef4aed42da43fe6da78e020398c072d3e4a3c5`，`riscv64-xs-kmhv2-ref_defconfig`；`commit_verified=false`、`provenance_verified=true`（来自 RTL `f2145ad6dd` 的 ready-to-run 子模块 `05f8ea688bfae924d1189edd8aaec05b5e2f5ab8`，该提交的 `riscv64-nemu-interpreter-so` blob SHA256 与包内库一致）
- 程序：3 个候选（`sinval-prefetchi-deadlock.bin`、`control-sfence.bin`、`control-no-gpf.bin`），6 次运行（每个程序各跑 `--no-diff` 与 `--diff`）
- 版本与环境证据：`run/version.json`、`run/result.json`、`case/programs/programs.json`

## 运行结果

| 运行 | 模型 | 结果 | 终止位置 / 关键日志 | instrCnt / cycleCnt |
|---|---|---|---|---|
| `sinval-prefetchi-deadlock.bin-nodiff` | selfcheck（`--no-diff`） | `limit`，exit 0 | `EXCEEDING CYCLE/INSTR LIMIT at pc = 0x400c02fc` | 14,544 / 30,000 |
| `sinval-prefetchi-deadlock.bin-nemu` | nemu（`--diff`） | `diff_mismatch`，exit 1 | `No instruction of core 0 commits for 15000 cycles, maybe get stuck`；`s8 different at pc = 0x00400c02fc, right = 0x000000000000015a, wrong = 0x0000000000000159`；`ABORT at pc = 0x400c02fc` | 14,544 / 25,354 |
| `control-sfence.bin-nodiff` | selfcheck（`--no-diff`） | `good_trap`，exit 0 | 输出 `PASS`，`HIT GOOD TRAP at pc = 0x80000314` | 15,166 / 11,469 |
| `control-sfence.bin-nemu` | nemu（`--diff`） | `good_trap`，exit 0 | 输出 `PASS`，`HIT GOOD TRAP at pc = 0x80000314`，`diffs=[]` | 15,166 / 11,469 |
| `control-no-gpf.bin-nodiff` | selfcheck（`--no-diff`） | `good_trap`，exit 0 | 输出 `PASS`，`HIT GOOD TRAP at pc = 0x80000314` | 15,166 / 11,373 |
| `control-no-gpf.bin-nemu` | nemu（`--diff`） | `good_trap`，exit 0 | 输出 `PASS`，`HIT GOOD TRAP at pc = 0x80000314`，`diffs=[]` | 15,166 / 11,373 |

- 缺陷程序在两种模式下均与 issue 报告的失败签名逐项一致：`--no-diff` 达到 30,000 周期上限并在 `pc=0x400c02fc` 报限；NEMU difftest 先报告 15,000 周期无提交，再在 `pc=0x400c02fc` 报 `s8` 差异（right `0x15a` / wrong `0x159`）并 ABORT。
- 两个对照程序在两种模式下均打印 `PASS` 并以 `HIT GOOD TRAP` 结束，证明差异来自 `sinval.vma` 与 `prefetch.i` G-stage `X=0` 的组合路径，而非程序或参考模型环境问题。
- 关键日志行：`run/runs/sinval-prefetchi-deadlock.bin-nodiff/emu.log` L27922–L27923；`run/runs/sinval-prefetchi-deadlock.bin-nemu/emu.log` L9、L187–L189；`run/runs/control-sfence.bin-nodiff/emu.log` L1、L27923；`run/runs/control-sfence.bin-nemu/emu.log` L1、L27925；`run/runs/control-no-gpf.bin-nodiff/emu.log` L1、L27923；`run/runs/control-no-gpf.bin-nemu/emu.log` L1、L27925。

## RTL 分析

### 缺陷机制

1. `src/main/scala/xiangshan/frontend/icache/ICache.scala:672-686` 仅保留单个 `softPrefetch` 寄存器且连续 `prefetch.i` 会无条件覆盖；`prefetcher.io.req.valid := softPrefetchValid || io.ftqPrefetch.req.valid` 将连续 `prefetch.i` 请求送入 IPrefetch。
2. `src/main/scala/xiangshan/frontend/icache/IPrefetch.scala:113-116` 中 `s0_can_go = s1_ready && toITLB(0).ready && toITLB(1).ready && toMeta.ready`，`io.req.ready := s0_can_go`，`s0_fire := s0_valid && s0_can_go && !s0_flush`；但 `IPrefetch.scala:173-176` 的 `toITLB(i).valid := s1_need_itlb(i) || (s0_valid && (if (i == 0) true.B else s0_doubleline))` 未受 `s0_can_go` 门控，导致 `s0` 请求在未 fire 时仍可能泄漏到 iTLB。
3. 程序连续执行 `prefetch.i` 指向 `V_norm1=0x400f0000`、`V_gpf=0x400f1000`（G-stage PTE `X=0`）、`V_norm2=0x400f0040`；泄漏的 `V_gpf` 请求进入 iTLB 并使其锁存 `need_gpa=1`、`need_gpa_vpn=0x400f1`、`need_gpa_s2xlate=3`（波形证据见下）。
4. `src/main/scala/xiangshan/backend/decode/DecodeUnit.scala:448-460` 对 `SINVAL_VMA` 译码为 `FenceOpType.sfence`、`noSpec=T`、`blockBack=T`，不置 `flushPipe`；`SFENCE_W_INVAL` 同样不置 `flushPipe`，而 `SFENCE_INVAL_IR` 置 `flushPipe=T`。
5. `src/main/scala/xiangshan/cache/mmu/TLB.scala:337-345` 仅在 `(!isitlb && need_gpa_robidx_valid && need_gpa_robidx.needFlush(redirect)) || (isitlb && flush_pipe(i)) || need_clear_need_gpa || need_gpa_count_full || entries.io.multiHit` 时清除 `need_gpa`。`sinval.vma` 只产生 `flush_mmu=1`、`flush_pipe=0`，故 iTLB 的 `need_gpa` 与 `resp_gpa_refill` 状态不被清除。
6. `src/main/scala/xiangshan/cache/mmu/TLB.scala:599-609` 在 `need_gpa && !need_gpa_req_match && !resp_gpa_refill` 分支只产生 `io.tlbreplay(idx) := true.B`，不发起 PTW 请求。后续正常取指 miss 持续命中该分支，ROB 排空且不再提交，形成永久死锁。

### 程序与地址对应

- `case/programs/src/sinval-prefetchi-deadlock.s`：`critical_entry`（`0x400f0000`）先执行 `sfence.w.inval`（`0x400f0014`），再执行三个 `prefetch.i`（`0x400f0024`/`0x400f002c`/`0x400f0034`，目标 `V_norm1`/`V_gpf`/`V_norm2`），随后 `sinval.vma zero, zero`（`0x400f0038`）、900 条 `addi s8,s8,1` sled，最后跳转 `VA_PC_FINAL=0x400d0000` 执行 `sfence.inval.ir`、`li s7,2`、`ecall`。
- `vs_start` 先对 `VA_VGPF=0x400f1000` 执行 `prefetch.i` 并等待 128 条 `nop`，再循环访问 `gl0`/`vsl0`，将 `s7` 置 1 后跳入 `critical_entry`；`mtrap` 仅当 `mcause=10` 且 `s7=2` 时打印 `PASS` 并以 `HIT GOOD TRAP` 退出。
- 目标 PC `0x400c02fc` 是 `vs_start` 中前置循环里的 `add a0,a0,t3`，并不是 trap 地址；它作为前置指令在波形 cycle 10005 提交一次后，核心继续进入 `0x400f0000` 并执行 sled。
- `control-sfence.bin` 将 `0x400f0038` 的 `sinval.vma zero, zero` 替换为 `sfence.vma zero, zero`；`control-no-gpf.bin` 将 `V_gpf` 的 G-stage PTE 权限由 `X=0` 改为 `X=1`，其余流程一致。

## RISC-V 规范分析

- 使用 `/xs-riscv-manual` 核验最新正式版：`The RISC-V Instruction Set Manual`，edition `v20260120`（`latest_verified`）；总体判定 `violation`（置信度 `high`）。
- F1（Volume I §20.4.2.2，手册第 102 页 / PDF 第 121 页）：`prefetch.i` 为 cache-block prefetch HINT，访问不被允许的页不应触发异常；程序确实未在 `prefetch.i` 处陷入，判定 `compliant`。
- F2（Volume II §12.9，手册第 143 页 / PDF 第 150 页）：按序执行的 `SFENCE.W.INVAL`、`SINVAL.VMA`、`SFENCE.INVAL.IR` 必须与同参数 `SFENCE.VMA` 等价；程序未到达 `sfence.inval.ir` 并永久停顿，判定 `violation`。
- F3（Volume II §12.9，手册第 143 页 / PDF 第 150 页）：`SINVAL.VMA` 权限与异常规则同 `SFENCE.VMA`；`hstatus.VTVM=0` 下未触发虚拟指令异常，判定 `compliant`。
- F4（Volume II §15.5，手册第 176 页 / PDF 第 183 页）：两阶段翻译的 G-stage 权限检查；G-stage `X=0` 编码本身正确，但后续合法取指无法完成翻译，判定 `violation`（与 F2 同根因）。
- F5（Volume II §15.5.3，手册第 176 页 / PDF 第 183 页）：VS 模式 `SFENCE.VMA` 语义；`control-sfence.bin` 正常完成并打印 `PASS`/`HIT GOOD TRAP`，判定 `compliant`。
- 详细引文、页号、证据与未验证项见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## AI 语义复核

- 语义判定：`matches_issue`，`issue_validity=valid`，置信度 0.99。
- Issue 预期：合法的 Svinval 序列配合 `prefetch.i` 应执行完 900 条 sled，到达 `sfence.inval.ir`，打印 `PASS`，并在 `pc=0x80000314` 以 `HIT GOOD TRAP` 退出；两个对照程序也应通过。
- 实际观察：缺陷程序 `--no-diff` 在 `pc=0x400c02fc` 报周期上限（instrCnt=14,544，cycleCnt=30,000），NEMU difftest 报 15,000 周期无提交、`s8` right `0x15a`/wrong `0x159` 并 ABORT（instrCnt=14,544，cycleCnt=25,354）；两个对照程序在两种模式下均 `PASS` 并 `HIT GOOD TRAP at pc=0x80000314`。行为与 issue 描述一致，并由 RTL 缺陷机制直接解释。
- 已排除替代解释：三个 raw BIN 从共享 `.s` 源重建后与原始附件逐字节一致；对照实验隔离出 `sinval.vma` 与 G-stage `X=0` 的组合；同一 EMU 与参考模型上对照程序无差异。
- 反汇编显示说明：xPack `objdump` 将 `prefetch.i` 编码 `0x0005e013`/`0x00066013`/`0x0006e013` 显示为 `ori zero,...`，属 HINT 编码的反汇编显示差异，不影响执行语义。

## 波形与规范产物

- 波形分析由 `wave_analyze.py`（wavekit 0.8.3）完成，完整波形在分析期间采集于 `run/wave_full/`，报告完成后已清理并在 `run/wave/wave_manifest.json`、`report/wave_analysis.json`、`run/result.json` 与各 run 记录中保留路径、字节数、SHA256、`complete` 及清理元数据；完整波形不进入交付包。
- 完整波形采集记录（6 个 run，均 `complete=true`）：
  - `run/wave_full/sinval-prefetchi-deadlock.bin-nodiff.vcd`：5,807,893,664 bytes，SHA256 `fa53b4549d5296d1633dd3b466095ce6c9e009bfd8d20741161af530cba984c8`
  - `run/wave_full/sinval-prefetchi-deadlock.bin-nemu.vcd`：5,027,074,176 bytes，SHA256 `f5766ac732b76857c0778783027462b3dab8b8f6a45103b3fc063e002d1b3ed5`
  - `run/wave_full/control-sfence.bin-nodiff.vcd`：2,748,757,596 bytes，SHA256 `268e4ba28c361a4199ca1c96e9ce5c54c7763674b4da12bbf6718c64e5ab3540`
  - `run/wave_full/control-sfence.bin-nemu.vcd`：2,748,757,592 bytes，SHA256 `2845418ead28a1055037eca68518e879f6ff6a938aa2ac0325198e2c8d4f3a26`
  - `run/wave_full/control-no-gpf.bin-nodiff.vcd`：2,732,208,936 bytes，SHA256 `96ad76fea944b8bd84307c45ae0394ea9f0aedca3a876c00ac8612002e96ae32`
  - `run/wave_full/control-no-gpf.bin-nemu.vcd`：2,732,208,936 bytes，SHA256 `96ad76fea944b8bd84307c45ae0394ea9f0aedca3a876c00ac8612002e96ae32`
- 交付关键窗口：`run/wave/control-no-gpf.bin-{nemu,nodiff}_window.vcd`（cycles `9852..11304`）、`run/wave/control-sfence.bin-{nemu,nodiff}_window.vcd`（cycles `9855..11405`）、`run/wave/sinval-prefetchi-deadlock.bin-{nemu,nodiff}_window.vcd`（cycles `9855..10305`）；事件摘录位于 `run/wave/text/`，清单见 `run/wave/wave_manifest.json`。
- 一致性判定：`bug_consistency.verdict=consistent`（置信度 `high`），状态 `pass`；自动检查中控制程序 C5 因按 `mepc == 0x400c02fc` 判定而误报，人工复核完整波形后已修正并记录 M1–M4 findings 与 notes。
- 死锁波形证据（`sinval-prefetchi-deadlock.bin-nodiff` / `-nemu`）：目标 PC `0x400c02fc` 于 cycle 10005 提交；最后一次提交为 cycle 10403 的 `0x400f059c`（`addi s8,s8,1`），此后至波形结束（nodiff cycle 30055 / nemu cycle 25408）无提交。iTLB `need_gpa` 自 cycle 10038 保持 1 至结束，`need_gpa_vpn=0x400f1`、`need_gpa_s2xlate=3`，`resp_gpa_refill` 全程 0；`io_ptw_req_0_valid` 最后有效于 cycle 10037，此后无 PTW 请求；`sinval.vma` 于 cycle 10050 触发 `io_sfence_valid=1` 且 `io_sfence_flushPipe=0`，`flush_mmu` 在 cycle 10052 单周期脉冲但 `need_gpa` 未清除；未观察到 trap CSR 更新。
- 对照波形证据：`control-sfence.bin-nodiff` 在 cycle 10050 的 `sfence.vma` 触发 `io_sfence_valid=1`、`io_sfence_flushPipe=1`，`need_gpa` 区间 `10038..10057` 后清零，第二次区间 `10747..10766`，`resp_gpa_refill` 在 cycle `10766..10904` 有效，PTW 请求持续至 cycle 10958，cycle 11105 在 ecall 处进入 M-mode trap（`mcause=0xa`、`mepc=0x400d0008`），cycle 11518–11522 提交 `0x80000314`；`control-no-gpf.bin-nodiff` 全程 `need_gpa=0`、`resp_gpa_refill=0`，cycle 11004 进入同一 ecall trap，cycle 11422–11426 提交 `0x80000314`。
- 日志/issue 报告 `pc=0x400c02fc` 与波形提交记录的差异：日志签名与 issue 一致；完整波形显示目标 PC 于 cycle 10005 提交后核心继续进入 `0x400f0000` 并执行 sled，最终在 `0x400f059c` 后停止提交，未到达 `sfence.inval.ir`。两者分别如实记录，不将波形停摆位置误写为目标 PC。
- 波形报告见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

## 结论

- `reproduced=true`：在精确匹配 RTL commit、配置与核数的 trace-enabled EMU 与 NEMU 参考模型上，缺陷程序出现与 issue 一致的周期上限/无提交/`s8` 差异签名，两个对照程序均通过。
- `is_rtl_bug=true`：缺陷位于前端 iTLB/IPrefetch 与 `SINVAL.VMA` flush 语义的交互（`ICache.scala`、`IPrefetch.scala`、`DecodeUnit.scala`、`TLB.scala`），属于运行时 RTL 缺陷，非构建期、配置或参考模型问题。
- `deliver=true`：程序四件套、匹配的 trace-enabled EMU、参考模型 provenance、规范分析与一致性波形分析均齐备；完整波形已清理且不进入交付包。

产物目录 `workplace/issue-7307` · [result.json](../run/result.json) · [version.json](../run/version.json) · [wave_analysis.json](wave_analysis.json)
