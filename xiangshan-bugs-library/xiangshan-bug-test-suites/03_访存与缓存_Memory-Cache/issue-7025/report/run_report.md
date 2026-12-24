# #7025 带程序复现 · reproduced

核心bug:StoreQueue.scala:1203-1205 在第二出队端口仅凭完整 ROB tag 相等把相邻向量 flow 的 hasException 继承给复用同一 ROB tag 的 trap 入口标量 FSD，使 L1250 的 toSbufferVecValid/vecValid 被置为 0，标量 FSD 不写 Sbuffer 而被静默丢弃；后续 FENCE 后的 load 读到旧哨兵 0x8877665544332211，违反 RV64 FSD 存储语义与 RVWMO Load Value Axiom。

## 触发条件合取式

(RTL 提交 1fd6f257469ba99a00004595c92a3e5d482e9619)
∧ (KunminghuV2Config)
∧ (NUM_CORES=1)
∧ (mstatus.VS=1)
∧ (mstatus.FS=1)
∧ (satp=0（Bare 地址翻译）)
∧ (PMP 将 0x80300000 起的页面配置为 S 模式可读但不可写)
∧ (medeleg 将 cause 7（store/AMO access fault）委托给 S 模式)
∧ (stvec=0x80000240)
∧ (vsse32.v 在 S 模式执行)
∧ (执行 vsse32.v v8,(t2),t4（PC=0x80000228）)
∧ (vsetvli 将向量配置设为 e32、m8)
∧ (vl=32)
∧ (t2=0x802ffc00)
∧ (t4=64)
∧ (vsse32.v 的第 16 号元素地址为 0x80300000)
∧ (vsse32.v 在元素 16 触发 store access fault)
∧ (scause=7)
∧ (vstart=16)
∧ (trap 返回后、vsse32.v 之前额外执行标量存储 sd s0,8(t2))
∧ (trap 入口 PC=0x80000240 的首条指令为 fsd ft0,0(sp))
∧ (trap 入口执行时 sp=0x80040000)
∧ (trap 入口执行时 ft0=0x123456789abcdef0)
∧ (trap 入口执行前 mem[0x80040000]=0x8877665544332211)
∧ (故障向量指令的最后一个 flow 与 trap 入口标量 FSD 同时被 StoreQueue 双出队端口选中)
∧ (该向量末 flow 的 isVec=1 且 hasException=1)
∧ (该 FSD 条目的 isVec=0 且 hasException=0)
∧ (两条 StoreQueue 条目具有相同的完整 ROB tag)

完整规则：
(RTL 提交 1fd6f257469ba99a00004595c92a3e5d482e9619) ∧ (KunminghuV2Config) ∧ (NUM_CORES=1) ∧ (mstatus.VS=1) ∧ (mstatus.FS=1) ∧ (satp=0（Bare 地址翻译）) ∧ (PMP 将 0x80300000 起的页面配置为 S 模式可读但不可写) ∧ (medeleg 将 cause 7（store/AMO access fault）委托给 S 模式) ∧ (stvec=0x80000240) ∧ (vsse32.v 在 S 模式执行) ∧ (执行 vsse32.v v8,(t2),t4（PC=0x80000228）) ∧ (vsetvli 将向量配置设为 e32、m8) ∧ (vl=32) ∧ (t2=0x802ffc00) ∧ (t4=64) ∧ (vsse32.v 的第 16 号元素地址为 0x80300000) ∧ (vsse32.v 在元素 16 触发 store access fault) ∧ (scause=7) ∧ (vstart=16) ∧ (trap 返回后、vsse32.v 之前额外执行标量存储 sd s0,8(t2)) ∧ (trap 入口 PC=0x80000240 的首条指令为 fsd ft0,0(sp)) ∧ (trap 入口执行时 sp=0x80040000) ∧ (trap 入口执行时 ft0=0x123456789abcdef0) ∧ (trap 入口执行前 mem[0x80040000]=0x8877665544332211) ∧ (故障向量指令的最后一个 flow 与 trap 入口标量 FSD 同时被 StoreQueue 双出队端口选中) ∧ (该向量末 flow 的 isVec=1 且 hasException=1) ∧ (该 FSD 条目的 isVec=0 且 hasException=0) ∧ (两条 StoreQueue 条目具有相同的完整 ROB tag) ⇒ 该 trap 入口标量 FSD ft0,0(sp) 将 0x123456789abcdef0 写入 0x80040000，FENCE rw,rw 之后的检查 load 读取该值并通过比较进入成功循环 0x80002534

## 判定摘要

| 字段 | 值 |
| --- | --- |
| verdict | `reproduced` |
| reproduced | `true` |
| is_rtl_bug | `true` |
| deliver | `true` |
| program_reproduced | `true` |
| issue_validity | `valid` |
| deterministic_verdict | `reproduced` |
| deterministic_evidence | `selfcheck_terminal_pc_limit_0x80002578` |
| reference / model | `selfcheck`（`--no-diff` 程序内哨兵/期望值自检；无外部参考模型 diff） |
| RTL commit | `1fd6f257469ba99a00004595c92a3e5d482e9619`（运行时 EMU marker `Core  0's Commit SHA is: 1fd6f25746, dirty: 0`） |
| 配置 / 核数 | `KunminghuV2Config` / 1 core |
| EMU | `artifacts/emulator/emu-1fd6f257469ba99a00004595c92a3e5d482e9619-KunminghuV2Config`（295,657,344 bytes，SHA256 `8a1e9e10d79aa45270c852d5d6f9777ac1b9f83169599edd07fda40d634b19e0`，trace-enabled VCD） |
| 目标 PC / 指令 | `0x80000228`：`0bd3e427 .insn 4, 0x0bd3e427`（`vsse32.v v8,(t2),t4`） |
| 失败循环 PC | `0x80002578`（`j 0x80002578`）；成功循环 PC `0x80002534`（`j 0x80002534`） |
| 波形分析 | `run/wave/` 关键窗口 + `report/wave_analysis_report.md`；bug 一致性判定 `consistent`（confidence `high`） |
| 规范分析 | `report/spec_analysis_report.md`（Unprivileged ISA v20260120 §22.3、§18.1.4.1）；overall verdict `violation` |

## 输入与程序构造

- Issue 输入为 `issue-7025` 的 `description.md`、`metadata.json` 与附件 `kunminghu-v2-SQ6976D01-reproducer-20261121.zip`，附件含预编译 `SQ6976D01.elf`、`run.log` 与被动观测 FST；`metadata.json` 标明 `has_comments=false`，输入目录没有评论文件，未抓取评论。
- 保留原始 ELF 与按反汇编重建的 `.s`、BIN、disasm 作为四件套；另依据原始反汇编构造最小变体 `SQ6976D01_repro`（`kind: "built"`，`origin: "constructed/case/programs/src/SQ6976D01_repro.s"`）：
  - `case/programs/bin/SQ6976D01.bin` SHA256 `3e83b54a31fd7b2941b4dfff71fbb4c9c2cec8a9f2cf7de1c2687f7d8b8f8c0d`
  - `case/programs/elf/SQ6976D01.elf` SHA256 `220cada09b9489ee37f4d6fe1408a9a9db0d4b4404fb0759f4c470aefca35aa1`（与附件 ELF 逐字节一致）
  - `case/programs/disasm/SQ6976D01.disasm` SHA256 `b3308308466515d9b338f1d56fcf8627f82cf53836d2a487e91513f7d76ead28`
  - `case/programs/src/SQ6976D01.s` SHA256 `b3d838981abacc00fcc1a7a73d624f56d6b4a01c35b1377c8236a22e0b66f288`
  - `case/programs/bin/SQ6976D01_repro.bin` SHA256 `64b4ad2f98f8954ceeb6f9adbed3e675b114743e158a35c6975a270f23e69b03`
  - `case/programs/elf/SQ6976D01_repro.elf` SHA256 `fc13983a7d80c34b8ba527b9f53ffc5ec17bfd63689fb72e6d0cfee7e9a5443f`
  - `case/programs/disasm/SQ6976D01_repro.disasm` SHA256 `36c07c2e071e34a832d91d660eca1035fce08a54e780363e6eb6536d994bff5c`
  - `case/programs/src/SQ6976D01_repro.s` SHA256 `3bacc8ca286e1d07a5067e511706a81b87df5c0cdf87cf46cc35a514824f2b99`
  - 重建脚本：`case/programs/src/build_elf.py` SHA256 `10edaf3585f168f918d8c9417674973137783d4467b2281c086b024895c5d70a`、`case/programs/src/build.sh` SHA256 `c0454d0f4c050711e010c31eb7bd3c5b431c1de505599fa8cc748bd9fbda8e9e`
- 重建验证：使用 `case/programs/src/build.sh` 在隔离目录重新汇编/链接后，两个 stem 的 ELF、BIN、disasm 与保留件逐字节一致；完整记录见 `case/programs/programs.json`。
- 最小变体补丁（仅改两处、不改变 issue 架构触发条件）：
  - `0x80000198`：`addi t0,t0,464`（原为 `512`），使 `mret` 返回到代码洞 `0x800001d0`。
  - `0x800001d0`：`0083b423 sd s0,8(t2)`（向未使用的 `0x80040008` 写哨兵，占一个 StoreQueue 槽位并偏移出队对齐），`0x800001d4`：`02c0006f j 0x80000200` 跳回原向量存储路径。
  - 变体仍保持 `vsse32.v v8,(t2),t4` 元素 16 访问 `0x80300000` 触发 store access fault、S trap 入口 `0x80000240` 首条指令 `fsd ft0,0(sp)`、`sp=0x80040000`、`ft0=0x123456789abcdef0` 与旧哨兵 `0x8877665544332211` 不变。

## 运行命令与观测结果

### 运行记录

两个程序均使用同一精确匹配的 trace-enabled EMU，命令和工作目录均以包根目录为基准：

```bash
artifacts/emulator/emu-1fd6f257469ba99a00004595c92a3e5d482e9619-KunminghuV2Config \
  -i case/programs/elf/SQ6976D01_repro.elf \
  --no-diff -I 4000 -C 50000 \
  --dump-wave-full --wave-path=run/wave_full/SQ6976D01_repro-selfcheck.vcd \
  --seed=1
```

原始附件程序的对照命令相同，仅将输入替换为 `case/programs/elf/SQ6976D01.elf` 与对应的波形路径。

- 变体运行目录：`run/runs/SQ6976D01_repro-selfcheck/`（`command.json`、`result.json`、`emu.log`、`environment.json`）
  - `outcome=limit`、`exit_code=0`、`timed_out=false`、`duration_seconds=23.477`、`timeout_seconds=300.0`
  - 关键日志：`run/runs/SQ6976D01_repro-selfcheck/emu.log` L27914 `Core  0's Commit SHA is: 1fd6f25746, dirty: 0`；L27922 `Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x80002578`；L27923 `Core-0 instrCnt = 4,000, cycleCnt = 9,245, IPC = 0.432666`
  - 自检期望正则 `Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x80002578` 命中，outcome `limit` 命中，`selfcheck.matches_expected=true`；未出现 `RESULT` 行（程序以成功/失败循环 PC 作为判据）。
- 原始附件对照运行目录：`run/runs/SQ6976D01-selfcheck/`
  - `outcome=limit`、`exit_code=0`、`timed_out=false`、`duration_seconds=37.841`、`timeout_seconds=900.0`
  - 关键日志：`run/runs/SQ6976D01-selfcheck/emu.log` L27914 同样显示匹配 commit marker；L27922 `Core 0: EXCEEDING CYCLE/INSTR LIMIT at pc = 0x80002538`；L27923 `Core-0 instrCnt = 4,001, cycleCnt = 15,146, IPC = 0.264162`
  - 该原始 ELF 在此独立执行配置下到达成功循环 `0x80002538`，未进入失败循环 `0x80002578`；作为对照 run 保留。差异原因是原始程序的 StoreQueue 双出队槽位对齐未使故障向量末 flow 与同 ROB tag 的 trap 入口 FSD 同时出队。
- 两个 run 均采集到 `complete=true` 的完整 VCD（见 `run/wave/wave_manifest.json` 与 `run/result.json`），并在分析完成后清理，仅保留路径、字节数、SHA256 与清理元数据。

## RTL 分析

以下 RTL 引用均相对于 XiangShan 仓库，commit 为 `1fd6f257469ba99a00004595c92a3e5d482e9619`。

### 缺陷机制与源码摘录

- `src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:1203-1205`：

```scala
val exceptionValid = if(i == 0) hasException(rdataPtrExt(0).value) else {
  hasException(rdataPtrExt(i).value) || (hasException(rdataPtrExt(i-1).value) && uop(rdataPtrExt(i).value).robIdx === uop(rdataPtrExt(i-1).value).robIdx)
}
```

  第二出队端口（`i=1`）在自身条目 `hasException=0` 时，只要相邻前一条目 `hasException=1` 且两者完整 `robIdx` 相等，就把前一条目的异常继承给当前条目。

- `StoreQueue.scala:1208`：

```scala
val vecHasExceptionFlagValid = vecExceptionFlag.valid && isVec(ptr) && vecExceptionFlag.bits.robIdx === uop(ptr).robIdx
```

- `StoreQueue.scala:1250`：

```scala
val toSbufferVecValid = (!isVec(ptr) || (vecMbCommit(ptr) && allvalid(ptr) && vecNotAllMask)) && !exceptionValid && !vecHasExceptionFlagValid
```

  右侧 `vecValid` 使用 `toSbufferVecValid`。当故障向量指令（`vsse32.v`）在元素 16 触发 store access fault 被 trap 后，向量指令的最后一个 flow 在 StoreQueue 中仍为 `isVec=1` 且 `hasException=1`；trap 入口处 `fsd ft0,0(sp)` 的标量 StoreQueue 条目标记 `isVec=0`、`hasException=0`，但由于 ROB tag 复用而具有与该向量 flow 相同的完整 `robIdx`。两者在同一周期被 StoreQueue 双出队端口选中时，`exceptionValid` 被错误置 1，`vecValid`/`toSbufferVecValid` 变为 0，标量 FSD 不写 Sbuffer，随后 StoreQueue 正常完成并释放该条目，地址 `0x80040000` 保留旧哨兵 `0x8877665544332211`。

### 上游修复对照

- 本地 XiangShan 仓库上游修复 commit：`86dbad9bf4306449ae9069baff3c58a47af0b8e4 fix(StoreQueue): isolate vector exceptions across instructions (#7061)`，提交信息含 `Fixes #7025`。修复引入 `previousVecLastFlow`、同/不同向量指令区分与 `vecExceptionFlagCancel`，使向量异常不再仅凭 ROB tag 相等传播到不同指令的标量 store。

### 波形闭环证据（`report/wave_analysis_report.md` / `report/wave_analysis.json`）

- 强制波形分析覆盖两个 run 的完整 VCD，每个 run 的 C1-C6 均 `pass`（C7 UART 复核因无 `RESULT` 行且波形未提供 UART 信号而为 `unknown`），综合 `bug_consistency.verdict=consistent`（confidence `high`）。
- 目标 PC 锚点：反汇编 `0x80000228` 为 `0bd3e427 .insn 4, 0x0bd3e427`（`vsse32.v v8,(t2),t4`）；波形 ROB commit PC 观察到该 PC（两个 run 各 13 个事件）。
- trap CSR 证据：对照 run 在 cycle 4946/4988 观察到 `scause=0x7, sepc=0x80000228`；变体 run 在 cycle 4964/5006 观察到 `scause=0x7, sepc=0x80000228`，与 issue 报告的 `scause=7`、`vstart=16` 及 store access fault 一致。
- 完整波形交叉核对（`SQ6976D01_repro-selfcheck`）：故障向量指令末 flow 位于 StoreQueue 槽位 34（地址 `0x803003c0`，`isVec=1`、`hasException=1`、`robIdx=94`），trap 入口标量 FSD 位于槽位 35（地址 `0x80040000`，`isVec=0`、`hasException=0`、`robIdx=94`）；双出队同周期选中后，FSD 的输出 `vecValid=0`、`toSbufferVecValid=0`，Sbuffer 无写入，随后 FENCE 后的检查 load 读回旧哨兵 `0x8877665544332211`，在 `0x80000404` 比较失败并跳转 `0x80002578`。
- 原始附件对照 run 的槽位对齐不同（向量末 flow 槽位 33 地址 `0x803003c0`，标量 FSD 槽位 34 地址 `0x80040000`，两者未同周期配对），因此到达成功循环 `0x80002538`；该对照支持“仅双出队同周期 ROB tag 误配对触发缺陷”的归因，而非程序不可运行或环境失配。

## AI 语义复核

- **Issue 有效性**：`valid`。Issue `#7025`（`[Bug] Kunminghu-v2: vector-store exception propagates to a later scalar FSD after ROB tag reuse, silently dropping the store`）描述 `kunminghu-v2` 上向量 store 异常在 ROB tag 复用后传播到后续标量 FSD 并静默丢弃存储；属于可运行的运行时 RTL 缺陷，不是配置/构建问题或预期行为。
- **是否复现 issue**：`reproduced=true`（AI semantic verdict `matches_issue`，confidence `0.99`）。在精确匹配 commit/config/cores 的 trace-enabled EMU 上，构造的最小变体到达失败循环 PC `0x80002578`（`outcome=limit`、`exit_code=0`、`instrCnt=4000`、`cycleCnt=9245`、自检正则命中），失败现象与 issue 描述的标量 FSD 被静默丢弃、检查 load 读回旧哨兵 `0x8877665544332211` 一致。
- **是否运行时 RTL bug**：`is_rtl_bug=true`。`StoreQueue.scala:1203-1205` 仅在 ROB tag 相等时继承相邻向量 flow 异常，`StoreQueue.scala:1250` 用该异常清零 `toSbufferVecValid`/`vecValid`，导致标量 FSD 未发起 Sbuffer 写入却被正常释放；这是 RTL 运行时逻辑缺陷，非参考模型/环境失配。
- **替代解释排查**：不是程序未进入 trap 或 CSR 状态错误（波形 `scause=0x7, sepc=0x80000228` 且 `stvec=0x80000240`）；不是访存地址/数据/mask 错误（FSD 条目地址 `0x80040000`、数据 `0x123456789abcdef0`、mask `0xff` 正确进入 StoreQueue）；不是外部 difftest 失配（本次 `--no-diff` 程序内自检）；不是原始 ELF 本身与 issue 不符导致的不可复现（原始 ELF 也正确进入 trap 并运行，只是未形成双出队 ROB tag 误配对，变体仅偏移槽位对齐即稳定复现）。
- **交付判定**：`deliver=true`。匹配 EMU 运行成功、程序四件套与重建校验完整、RTL 波形与规范分析闭环、`bug_consistency.verdict=consistent`、规范综合判定 `violation`。
- **已知限制**：仅验证 `KunminghuV2Config`、1 core、`-I 4000 -C 50000 --seed=1`；未做 fixed RTL 对照运行（仅通过上游修复 commit 源码对照确认修复方向）；完整波形分析未覆盖所有 StoreQueue 内部握手信号，仅通过关键槽位/出队信号交叉核对；UART RESULT 子检查为 `unknown`（程序无 UART RESULT 行）。

## 波形与规范结论

### 波形

- 完整波形：
  - `run/wave_full/SQ6976D01-selfcheck.vcd`：3,158,359,503 bytes，SHA256 `0453107f2571f7d45a6158d77b962de3c12eee7edb8da2f1e4a3c31cee06a717`，`complete=true`
  - `run/wave_full/SQ6976D01_repro-selfcheck.vcd`：1,904,559,986 bytes，SHA256 `55601a7b6dbbe1c226e3c10d41c7b956721b88429413747c9707c7428f4ddc6c`，`complete=true`
  - 以上完整波形仅在 workplace 分析与报告期间使用，收尾时清理并保留路径、字节数、SHA256、`complete`、`purged`/`purged_at`/`purge_reason` 元数据；不进入 `deliver/`、`manifest.json` 或 `SHA256SUMS`。
- 交付窗口（`run/wave/`）：
  - `run/wave/SQ6976D01-selfcheck_window.vcd`：37,371 bytes，SHA256 `b44129a3b975aea6d7dcf44a0d1126b72e7d0d4e41d04db41352615109f4bc0f`，cycles 4752..5288
  - `run/wave/SQ6976D01_repro-selfcheck_window.vcd`：37,567 bytes，SHA256 `7d38daf4674762b6a31ae9863d237925443403ef2d9862be7a6ff847fce237eb`，cycles 4770..5306
  - `run/wave/text/SQ6976D01-selfcheck_events.txt`：6,546 bytes，SHA256 `e2a8e87195edc085b214f026acead30d9117f3e0d6a5e04a512291fbcc277907`
  - `run/wave/text/SQ6976D01_repro-selfcheck_events.txt`：6,553 bytes，SHA256 `4b89ae60cba4e2928e80272433182fe5e6efffaf60584f4e13673a8d2ac86ee2`
  - 清单：`run/wave/wave_manifest.json`；报告：`report/wave_analysis_report.md`、`report/wave_analysis.json`；一致性判定 `consistent`（`high`）。

### 规范

- 已通过 `/xs-riscv-manual` 核验最新正式版（active edition `v20260120`，status up to date，来源 `https://docs.riscv.org/reference/isa/`），规范分析详见 `report/spec_analysis_report.md` 与 `report/spec_analysis.json`；综合判定 `violation`（confidence `high`）。
- 主要依据：
  - Unprivileged ISA v20260120 §22.3 Double-Precision Load and Store Instructions（印刷页 122 / PDF 页 141）：FSD 将双精度浮点寄存器值写入内存且不修改传输位；`sp=0x80040000` 自然对齐且 `ft0=0x123456789abcdef0` 时，trap 入口 FSD 必须把这 64 位写入 `0x80040000`。
  - Unprivileged ISA v20260120 §18.1.4.1 Load Value Axiom（印刷页 89 / PDF 页 108）：load 看到的字节值必须是全局内存序中最新写入该字节的 store 值；本单 hart 程序在 FSD 与检查 load 之间无其他写入 `0x80040000` 的 store，且中间有 FENCE，load 必须返回 `0x123456789abcdef0`，返回旧哨兵 `0x8877665544332211` 是不允许的结果。

## 结论

- 判定：`verdict=reproduced`、`reproduced=true`、`is_rtl_bug=true`、`program_reproduced=true`、`deliver=true`。
- 核心根因位于 `StoreQueue.scala:1203-1205` 的跨指令异常继承与 `StoreQueue.scala:1250` 的 `vecValid` 门控；最小变体在匹配 RTL EMU 上稳定到达失败循环 `0x80002578`，波形一致性 `consistent`，规范判定 `violation`，满足全部自动交付门禁。
- 交付目录：`deliver/issue-7025/`（与 workplace 同步，不含 `run/wave_full/**`）；结构化结果：`run/result.json`、`run/version.json`。
