# #6851 [Bug] Trigger on a vector load/store element writes the first active byte of the flow to mtval, not the element's address · reproduced

核心bug:向量 trigger 已正确计算 vstart，但异常地址仍取 flow 首个 active byte，导致 mtval 报告错误元素地址。

原始 difftest 判定：`reproduced`（`selfcheck_mtval_mismatch_B_F_and_bad_trap_at_0x80000302`）

RTL 提交 `e7bab53e66dfb3c4a1d11cf9519b0396f8576cae` · Config `KunminghuV2Config`/`KunminghuV2Config` · EMU `matched` · `artifacts/emulator/emu-e7bab53e66dfb3c4a1d11cf9519b0396f8576cae-KunminghuV2Config`
参考模型：`selfcheck`（程序自带期望表并以 bad trap 结束；附件 Sail 输出仅作规范期望对照，不依赖 NEMU/Spike 参考库）

候选程序 1 个 · 实际运行 1 次
- `vtrig.bin` 反汇编：`case/programs/disasm/vtrig.disasm`

## 触发条件合取式

(KunminghuV2Config)
∧ (commit=e7bab53e66dfb3c4a1d11cf9519b0396f8576cae（dirty: 0）)
∧ (单核运行（Core 0）)
∧ (M 模式且 mstatus.MIE=1)
∧ (trigger 0 配置为 mcontrol6（type=6，m=1，match=0，size=0，select=0，action=0）)
∧ (tdata2=buf+OFF 指向向量访问中的非首元素)
∧ (执行向量 load 或 store（含带 mask v0.t 的 vle8.v）)
∧ (命中元素地址不等于所在 16-byte flow 的首个 active byte 地址)
∧ (RTL 异常地址路径使用 flow 首个 active byte 地址而非命中元素地址)

完整规则：
(KunminghuV2Config) ∧ (commit=e7bab53e66dfb3c4a1d11cf9519b0396f8576cae（dirty: 0）) ∧ (单核运行（Core 0）) ∧ (M 模式且 mstatus.MIE=1) ∧ (trigger 0 配置为 mcontrol6（type=6，m=1，match=0，size=0，select=0，action=0）) ∧ (tdata2=buf+OFF 指向向量访问中的非首元素) ∧ (执行向量 load 或 store（含带 mask v0.t 的 vle8.v）) ∧ (命中元素地址不等于所在 16-byte flow 的首个 active byte 地址) ∧ (RTL 异常地址路径使用 flow 首个 active byte 地址而非命中元素地址) ⇒ 触发 breakpoint 异常，mcause=0x3、vstart=命中元素索引、mtval=命中元素虚拟地址（tdata2=buf+OFF）

## 运行结果

- `vtrig.bin`（raw，`case/attachments/xiangshan-vector-trigger-tval.tar.gz:xiangshan-vector-trigger-tval/vtrig.elf`）× selfcheck → `bad_trap`（退出码 1，303.0 s，instrCnt=9823，cycleCnt=71770）
  - 日志：`run/runs/vtrig-selfcheck/emu.log`
  - `A` 与 `G` 控制项 `ok`；`B`、`C`、`D`、`E`、`F` 均为 `WRONG`，最终打印 `FAIL`
  - B：期望 `mcause=0x3 mtval=buf+0x8 vstart=0x8`，实际 `mtval=buf+0x0 vstart=0x8`
  - C：期望 `mtval=buf+0x18 vstart=0x18`，实际 `mtval=buf+0x10 vstart=0x18`
  - D：期望 `mtval=buf+0x8 vstart=0x8`，实际 `mtval=buf+0x4 vstart=0x8`
  - E：期望 `mtval=buf+0x8 vstart=0x2`，实际 `mtval=buf+0x0 vstart=0x2`
  - F：store 场景期望 `mtval=buf+0x8 vstart=0x8`，实际 `mtval=buf+0x0 vstart=0x8`
  - `Core  0's Commit SHA is: e7bab53e66, dirty: 0`；`Core 0: HIT BAD TRAP at pc = 0x80000302`；`Core-0 instrCnt = 9,823, cycleCnt = 71,770`

## AI 语义复核

- 结论：`matches_issue`（置信度 0.98）
- 是否为真实 RTL bug：`true`（依据：精确匹配 commit `e7bab53e66`、`KunminghuV2Config`、1 core 的 RTL EMU 上，A/G 通过而 B/C/D/E/F 全部在 `mcause/vstart` 正确的情况下报告错误 `mtval`；RTL 已经计算出正确 trigger offset，但异常地址仍走 flow 首地址路径。）
- Issue 期望：vector load/store 的 `mcontrol6` action=0 触发器命中非首元素时，`mcause=3`、`vstart` 为命中元素索引，`mtval` 必须等于实际命中元素的虚拟地址（`tdata2 = buf+OFF`）；A/G 控制项也应正确。
- 实际观察：A/G 正确；B/C/D/E/F 均为 `WRONG`：B/E/F 报 `buf+0x0`，C 报 `buf+0x10`，D 报 `buf+0x4`，而 `vstart` 与 `mcause` 正确；程序打印 `FAIL` 并以 `HIT BAD TRAP at pc=0x80000302` 结束（`instrCnt=9823`、`cycleCnt=71770`）。
- 理由：`LoadUnit`/`StoreUnit` 已由 trigger 命中元素正确计算 `vstart`，但异常地址路径继续使用 `s3_in.fullva` 与 `VMergeBuffer` 的首个 active byte 地址，因此 `mtval` 与真正触发 trigger 的元素地址脱节；C/D 分别暴露 flow 偏移与 mask 首字节，隔离出异常地址选择缺陷。
- 替代解释：未发现程序或参考模型错误；scalar load 与元素 0 均正确，且 `vstart` 在所有失败案例中均正确，说明 trigger 命中判定无误，只有异常地址上报路径错误。
  - 证据：`run/runs/vtrig-selfcheck/emu.log:3-10,27872,27875-27876`；`case/programs/disasm/vtrig.disasm`（`0x80000302: .word 0x0005006b`）

## RTL 分析

- `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1150-1154`：计算 `vecVaddrOffset = triggerVaddr - vecBaseVaddr`；`:1431` 由该 offset 得到 `vstart`，因此 `vstart` 正确。
- `src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1864`：异常输出 `vecldout.vaddr := s3_in.fullva`，回到 flow 起始地址；`StoreUnit.scala:405-409` 存在同类 store 路径。
- `src/main/scala/xiangshan/mem/pipeline/VMergeBuffer.scala:123,285-287,299`：`BaseVMergeBuffer` 使用 `selVaddr + genVFirstUnmask(mask)` 设置 `entry.vaddr`，把 flow 首个 active byte 地址作为异常地址传给下游。
- 结果：`mcontrol6 action=0` 命中非首元素时，`vstart` 指向正确元素而 `mtval` 写成 flow 首地址，违背触发异常应报告实际触发元素虚拟地址的规范要求。
- 本 case 使用 issue 附件中的原始程序四件套，未额外构造新程序；附件 ELF 与源码为精确副本，BIN 由 ELF 导出并与 `build.sh` 重建结果逐字节一致。

## RISC-V 规范分析

- 结论：`violation`（置信度 `high`）。
- 依据：RISC-V Privileged Architecture `v20260120 Official Release`，Volume II §3.1.16 Machine Trap Value (mtval) Register（印刷页 52 / PDF 页 59）：如果 `mtval` 在 load/store 的 breakpoint 等异常时被写为非零值，则 `mtval` 包含 faulting virtual address。程序触发的是非首元素的元素访问，且 `vstart`/`mcause` 已确认落入正确元素路径，实际 `mtval` 却为首地址。
- 限制：`mcontrol6`/Sdtrig 的逐条规范细项未在本轮独立复核，详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析

- 完整波形由 trace-enabled EMU 生成于 `run/wave_full/vtrig-selfcheck.vcd`（12,967,292,736 bytes，SHA256 `b1366ae95ae034e00f82775e817873c94771b1fa11acff4649e774873f40d2cd`），使用 wavekit 0.8.3 解析；报告完成后已清理并保留路径、字节数、SHA256、`complete` 与清理元数据，完整波形不进入 deliver。
- 交付关键窗口：`run/wave/vtrig-selfcheck_window.vcd`（cycles `7337..10337`）；事件文本位于 `run/wave/text/`，清单为 `run/wave/wave_manifest.json`。
- 波形一致性判定：`consistent`（置信度 `high`）。在 `rob_commit` 观察到 bad-trap PC `0x80000302`；在 cycles `7487/16847/26256/37329/46691` 观察到 `mcause=0x3` 的 trap CSR 更新，与日志中的向量 trigger 异常序列一致。
- 限制：目标 PC `0x80000302` 是 bad-trap PC 而非异常 `mepc`，因此 `C5` 为 `unknown`；波形不含可用 UART 信号，`C7` 为 `unknown`。完整分析见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

## 结论

`reproduced`：在精确匹配 commit `e7bab53e66`、`KunminghuV2Config`、1 core 的 RTL EMU 上，`vtrig.bin` 复现了向量 load/store trigger 命中非首元素时 `vstart` 正确但 `mtval` 报告 flow 首地址的错误；RTL 源码、自检输出、波形与规范分析一致，`is_rtl_bug=true`、`deliver=true`。

产物目录 . · [result.json](../run/result.json)
