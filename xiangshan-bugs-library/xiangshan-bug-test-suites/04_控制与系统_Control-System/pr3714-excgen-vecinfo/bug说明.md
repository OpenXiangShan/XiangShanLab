# #3714 同一 robIdx 的向量异常信息合并必须整组赋值

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`19870d35a9c22a6a1ff24008e5a16b426cc68a9f`
  （2024-10-12 14:24:54 +0800，Xuan Hu，
  “fix(ExceptionGen): assign vector exception info when robidxes equal (#3714)”），
  1 个文件、+13/−2：`backend/rob/ExceptionGen.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3714
- 清单条目（`build/index_101_200.tsv` 序号 124）：
  “same robIdx vector uops update exception info repeatedly (A)
  ∧ trigger merged by OR (B) ∧ vstart chosen only by isVecUpdate (C)
  ⇒ vector exception info taken from wrong uop
  ⇒ trigger/vstart/nf/vsew/vlmul mismatch; temporal relation not specified”
- Bug 版本 emu：`emu-b7a4433de848ddb530308562256a8667f76eaad6`
  （292,805,176 B，md5 `f45b758b1355796cad2b9034d6e3ccd5`）
- 反向对照 emu：`emu-19870d35a9c22a6a1ff24008e5a16b426cc68a9f`
  （292,587,384 B，md5 `8bb92514ef76dfebd2ad0b1c512b12b2`）
- 测试程序：`pr3714_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3714_repro.baseline.log`、`pr3714_repro.fixed.log`
  （保留 emu 的 `[PERF ]` 输出，未做删减）
- 类别：`backend` / ROB / 向量异常信息（ExceptionGen 同 robIdx 合并）

## 缺陷（来自 diff）

`ExceptionGen` 在同一个 robIdx 的两条报告相遇时进入合并分支。
改前（`b7a4433d`）只更新了其中一部分字段：

```scala
current.exceptionVec := Mux(isVecUpdate, s1_out_bits.exceptionVec, current.exceptionVec)
current.flushPipe   := (s1_out_bits.flushPipe || current.flushPipe) && !s1_out_bits.exceptionVec.asUInt.orR
current.replayInst  := s1_out_bits.replayInst || current.replayInst
current.singleStep  := s1_out_bits.singleStep || current.singleStep
current.trigger     := (s1_out_bits.trigger | current.trigger)     // 按位 OR
current.vstart      := Mux(isVecUpdate, s1_out_bits.vstart, current.vstart)
// hasException / vstartEn / isVecLoad / isVlm / isStrided / isIndexed /
// isWhole / nf / vsew / veew / vlmul 都没有赋值
```

修复（`19870d35`）在 `isVecUpdate` 时把整组向量异常信息都从
`vstart` 更小的那条报告拷贝过来，`trigger` 也改为选择而不是 OR：

```scala
current.hasException := Mux(isVecUpdate, s1_out_bits.hasException, current.hasException)
...
current.trigger      := Mux(isVecUpdate, s1_out_bits.trigger, current.trigger)
current.vstart       := Mux(isVecUpdate, s1_out_bits.vstart, current.vstart)
current.vstartEn     := Mux(isVecUpdate, s1_out_bits.vstartEn, current.vstartEn)
current.isVecLoad    := Mux(isVecUpdate, s1_out_bits.isVecLoad, current.isVecLoad)
current.isVlm / isStrided / isIndexed / isWhole / nf / vsew / veew / vlmul ...
```

注意 `isVecUpdate = s1_out_bits.vstart < current.vstart || !current.vstartEn`：
入队路径（enq）填的 `vstartEn` 恒为 false，所以只要是“入队报告 + 写回异常”
合并，就必然 `isVecUpdate = true`，正是修复要处理的场景。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4

共 4 个条件必须同时成立。

- **C1**：在 **CSR `vstart` 非 0** 时解码一条向量 load。`DecodeUnitComp.scala` 在 `vstartReg =/= 0` 时会给 uop0 和最后一个 uop 置 `flushPipe` （第 197/1946 行，用于“最后一条 uop 把 vstart 改回 0”）；
- **C2**：该 `flushPipe` 让 ExceptionGen 在**入队路径**登记一条同 robIdx 的报告： `hasException = false`、`flushPipe = true`、`vstartEn = false`、 `isVecLoad = false`、`vstart = 0`。该指令仍会正常派发/执行 （`flushPipe` 不阻止 `canEnterDpq`）；
- **C3**：这条 load 在元素 4 处访问 PMP 拒绝页，写回路径上报 `exceptionVec = accessFault`、`vstartEn = true`、`vstart = 4`、 `isVecLoad = true` 的同 robIdx 报告；
- **C4**：两条报告在 ExceptionGen 合并，`isVecUpdate = true`。

### 原始说明

1. 在 **CSR `vstart` 非 0** 时解码一条向量 load。`DecodeUnitComp.scala`
   在 `vstartReg =/= 0` 时会给 uop0 和最后一个 uop 置 `flushPipe`
   （第 197/1946 行，用于“最后一条 uop 把 vstart 改回 0”）；
2. 该 `flushPipe` 让 ExceptionGen 在**入队路径**登记一条同 robIdx 的报告：
   `hasException = false`、`flushPipe = true`、`vstartEn = false`、
   `isVecLoad = false`、`vstart = 0`。该指令仍会正常派发/执行
   （`flushPipe` 不阻止 `canEnterDpq`）；
3. 这条 load 在元素 4 处访问 PMP 拒绝页，写回路径上报
   `exceptionVec = accessFault`、`vstartEn = true`、`vstart = 4`、
   `isVecLoad = true` 的同 robIdx 报告；
4. 两条报告在 ExceptionGen 合并，`isVecUpdate = true`。

改后：`vstartEn/vstart/isVecLoad` 都到达 ROB，异常提交时
`io.csr.vstart` 被写成 4，并启动 VecExcpMod 的旧/新 vd 合并；
改前：`exceptionVec`、`vstart` 被更新，但 `vstartEn/isVecLoad` 仍是
入队报告的 false，于是 `io.csr.vstart.valid = false`（vstart 停在旧值 1），
`vecExcpInfo.valid = false`（不启动合并）。

## 测试程序

`pr3714_repro.S`：

1. M：`mtvec=m_trap`；PMP entry0 TOR [0, 0x80200000) R/W/X，
   entry1 TOR [0x80200000, 0x80201000) 无权限，
   entry2 TOR [0x80201000, 2^48) R/W/X；`mstatus.FS/VS=Initial`；
   `0x801FFFF4/8/C = 0x55555555`；`medeleg=0`；`MPP=S`；`mret` 进 S；
2. S：`vsetvli s10, 32, e32, m8, tu, mu`，`vmv.v.x` 把 v8..v15
   （32 个 e32 元素）置为 `0xAAAAAAAA`；然后
   ```asm
     li a0, 0x801FFFF0
     li t0, 1
     csrw vstart, t0      # 0 -> 1，NewCSR vstartChange 触发冲刷，
                          # 使后面的 vle 以 vstart = 1 重新解码
   vle_insn:
     vle32.v v8, (a0)     # 从元素 1 开始；元素 4 (= 0x80200000) 越界
     ecall                # 若没有取到 trap 才会执行
   ```
   元素 1..3 读到 `0x55555555`，元素 4 落在拒绝页，
   提交时触发 load access fault（`mcause 5`，`vstart 4`，
   `mtval 0x80200000`）；
3. M handler：先读 `mcause/mepc/mtval/vstart`（`vstart` 必须在
   任何向量指令之前读），再用 `vse32.v` 把 v8..v15 整组存出，
   逐元素检查：
   - `vd[0] = 0xAAAAAAAA`（低于初始 vstart，保持旧值）；
   - `vd[1..3] = 0x55555555`（本指令完成的元素）；
   - `vd[4..31] = 0xAAAAAAAA`（tail，应为指令前旧数据）；
   并要求 `mcause=5`、`mepc=vle_insn`、`mtval=0x80200000`、
   `vstart=4`，全部满足打印 `PASS pr3714`，否则 `BUG pr3714`。

## 复现结果

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `b7a4433d` | `M_TRAP`；`mcause 0x5`，`mepc 0x800000ec`（= `vle_insn`），`mtval 0x80200000`；**`vstart 0x1`**（停在 CSR 写 `vstart` 后的旧值）；vd 元素 `[0]=0xaaaaaaaa`、`[1..3]=0x55555555`、`[4..31]=0xaaaaaaaa`，`mismatches 0`；`BUG pr3714 stale vector exception info merged for equal robIdx` | HIT GOOD TRAP，pc 0x800003c6，instrCnt 6,580 / cycleCnt 39,599 / IPC 0.166166 |
| fix emu `19870d35` | `M_TRAP`；`mcause 0x5`，`mepc 0x800000ec`，`mtval 0x80200000`；**`vstart 0x4`**；vd 同上，`mismatches 0`；`PASS pr3714 vector exception info matches the smaller-vstart uop` | HIT GOOD TRAP，pc 0x800003c6，instrCnt 6,591 / cycleCnt 39,677 / IPC 0.166116 |

- 两版的异常成因、`mepc`、`mtval` 完全一致，唯一架构可见的差异是
  **trap 后 `vstart` CSR 的值**：修复版为第一个出错元素 4，
  bug 版仍是 1；
- 该差异与 RTL 推导一一对应：bug 版合并后
  `exceptionDataRead.bits.vstartEn` 仍为 false
  （入队报告的值未被修复逻辑覆盖），因此 ROB 的
  `io.csr.vstart.valid = RegNext(Mux(exceptionHappen, vstartEn, resetVstart))`
  为 false，`vecExcpInfo.valid = exceptionHappen && vstartEn && isVecLoad`
  也为 false（不启动 VecExcpMod 合并）；
- 本例中 vd 在 bug 版也保持完好，原因是 `tu`（tail undisturbed）的
  向量 load 在写回时会把 tail 元素按旧数据写入；因此 vd 不能作为
  本场景的判据，`vstart` 才是（这也正好对应清单描述里的
  “vstart ... mismatch”）。

## 波形证据

本项没有取波形：入队路径的 `vstartEn=false / isVecLoad=false` 是
`Rob.scala` 第 1152/1155 行的硬编码，合并分支只拷贝部分字段是 diff 的
直接事实；两版唯一可观测差异 `vstart 1` vs `vstart 4` 就是改动点的结果。

## 结论

**`reproduced`**（已复现）。

- bug 版本：同一 robIdx 的入队报告与写回异常合并后，
  `vstartEn/isVecLoad` 没有更新，trap 提交时 `vstart` CSR 没有被写成
  第一个出错元素 4，VecExcpMod 也没有被启动；
- 修复版本：整组向量异常信息从 vstart 更小的写回报告拷贝，
  `vstart` CSR 正确写为 4，符合架构要求；
- 机制与 diff 逐字对应：`hasException/vstartEn/isVecLoad/vstart/...`
  在 `isVecUpdate` 时整组赋值，`trigger` 由按位 OR 改为选择。

## 备注

- `b7a4433d` 是 `19870d35` 的父提交，与 `index_101_200.tsv` 的
  bug/fix 对应一致；
- `csrw vstart, 1` 的 0→1 写在 NewCSR 中产生 `vstartChange`，
  会触发前端冲刷；随后 `vle32.v` 以 `vstart=1` 重新解码，
  从而在入队时就带上 `flushPipe`——这是构造“入队报告 + 写回异常”
  同 robIdx 合并的必要条件；
- 两版 emu 均启用 `EMU_TRACE=1`，日志末尾带约 4.8 MB `[PERF ]` 段，
  属正常输出。
