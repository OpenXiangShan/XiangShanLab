# #3674 TLB：高位截断异常触发时没有覆盖 resp.miss / resp.gpaddr

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`a94d0ababb4052cef0681edf80cbd85cca04fd49`
  （2024-09-28 00:30:57 +0800，Haoyuan Feng，
  “fix(tlb): overwrite resp information when high address exception happens (#3674)”），
  1 个文件、+3/−0：`cache/mmu/TLB.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3674
- 清单条目（`build/index_101_200.tsv` 序号 108）：
  “high-address truncation exception (preaf ∨ prepf ∨ pregpf) (A) ∧ TLB miss (B)
  ⇒ resp.miss stays 1 ∧ gpaddr not overwritten with vaddr ⇒ returned exception
  treated invalid; temporal relation not specified”
- Bug 版本 emu：`emu-18560912f7976a7be0ea5dbf9c240407df065ca1`
  （291,602,024 B，md5 `1a6ba66ff3aacc81035dee1507de5fb4`；
  `18560912` 是修复提交的直接父提交）
- 修复版本 emu：`emu-a94d0ababb4052cef0681edf80cbd85cca04fd49`
  （291,568,112 B，md5 `259770ff53ad35b6008c3ab2a61247d5`）
- 测试程序：`pr3674_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3674_repro.baseline.log`（bug 侧）、`pr3674_repro.fixed.log`（fix 侧），
  两次均为 `EMU_TRACE=1 --no-diff -C 100000`，串行、默认优先级
- 类别：`backend` / `mem` / `mmu` / TLB（`TLB.scala` 的 perm_check 预检查路径）

## 缺陷（来自 diff）

TLB 的 `perm_check` 会对 LSU 请求做“高位地址截断”预检查；一旦
`RegNext(prepf || pregpf || preaf)` 成立，就直接把对应的
page fault / guest page fault / access fault 位写进
`resp(idx).bits.excp(nDups)`：

```scala
when (RegNext(prepf || pregpf || preaf)) {
  resp(idx).bits.isForVSnonLeafPTE := false.B
  resp(idx).bits.excp(nDups).pf.ld   := RegNext(prepf)  && isLd
  ... // gpf / af 同理
  resp(idx).bits.excp(nDups).vaNeedExt := false.B
  // 改前到此为止
} .otherwise { ... }
```

但这条路径没有覆盖 `resp(idx).bits.miss` 和 `resp(idx).bits.gpaddr`：

- `resp.miss` 仍是从 TLB 表项读出的“未命中”值（截断后的 VPN 匹配不到
  任何表项，所以通常是 1）；
- `resp.gpaddr` 仍是陈旧/无意义的值（由旧的 `gvpn` 寄存器拼出）。

LSU 用 `!tlb_miss` 门控异常，于是这条已经置好异常位的响应被判为
“无效响应”，异常被丢弃：请求带着**截断后**的地址被送去 PTW，回来
replay 时可能正常完成；即使最终进 trap，`htval` 也来自未更新的
`gpaddr`，是错值。

修复（+3 行）在预检查分支里补上：

```scala
// overwrite miss & gpaddr when exception related to high address truncation happens
resp(idx).bits.miss := false.B
resp(idx).bits.gpaddr(nDups) := RegNext(req(idx).bits.fullva)
```

即：预检查异常必须直接作为“有效响应”送出，并且 `gpaddr` 用**完整
虚拟地址**（`fullva`）覆盖，使 `htval = fullva >> 2`。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3

共 3 个条件必须同时成立。

- **C1**：H 扩展、HS 态；`vsatp = Bare`（VS 阶段不翻译，GVA 直接当 GPA 用）， `hgatp = Sv39x4`；
- **C2**：用 `hlv.b` 访问 `fullva = 0x8000_0000_0000_0000`（bit 63 置位， `fullva[63:41] ≠ 0`，超出 Sv39x4 的 41 位 GPA 空间）；
- **C3**：该请求 `s2xlate = onlyStage2`，TLB 预检查算出 `pregpf = 1`；同时 截断后的 VPN 在 TLB 中未命中（`resp.miss = 1`）——两个条件恰好 同时成立，走进有缺陷的分支。

### 原始说明

- H 扩展、HS 态；`vsatp = Bare`（VS 阶段不翻译，GVA 直接当 GPA 用），
  `hgatp = Sv39x4`；
- 用 `hlv.b` 访问 `fullva = 0x8000_0000_0000_0000`（bit 63 置位，
  `fullva[63:41] ≠ 0`，超出 Sv39x4 的 41 位 GPA 空间）；
- 该请求 `s2xlate = onlyStage2`，TLB 预检查算出 `pregpf = 1`；同时
  截断后的 VPN 在 TLB 中未命中（`resp.miss = 1`）——两个条件恰好
  同时成立，走进有缺陷的分支。

## 测试程序

`pr3674_repro.S`：

1. M 态设置 `mtvec`、PMP、`medeleg`（委托 `scause 21`，load guest page
   fault 在 HS 处理），`mstatus.MPP=S` 后 `mret` 到 HS；
2. HS 态：`hstatus.SPVP=1`（HLV 的翻译按 S 权限进行）；回读并打印
   `vsatp`/`hgatp`/`hstatus`；`hgatp` 的 16 KiB 根表 `.balign 16384`，
   只把 GPA 0 的 4 KiB 页映射到 PA 0x80020000 并写入 `0x42`；
3. `hlv.b t1, (0x8000_0000_0000_0000)`，预期 load guest page fault，
   且 `htval == fullva >> 2 == 0x2000_0000_0000_0000`；
4. HS trap 处理器依次打印 `scause/sepc/stval/htval`；`scause==21` 且
   `htval==fullva>>2` 时打印 `PASS pr3674`，否则打印 `BUG pr3674`。

## 复现结果

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `18560912` | `vsatp 0x0`、`hgatp 0x8000000000080010`、`hlv_addr 0x8000000000000000`；`H_TRAP`：`scause 0x15`、`sepc 0x8000011c`、`stval 0x0`、`htval 0x0` → `BUG pr3674 high-address exception lost its gpaddr (pre-check did not overwrite resp)` | HIT GOOD TRAP @ `0x8000036a`，instrCnt 2,094 / cycleCnt 20,799 |
| fix emu `a94d0aba` | 同样 `IN_HS`/`vsatp`/`hgatp`/`hstatus`/`hlv_addr`；`H_TRAP`：`scause 0x15`、`sepc 0x8000011c`、`stval 0x8000000000000000`、`htval 0x2000000000000000` → `PASS pr3674 high-address guest page fault delivered with htval = fullva>>2` | HIT GOOD TRAP @ `0x8000036a`，instrCnt 2,044 / cycleCnt 20,414 |

两版都在 HS 收到 load guest page fault，差别正是缺陷本身：

- bug 侧 `stval = 0`、`htval = 0`——异常信息来自未覆盖的
  `resp.gpaddr`/截断地址，`htval` 完全丢失了 `fullva` 的高位；
- fix 侧 `stval = fullva`、`htval = fullva >> 2 = 0x2000_0000_0000_0000`，
  与 spec 要求一致。

`instrCnt` 差 50 条（2,094 vs 2,044）也符合预期：bug 侧异常被吞后走了
一次 PTW 翻译与 replay，而 fix 侧预检查异常直接送达。

## 结论

**`reproduced`**（已复现）。

- 同一 `.bin`：bug emu 打印 `BUG`（`htval = 0`），fix emu 打印 `PASS`
  （`htval = fullva >> 2`），差异只取决于 `resp.miss/gpaddr` 是否被
  预检查分支覆盖；
- 触发条件可确定性构造（HS + `vsatp=Bare` + `hgatp=Sv39x4` +
  `hlv.b` 访问 bit 63 置位地址），不依赖时序或微架构事件。

## 备注

- 程序只访问 GPA 0 的 4 KiB 页；bug 侧之所以还能走到 trap，是因为
  截断后的地址（GPA 0）有映射，PTW 走完后 replay 请求在 TLB 中命中，
  但 trap 携带的 `htval/stval` 已丢失高位；如果截断地址无映射，bug 侧
  会表现成另一次 walk 或停顿（不在本行判据内）。
- `pr3674_repro.baseline.log` / `.fixed.log` 均来自上表所列 per-PR emu。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-18560912f7976a7be0ea5dbf9c240407df065ca1` | `ABORT` | `  stval different at pc = 0x0080000282, right= 0x8000000000000000, wrong = 0x0000000000000000` |
| 对照版 `emu-a94d0ababb4052cef0681edf80cbd85cca04fd49` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x8000036a` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3674_repro.baseline.difftest.log`，对照版见
`log/pr3674_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
