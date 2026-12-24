# #7294 带程序复现 · reproduced

核心bug:16 字节单元步长向量 beat 内更早活动元素的 Page/Access Fault 被后一元素 mcontrol6 数据地址 trigger 覆盖，StoreUnit/LoadUnit 按 trigger 元素生成 vecVaddrOffset/vecTriggerMask，VMergeBuffer 将 mtval 指向后一 trigger 地址，TrapHandleModule 令 breakPoint(3) 优先于 load/store Access/Page Fault(5/7/13/15)，导致 mcause=3、vstart 推进到后一元素并永久跳过真正故障元素，load 还在 vstart 之前破坏 vd。

## 基本信息

- Issue：OpenXiangShan/XiangShan #7294，`[Bug] Unit-stride vector load/store later-element mcontrol6 trigger overrides earlier-element Page/Access Fault and advances vstart past the faulting element (kunminghu-v2)`
- 分支/提交：`kunminghu-v2` / `f2145ad6dd8cd2568711123c28ea5859ef1a60f6`
- 配置：`DefaultConfig`，`NUM_CORES=1`，trace-enabled EMU（VCD），`EMU_THREADS=16`，`WITH_CHISELDB=1`，`WITH_CONSTANTIN=0`
- 参考模型：ready-to-run NEMU，`artifacts/references/ready-nemu.so`（来自 RTL commit 固定的 `ready-to-run` 子模块 `05f8ea688bfae924d1189edd8aaec05b5e2f5ab8`，sha256 `377727a6fa50e243c491e0e03f9a5706b117ae947c23f9d79e1b106b556f8a20`；内部 commit 记录为 `75ef4aed42da43fe6da78e020398c072d3e4a3c5`，无独立可读字符串故 `commit_verified=false`）
- 程序：4 个（`case/programs/programs.json`），运行：8 个（每程序 1 次 NEMU difftest + 1 次 `--no-diff` 自检），均生成完整波形并完成分析
- 反汇编：`case/programs/disasm/<stem>.disasm`；PMP 用例目标指令 `0x80000088`，Sv39 用例目标指令 `0x80000128`
- 原始 issue 行为：issue 报告上述四个用例在 f2145ad6dd/DefaultConfig/1-core 上 DUT 均给出 `mcause=3`、`mtval=0x80201004`、`vstart=e_trig`，load 用例同时暴露 `v8_low` 差异；`--no-diff` 自检进入 `HIT BAD TRAP`。本包运行结果与之一致。

## 运行结果

| 程序 | 运行 | 结果 | 关键证据 |
|---|---|---|---|
| `vse32_pmp_af_elem0_trig_elem1.bin` | `-nemu` | `diff_mismatch`（exit 1） | right mcause=7 / mtval=0x80201000 / vstart=0；wrong mcause=3 / mtval=0x80201004 / vstart=1；ABORT pc=0x36f4b305fe；`run/runs/vse32_pmp_af_elem0_trig_elem1.bin-nemu/emu.log:184-188` |
| `vse32_pmp_af_elem0_trig_elem1.bin` | `-nodiff` | `bad_trap`（exit 1） | `HIT BAD TRAP at pc = 0x80000090`；`run/runs/vse32_pmp_af_elem0_trig_elem1.bin-nodiff/emu.log:29898-29899` |
| `vle32_pmp_af_elem0_trig_elem1.bin` | `-nemu` | `diff_mismatch`（exit 1） | right mcause=5 / mtval=0x80201000 / vstart=0；wrong mcause=3 / mtval=0x80201004 / vstart=1；v8_low right=0xe6fda4b47efd3c73 vs wrong=0xe6fda4b4f7ca8e68；`run/runs/vle32_pmp_af_elem0_trig_elem1.bin-nemu/emu.log:185-190` |
| `vle32_pmp_af_elem0_trig_elem1.bin` | `-nodiff` | `bad_trap`（exit 1） | `HIT BAD TRAP at pc = 0x80000090`；`run/runs/vle32_pmp_af_elem0_trig_elem1.bin-nodiff/emu.log:29898-29899` |
| `vse32_sv39_pf_elem1_trig_elem2.bin` | `-nemu` | `diff_mismatch`（exit 1） | right mcause=15 / mtval=0x80201000 / vstart=1；wrong mcause=3 / mtval=0x80201004 / vstart=2；ABORT pc=0xffff132b0da64dae；`run/runs/vse32_sv39_pf_elem1_trig_elem2.bin-nemu/emu.log:184-188` |
| `vse32_sv39_pf_elem1_trig_elem2.bin` | `-nodiff` | `bad_trap`（exit 1） | `HIT BAD TRAP at pc = 0x80000130`；`run/runs/vse32_sv39_pf_elem1_trig_elem2.bin-nodiff/emu.log:29898-29899` |
| `vle32_sv39_pf_elem1_trig_elem2.bin` | `-nemu` | `diff_mismatch`（exit 1） | right mcause=13 / mtval=0x80201000 / vstart=1；wrong mcause=3 / mtval=0x80201004 / vstart=2；v8_low right=0xe6fda4b400000000 vs wrong=0x200000cf00000000；`run/runs/vle32_sv39_pf_elem1_trig_elem2.bin-nemu/emu.log:184-189` |
| `vle32_sv39_pf_elem1_trig_elem2.bin` | `-nodiff` | `bad_trap`（exit 1） | `HIT BAD TRAP at pc = 0x80000130`；`run/runs/vle32_sv39_pf_elem1_trig_elem2.bin-nodiff/emu.log:29898-29899` |

所有运行的命令、环境与原始结果分别在 `run/runs/<run>/command.json`、`environment.json`、`result.json`、`emu.log`；汇总在 `run/result.json`。

## AI 语义复核

- issue 有效性：`valid`
- 语义判定：`matches_issue`
- 判定依据：四个用例的 NEMU difftest right 值均与程序 trap handler 期望一致（PMP store/load mcause=7/5，Sv39 store/load mcause=15/13，mtval=0x80201000，vstart=0/0/1/1）；DUT wrong 值统一为后一元素 trigger 的 mcause=3、mtval=0x80201004、vstart=1/1/2/2；load 用例还在 vstart 之前破坏 `v8_low`。`--no-diff` 自检同样在 `bad` 处 `HIT BAD TRAP`，排除参考模型问题。现象与 issue 描述及 RTL 根因逐项吻合。
- 替代解释：已排除程序错误、参考模型错误和环境/提交不匹配；匹配 EMU 的 `build.log`、嵌入 CommitID marker（`f2145ad6dd, dirty: 0`）与 issue 指定提交一致。

## RTL 分析与最小复现

### 缺陷机制

1. 16 字节单元步长向量访存 beat 同时覆盖多个活动元素：PMP 用例 `vse32.v`/`vle32.v`（`e32,m1,vl=4`）在 `0x80201000` 上元素 0..3 同属一个 beat，元素 0 触发 PMP Access Fault、元素 1 命中 mcontrol6 `EQ(0x80201004)`；Sv39 用例在 `0x80200ffc` 上 Beat 1 覆盖元素 1..3，元素 1 在 `0x80201000` 触发 Page Fault、元素 2 命中 `EQ(0x80201004)`。
2. XiangShan commit `f2145ad6dd8cd2568711123c28ea5859ef1a60f6` 中：
   - `src/main/scala/xiangshan/mem/pipeline/StoreUnit.scala:400-402,405-413,497-505` 与 `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1052-1054,1165-1175,1452`：按 beat 首个活动字节（`vaddr + genVFirstUnmask(mask)`）置 `storePageFault`/`storeAccessFault`/`storeGuestPageFault` 或 `loadPageFault`/`loadAccessFault`/`loadGuestPageFault`，同时在全部活动字节上独立计算 `storeTrigger`/`loadTrigger` 并置 `uop.trigger` 与 `exceptionVec(breakPoint)`；只要 trigger 命中就无条件用 `triggerVaddr - vecBaseVaddr` 生成 `vecVaddrOffset`（决定 `vstart := vecVaddrOffset >> veew`），并用 `triggerMask` 生成 `vecTriggerMask`，未检查同一 beat 内更早活动元素是否已异常。
   - `src/main/scala/xiangshan/mem/pipeline/VMergeBuffer.scala:285-291`：`excpMask := Mux(isTrigger, selPort(0).vecTriggerMask, selPort(0).mask)`，使 `mtval` 取自后一 trigger 字节。
   - `src/main/scala/xiangshan/backend/exu/trap/TrapHandleModule.scala:55,77-81`：`highestPrioEX` 令 `breakPoint(3)` 优先于 `loadAccessFault(5)`、`storeAccessFault(7)`、`loadPageFault(13)`、`storePageFault(15)`；该优先级隐含假设同一 uop/beat 内所有异常对应同一架构元素，跨元素时失效。
3. 结果：`vstart=e_trig` 宣称更早的故障元素已完成；软件清除 trigger 后从 `vstart=e_trig` 执行 `mret` 会永久跳过真正出错的 `e_fault`。load 用例还在 `vstart` 之前的元素上写坏 `vd`（PMP 低 32 位、Sv39 高 32 位），违反精确向量异常对 `vstart` 之前元素结果已提交的要求。

### 最小复现程序

- 四个程序均为 `kind=built`，由 `case/programs/src/*.s` 与 `case/programs/src/link.ld` 通过 `case/programs/src/build.sh` 生成；issue 仅提供汇编源与 link.ld，没有预编译 ELF/BIN。四个程序在隔离临时目录重建后 BIN/ELF/disasm 与包内文件逐字节一致。
- `vse32_pmp_af_elem0_trig_elem1.s` / `vle32_pmp_af_elem0_trig_elem1.s`：M-mode，locked NAPOT PMP entry 0（`L=1,A=NAPOT,RWX=0`）拒绝 `[0x80201000,0x80202000)`；`vse32.v`/`vle32.v` 在 `0x80201000` 上元素 0 应触发 Access Fault（store mcause=7 / load mcause=5，mtval=0x80201000，vstart=0），同时 mcontrol6 `EQ(0x80201004)` 命中元素 1。
- `vse32_sv39_pf_elem1_trig_elem2.s`：S-mode Sv39，`0x80200000` 映射 RW、`0x80201000` PTE=0；`vse32.v` 在 `0x80200ffc` 上 Beat 1 元素 1 应触发 Store Page Fault（mcause=15，mtval=0x80201000，vstart=1），mcontrol6 `EQ(0x80201004)` 命中元素 2。
- `vle32_sv39_pf_elem1_trig_elem2.s`：由 issue description 的 Sv39 跨页程序派生的 load 变体（`origin` 以 `constructed/` 开头），仅将 mcontrol6 改为 `load=1`、指令改为 `vle32.v`、期望 mcause 改为 13；其余页表、trigger 地址、期望 mtval=0x80201000、vstart=1 保持一致。issue `source/` 未单独提供该 `.S`，已在 `case/programs/programs.json` 标注。

### 修复方向（issue 建议，未在本包验证）

在 StoreUnit/LoadUnit S1（并同时覆盖 S2 PMP `pmp.st`/`pmp.ld`/`uncache` 访问故障）中，当 16 字节单元步长 beat 同时存在 trigger 命中与更早活动字节的异常（故障 beat 上 `triggerFirstOffset > firstActiveOffset`）时，抑制 `uop.trigger := TriggerAction.None` 与 `exceptionVec(breakPoint) := false.B`，保持 `vecVaddrOffset := vaddr + genVFirstUnmask(mask) - vecBaseVaddr`（并令 `vecTriggerMask := 0.U`），使 `mcause/mtval/vstart` 报告更早的故障元素。

## RISC-V 规范分析

已完成，详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`：判定 `violation`（high confidence）。主要依据为 RISC-V Unprivileged Architecture v20260120 §31.17/§31.17.1（手册第 369-370 页 / PDF 第 388-389 页，精确向量陷阱与 `vstart` 元素索引）、§31.7（手册第 304 页 / PDF 第 323 页，unit-stride 元素访问无序不豁免精确陷阱）、§31.7.7（手册第 308 页 / PDF 第 327 页，load 只允许改写陷阱索引之后的元素）；Debug Spec 1.0 §5.3 Table 13（手册第 60-61 页 / PDF 第 65-66 页）与 §5.7.12（手册第 78-79 页 / PDF 第 83-84 页）的 breakpoint 优先级仅作用于单个精确 trigger/异常点，不定义同一向量指令跨元素优先级，记为 `ambiguous`，不单独作为 violation 依据。

## 波形分析

已完成，详见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。8 个 run 均采集完整波形到 `run/wave_full/`（分析后清理，保留路径/字节数/SHA256/complete/purged 元数据，不进入交付包），使用 wavekit 0.8.3 分析并生成 `run/wave/` 关键窗口与文本事件；自动检查 `bug_consistency.verdict=consistent`（confidence=high，contradictions=[]）。人工深度核对确认：四个 `-nemu` run 的目标 beat 同时出现更早元素异常与后一元素 trigger，StoreUnit/LoadUnit 输出按 trigger 元素生成 `vecVaddrOffset`/`vecTriggerMask`/`vstart`，TrapHandle 的 `highestPrioEXVec_3=1` 选中 `mcause=3`，endpoint CSR 写 `mtval=0x80201004`；Sv39 load 中更早元素的 TLB miss 仍挂起时 trapVec 只含 breakpoint 位。

## 结论

- `verdict = reproduced`，`reproduced = true`，`is_rtl_bug = true`，`deliver = true`。
- 四个程序在匹配 RTL 提交/配置/核数的 trace-enabled EMU 上稳定复现 issue 描述的 mcause/mtval/vstart 差异及 load `v8_low` 破坏；`--no-diff` 自检同样失败，参考模型行为与程序期望一致，属于真实运行时 RTL 缺陷。
- 已满足波形一致性门禁（`consistent`）与规范判定（`violation`）；详见 `README.md` 的复跑与校验命令。
