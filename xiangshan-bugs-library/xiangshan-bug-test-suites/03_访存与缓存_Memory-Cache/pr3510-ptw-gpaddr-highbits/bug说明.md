# #3510 PTW/RVH：onlyStage2 判断 gvpn_gpf 时用的是 `req.fire` 之前寄存的旧 vpn，hfence 清掉页表缓存后 VS 取指仍拿到旧翻译（执行流错误）

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`f284fbffa4da4e9e74d9f191db77c3f19ff75a97`
  （2024-09-07 20:08，“fix(PTW, RVH): fix the high bits check of gpaddr
  when onlyS2 (#3510)”）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3510
- 清单条目（`build/manifest.tsv` 第 51 行 / 序号 50）：
  “出现 Bug 时的 RTL 版本号 `e1e27da75a3ac9fc714ef66498d596535446ce05`”
- Bug 版本 emu：`emu-e1e27da75a3ac9fc714ef66498d596535446ce05`
  （RTL `e1e27da7`，**就是修复提交的直接父提交**：
  `git log -1 --format='%P' f284fbffa4` → `e1e27da7`）
- 修复版本 emu：`emu-f284fbffa4da4e9e74d9f191db77c3f19ff75a97`
  （RTL `f284fbffa4`，即修复提交本身，工作区 `~/xs_build/ws8` 编译）
- 测试程序：`pr3510_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3510_repro.baseline.log`（改前）、`pr3510_repro.fixed.log`
  （改后）；ANSI 颜色转义、`[PERF ]` 统计行已去除，其余原样
- 类别：`MMU` / `PTW` / `PageTableWalker` 的 `gvpn_gpf` 高位判断 +
  RVH `onlyStage2` 翻译（**架构可见**：客户机改了页表并执行
  `hfence.gvma` 之后，VS 取指仍然从旧物理页取指令——静默的取指错误）

## 修复提交与所用 emu

`src/main/scala/xiangshan/cache/mmu/PageTableWalker.scala`，`io.req.fire`
分支里只有 3 行新增 / 1 行删除：

```diff
     pte_valid := false.B
     req_s2xlate := io.req.bits.req_info.s2xlate
     when(io.req.bits.req_info.s2xlate =/= noS2xlate && io.req.bits.req_info.s2xlate =/= onlyStage1){
-      when(io.req.bits.req_info.s2xlate === onlyStage2 && gvpn_gpf){
+      val onlys2_gpaddr = Cat(io.req.bits.req_info.vpn, 0.U(offLen.W)) // is 50 bits, don't need to check high bits when sv48x4 is enabled
+      val check_gpa_high_fail = Mux(io.req.bits.req_info.s2xlate === onlyStage2 && io.csr.hgatp.mode === Sv39x4, onlys2_gpaddr(onlys2_gpaddr.getWidth - 1, GPAddrBitsSv39x4) =/= 0.U, false.B)
+      when(io.req.bits.req_info.s2xlate === onlyStage2 && check_gpa_high_fail){
         mem_addr_update := true.B
         last_s2xlate := false.B
       }.otherwise{
```

- 旧代码用的 `gvpn_gpf` 由 `gpaddr = Cat(vpn, 0)` 算出，而 `vpn` 是
  PTW 内的寄存器，在 `io.req.fire` 的同一拍**还没有**被更新为本请求的
  vpn（`PageTableWalker.scala:111` 声明，`:277` 在 `when(io.req.fire)`
  里赋值），于是它反映的是**上一个请求**的 GPA 高位。
- 新代码用组合逻辑 `Cat(io.req.bits.req_info.vpn, 0)` 直接拿当前请求的
  vpn 判高位，并且只在 hgatp = Sv39x4 时检查（Sv48x4 的 GPA 合法位宽
  就是 50 位，不需要检查）。

相关参数（`MMUConst.scala`）：`offLen = 12`、`vpnnLen = 9`、
`vpnLen = 38`、`gvpnLen = GPAddrBits - 12 = 29`、
`GPAddrBitsSv39x4 = 41`、`GPAddrBits = 50`。

## 缺陷机制

`onlyStage2`（客户机 `vsatp = Bare`、`hgatp = Sv39x4`）时，PTW 只做
G 阶段走表。关键代码（`e1e27da7`）：

```
:167  val gpaddr = MuxCase(mem_addr, Seq(
        stage1Hit      -> Cat(stage1.genPPN(), 0.U),
        onlyS2xlate    -> Cat(vpn, 0.U(offLen.W)),      // 用的寄存器 vpn
        !s_last_hptw_req -> ..., 0.U))
:177  val gvpn_gpf = Mux(enableS2xlate && hgatp.mode === Sv39x4,
                         gpaddr(gpaddr.getWidth-1, GPAddrBitsSv39x4) =/= 0.U, ...)
:181  fake_h_resp.entry.tag := get_pn(gpaddr)
:183  fake_h_resp.gpf       := true.B
:200  val normal_resp = idle === false.B && mem_addr_update && !last_s2xlate &&
                        (guestFault || (w_mem_resp && find_pte) || ... || onlyS2xlate)
:205  io.resp.bits.h_resp := Mux(gvpn_gpf, fake_h_resp, hptw_resp)
```

时序：请求 X 被接收的那一拍（`io.req.fire`），`when(io.req.fire)` 块
正在把 `vpn := X.vpn` 写进寄存器，而本拍所有组合逻辑读到的 `vpn`
仍是**上一个请求** P 的值。所以：

1. 若 P 的 GPA 高位非法（例如 P 是一个 41 位以上的非法 GPA），本拍
   `gvpn_gpf` 为 1，X 这个完全合法的请求也会进“快速路径”分支
   （`mem_addr_update := true`、`last_s2xlate := false`），下一拍
   `normal_resp` 成立，**不走表**直接返回响应：
   - 本拍 `gvpn_gpf` 也是 1（同一寄存器值）→ `h_resp := fake_h_resp`，
     tag = `get_pn(gpaddr)`，`gpf := true`；
   - 本拍 `gvpn_gpf` 为 0 → `h_resp := hptw_resp`，即**上一次走表**的
     真实结果（`hptw_resp` 在 `io.hptw.resp.fire` 时更新，见
     `:247/:307`；`when(flush)` 块不清它）。
2. 这个错误响应能被后续请求接受，是因为 `HptwResp.hit`
   （`MMUBundle.scala:1061`）在最大一级只比较 `tag` 与 `gvpn` 的
   `[gvpnLen-1 : vpnnLen*3]` 位，即 **GPA[40:12] 的 29 位**，而 vpn 的
   高 9 位（GPA[49:41]）不参与比较。只要新旧两个 GPA 落在同一个 4KB
   页，旧响应就“名字对得上”，会被 TLB 过滤器收下并作为本请求的翻译
   装入 TLB。
3. `hfence.gvma` 会清 TLB 里所有 G 阶段条目（`TLBStorage.scala:216-241`）
   和 PtwCache 的 l0 G 阶段条目（`PageTableCache.scala:911-912`），所以
   `hfence` 之后一定重新发 PTW 请求；但它**不清 PTW 的 `vpn` 和
   `hptw_resp` 寄存器**，因此旧 vpn / 旧走表结果仍然留在 PTW 里。

净效果：客户机改了页表项并执行了 `hfence.gvma`，对同一页的下一次
翻译（本程序里是 `sret` 后的取指）在改前版本上仍被判定为“上一个请求
GPA 高位非法”，直接拿到**旧页表项**的翻译——取指从旧物理页读指令。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3

共 3 个条件必须同时成立。

- **C1**：`hgatp = Sv39x4`、VS 侧 `vsatp = Bare`，即所有 VS 访问都走 `onlyStage2`（`s2xlateEnable` 为真），每个新页都要发 PTW 请求。
- **C2**：再访问 A = P + 2^41（GPA 第 41 位为 1，非法）：A 的请求走正常路径， 响应是 `fake_h_resp`（gpf，tag 仍是 P 的页号），并被计入 `vpn` 寄存器——A 成为“上一个请求”。
- **C3**：HS 陷阱处理器把 P 的页表项由 X 改成 Y，执行 `hfence.gvma`， 再 `sret` 回 VS。

### 原始说明

1. `hgatp = Sv39x4`、VS 侧 `vsatp = Bare`，即所有 VS 访问都走
   `onlyStage2`（`s2xlateEnable` 为真），每个新页都要发 PTW 请求。
2. 先让 PTW 为页 P 正常走一次表，把结果 X 留在 `hptw_resp` 里
   （本程序里就是 VS 的第一条取指）。
3. 再访问 A = P + 2^41（GPA 第 41 位为 1，非法）：A 的请求走正常路径，
   响应是 `fake_h_resp`（gpf，tag 仍是 P 的页号），并被计入
   `vpn` 寄存器——A 成为“上一个请求”。
4. HS 陷阱处理器把 P 的页表项由 X 改成 Y，执行 `hfence.gvma`，
   再 `sret` 回 VS。
5. `sret` 后必须重新取指：取指先翻译 PC 所在页 P。这是 A 之后的
   **下一个** PTW 请求（HS 处理器在 Bare 下运行，不产生 PTW 请求；
   `hfence` 不清 `vpn`/`hptw_resp`），改前版本用 A 判高位 → 快速路径
   → 把旧的 X 当作 P 的翻译返回。

## 测试程序

G 阶段三级表（Sv39x4，root 在 `0x80010000`）：

```
root[1]     1GB leaf -> PA 0x40000000    (UART)
root[2]   -> l1_tbl @0x80014000
  l1[0]     2MB leaf -> PA 0x80000000    (VS 代码区 0x80000000-0x801FFFFF)
  l1[1]     2MB leaf -> PA 0x80200000
  l1[0x80]-> l0_tbl @0x80015000          (GPA 0x90000000-0x901FFFFF)
    l0[0]   4KB leaf -> X = 0x80300000   (初始页表项 0x200C00FF)
```

- VS 入口 VA = GPA `0x90000000`（`vsatp = Bare`，所以 VA == GPA）。
- HS 建立 `hgatp` 之前，先把一段位置无关的 stub 拷到 PA `X` 和
  PA `Y`，两份只有尾指令不同：

  ```
  stub:  li   t2, 0x20090000000     # A = P + 2^41
         ld   s1, 0(t2)             # -> guest page fault
         <tail>                     # X 侧: 0x00000000 (illegal)
                                    # Y 侧: 0x00100073 (ebreak)
  ```

  X/Y 两侧的尾指令不同（`0x00000000` / `0x00100073`），因此“取指取到
  了哪一份”可以在架构上直接看出来。
- HS 的 gpf 处理器：`sepc += 4`（跳过 faulting load）；把 `l0[0]` 由
  X（`0x200C00FF`）改成 Y（`0x201000FF`）；`hfence.gvma zero, zero`；
  恢复 `hstatus.SPV`/`sstatus.SPP`/`sstatus.SIE` 后 `sret`。
- `sret` 后取指地址 `0x90000010`（尾指令）：
  - 改前：拿到 X 的 `0x00000000` → illegal instruction（`scause=2`，
    按 `medeleg[2]` 进 HS）→ 打 `BUG pr3510`；
  - 改后：重新走表拿到 Y 的 `0x00100073` → ebreak（`scause=3`）→
    打 `PASS pr3510`。

为什么用“取指”做验证访问：`sret` 之后 CPU 必须先取指，取指必然翻译
PC 所在页，而这个页正是刚被改过页表项的 P；它在顺序上紧跟 A，且其
vpn 的低 29 位与 A 相同（同一页），所以旧响应一定能被过滤器匹配上。
这样改前版本不会触发 `PTWFilterEntry` 的 “doesn't recv resp in time”
超时断言（见 `pr3343-mmu-llptw-stage1-overwrite`），而是以一个正常的、
可打印的架构结果（执行流不同）收场。

## 复现结果

同一份 bin（`pr3510_repro.bin`）、同样参数 `--no-diff -C 400000`：

| emu | 第一次陷阱（A 的 gpf） | `sret` 后 `0x90000010` 取到的指令 | 第二次陷阱 | 程序输出 |
|---|---|---|---|---|
| `emu-e1e27da7…`（改前） | `scause=0x15` `sepc=0x9000000c` `stval=0x90000000` | `0x00000000`（PA X 的旧字节） | `H_ILL scause=2 sepc=0x90000010 stval=0` | `BUG pr3510` + `HIT GOOD TRAP` |
| `emu-f284fbff…`（改后） | 同上 | `0x00100073`（PA Y 的新字节） | `M_EBREAK mcause=3 mepc=0x90000010` | `PASS pr3510` + `HIT GOOD TRAP` |

两次运行的 `HIT GOOD TRAP` 落点相同（`pc = 0x800004c6`，即 `halt`），
改前 `instrCnt=2,192`，改后 `instrCnt=2,074`。

## 机制证据

1. 分岔点之前两次运行完全一致：都先回显
   `X_TAIL 0x0000000000000000` / `Y_TAIL 0x0000000000100073`、
   `HGATP 0x8000000000080010`，然后 A 的 gpf 都是
   `scause=0x15 sepc=0x9000000c stval=0x90000000`。
2. 分岔点只在 `sret` 之后对**同一个 VA** `0x90000010` 的取指：
   改前从 PA X 取到 `0x00000000`，说明这次翻译**没有**重新走表
   （hfence 已经把 PtwCache 里 P 的 l0 条目清掉，走表会读到 Y）；
   改后从 PA Y 取到 `0x00100073`，说明走表正常。
3. 结构上，旧响应之所以能被收下，是因为 `HptwResp.hit` 只比较
   GPA[40:12]；如果换成一个不同 4KB 页的请求，旧响应匹配不上，
   就会退化成 `PTWFilterEntry` 的超时断言（`PTWFilterEntry.sv` 里
   `assert(1'b0)`，见 `pr3343`），仿真中止。本程序特意选择“同一页”，
   把缺陷表现为架构可见的取指错误而不是仿真 abort。

## 结论

**`reproduced`**：

- 正向：改前 emu 上同一份 bin 打印 `BUG pr3510`，并正常到达
  `HIT GOOD TRAP`（不是超时、不是断言中止）。
- 反向：同一份 bin 在含修复的 emu `f284fbffa4` 上打印 `PASS pr3510`，
  同样到达 `HIT GOOD TRAP`。
- 机制：分岔发生在 `sret` 后对同一页的取指翻译，改前拿到的是
  `hfence` 之前的旧页表项对应的物理页内容。

## 备注

- 复现稳定：改前/改后各重复跑 3 次，结果完全一致（确定性）。
- 本 RTL 上 VS 模式的 breakpoint 不按 `medeleg[3]` 委派到 HS
  （实测 `mcause=3` 直接进 M，`mepc=0x90000010`），所以 `PASS` 的判定
  放在 M 的 trap 处理器里；这与缺陷本身无关。`medeleg` 写的是
  `0x00A0B00C`（bit 2/3 与 gpf 的 21/23 等）。
- HS 处理器全部运行在 `satp = Bare`，不会产生 PTW 请求，因此 A 之后
  到 `sret` 取指之间的“下一个 PTW 请求”一定是 P 的取指翻译。
