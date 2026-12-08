# #3492 ICache / IPrefetch：MSHR 更新 waymask 时不更新 meta_codes，parity 打开时把正常取指行误判成 meta ECC 损坏（取指 access fault）

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`5ce9470816ee7276fb4885224103507d65cc0407`
  （2024-09-06 16:17，“fix(ICache): MSHR also update meta_codes when
  updating waymasks (#3492)”）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3492
- 清单条目（`index.tsv` 第 45 行 / 序号 45）：
  “出现 Bug 时的 RTL 版本号 3adbf90601a6660c0cc6011da10967d5843e3a06”
- Bug 版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-3adbf90601a6660c0cc6011da10967d5843e3a06`
  （RTL `3adbf906`，就是修复提交的**直接父提交**）
- 修复版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-e1e27da75a3ac9fc714ef66498d596535446ce05`
  （RTL `e1e27da7`，比修复提交晚 4 个提交：`e1e27da7` #3505 ROB hinval
  → `e1d5ffc2` #3487 CoupledL2/HuanCun 子模块 → `f4221883` #3508 L1PF
  Stream → `7bd3dbdd` #3509 dcache 性能；都不碰 ICache meta 通路。
  修复提交本身没有对应的 emu）
- 测试程序：`pr3492_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3492_repro.baseline.log`（改前）、`pr3492_repro.fixed.log`
  （改后）；ANSI 颜色转义与 `[PERF ]` 行已去除，其余原样
- 类别：`ICache` / `IPrefetch` / `MSHR` / `meta ECC` / `parity`
  （**架构可见**：parity 打开时，完全合法的代码地址收到 `mcause=1`
  的取指 access fault；同时 ICache 向 BEU 报 `I_ECC`。parity 关闭时
  该不一致在功能上不可见——见“触发条件”）

## 缺陷

`IPrefetchPipe` 的 s1 把 SRAM 读出的 meta 和 MSHR 的填充响应合成
WayLookup 条目。改前只有 waymask 跟着 MSHR 更新，meta_codes 仍从
**填充前的 SRAM 读出值**里选：

```scala
// 改前（3adbf906）IPrefetch.scala
def update_waymask(mask: UInt, vSetIdx: UInt, ptag: UInt): UInt = {
  ...
  when(valid && vset_same) {
    when(ptag_same) {
      new_mask := fromMSHR.bits.waymask      // miss -> hit
    }.elsewhen(way_same) {
      new_mask := 0.U
    }
  }
  new_mask
}

(0 until PortNumber).foreach{i =>
  val old_waymask = Mux(s1_SRAM_valid, s1_SRAM_waymasks(i), s1_waymasks_r(i))
  s1_waymasks(i) := update_waymask(old_waymask, s1_req_vSetIdx(i), s1_req_ptags(i))
}

// meta_codes 仍用“更新后的 waymask”去选“未更新的 SRAM code”
val s1_meta_codes = VecInit((0 until PortNumber).map { port =>
  Mux1H(s1_waymasks(port), fromMeta.codes(port))
})

toWayLookup.valid           := (...) && !s1_flush && !fromMSHR.valid && ...
toWayLookup.bits.waymask    := s1_waymasks
toWayLookup.bits.meta_codes := s1_meta_codes
```

时序链路：

1. IPrefetch s1 对块 X 发 meta 读，SRAM 返回“miss（waymask=0）+ 旧的
   code 字段”（`SRAMTemplate` `holdRead=true`，读数据一直保持到下一次
   读）；
2. 恰好此时（或紧接着）MissUnit 对 X 的填充返回（`fromMSHR.valid`，
   vSetIdx+ptag 相同），`update_waymask` 把 `s1_waymasks` 从 0 改成
   填充的 waymask——**hit**；
3. `s1_meta_codes = Mux1H(s1_waymasks, fromMeta.codes)` 于是从“已经
   变成 hit”的 way 上选出**填充前**的 code 字段，与
   `encodeMetaECC(ptag)` 不一致；
4. `toWayLookup.valid` 被 `!fromMSHR.valid` 挡住，这一拍不入队；
   `s1_waymasks_r` 寄存器保存了“hit”，下一拍把这条 “hit + 旧 code”
   的条目写进 WayLookup；
5. ICacheMainPipe s1 看到 `hit_num==1` 且
   `encodeMetaECC(ptag) =/= meta_codes` → `s1_meta_corrupt` 置位（假
   ECC 错）；parity 打开时 `s1_meta_exception = af`，并向 BEU 上报
   `I_ECC`。

改后：

```scala
// 5ce9470816
def update_meta_info(mask, vSetIdx, ptag, code): Tuple2[UInt, UInt] = {
  ...
  val new_code = WireInit(code)
  when(valid && vset_same) {
    when(ptag_same) {
      new_mask := fromMSHR.bits.waymask
      new_code := encodeMetaECC(ptag)   // 和 waymask 一起更新
    }.elsewhen(way_same) { new_mask := 0.U }
  }
  (new_mask, new_code)
}
// 新增 s1_SRAM_meta_codes / s1_meta_codes / s1_meta_codes_r，
// 与 waymask 走同一条寄存器路径
```

同一提交里 `WayLookup.scala` 只是把 `encodeMetaECC(getPhyTagFromBlk(...))`
换成 `encodeMetaECC(entry.ptag(i))`（时序优化，改前也已经更新 meta_codes），
功能差别全部在 IPrefetch 这一条。

**为什么只有 parity 打开才看得见**：waymask 本身是对的（就是 MSHR 填
进来的那个 way，数据也已经填好），被搞错的只有 meta 的 ECC 校验码。
parity 关闭时这个错误码不被使用，取指功能完全正常；打开后
`ExceptionType.fromECC(enable, corrupt)` 把它变成取指 access fault。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3

共 3 个条件必须同时成立。

- **C1**：打开 ICache parity：`sfetchctl[0]`（自定义 CSR `0x9e0`，M 模式可写， 复位的默认值为 0）写 1；
- **C2**：同一个 cache 行上出现**密集的“同块” FTQ 预取流**，且该行在 IPrefetch 处理它的 s1 请求期间正好收到 MSHR 填充；
- **C3**：外层每圈 `fence.i` 把 meta 的 valid 位全部作废，保证每圈都会重新 产生填充。

### 原始说明

- 打开 ICache parity：`sfetchctl[0]`（自定义 CSR `0x9e0`，M 模式可写，
  复位的默认值为 0）写 1；
- 同一个 cache 行上出现**密集的“同块” FTQ 预取流**，且该行在
  IPrefetch 处理它的 s1 请求期间正好收到 MSHR 填充；
- 外层每圈 `fence.i` 把 meta 的 valid 位全部作废，保证每圈都会重新
  产生填充。

本程序用一个只有 `addi/bnez` 的紧循环（`0x800000b6`/`0x800000b8`，
与回边同一行）制造同块预取流，外层 20 圈、每圈 32 次内层迭代，
每圈先 `fence.i`。改前 emu 在第 1 圈内层就复现；改后 emu 20 圈跑完
零事件。

## 测试程序

| 段 | 内容 | 目的 |
|---|---|---|
| 初始 | `sp`、`mscratch`=现场区、`mtvec`=trap_h | 陷阱记录/重试 |
| 打开校验 | `csrw sfetchctl, 1` 后回读打印 `SFC` | 让 meta 假错变成架构异常 |
| BEU | 读 `0x10` 打印 `BEU_EN`，写 `0x20` 清 accrued 后回读 | 证明 BEU 已使能且计数从 0 开始 |
| 触发环 | `outer:` `fence.i` + `inner:` 32 次 `addi/bnez`，共 20 圈 | 同块预取流撞填充 |
| 汇总 | 打印 `DONE` / `TRAP_CNT` / `BEU_ACC` / `BEU_CAUSE` / `BEU_VALUE` / `TRAP_EPC` / `TRAP_TVAL` / `TRAP_CYC` | 证据 |
| 判定 | `TRAP_CNT | BEU_ACC` 非 0 → `BUG pr3492`，否则 `PASS pr3492` | 结论 |
| `trap_h` | 保存 t 寄存器；`mcause==1` 时计数并记录 `mepc/mtval/mcycle`，就地 `mret` 重试；其它异常跳 `trap_abort` | 只让 af 被计数，避免死循环 |

`TRAP_CYC` 是 `mcycle` 在进陷阱时相对程序起点的差值（本 RTL 的
`mcycle` 复位基值是一个固定的随机数，但每拍正常递增，所以只用差值）。

## 复现结果

同一份 bin（`pr3492_repro.bin`）、同样参数
`--no-diff -C 300000`：

| 项目 | 改前 emu（`3adbf906`） | 改后 emu（`e1e27da7`） |
|------|------------------------|------------------------|
| `SFC` 回读 | `0x1`（parity 已打开） | `0x1` |
| `BEU_EN` | `0x7`（icache/dcache/l2 三路使能） | `0x7` |
| 清空后 `BEU_ACC` | `0x0` | `0x0` |
| 程序输出 | `DONE pr3492` 后 **`BUG pr3492`** | `DONE pr3492` 后 `PASS pr3492` |
| `TRAP_CNT` | **`0x1`**（1 次 `mcause=1`） | `0x0` |
| `BEU_ACC` | **`0x1`**（bit0 = I_ECC，sticky） | `0x0` |
| `BEU_CAUSE` | `0x0`（XSL1BusErrors 里 icache 就是 0 号源） | `0x0`（未写入） |
| `BEU_VALUE` | **`0x00000000800000f6`**（错误报出的取指 paddr） | `0x2f45029d4b7a`（寄存器未复位、也从未写入，无意义） |
| `TRAP_EPC` / `TRAP_TVAL` | **`0x800000b6` / `0x800000b6`**（`inner:` 的 `addi`，合法代码） | `0x0` / `0x0`（没有陷阱） |
| `TRAP_CYC` | `0xe02`（相对程序起点约 3586 拍） | 随机基值（无意义） |
| 结束状态 | `HIT GOOD TRAP` @ `0x800003e0` | `HIT GOOD TRAP` @ `0x800003e0` |
| instrCnt / cycleCnt | 3,509 / 22,193 | 3,491 / 22,078 |

要点：改前在 `0x800000b6`（`inner` 循环的 `addi t3,t3,-1`）上收到
`mcause=1`，`mepc=mtval=0x800000b6`——这是一条完全合法、可执行的
指令地址；同一时刻 BEU 的 I_ECC（bit0）被置起。改后同一份 bin 跑完
20 圈，既没有陷阱也没有任何 BEU 事件。

## 波形证据

**本批 emu 的 `--dump-wave` 无法用于 ICache 控制通路**：试过改前/改后
两个 emu、posedge/full 两种模式、从复位附近到陷阱前后的多个窗口，
VCD 里 `frontend/icache/mainPipe`、`frontend/icache/prefetcher` 的
控制信号（`s1_fire`、`state`、`s1_waymasks*`、`s1_meta_codes*`、
`s1_meta_corrupt*`、`io_errors*`、`io_MSHRResp_*` 等）在整个 dump
里始终停在初始值，而同一模块里每拍递增的计数器
（`cntFtqFireInterval`、`icache_bubble_*Counter`）和 SRAM 阵列
（`dataArray/*/RW0_rdata`）是正常记录的——即不是“模块没工作”，而是
这个 emu 的 trace 没有记录这些网表。后端（ROB/CSR）信号则正常。
因此本 PR 的证据用**程序侧读数**给出：同一份 bin 上“改前 `mcause=1`
＋ BEU I_ECC，改后全 0”，且陷阱地址是完全合法的代码地址。

（已删除分析用的 VCD，约 270 MB。）

## 结论

**`reproduced`**：

- 同一份 bin、同样打开 `sfetchctl` parity，改前 emu 跑了 20 圈
  `fence.i` + 紧循环后，在 `0x800000b6` 收到取指 access fault，
  BEU accrued 的 bit0（I_ECC）同时置起；`mepc=mtval=0x800000b6`，
  是一条合法指令，说明不是真正的取指非法；
- 改后 emu 同一程序零陷阱、零 BEU 事件，`PASS pr3492`；
- 改前 emu 就是修复提交的直接父提交 `3adbf906`；改后 emu 与修复提交
  之间只有 4 个与本通路无关的提交（ROB、CoupledL2 子模块、L1 数据
  预取、dcache 性能），且本 PR 的 `WayLookup.scala` 改动只是把
  `getPhyTagFromBlk(...)` 换成等价的 `entry.ptag(i)`，功能差别全部
  落在 IPrefetch 的 `update_meta_info` 上——与实测现象一一对应。

## 备注

- **BEU 的寄存器布局**（L2Top 里 `BusErrorUnit`，基址
  `0x38010000`，PMA 里标为 BEU、uncacheable/mem）：
  `+0x00 cause`、`+0x08 value`、`+0x10 enable`（存在源默认 1）、
  `+0x18 plic_interrupt`、`+0x20 accrued`（sticky，写 0 清）、
  `+0x28 local_interrupt`。`XSL1BusErrors.toErrorList` 的顺序是
  icache(0, "I_ECC")、dcache(1)、uncache(2)、l2(3)，所以
  `BEU_CAUSE=0` 恰好就是 I_ECC。
- **`BEU_VALUE=0x800000f6` 与 `TRAP_EPC=0x800000b6` 不同**：BEU 记录
  的是清空后**第一个**错误事件，它发生在一条前瞻/预取回来的合法
  代码地址上（0xf6 是 FTQ 给出的 2 字节对齐取指地址）；真正被主流水
  消费、落到架构上的那条错误是 `inner` 行，两者都是同一个
  “hit+旧 code”条目引发的假 meta corrupt。
- **改后 emu 的 `BEU_VALUE` 是垃圾值**：改后从清空到结束从未有错误，
  BusErrorUnit 的 `value` 寄存器没有复位，读出来是原始随机值；判断
  要看 `BEU_ACC=0` 和 `TRAP_CNT=0`。
- **emu 距离修复提交**：`5ce94708` 本身没有编 emu，改后用
  `e1e27da7`。`git log --oneline 3adbf90601..5ce9470816` 只有修复
  提交本身；`git log -1 --format='%P' 5ce9470816` 的父提交就是
  `3adbf906`。`git log --oneline 5ce9470816..e1e27da75a` 是
  #3505/#3487/#3508/#3509 四个提交。
- **为什么用 `fence.i` 开头**：本版本的 fence.i 只清 meta 的 valid
  位（不动 WayLookup/data），因此每圈都强制重新填充同一行，给
  “IPrefetch s1 处理 X 时正好 X 的填充返回”制造重复窗口。

## difftest 判定（issue7132 口径）

| 版本 | difftest | 关键证据 |
|---|---|---|
| 缺陷版 `emu-3adbf90601a6660c0cc6011da10967d5843e3a06` | `ABORT` | `     t3 different at pc = 0x00800000b8, right= 0x0000000000000017, wrong = 0x0000000000000018` |
| 对照版 `emu-e1e27da75a3ac9fc714ef66498d596535446ce05` | 无分叉 | `Core 0: HIT GOOD TRAP at pc = 0x800003e0` |

REF：`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024`（md5 `72140ab829961cf8ed8ba10692813d1c`）。缺陷版日志见
`log/pr3492_repro.baseline.difftest.log`，对照版见
`log/pr3492_repro.fixed.difftest.log`。`--no-diff` 下的判定串仍保留，作为同一次
复现的辅助证据；本案例的复现结论以 difftest 为准。
