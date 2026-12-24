# #7028 带程序复现 · reproduced
核心bug:跨页 StoreMisalignBuffer 在 committed 后仍等待 StoreQueue 出队时，ROB 指针推进超过 RobSize=160 导致后续 redirect 使 needFlush 错误命中该已提交 store，flush 清掉 SMB 的高页翻译状态；StoreQueue 随后走 paddrLow+8 fallback，把跨页 store 高 4 字节写到物理相邻页 0x80049000 而非翻译高页 0x8004a000，破坏架构存储语义并使 NEMU difftest 报 store commit mismatch。

## 触发条件合取式

(RTL 提交 9c53db086a3b5bfe7a95a57e18de0e9662d64a38)
∧ (KunminghuV2Config)
∧ (NUM_CORES=1)
∧ (PC=0x800002cc 执行 sd a4,0(t0))
∧ (目标 VA=0x100010ffc)
∧ (存储值=0x8877665544332211)
∧ (8 字节 store 跨越 4KiB 页边界)
∧ (低页 PA=0x80048000)
∧ (高页 PA=0x8004a000)
∧ (高页 PBMT=NC)
∧ (目标 store 在 StoreMisalignBuffer 中拆分为低半 mask=0xf000 与高半 mask=0xf)
∧ (拆分高半 paddr=0x8004a000 送入 StoreQueue 后 SMB 进入 s_block)
∧ (目标 store 于 cycle 5079 在 ROB slot 0 提交且 robIdx flag=1/value=1)
∧ (RobSize=160)
∧ (目标 sqIdx=0x20 在 StoreQueue 中直到 cycle 6124 才出队)
∧ (期间 ROB 指针推进超过 RobSize=160)
∧ (cycle 5416 出现后续 redirect 且其 robIdx flag=0/value=0xd)
∧ (8-bit 环形指针比较使该已提交 store 的 needFlush 误判为真)
∧ (cycle 5417 SMB 在目标 SQ 项出队前被清回 s_idle 且 crossPageWithHit=0)
∧ (cycle 6124 StoreQueue 出队目标项时走 paddrHigh=Cat(paddrLow[47:3],0)+8 fallback)

完整规则：
(RTL 提交 9c53db086a3b5bfe7a95a57e18de0e9662d64a38) ∧ (KunminghuV2Config) ∧ (NUM_CORES=1) ∧ (PC=0x800002cc 执行 sd a4,0(t0)) ∧ (目标 VA=0x100010ffc) ∧ (存储值=0x8877665544332211) ∧ (8 字节 store 跨越 4KiB 页边界) ∧ (低页 PA=0x80048000) ∧ (高页 PA=0x8004a000) ∧ (高页 PBMT=NC) ∧ (目标 store 在 StoreMisalignBuffer 中拆分为低半 mask=0xf000 与高半 mask=0xf) ∧ (拆分高半 paddr=0x8004a000 送入 StoreQueue 后 SMB 进入 s_block) ∧ (目标 store 于 cycle 5079 在 ROB slot 0 提交且 robIdx flag=1/value=1) ∧ (RobSize=160) ∧ (目标 sqIdx=0x20 在 StoreQueue 中直到 cycle 6124 才出队) ∧ (期间 ROB 指针推进超过 RobSize=160) ∧ (cycle 5416 出现后续 redirect 且其 robIdx flag=0/value=0xd) ∧ (8-bit 环形指针比较使该已提交 store 的 needFlush 误判为真) ∧ (cycle 5417 SMB 在目标 SQ 项出队前被清回 s_idle 且 crossPageWithHit=0) ∧ (cycle 6124 StoreQueue 出队目标项时走 paddrHigh=Cat(paddrLow[47:3],0)+8 fallback) ⇒ 高半 4 字节 0x88776655 写入高页翻译后的 PA 0x8004a000 且 PA 0x80049000 保持不变

## 原始 issue 与复现材料

- Issue：#7028 `StoreMisalignBuffer: a cross-page store writes to the wrong page after ROB wraparound`
- 来源：`https://github.com/OpenXiangShan/XiangShan/issues/7028`
- 分支/配置：`kunminghu-v2`；`KunminghuV2Config`；1 core
- RTL commit：`9c53db086a3b5bfe7a95a57e18de0e9662d64a38`（`9c53db086a`，`fix(MMU): drain L2 TLB requests on one-sided stalls (#7018)`，2026-11-20 09:48:02 +0800）
- 精确匹配 EMU：`artifacts/emulator/emu`，SHA256 `7ac5f2f8e34985e5d88b974c4660002f0750bfcc8add5b0fa1f6d406a7223e92`，内嵌与运行期 marker 均 `SHA=9c53db086a, dirty: 0`；`build.log` 记录 `config=KunminghuV2Config threads=16 trace=1 difftest=1 chisel=1`、`--num-cores 1`、`make complete`、`rc=0`
- 参考模型：`artifacts/references/ready-nemu.so`，SHA256 `f0c3361bb8f3e186ad55567918a7e8b93c28341366e02ba354229e825cfb8d0f`；NEMU commit `de1cb67b1a1d1c946ac0e985b869e04470d1719e` 为 `user_supplied_unverified`（`commit_verified=false`）
- 候选程序（4 个，均为 issue 附件原始 `.bin` + 验证过的 `.s` 重建 ELF）：`smbs2_ncbr.bin`、`smbs2_nc48br.bin`、`smbs2_ncnb.bin`、`smbs2_cbr.bin`
- 实际运行（2 次，均 trace-enabled 并生成完整波形）：
  - `run/runs/smbs2_ncbr-nemu/emu.log`：`--diff artifacts/references/ready-nemu.so`，exit_code=1，outcome=`unknown_exit`（helper 将 difftest ABORT 归为该值；日志明确为 `Mismatch for store commits` + ABORT）
  - `run/runs/smbs2_ncbr-selfcheck/emu.log`：`--no-diff`，exit_code=0，outcome=`good_trap`，`HIT GOOD TRAP at pc = 0x80000230`
- 目标指令：`sd a4,0(t0)` @ PC `0x800002cc`（`case/programs/disasm/smbs2_ncbr.disasm`）
- 程序路径：`case/programs/bin/smbs2_ncbr.bin`；同 stem 四件套见 `case/programs/programs.json`

## 运行结果

### 1) NEMU difftest 运行（`smbs2_ncbr-nemu`）

命令：

```text
artifacts/emulator/emu -i case/programs/bin/smbs2_ncbr.bin --diff artifacts/references/ready-nemu.so --ram-size=256MB -C 3000000 --dump-wave-full --wave-path=run/wave_full/smbs2_ncbr-nemu.vcd
```

关键日志（`run/runs/smbs2_ncbr-nemu/emu.log`）：

```text
L5  Core  0's Commit SHA is: 9c53db086a, dirty: 0
L12 Mismatch for store commits
L13 REF commits addr 0x000000008004a000, data 0x000000000088776655, mask 0x0f, pc 0x00000000800002cc
L14 DUT commits addr 0x0000000080049000, data 0x000000000088776655, mask 0x0f, pc 0x0000000080000fec, robidx 0x1
L15 DUT origin: addr 0x0000000080049000, high:0x000000000088776655, low 0x4433221188776655, mask:0x000f
L16 Core 0: ABORT at pc = 0x80001468
```

运行结束：`exit_code=1`，instrCnt=1292，cycleCnt=6074，耗时 50.427 s。difftest 明确报告：参考模型期望高半写入翻译高页 PA `0x8004a000`，DUT 实际写入 PA `0x80049000`，数据均为 `0x88776655`、mask 均为 `0x0f`。

### 2) 自检运行（`smbs2_ncbr-selfcheck`）

命令：

```text
artifacts/emulator/emu -i case/programs/bin/smbs2_ncbr.bin --no-diff --ram-size=256MB -C 3000000 --dump-wave-full --wave-path=run/wave_full/smbs2_ncbr-selfcheck.vcd
```

关键日志（`run/runs/smbs2_ncbr-selfcheck/emu.log`）：

```text
L3     K000... p4433221111111111 q2222222288776655 r3333333333333333
L27928 Core 0: HIT GOOD TRAP at pc = 0x80000230
```

期望值（issue 描述/程序自检）：`p4433221111111111 q2222222222222222 r3333333388776655`。实际 `q` 读到 `0x88776655`、`r` 保持 `0x3333333333`，说明高 4 字节写到了物理相邻页 `0x80049000`，而翻译高页 `0x8004a000` 未被写入。

### 3) 候选程序与对照说明

- 本包实际运行的是 `smbs2_ncbr.bin` 的两次运行。
- 候选目录同时保留 issue 附件中的 `smbs2_nc48br.bin`、`smbs2_ncnb.bin`、`smbs2_cbr.bin` 及其重建四件套；issue 描述给出 ncbr/nc48br 复现、ncnb/cbr 为对照的预期，但本包未实际执行后三个程序，因此不对它们做"实测"结论。
- 四个 ELF 均由已验证 `.s` 使用 `case/programs/src/build.sh` 重建，并在 `case/programs/programs.json` 标记 `elf_kind=reconstructed` 与 `rebuild` 元数据；重建 BIN 与 issue 附件原始 BIN 逐字节一致（SHA256 见 `programs.json`）。

## AI 语义复核

- 语义判定：`matches_issue`；issue 有效性：`valid`；确定性判定：`reproduced`。
- **与 issue 的一致性**：issue 报告的失败现象、错误自检 `q/r` 值、NEMU REF `0x8004a000` vs DUT `0x80049000`、data `0x88776655`、mask `0x0f`、目标指令 `sd a4,0(t0)` @ `0x800002cc` 与包内运行日志、反汇编及波形逐周期证据全部一致。
- **排除程序/参考模型问题**：同一程序在 `--no-diff` 自检中也输出同样的错误 `q/r`，说明不依赖 NEMU；NEMU 参考模型给出正确高页地址 `0x8004a000`；错误地址 `0x80049000` 恰等于 RTL StoreQueue fallback 公式 `Cat(0x80048ffc[47:3],0)+8`，且波形显示正确高页地址 `0x8004a000` 已在 cycle 5075 得到、cycle 5076 送到 sqControl，直至 cycle 5417 被错误 flush 后才丢失。
- **运行时 RTL 缺陷**：程序在精确匹配 commit/config/cores 的 RTL EMU 上实际运行并触发存储地址错误，非构建期、配置或环境差异。
- 详细语义判断与证据行见 `run/result.json` 的 `ai_triage` 字段。

## RTL 分析与最小复现

### 缺陷机制（按精确 commit 源码与波形）

1. **跨页 store 入队与翻译**：`case/programs/src/smbs2_ncbr.s` 在 `stub_smbs`（`0x80000290`）对 VA `0x100010ffc` 执行 `sd a4,0(t0)` 写 `0x8877665544332211`；页表映射低页 PA `0x80048000`、高页 PA `0x8004a000`，并设 PBMT=NC。波形：cycle 5062 SMB 入队（`sqIdx=0x20`, robIdx `flag=1/value=1`）；cycle 5069 检测跨页并拆成低半 `0x100010ffc` mask `0xf000` 与高半 `0x100011000` mask `0xf`；cycle 5072 低半 paddr `0x80048ffc`，cycle 5075 高半 paddr `0x8004a000`；cycle 5076 `splitStoreResp_1_paddr`/`sqControl.paddr=0x8004a000`；cycle 5077 writeBack，cycle 5078 进入 `s_block`。
2. **已提交但长时间等待 SQ 出队**：目标 store 于 cycle 5079 在 ROB slot 0 真实提交（`commitValid=1`, `commit_v=1`, `isCommit=1`, robIdx `flag=1/value=1`）。SMB 的 `s_block` 依赖 StoreQueue 出队；SQ 按队头顺序每 36 周期左右出队一项，目标 `sqIdx=0x20` 直到 cycle 6124 才出队，期间 ROB 指针推进已超过 `RobSize=160`。
3. **ROB 环形指针 `needFlush` 误判**：cycle 5416 后续 redirect `robIdx flag=0/value=0xd` 到达。`src/main/scala/xiangshan/backend/rob/RobBundles.scala:210-212` 定义 `needFlush = flushItself || isAfter(this, redirect.bits.robIdx)`；`utility` 子模块 commit `2f0743f...` 的 `CircularQueuePtr.scala` 中 `>` 为 `differentFlag ^ (this.value > that.value)`。`RobSize=160`（`src/main/scala/xiangshan/Parameters.scala:178`）非 2 的幂、8-bit value 比较在目标 `(flag=1,value=1)` 与 redirect `(flag=0,value=0xd)`（距离 172）上给出错误“更年轻”结果，使 `needFlush` 对已提交 store 误真。
4. **错误 flush 清空 SMB 高页状态**：`src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:641-645` 的 `flush = req_valid && req.uop.robIdx.needFlush(io.redirect)` 在 cycle 5416 为真；cycle 5417 SMB 被清回 `s_idle`，`req_valid=false`、`isCrossPage=false`、`cross4KBPageBoundary=false`，`sqControl.crossPageWithHit` 仍为 0。目标 SQ 项尚未出队。
5. **StoreQueue fallback 写错物理页**：cycle 6124 SQ 出队目标项（`io_sqDeq=1`, deqPtr `0x20`），但 `crossPageWithHit=0`、`crossPageCanDeq=0`、`doDeq=0`；`src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala:1205/1209/1251` 因而走 fallback `paddrHigh = Cat(paddrModule.io.rdata(0)[47:3], 0) + 8`。cycle 6125 实际发两个 sbuffer：`sb0 addr=0x80048ff8 mask=0xf000 data=0x443322110000...`，`sb1 addr=0x80049000 mask=0x000f data=0x887766554433221188776655`。该 `0x80049000 = Cat(0x80048ffc[47:3],0)+8`，使高 4 字节写到错误物理相邻页，而不是已翻译的 `0x8004a000`。

### RTL 最小触发条件（合取式）

- 一条跨 4KiB 页边界的 misaligned store，进入 SMB 并完成拆分翻译后处于 `s_block`；
- StoreQueue 出队较慢，使该 store 在 `s_block` 期间已经 committed，且 ROB 指针在其后推进超过 `RobSize=160`；
- 期间出现一条合法的后续 redirect（程序中的 taken forward branch 循环可稳定触发），其 robIdx 与已提交 store 的 8-bit 环形比较跨过 flag 回绕边界；
- 该 redirect 使 `needFlush` 误真并在 SQ 出队该项前清空 SMB，SQ 出队时取不到 `crossPageWithHit` 的高页 paddr，只能走 `paddrLow+8` fallback。

### 程序与指令证据

- 源码：`case/programs/src/smbs2_ncbr.s`；目标 `sd a4,0(t0)` @ `0x800002cc`，`stub_smbs` @ `0x80000290`；`rt.S` 设置 `mnstatus.NMIE`、清 `mstatus.MDT`、使能 `menvcfg.PBMTE` 并初始化 S-mode/PBMT 页表。
- 反汇编：`case/programs/disasm/smbs2_ncbr.disasm`（`800002cc: 00e2b023 sd a4,0(t0)`）。
- 四件套与 SHA256：`case/programs/programs.json`、`run/result.json:programs`。
- 关键窗口/完整波形分析：`report/wave_analysis_report.md`、`report/wave_analysis.json`、`run/wave/smbs2_ncbr-nemu_window.vcd`；一致性命中 `consistent`（高置信度）。

## RISC-V 规范分析

- 已通过 `/xs-riscv-manual` 核验最新正式版 `v20260120 Official Release`（校验时间 `2026-12-23T10:39:24+08:00`）。
- 关键条款：Privileged Vol II §12.4.1 Addressing and Memory Protection（印刷 p136 / PDF p143）规定 Sv39 页翻译使用 VPN 产生 PPN、12-bit 页内偏移不翻译；§12.8 Svpbmt v1.0（印刷 p141 / PDF p148，Table 43）规定 PBMT=NC（编码 1）为 non-cacheable、idempotent、weakly-ordered，覆盖 PMAs 而不改变地址翻译；§15.5.2 Guest-Page Faults（印刷 p176 / PDF p183）与 Unprivileged Vol I §2.6 Load and Store Instructions（印刷 p34 / PDF p53）说明跨页边界 misaligned access 涉及两次翻译，EEI 可分解处理。
- 结论：跨页 store 的高半必须使用高页独立翻译后的 PA `0x8004a000`；写入 `0x80049000` 违反页翻译与跨页 store 语义，`PBMT=NC` 不构成豁免。本包不依赖 stval/trap CSR 路径，未对未发生的 trap 情况作规范结论。
- 详细规范分析：`report/spec_analysis_report.md`、`report/spec_analysis.json`。

## 结论

- `verdict`: `reproduced`，`reproduced=true`，`program_reproduced=true`，`is_rtl_bug=true`，`deliver=true`
- 证据：精确匹配 EMU 上 NEMU difftest 报 `Mismatch for store commits`（REF PA `0x8004a000` vs DUT PA `0x80049000`，data `0x88776655`，mask `0x0f`）并 ABORT；`--no-diff` 自检输出错误 `q/r` 并 GOOD TRAP；完整波形逐周期确认已提交跨页 store 在 cycle 5417 被后续 redirect 错误 flush，SQ 于 cycle 6125 走 `paddrLow+8` fallback。
- 架构影响：跨页 store 高半写入错误物理页，真正翻译高页保持旧值，违反 RISC-V Sv39 页翻译与跨页 misaligned store 语义。
- 汇总机器可读结果：[result.json](../run/result.json)；版本与子模块：[version.json](../run/version.json)；程序清单：[programs.json](../case/programs/programs.json)。
