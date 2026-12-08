# #3458 StoreQueue / SimMMIO / L2：SoC 对空洞地址的 uncache store 回 DECERR，StoreQueue 却静默退休、不报 store access fault、不写 mtval

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复侧由 4 个提交组成（修复 emu 全含，缺陷 emu 一个都不含）：
  - `7054ad47a08c09c5074a312664ba78bdc9206e49`（2024-08-30）
    “StoreQueue: fix bug in updating non-data error into `uncacheUop`”
  - `d880df45def02ae3303611d2315cbf1d5e51f0be`（2024-08-31）
    “SimMMIO: add AXI4Error to handle void address space”
  - `ea7797f5ca6d488dae2883034dbad5e7ae6fcfcd`（2024-08-31）
    “StoreQueue: write vaddr into exception buffer when SoC af is detected”
  - `5334e133a82081f6ae2fd40c80a7686b76fb37bc`（2024-09-12）
    “submodule(CoupledL2): denial of access must assert corrupt”
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3458
- 清单条目（`bugs_from_pr.xlsx` 第 39 行）：
  “SoC returns DECERR (non-data error) (A) ∧ store commits (B) ⇒
  StoreQueue does not raise store access fault and does not update mtval
  ⇒ missing or wrong exception”
- Bug 版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-052738a7cd4f154bf5fb0305a633a9849b9e3158`
  （RTL `052738a7`，不含上述四个提交）
- 修复版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-f018fe86fcd3ec4a66e67ed400d9cea2a008f7af`
  （RTL `f018fe86`，包含上述四个提交）
- 测试程序：`pr3458_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3458_repro.baseline.log`（改前）、`pr3458_repro.fixed.log`
  （改后；保留 emu 的 `[PERF ]` 输出，只去掉 ANSI 颜色转义）
- 类别：`mem` / `lsqueue` / `SoC(SimMMIO)`（**架构可见**：缺一条异常）

## 缺陷

四条改动合起来修的是同一条通路“SoC 报错 → uncache store 以
store access fault 退休、mtval 为该 store 的虚拟地址”：

```scala
// 7054ad47：nderr 到来时写错了寄存器
when (io.uncache.resp.bits.nderr) {
-  uop(deqPtr).exceptionVec(storeAccessFault) := true.B   // 改前
+  uncacheUop.exceptionVec(storeAccessFault) := true.B    // 改后
}
```

`uncacheUop` 才是 `s_wb` 阶段实际回写给 ROB 的那份 uop；改前把它
对应的 `uop(deqPtr)` 置位，异常根本无法随 uncache store 提交。

```scala
// d880df45：SimMMIO 原来没有“错误从设备”
val error = LazyModule(new AXI4Error(illegalRange))
error.node := axiBus
```

改前 SimMMIO 的 AXI 交叉开关只挂 flash/UART/SD/intrGen。
`0x0–0x7fff_ffff` 中未映射的地址没有任何从设备认领，
AXI4Xbar 按 `AddressDecoder` 的最小位集合把各从设备地址区间
`widen` 放大后做路由，空洞地址会**落到某个真实从设备上并得到 OKAY**。

```scala
// ea7797f5：把 vaddr + uncacheUop 送进 StoreExceptionBuffer 的新增入队口
val enqPortNum = StorePipelineWidth * 2 + VecStorePipelineWidth + 1
exceptionBuffer.io.storeAddrIn.last.valid := io.mmioStout.fire
exceptionBuffer.io.storeAddrIn.last.bits.vaddr := vaddrModule.io.rdata.head
exceptionBuffer.io.storeAddrIn.last.bits.uop   := uncacheUop
```

改前 `StoreExceptionBuffer` 只有 `2*StorePipelineWidth + VecStorePipelineWidth`
（本配置 6 个）入队口，SoC 侧错误没有入口，异常地址/`mtval` 也就没有来源。

`5334e133` 是 CoupledL2 子模块 bump（`084df8f7b3 → 4ded0896c1`），
“denial of access must assert corrupt”，保证 L2 侧拒绝访问时错误能沿总线
上报。本程序走 MMIO 端口，不经过 L2 的 denial 路径，因此这条改动
不在本程序的观测范围内（见备注）。

## 触发条件（合取形式）

Trigger = C1 ∧ C2

共 2 个条件必须同时成立。

- **C1**：(A) SoC 返回 DECERR：`sd` 到 SimMMIO 的 `illegalRange`，即 `0x0–0x7fff_ffff` 去掉片上外设（`0x3800_0000`+）、UART （`0x4060_0000`）、flash（`0x1000_0000`+）、SD（`0x4000_2000`）、 intrGen（`0x4007_0000`）之后的空洞。本程序用 `0x5000_0000`。
- **C2**：程序用一条 `sd` 到 `0x5000_0000` 同时满足 A 和 B。

### 原始说明

- (A) SoC 返回 DECERR：`sd` 到 SimMMIO 的 `illegalRange`，即
  `0x0–0x7fff_ffff` 去掉片上外设（`0x3800_0000`+）、UART
  （`0x4060_0000`）、flash（`0x1000_0000`+）、SD（`0x4000_2000`）、
  intrGen（`0x4007_0000`）之后的空洞。本程序用 `0x5000_0000`。
- (B) 该 store 会正常提交到 ROB 头并走 uncache 通道（PMA 判定
  `c=0`，uncache FSM 完成 req/resp/wb）。
- 程序用一条 `sd` 到 `0x5000_0000` 同时满足 A 和 B。

## 测试程序

`pr3458_repro.S`：M 模式裸机程序，三段：

| 段 | 内容 | 目的 |
|---|---|---|
| 对照 1 | `sd`/`ld` 到 `0x8010_1000` 往返，差值存 `ctl_res` | 证明普通 cached 访问正常，且跨 trap 的自检值不放在寄存器里 |
| 对照 2 | `sb` 到 UART（`0x4060_0004`）打印 `G` | 证明合法 uncache（MMIO）写通路正常 |
| 触发 | `sd` 到 `0x5000_0000`（`trig_store`，PC `0x8000_006e`） | 空洞地址的 uncache store |
| handler | 先做一条普通 cached store，再打印并检查 `mcause/mepc/mtval/ctl` | 期望 cause=7、mepc=`trig_store`、mtval=`0x5000_0000` |

判定：
- 改前：没有异常 → 打印 `BUG pr3458 no-fault ctl=<对照1差值>`；
- 改后：进入 trap 且 `mcause=7`、`mepc=0x8000_006e`、
  `mtval=0x5000_0000`、`ctl=0` → `PASS pr3458`；
  任一不符打印 `BUG pr3458 fails=1`。

handler 的第一条 store 必须是普通 cached store，原因见备注 1。

## 复现结果


| 项目 | 改前 (052738a7) | 改后 (f018fe86) |
|------|-----------------|-----------------|
| UART 输出 | `G` + `BUG pr3458 no-fault ctl=0x0` | `G` + `TRAP cause/mepc/mtval/ctl:` |
| mcause / mepc / mtval | ——（无异常） | `0x7` / `0x8000_006e` / `0x5000_0000` |
| 对照 1 差值 | 0 | 0 |
| 程序判定 | `BUG pr3458 no-fault` | `PASS pr3458` |
| 结束状态 | HIT GOOD TRAP @ `0x80000268` | HIT GOOD TRAP @ `0x80000268` |
| instrCnt | 313 | 837 |
| cycleCnt / IPC | 10,177 / 0.030756 | 13,009 / 0.064340 |

改前同一份 bin 把对 `0x5000_0000` 的 store 当作成功退休，
没有任何异常、也没有 `mtval`；改后同一条 store 产生
store access fault（cause 7），`mtval` 正确等于该 store 的虚拟地址。

## 波形证据

只截 8400–9300 拍（覆盖“G”、触发 store、trap 入口与 handler 首条 store）：


（每个 VCD 约 300 MiB，分析完已删除。）

**1) 两版都发出了同一条 uncache 请求，状态机轨迹一致：**

| 信号（`storeQueue/` 下） | 改前 | 改后 |
|---|---|---|
| `io_uncache_req_valid & ready` | 8433 拍（1 拍） | 8433 拍（1 拍） |
| `io_uncache_req_bits_addr` | `0x5000_0000` | `0x5000_0000` |
| `uncacheState` | 8433=s_req → 8434=s_resp | 8433=s_req → 8434=s_resp |

**2) 同一拍到达 SimMMIO，但路由到了不同的从设备：**

| 信号（`l_simMMIO/` 下） | 改前 | 改后 |
|---|---|---|
| `*_auto_in_aw_valid` @8447 | **`sd` = 1**，uart/flash/intrGen = 0 | **`error` = 1**，其余 = 0 |
| 收到 AW 的从设备地址 | `sd/auto_in_aw_bits_addr` = `0x5000_0000` | `error/auto_in_aw_bits_addr` = `0x5000_0000` |
| `io_axi4_0_b_valid` / `b_bits_resp` | 8449 拍 / **`RESP=0` OKAY** | 8449 拍 / **`RESP=3` DECERR** |

改前 build 的 VCD 里根本没有 `l_simMMIO/error` 这个实例——`d880df45`
没有加错误从设备时，AXI4Xbar 把空洞地址放大进了 SD 的地址区间
（`AddressSet.widen(~AddressDecoder(...))`），`AXI4DummySD` 回 OKAY。

**3) StoreQueue 看到 nderr 的差别：**

| 信号（`storeQueue/` 下） | 改前 | 改后 |
|---|---|---|
| `io_uncache_resp_valid` | 8463 拍 = 1 | 8463 拍 = 1 |
| `io_uncache_resp_bits_nderr` @8463 | **0** | **1** |
| `uncacheUop_exceptionVec_7`（storeAccessFault） | 恒 0 | **8464–8522 = 1** |
| `exceptionBuffer` 入队口数 | 6 个（`io_storeAddrIn_0..5`） | **7 个**（`0..6`） |
| `exceptionBuffer/io_storeAddrIn_6_valid` | 信号不存在 | **8464 = 1**，`vaddr=0x5000_0000`、`robIdx=25`、`exceptionVec_7=1` |
| `exceptionBuffer/io_storeAddrIn_5_valid` | 恒 0 | 恒 0 |

改后的因果链（拍号）：

```
8433  uncacheState=s_req，req.fire，addr=0x50000000
8447  SimMMIO: error 从设备收 AW(0x50000000)
8449  SimMMIO: B.resp=3 (DECERR)  →  AXI R/B 回到 dcache 的 uncache 缓冲
8463  io_uncache.resp.fire，resp.bits.nderr=1
8464  uncacheState=s_wb；uncacheUop.exceptionVec_7 := 1；
      exceptionBuffer 第 7 个入队口 valid=1，vaddr=0x50000000，robIdx=25
8465  uncacheState=s_wait
8505  s_wait → s_idle（handler 首条 cached store 提交，scommit>0）
8522  状态机开始下一条 uncache（handler 打印的第一个字符）
```

改前的同一时间窗里，`io_uncache.resp_bits_nderr` 在 8463 拍为 0，
`uncacheUop_exceptionVec_7` 从未置位，第 7 个入队口不存在、
端口 5 也始终为 0——异常既没有产生也没有入口。

改前状态机在 8470 拍就离开 `s_wait`（那条空洞 store 正常提交，
`scommit>0`），改后则一直等到 8505 拍 handler 里的 cached store
提交才离开——这也从侧面证明改前那条 store 是“成功退休”的。

## 结论

**`reproduced`**：

- 同一份 bin：改前把对 `0x5000_0000` 的 uncache store 静默退休
  （SimMMIO 回 OKAY、无异常、无 `mtval`），打印
  `BUG pr3458 no-fault`；
- 改后同一 store 产生 `mcause=7`（store access fault），
  `mepc=0x8000_006e`（正是 `sd` 的 PC）、`mtval=0x5000_0000`，
  程序打印 `PASS pr3458`，两版都到达 `HIT GOOD TRAP`。
- 波形把两版的差别定位到三个点：SimMMIO 是否有 `AXI4Error`
  （OKAY vs DECERR）、`uncache.resp.bits.nderr`（0 vs 1）、
  `uncacheUop.exceptionVec(storeAccessFault)` 与
  `StoreExceptionBuffer` 第 7 个入队口（无 vs 有）。

## 备注

- **emu 行为 1：fault 之后的 uncache 通路需要一条 cached store 解锁。**
  uncache FSM 收到错误后进入 `s_wait`，只有 `rob.scommit > 0` 才回
  `s_idle`；此时出错的那条 store 不会提交，handler 若直接做 UART
  （uncache）输出会一直卡住。本程序 handler 的第一条 store
  `sd zero, 0(0x8010_1040)` 就是为了先让一条 cached store 提交。
- **emu 行为 2：进入 trap 时 x8(s0) 会被覆盖成 `sp + K`。**
  这些 emu 构建（两个版本、以及此前用过的其它 emu）在任意 trap
  入口都会破坏 x8，因此跨 trap 的自检值放在内存 `ctl_res`，
  handler 里用 s5 装载。寄存器的其它 30 个寄存器不受影响。
- **emu 选择**：bug 侧用 `052738a7`，fix 侧用 `f018fe86`。两者之间
  共有 8 个提交，除本 PR 的 4 个外还有
  `6962b4ff`（#3453 L2TLB 异常优先级）、`30e7906f`（Device 异步复位）、
  `24bb726d`（rocket-chip `io.time.valid` 延迟）、`f018fe86`（DM
  `hartResetReq` 删除）。本程序是单 hart、M 模式、只做
  load/store + trap，不涉及 TLB 异常、Device 复位、DM，
  因此这些提交不影响本对比。
- **`5334e133`（L2 corrupt）没有被本程序直接验证**：空洞地址按 PMA
  走 MMIO 端口，不进入 L2；这条改动对应的是 L2 侧拒绝访问的路径。
  本程序能完整覆盖的是 `7054ad47`、`d880df45`、`ea7797f5` 三条。
- **改前 build 无法单独复现 `7054ad47` 那一条**：因为没有 `AXI4Error`，
  空洞地址会被 xbar 路由到真实从设备并回 OKAY，`nderr` 通路根本
  不会被激活。也就是说，本对比证明的是“整组修复前 → 整组修复后”
  的架构差异；`7054ad47` 的作用由改后波形的
  `uncacheUop_exceptionVec_7 = 1`（而不是 `uop(deqPtr)`）与源码 diff
  共同说明。
- **清单谓词 (A) 在改前实际上是“SoC 回了 OKAY”**：改前的缺陷不只是
  “DECERR 被丢掉”，还包括“空洞地址根本没有被报错”。两者都属于
  本 PR 的修复范围，程序观测到的是最终结果：该 store 未产生异常。
- **`puthex`/`puts` 会破坏 t0–t6/a0–a1**：handler 因此先把
  `mcause/mepc/mtval/ctl` 存进 s1/s2/s3/s5，再打印、再比较。
- **日志不是逐字节一致**：两个 emu 构建的 `[PERF ]` 打印顺序/数值
  不同，文本不能 `cmp`；本文数值按“名字 + 数值”逐条比对。
- **波形已删除**：`/tmp/w3458/{bug1,fix1}.vcd`（各约 300 MiB）
  分析完已按约定删除，上表数据可用上面的命令重新抓取。
  VCD 变量 ID 每个二进制各自分配，跨二进制比较要按完整 scope
  路径重新建索引；同一 net 的多个别名可能共用一个 VCD id。
- **复跑方法**：见 `复现说明.md`。
