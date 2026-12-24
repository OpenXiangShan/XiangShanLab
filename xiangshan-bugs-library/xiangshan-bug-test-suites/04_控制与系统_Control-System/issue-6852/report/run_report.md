# #6852 [Bug] csrr of minstret/instret is not ordered after older instructions (counters missing from waitForwardInOrderCsrReadList) · reproduced

核心bug:waitForwardInOrderCsrReadList 缺少 instret/minstret，使计数器 CSR 读未等待更老指令完成而返回乱序值。

原始 difftest 判定：`reproduced`（`selfcheck_instret_delta_mismatch_and_bad_trap_at_0x80000180`）

RTL 提交 `e7bab53e66dfb3c4a1d11cf9519b0396f8576cae` · Config `KunminghuV2Config`/`KunminghuV2Config` · EMU `matched` · `artifacts/emulator/emu-e7bab53e66dfb3c4a1d11cf9519b0396f8576cae-KunminghuV2Config`
参考模型：`selfcheck`（程序自带差值检查并以 bad trap 结束；附件 Sail 输出仅作规范期望对照，不依赖 NEMU/Spike 参考库）

候选程序 1 个 · 实际运行 1 次
- `instret.bin` 反汇编：`case/programs/disasm/instret.disasm`

## 触发条件合取式

(RTL commit=e7bab53e66dfb3c4a1d11cf9519b0396f8576cae)
∧ (Config=KunminghuV2Config)
∧ (单核 Core 0 运行)
∧ (M 模式裸机程序 instret.bin)
∧ (mcountinhibit=0 使能 instret 与 minstret 计数)
∧ (执行显式 csrr 读取 minstret 或 instret)
∧ (同一计数器两次显式 csrr 之间执行 8 条指令)
∧ (8 条中间指令覆盖独立 addi、依赖 mul 链、ld 与 7 条使用者、2 div 与 6 addi)
∧ (每组 case 重复 4 次读取)
∧ (waitForwardInOrderCsrReadList 不包含 instret 与 minstret)
∧ (Rename 对该 csrr 不设置 waitForward 与 blockBackward)

完整规则：
(RTL commit=e7bab53e66dfb3c4a1d11cf9519b0396f8576cae) ∧ (Config=KunminghuV2Config) ∧ (单核 Core 0 运行) ∧ (M 模式裸机程序 instret.bin) ∧ (mcountinhibit=0 使能 instret 与 minstret 计数) ∧ (执行显式 csrr 读取 minstret 或 instret) ∧ (同一计数器两次显式 csrr 之间执行 8 条指令) ∧ (8 条中间指令覆盖独立 addi、依赖 mul 链、ld 与 7 条使用者、2 div 与 6 addi) ∧ (每组 case 重复 4 次读取) ∧ (waitForwardInOrderCsrReadList 不包含 instret 与 minstret) ∧ (Rename 对该 csrr 不设置 waitForward 与 blockBackward) ⇒ A-E 五组每次两次 csrr 的差值均为 9，程序打印 PASS 并以 a0=0 执行 0x0005006b 正常结束

## 运行结果

- `instret.bin`（raw，`case/attachments/xiangshan-instret-read-order.tar.gz:xiangshan-instret-read-order/instret.elf`）× selfcheck → `bad_trap`（退出码 1，165.324 s，instrCnt=4648，cycleCnt=26499）
  - 日志：`run/runs/instret-selfcheck/emu.log`
  - A（`minstret, 8 addi`）：`0x5 0x0 0x0 0x0`（要求每组 `0x9`）
  - B（`instret, 8 addi`）：`0x5 0x0 0x0 0x0`
  - C（`minstret, 8 mul chain`）：`0x5 0x5 0x0 0x22`
  - D（`minstret, ld + 7 users`）：`0x0 0x0 0x0 0x0`
  - E（`minstret, 2 div + 6 addi`）：`0x0 0x0 0x0 0x0`
  - 打印 `FAIL`；`Core  0's Commit SHA is: e7bab53e66, dirty: 0`；`Core 0: HIT BAD TRAP at pc = 0x80000180`；`Core-0 instrCnt = 4,648, cycleCnt = 26,499`

## AI 语义复核

- 结论：`matches_issue`（置信度 0.99）
- 是否为真实 RTL bug：`true`（依据：精确匹配 commit `e7bab53e66`、`KunminghuV2Config`、1 core 的 RTL EMU 上，A-E 五组 `instret/minstret` 两次读之间的差值均非 9，程序 FAIL 并以 bad trap 结束；RTL 的 `waitForwardInOrderCsrReadList` 缺少这两个计数器，rename 未阻塞旧指令回写。）
- Issue 期望：显式 CSR 读发生在所有可能修改 `instret/minstret` 的更老指令之后，且返回本指令执行前的值；两次 `csrr` 之间 8 条指令的差值必须为 9。
- 实际观察：A/B 为 `0x5 0x0 0x0 0x0`，C 为 `0x5 0x5 0x0 0x22`，D/E 全为 `0x0`；程序打印 `FAIL` 并以 `HIT BAD TRAP at pc=0x80000180` 结束（`instrCnt=4648`、`cycleCnt=26499`）。
- 理由：`instret/minstret` 会在每条更老指令退休时更新；由于它们不在 `waitForwardInOrderCsrReadList` 中，`Rename` 不对这些 `csrr` 设置 `waitForward/blockBackward`，CSR 读可能抢在更老指令提交前执行并返回尚未包含这些指令的旧值，直接解释差值为 0、5、34 等乱序表现。
- 替代解释：不存在 cycle/time 读取时刻未定义的歧义：本复现只使用架构上必须精确统计已退休指令的 `instret/minstret`，且同一段 8 条指令的重复差值稳定暴露顺序错误。
  - 证据：`run/runs/instret-selfcheck/emu.log:3-8,27870,27873-27874`；`case/programs/disasm/instret.disasm`（`0x80000180: .word 0x0005006b`）

## RTL 分析

- `src/main/scala/xiangshan/backend/fu/NewCSR/CSROoORead.scala:10-38`：`waitForwardInOrderCsrReadList` 包含 fflags/fcsr/vstart/status/interrupt 等 CSR，但没有 `instret`、`minstret`，也没有事件计数器。
- `src/main/scala/xiangshan/backend/rename/Rename.scala:290-297`：对不在该列表中的 CSRR 不设置 `waitForward`/`blockBackward`，因此计数器 CSR 读不会等待更老指令。
- 结果：CSR 读可能在更老指令提交或更新计数器前取值，违背显式 CSR 读必须排在可能修改该 CSR 的更老指令之后的架构顺序要求。
- 本 case 使用 issue 附件中的原始程序四件套，未额外构造新程序；附件 ELF 与源码为精确副本，BIN 由 ELF 导出并与 `build.sh` 重建结果逐字节一致。

## RISC-V 规范分析

- 结论：`violation`（置信度 `high`）。
- 依据：RISC-V Unprivileged Architecture `v20260120 Official Release`，Volume I §6.1 CSR Instructions（印刷页 49 / PDF 68）明确 `instret` 这类可能被指令执行副作用修改的 CSR 在显式读时返回指令执行前的值；§6.1.1 CSR Access Ordering（印刷页 49 / PDF 68）要求 CSR 访问排在所有可能修改或受该 CSR 状态影响的更老指令之后。实际 RTL 未保证该顺序。
- 详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`。

## 波形分析

- 完整波形由 trace-enabled EMU 生成于 `run/wave_full/instret-selfcheck.vcd`（5,081,818,745 bytes，SHA256 `25c9f50fdb624d5418ad78f6bedaaa4e3d133a99ee6a51938c993decf67fe00e`），使用 wavekit 0.8.3 解析；报告完成后已清理并保留路径、字节数、SHA256、`complete` 与清理元数据，完整波形不进入 deliver。
- 交付关键窗口：`run/wave/instret-selfcheck_window.vcd`（cycles `26398..26554`）；事件文本位于 `run/wave/text/`，清单为 `run/wave/wave_manifest.json`。
- 波形一致性判定：`consistent`（置信度 `medium`）。窗口在 cycles `26548..26554` 的 `rob_commit` 观察到目标 bad-trap PC `0x80000180`，与日志和反汇编一致；但窗口未读取到 trap CSR 更新，内部 `instret/minstret` CSR 总线也未采样，因此 `C5`、`C7` 为 `unknown`，架构差值证据来自程序自检输出和日志。完整分析见 `report/wave_analysis_report.md` 与 `report/wave_analysis.json`。

## 结论

`reproduced`：在精确匹配 commit `e7bab53e66`、`KunminghuV2Config`、1 core 的 RTL EMU 上，`instret.bin` 复现了 `csrr(instret/minstret)` 未等待更老指令完成而返回乱序计数差值的错误；RTL 源码、自检输出、波形 PC 对账与规范分析一致，`is_rtl_bug=true`、`deliver=true`。

产物目录 . · [result.json](../run/result.json)
