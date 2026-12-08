# #3580 TLB/RVH：s1 是非叶 PTE 时误报 VS page fault，真正的 guest-page fault 被吞掉（htval 也错）

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`2ea10b447b94867a77ff2a1c4b112a1ce4c807a8`
  （2024-09-15 12:12:55，“fix(TLB, RVH): fix the bug that pf happens because
  s1 is nonleaf (#3580)”，author Xiaokun-Pei）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3580
- 清单条目（`build/manifest.tsv` 第 78 行 / 序号 78）：
  “出现 Bug 时的 RTL 版本号 `90d824ceae19fdf6217c6c5e61328ba5986da57a`”
  （manifest 这一列是 **bug 侧** 的 RTL 版本，不是修复提交；
  `git rev-parse 2ea10b44^` = `90d824ce`，即修复提交的直接父提交。
  注意 `90d824ce` 自身的提交信息是 #3582，与 #3580 无关）
- Bug 版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-90d824ceae19fdf6217c6c5e61328ba5986da57a`
- 反向对照 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-6a8b2d5fde07281621dd39d673d9822c76ea6b5a`
  （`2ea10b44` 没有现成 emu；`6a8b2d5f` = `2ea10b44` + 6 个后续提交
  #3586 / #3594 / #3592 / #3591 / #3589 / #3590，全部改动只有 6 个文件
  （Rob.scala、LoadQueueReplay.scala、StoreQueue.scala、VSplit.scala、
  VecCommon.scala、scripts/xiangshan.py）。
  `git diff --stat 2ea10b44..6a8b2d5f -- src/main/scala/xiangshan/cache/mmu`
  为空，`-- src/main/scala/xiangshan/package.scala .../backend/fu/NewCSR`
  也是 0 行——MMU 与异常优先级一侧与修复提交完全一致）
- 测试程序：`pr3580_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3580_repro.baseline.log`、`pr3580_repro.fixed.log`
  （保留 emu 的 `[PERF ]` 输出，只去掉了 ANSI 颜色转义）
- 类别：`TLB` / `RVH` 两阶段地址翻译（Sv39x4 + Sv39x4）、异常优先级
- **判定：`reproduced`**——同一 `.bin` 上 bug 版把本应是 instr guest-page
  fault（cause 20，htval=GPA>>2）的访问报成 instr page fault（cause 12，
  htval=0），修复版给出 cause 20 且 htval 正确；另一条控制相位两版一致
  （见“实测”“波形证据”）。

## 缺陷（来自 diff）

修复只动了两个文件（`MMUBundle.scala` +5，`TLB.scala` 17 行重写）。
改前 `TLB.perm_check`（`90d824ce`，`TLB.scala:298-321`）：

```scala
val isFakePte = !perm.v && !pf && !perm.af
val s1_valid = portTranslateEnable(idx) && !onlyS2 && !isFakePte
...
val hasPf = (ldPf || ldUpdate || stPf || stUpdate || instrPf || instrUpdate) && s1_valid && !af
resp(idx).bits.excp(nDups).pf.instr := (instrPf || instrUpdate) && s1_valid && !af
...
resp(idx).bits.excp(nDups).gpf.instr := (instrGpf || g_instrUpdate) && s2_valid && !af && !hasPf
```

`perm_check` 对**所有** s1 PTE 都按“叶子权限”检查。PTW 返回的 s1 如果是
VS 页表的**非叶** PTE（v=1 但 R=W=X=0，A=0），就必然得到
`instrPf=1`（`perm.x=0`）和 `instrUpdate=1`（`perm.a=0`），而
`isFakePte` 因 `perm.v=1` 为假、`s1_valid` 仍为 1，于是 `hasPf=1`；
`gpf.instr` 末尾的 `&& !hasPf` 把真正的 G 阶段 page fault 掩盖掉。
异常优先级里 `instrPageFault(12)` 高于 `instrGuestPageFault(20)`
（`xiangshan/package.scala` 的 `ExceptionNO`，`TrapHandleModule` 用
`highestPrioEXVec` 按 `ExceptionNO.priorities` 选最高优先级），
所以最终 trap 是 cause 12，且 `htval` 只在 guest-page fault 时才写
（`tval2`），结果 htval=0。

同时，htval 用的 GPA 也来自 s1 的“PPN 还原”：

```scala
// 改前 TLB.scala:184（need_gpa 路径）
resp_gpa_gvpn := Mux(..., ptw.resp.bits.s1.genPPN(need_gpa_vpn))
// 改前 TLB.scala:464（bypass 路径，p_gvpn）
val p_gvpn = RegEnable(Mux(onlyS2, ptw.resp.bits.s2.entry.tag, ppn_s1), io.ptw.resp.fire)
```

`genPPN` 对非叶 PTE 没有意义（它按 `entry.level` 拼 vpn），算出来不是
下一级页表所在的 GPA。

修复新增 `PtwSectorResp.genGVPN`，并在 `perm_check` 里显式识别非叶 PTE：

```scala
// MMUBundle.scala（新增）
def genGVPN(vpn: UInt): UInt = {
  val isNonLeaf = !(entry.perm.get.r || entry.perm.get.x || entry.perm.get.w) && entry.v && !pf && !af
  Mux(isNonLeaf, Cat(entry.ppn(entry.ppn.getWidth - 1, 0), ppn_low(vpn(sectortlbwidth - 1, 0))), genPPN(vpn))
}

// TLB.scala
val isFakePte = !perm.v && !perm.pf && !perm.af
val isNonLeaf = !(perm.r || perm.w || perm.x) && perm.v && !perm.pf && !perm.af
val s1_valid  = portTranslateEnable(idx) && !onlyS2
...
val hasPf = (...) && s1_valid && !af && !isFakePte && !isNonLeaf
resp(idx).bits.excp(nDups).pf.instr := (...) && s1_valid && !af && !isFakePte && !isNonLeaf
```

并把两处 GPA 计算换成 `genGVPN`（`resp_gpa_gvpn` 与 `p_gvpn`）。

## 机制

1. VS 页表根表位于 GPA 0x90000000（由 G 阶段映射到 PA 0x80018000）。
   VS 访问 VA=0x40000000，VPN[2]=1，根表 PTE[1] 是一条**非叶** PTE
   （v=1, R=W=X=0, U=0, A=D=0，PPN=0xA0000，即下一级 VS 表在
   GPA 0xA0000000）。
2. PTW 接着要取 GPA 0xA0000000 处的 L1 PTE，走 G 阶段；G 阶段对该 GPA
   **没有映射**（PTE=0），于是 PTW 产生 gpf。PTW 返回的 `PtwSectorResp`
   里：`s1` = 那条非叶 PTE（`entry.v=1`、perm r/w/x=0、`entry.level=2`、
   `entry.ppn=0x14000`=PTE PPN[43:3]、`ppn_low=0`），`s2.gpf=1`、
   `s2.gaf=0`、`s2xlate=allStage`。
3. L1ITLB 收到响应后一拍（`p_hit` 生效）对 VA 0x40000000 做 perm 检查：
   - **bug 版**：把非叶 s1 当叶子检查 → `instrPf=1`、`instrUpdate=1`，
     `s1_valid=1`，得到 `pf.instr=1`、`hasPf=1` → `gpf.instr=0`。
     取指侧只剩 instrPageFault(12)，异常优先级选 12；htval 不写，保持 0。
     （内部 gpaddr 反而算成 `genPPN` 的 0x80000000，但非 guest 异常不落 tval2）
   - **修复版**：`isNonLeaf=1` 把 pf 全部压掉 → `pf.instr=0`，`hasPf=0`
     → `gpf.instr=1`，取指侧只剩 instrGuestPageFault(20)，cause=20。
     `p_gvpn` 经 `genGVPN` 取 `Cat(0x14000, 0)`=GPA PPN 0xA0000，
     `gpaddr = Cat(0xA0000, 0)` = 0xA0000000，htval = 0xA0000000>>2 =
     0x28000000。
4. 控制相位：把 hgatp 换成同时映射 GPA 0xA0000000（VS L1 表）、
   GPA 0xA0100000（VS L0 表）和 GPA 0xA0001000（代码页）的 G 根表后，
   同一 VA 的翻译成功，VS 侧取指到 `ecall`，两版都得到
   cause 10（ecall from VS-S），证明页表/走表结构没有问题，差异只来自
   非叶 PTE 的处理。

## 触发条件（合取形式）

Trigger = C1 ∧ C2

共 2 个条件必须同时成立。

- **C1**：`hgatp` 与 `vsatp` 同时非零（`s2xlate = allStage`），即真正的两阶段 翻译；
- **C2**：VS 页表的某一级 PTE 是**非叶** PTE（R=W=X=0、v=1），而它所指向的 下一级页表所在 GPA 的 G 阶段翻译失败（gpf）；实际效果是“取下级 PTE 时 G 阶段页错误”；

### 原始说明

- `hgatp` 与 `vsatp` 同时非零（`s2xlate = allStage`），即真正的两阶段
  翻译；
- VS 页表的某一级 PTE 是**非叶** PTE（R=W=X=0、v=1），而它所指向的
  下一级页表所在 GPA 的 G 阶段翻译失败（gpf）；实际效果是“取下级 PTE
  时 G 阶段页错误”；
- 访问类型不限（ld/st/instr 都会误报），但若想从 `scause` 上看出一眼
  可辨的差异，用取指最直观：12 在优先级上排在 20 之前，bug 版必然
  显示 12。

## 测试程序

`pr3580_repro.S`，单文件、两相位，M → HS 后通过 `hstatus.SPV` + `sret`
进入 VS-S：

1. M 模式：设 `mtvec`、PMP 全放行、`medeleg` 放行
   bit10（VS ecall）/ bit12（page fault）/ bit20（guest page fault），
   `MPP=S` 后 `mret` 到 HS。
2. HS：设 `stvec`、`satp=0`、`hgatp=rootA`（Sv39x4）、
   `vsatp=(8<<60)|0x90000`（VS 根表在 GPA 0x90000000），
   `hfence.gvma`/`hfence.vvma`/`sfence.vma`。
3. 相位 A：`SPV=1`、`SPP=S`、`sepc=0x40000000`、`sret`。
   取指在 VS 根表非叶 PTE 处遇到 GPA 0xA0000000 的 G 阶段 gpf；
   在 `hs_trap` 里读 `scause/sepc/stval/htval` 并打印 `PHA`。
4. 相位 B（控制）：在 hs_trap 里把 `hgatp` 换成 rootB（额外映射
   GPA 0xA0000000 / 0xA0100000 / 0xA0001000），同样 `sret` 回同一 VA；
   此时 VS 叶表把 VA 0x40000000 翻成 GPA 0xA0001000，G 阶段再翻到
   PA 0x80100000，执行 `li a3, 0x575; ecall`，产生 cause 10。
5. 判定：
   `s2==20 && s3==0x40000000 && s4==0x40000000 && s5==0x28000000
   && s6==10 && s7==0x40000004 && s8==0x575` → PASS，否则 BUG；
   `HIT GOOD TRAP` 结束（`_harness` 的 `halt`）。

页表布局（`.pt` 段，`link.ld` 把它放在 0x80010000；代码页在
`.org 0xF0000` → PA 0x80100000）：

| 标签 | PA | 内容 |
|---|---|---|
| `rootA` | 0x80010000 | G 根（Sv39x4），[2]→gA_l1 |
| `gA_l1` | 0x80011000 | GPA 0x90000000→gA_l0r；GPA 0xA0000000 项为 0（gpf） |
| `gA_l0r` | 0x80012000 | GPA 0x90000000→PA 0x80018000（VS 根页） |
| `rootB` | 0x80014000 | G 根（控制相位），[2]→gB_l1 |
| `gB_l1` | 0x80015000 | GPA 0x90000000→gB_l0r；GPA 0xA0000000→gB_l0l |
| `gB_l0r` | 0x80016000 | GPA 0x90000000→PA 0x80018000 |
| `gB_l0l` | 0x80017000 | GPA 0xA0000000→0x80019000；0xA0001000→0x80100000；0xA0100000→0x8001A000 |
| `vs_root` | 0x80018000 | VS 根（GPA 0x90000000）：[1]=[2]=0x28000001（非叶） |
| `vs_l1` | 0x80019000 | VS L1（GPA 0xA0000000）：[0]=0x28040001（非叶） |
| `vs_l0` | 0x8001A000 | VS L0（GPA 0xA0100000）：[0]=0x280004CF（4KB 叶→GPA 0xA0001000） |
| 代码页 | 0x80100000 | `li a3,0x575; ecall; j .`（GPA 0xA0001000） |

## 复现结果

| 项目 | bug 版 `emu-90d824ce` | 修复版 `emu-6a8b2d5f` |
|---|---|---|
| 相位 A `scause` | **12**（instr page fault） | **20**（instr guest-page fault） |
| 相位 A `sepc` | 0x0000000040000000 | 0x0000000040000000 |
| 相位 A `stval` | 0x0000000040000000 | 0x0000000040000000 |
| 相位 A `htval` | **0** | **0x0000000028000000**（=GPA 0xA0000000>>2） |
| 相位 B `scause` | 10（ecall from VS-S） | 10 |
| 相位 B `sepc` | 0x0000000040000004 | 0x0000000040000004 |
| 相位 B `a3` | 0x575 | 0x575 |
| 结论行 | `BUG pr3580 (non-leaf s1 raised vs page fault / wrong htval)` | `PASS pr3580 (s1 non-leaf -> guest page fault only)` |
| 结束 | `HIT GOOD TRAP at pc = 0x8000036e` | `HIT GOOD TRAP at pc = 0x8000036e` |
| `instrCnt` / `cycleCnt` / IPC | 1,524 / 18,083 / 0.084278 | 1,490 / 17,740 / 0.083991 |

两条相位的页表与访问完全相同，唯一变化是相位 A 的 `scause` 与 `htval`；
相位 B 两版都正常走通两阶段翻译并执行到 `ecall`，证明走表结构本身没有
问题，差异只落在“非叶 s1 该不该报 pf / GPA 怎么拼”。

`instrCnt` 的小差异来自控制流分叉与异常路径（bug 版第一条检查就跳到
`bad`，修复版走完全部检查），不影响判定。

## 波形证据

VCD 范围：bug 版 `-b 8800 -e 10600`，修复版 `-b 9300 -e 10400`
（`--dump-wave`，只在这个窗口落盘）。探针与 VCD 只在 `/tmp/pr3580/w/`，
分析完已删除（约 0.85GB）。

观察层次：`TOP.SimTop.l_soc.core_with_l2.core.frontend.itlb`
（L1ITLB，`TLB.scala` 的 `perm_check`/`ptw_resp_bypass` 所在模块）。

| 周期 | 信号 | bug 版 | 修复版 |
|---|---|---|---|
| 9446 | `io_ptw_resp_valid` | 1 | 1 |
| 9446 | `io_ptw_resp_bits_s1_entry_v` | 1 | 1 |
| 9446 | perm_r / perm_w / perm_x | 0 / 0 / 0 | 0 / 0 / 0 |
| 9446 | `io_ptw_resp_bits_s1_entry_level` | 2 | 2 |
| 9446 | `io_ptw_resp_bits_s1_entry_ppn` | 0x14000（PTE PPN[43:3]） | 0x14000 |
| 9446 | `io_ptw_resp_bits_s2_gpf` / `s2_gaf` | 1 / 0 | 1 / 0 |
| 9446 | `io_ptw_resp_bits_s2xlate` | 3（allStage） | 3 |
| 9447 | `req_out_0_vaddr` / `hit_read_0` | 0x40000000 / 1 | 0x40000000 / 1 |
| 9447 | `pf.instr`（requestor 0/1） | **1 / 1** | **0 / 0** |
| 9447 | `gpf.instr`（requestor 0/1） | **0 / 0** | **1 / 1** |
| 9447 | `isNonLeaf` | （改前无此信号） | **1** |
| 9447 | `resp.gpaddr`（requestor 0） | 0x80000000（`genPPN`，错值） | **0xA0000000**（`genGVPN`） |

关键点：

- 两版在 9446 拿到的 PTW 响应**内容完全相同**（同一非叶 s1、同一
  G 阶段 gpf），说明差异不是走表时序导致的；
- 9447 这一拍 `p_hit` 生效、`hit_read=1`，L1ITLB 对 VA 0x40000000 的
  响应异常位：bug 版 `pf.instr=1 & gpf.instr=0`（`hasPf` 把 gpf 压掉），
  修复版 `pf.instr=0 & gpf.instr=1`（`isNonLeaf=1` 压掉 pf）——与
  程序侧 `scause` 12 / 20 一一对应；
- 修复版同一拍的 `resp.gpaddr=0xA0000000` 正好是 `htval` 的来源
  （>>2 = 0x28000000），bug 版这里是 `genPPN` 算出的 0x80000000，
  而且因为最终异常是 cause 12（非 guest），它连 `htval` 都没有写入；
- 修复版在 9447 还看到 `io_ptw_req_*_bits_getGpa=1`（`hasGpf` 触发了
  need_gpa 反查），bug 版没有——这是 `hasGpf=0` 的直接后果；
- 两版 `s1_valid` 在 9447 都是 1：改前 `s1_valid` 只排除 fake PTE，
  改后改由 `!isFakePte && !isNonLeaf` 在 pf 项上排除，所以“s1 参与
  检查”这点不变，变的是非叶 PTE 的结论。

## 结论

- bug 版：两阶段翻译中，PTW 返回的非叶 s1 PTE 被 L1ITLB 当成叶子做
  权限检查，误报 VS page fault（cause 12），并把真正的 G 阶段
  guest-page fault 抑制掉；`htval` 因异常类型不是 guest fault 而保持 0。
  程序打印 `BUG pr3580`。
- 修复版：`isNonLeaf` 压掉 pf、保留 gpf，`genGVPN` 给出下级页表所在
  GPA，最终 cause 20、htval=0x28000000；控制相位（正常两阶段翻译 +
  VS `ecall`）两版一致。程序打印 `PASS pr3580`，两版都以
  `HIT GOOD TRAP` 正常结束。**判定 `reproduced`。**

## 备注

- manifest 第 78 行的 hash 是 **bug 侧 RTL**（`90d824ce`），修复提交是
  `2ea10b44`；`90d824ce` 的提交信息是 #3582。
- 修复提交没有现成 emu，反向对照用的是 6 个提交之后的 `6a8b2d5f`；
  `git diff 2ea10b44..6a8b2d5f -- src/main/scala/xiangshan/cache/mmu`
  为空，`package.scala`（异常优先级）与 `backend/fu/NewCSR` 也 0 行，
  对照有效。
- `htval` 只在 guest-page fault 时写入（`tval2`）；所以 bug 版虽然内部
  `resp.gpaddr` 也是错的（0x80000000），程序读到的 `htval` 是 0——
  “htval 错”在架构上表现为“根本没填”。
- 相位 B 故意让 VS 叶页翻到 GPA 0xA0001000 再经 G 阶段到 PA 0x80100000，
  避免“VS 叶直接映射到 PA、G 阶段查不到”这种结构性假象；只有这样才能
  证明相位 A 的差异来自非叶处理而不是页表搭错。
- 波形只抓了 L1ITLB 一侧；PTW/PageTableWalker 的 `gpf_level` 等内部
  信号未再展开——两版 PTW 响应内容逐位相同已足以排除 PTW 侧差异。
- 波形文件已删除；探针脚本只在 `/tmp/pr3580/` 下，未归档。
