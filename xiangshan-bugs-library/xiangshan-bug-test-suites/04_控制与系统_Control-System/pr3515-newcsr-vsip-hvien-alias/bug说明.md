# #3515 NewCSR：vsip LocalIP 写入 hvip 的使能位应为 hvien 而非 mvien（基线版本无 NewCSR，结构缺失）

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交（两个）：
  - `14d856d96469b9ec1c8c625a8382b423334c7bbf`
    （2024-09-06 12:10，“fix(CSR): LCOFIP should not always be updated
    with lcofiReq from hpmevent.OF”）
  - `60b1c0814fa5ab114032812f338b6cc7e4254eaa`
    （2024-09-06 19:11，“fix(CSR): typo in vsip.LocalIP's alias condition”）
  - 两提交都来自 PR #3515（作者 Xuan Hu，PR 标题 “Fix mip implementation”）；
    GitHub patch 里原始分支 SHA 为 `a5c23702df` / `abd2e819cb`，
    合入 master 后成为上面两个 SHA
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3515
- 清单条目（`build/manifest.tsv` 第 55 行 / 序号 54）：
  “出现 Bug 时的 RTL 版本号 `b6262ab36fd0bd3e6e6788f01741f204340624a4`”
- Bug 版本 emu：`emu-b6262ab36fd0bd3e6e6788f01741f204340624a4`
  （RTL `b6262ab3`，2024-07-15 “perf: use perfUtils in `Utility`”）
- 反向对照 emu：`emu-c1b28b66879239a5b3a44741376f3b002e8ac834`
  （RTL `c1b28b66`；`git merge-base --is-ancestor 60b1c0814f c1b28b66`
  为真。`69652e6e..c1b28b66` 之间只有 `c776f0d5`（#3514 RAS）与
  `c1b28b66`（#3003 跳转目标高位）两个提交，都不改 CSR）
- 测试程序：`pr3515_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3515_repro.baseline.log`、`pr3515_repro.fixed.log`
- 类别：`csr` / `backend/fu/NewCSR`（`MachineLevel.scala`、
  `VirtualSupervisorLevel.scala`）

## 缺陷（来自 diff）

`pr3515.diff` 只有两个文件、两处改动：

1. `MachineLevel.scala` 的 `mip.LCOFIP`：

   ```diff
   -    reg.LCOFIP := lcofiReq
        when (fromSip.LCOFIP.valid || fromVSip.LCOFIP.valid || wen) {
          reg.LCOFIP := Mux1H(...)
   +    }.elsewhen(lcofiReq) {
   +      reg.LCOFIP := lcofiReq
        }
   ```

2. `VirtualSupervisorLevel.scala` 的 **vsip 写入 hvip 的路由使能**：

   ```diff
   -      (mideleg.getLocal lazyZip hideleg.getLocal lazyZip mvien.getLocal) foreach {
   -        case (wLCIP, (...), (midelegBit, hidelegBit, mvienBit)) =>
   +      (... lazyZip mvien.getLocal lazyZip hvien.getLocal) foreach {
   +        case (wLCIP, (...), (midelegBit, hidelegBit, mvienBit, hvienBit)) =>
              toMipLCIP .valid := wen &&  hidelegBit &&  midelegBit
              toMvipLCIP.valid := wen &&  hidelegBit && !midelegBit &&  mvienBit
   -          toHvipLCIP.valid := wen &&                !hidelegBit &&  mvienBit
   +          toHvipLCIP.valid := wen &&                !hidelegBit &&  hvienBit
   ```

   即：写 `vsip` 的 LocalIP 位（如 bit 13 LCOFIP）时，若 `hideleg[i]=0`
   （该中断不属于 VS 层），应写穿到 `hvip`，其可写条件由 **hvien[i]**
   决定；旧代码错用了 **mvien[i]**。读侧 `originIP` 本来就是
   `(~hideleg & hvien & hvip)`，所以改前读写口径不一致：
   `hvien[13]=1, mvien[13]=0` 时写 vsip.LCOFIP 被丢弃；
   `hvien[13]=0, mvien[13]=1` 时写入反而落到 hvip。

所要观察的架构行为：

| 状态/操作（hideleg[13]=0） | 正确（改后） | 改前错误路径 |
|---|---|---|
| hvien[13]=1, mvien[13]=0，写 vsip[13]=1 | vsip/hvip 都读到 1 | 写入被丢弃，读到 0 |
| hvien[13]=0, mvien[13]=1，写 vsip[13]=1 | 写入被丢弃，读到 0 | 写入落到 hvip，读到 1 |

## 为什么本行是“结构缺失”

清单给的本行 bug 版本 `b6262ab3` 是 2024-07-15 的 master 提交，也是 PR
分支创建时的基线。但是 `NewCSR` 这套 CSR 实现是在一条独立开发分支上
完成、在 **7 月 15 日之后**才合入 master 的：

```text
$ git -C ~/xs_build/ws0 merge-base --is-ancestor 039cdc35f5 b6262ab3
# 返回非 0（否）：NewCSR 的引入提交不是 b6262ab3 的祖先
$ git -C ~/xs_build/ws0 log --format='%h %ad %s' --date=short -1 039cdc35f5
039cdc35f5 2024-03-08 NewCSR: modulized implementation
```

所以 `b6262ab3` 的代码树里根本没有 `NewCSR` 目录：

```text
$ git -C ~/xs_build/ws0 ls-tree -r --name-only b6262ab3 | grep -ci newcsr
0
$ git -C ~/xs_build/ws0 grep -n -i 'hvien\|mvien' b6262ab3 -- src/main/scala
（无匹配）
$ git -C ~/xs_build/ws0 grep -c 'LCOFI' b6262ab3 -- src/main/scala
（无匹配）
```

基线 `CSR.scala` 里与 hypervisor 中断相关的内容只有：
`hvipMask = bits {2,6,10}`、`vsip_WMask = hideleg & mideleg & vssip_Mask`
（仅 bit 1 可写），bit 13 的 LCOFI 字段完全不存在。emu 二进制也一致：
Verilator 带调试符号，`LCOFIP` / `lcofiReq` 字符串在基线 emu 中为 0 次，
在修复侧 emu 中分别为 15 / 1 次。

因此本 PR 改动的**模块（NewCSR）和字段（hvien/mvien/mip.LCOFIP）在基线
RTL 中均不存在**，无法在该版本上构造“mvien 误当 hvien”这一缺陷路径。
按工作流 §4：“版本里结构缺失（模块/字段不存在）→ `control_structurally_absent`”。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4

共 4 个条件必须同时成立。

- **C1**：基线 RTL 为 `b6262ab3`，`NewCSR`/`hvien`/`mvien`/`mip.LCOFIP` 在代码树中结构性缺失
- **C2**：`hideleg[13]=0`、`mideleg[13]=0`
- **C3**：T1：`hvien[13]=1`、`mvien[13]=0`；T2：`hvien[13]=0`、`mvien[13]=1`
- **C4**：写 `vsip[13]=1` 后读回 `vsip[13]`/`hvip[13]`

注意：基线 `b6262ab3` 早于 NewCSR 合入，打印 `BUG` 反映的是整个子系统缺失，而不是 `mvien`/`hvien` 单个表达式；严格对照需用 `emu-253db1a4cf…` 对 `emu-60b1c0814f…`。

## 测试程序（诊断/控制组）

`pr3515_repro.S` 在 M 模式下工作，用一个“预期非法指令”trap 处理器
（`mcause=2` 时 `mepc += 4` 返回）把不存在的 CSR 记录为 `0xdead`，
程序继续跑完：

- **A 段：字段探针**——写/读 `mip[13]`、`hvien[13]`、`mvien[13]`，
  再读 `hvip`、`vsip` 的 bit 13；
- **B 段 T1（hvien 门控）**：`hideleg[13]=0`、`mideleg[13]=0`、
  `hvien[13]=1`、`mvien[13]=0`，写 `vsip[13]=1`，读 `vsip`/`hvip`；
- **C 段 T2（阴性对照）**：同样的写，但 `hvien[13]=0`、`mvien[13]=1`，
  正确实现应把写入丢弃；若旧代码仍按 `mvien` 门控，这一写会落到
  `hvip`。

T2 是专门用来区分的：T1/T2 只交换 `hvien` 与 `mvien` 两个 bit，
其它条件完全相同。在修复侧 emu 上 T1 得到 `0x2000/0x2000`、T2 得到
`0/0`，直接证明修复后的门控位是 hvien。

## 复现结果

同一份 bin（`pr3515_repro.bin`）、同样参数 `--no-diff -C 400000`，
两版 emu 各重复跑 3 次，3 次结果逐字节一致：

| 探针 | 基线 `emu-b6262ab3…` | 修复侧 `emu-c1b28b66…` |
|---|---|---|
| `A_MIP`（写 0x2000 后读回） | `0x0` | `0x2000` |
| `A_HVIEN` | `0xdead`（非法指令） | `0x2000` |
| `A_MVIEN` | `0xdead`（非法指令） | `0x2000` |
| `A_HVIP` / `A_VSIP` | `0x0` / `0x0` | `0x0` / `0x0` |
| `T1_VSIP` / `T1_HVIP` | `0x0` / `0x0` | `0x2000` / `0x2000` |
| `T2_VSIP` / `T2_HVIP` | `0x0` / `0x0` | `0x0` / `0x0` |
| 结论行 | `BUG pr3515` | `PASS pr3515` |
| `instrCnt` / `cycleCnt` | 2,270 / 19,998 | 2,134 / 19,397 |

两版都是 `HIT GOOD TRAP at pc = 0x800007be`（`halt`），不是超时。
基线打印 `BUG` 的原因是 `hvien`/`mvien` 访问触发非法指令、LCOFI 位恒为
只读 0——这是**整个 NewCSR/AIA LocalIP 子系统不存在**，不是本 PR
“mvien vs hvien”这一个表达式的效果；基线 emu 与修复侧 emu 之间隔着
513 个提交（含 NewCSR 分支合入），两侧计数差异不能归因于单个 hunk。

## 结论

**`control_structurally_absent`**：

- diff 确认修复的表达式真实存在且方向正确（vsip LocalIP 写穿 hvip 的
  使能位从 mvien 改为 hvien），修复侧 emu 的 T1/T2 对照完全符合修复后
  语义；
- 但本行清单给出的基线 RTL（`b6262ab3`，PR 创建时的 master 基线）早于
  NewCSR 合入 master，代码树中没有 `NewCSR`、没有 `hvien`/`mvien`、
  也没有 `mip.LCOFIP`，缺陷所在的模块/字段在基线版本中结构上不存在；
- 因此无法在该基线 emu 上构造出“旧表达式用错使能位”的 `BUG → PASS`
  架构复现；基线打印 `BUG` 只反映字段缺失，按 §4 归为
  `control_structurally_absent`，不把它算作 `reproduced`。

## 备注

- 清单里本行的 bug 版本是 PR 的**基线提交**而不是修复提交的父提交；
  修复提交的真实父提交是 `253db1a4cf`（2024-09-06 之前），如果按
  “修复前一行”重建 emu，就能直接比较 mvien/hvien 的差异。本任务的
  资产约定是只用清单提供的 98 个基线 emu，所以这里没有重建。
- 若要严格复现本 PR 的表达式缺陷，正确的对照应是
  `emu-253db1a4cf…`（含 NewCSR、旧表达式）对 `emu-60b1c0814f…`
  （含修复），用本程序的 T1/T2 即可直接区分。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-b6262ab36fd0bd3e6e6788f01741f204340624a4` | `ABORT` | `mstatus different at pc = 0x00800000c0, right= 0x0000000a00002200, wrong = 0x0000000a00003a00` |
| 对照版 `emu-c1b28b66879239a5b3a44741376f3b002e8ac834` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x800007be` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3515_repro.baseline.difftest.log`，对照版见
`log/pr3515_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
