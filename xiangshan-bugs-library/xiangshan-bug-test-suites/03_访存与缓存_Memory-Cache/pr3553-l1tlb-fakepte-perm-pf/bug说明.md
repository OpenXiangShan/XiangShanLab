# #3553 L1TLB/RVH：用 fake pte 做 stage-1 权限检查，把 guest page fault 误报成 page fault

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`7acf8b76acc8cac11d6618e8fa6c9812afddb83d`（2024-09-14 10:52:54 +0800，
  “fix(L1TLB, RVH): fix the wrong pf because the perm check of fake pte (#3553)”，
  Xiaokun-Pei；`PageTableWalker/MMUConst/MMUBundle/TLB/TLBStorage.scala` +13/−9）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3553
- Bug 版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-78a6e80966a2e90a40cf7abc021fa308cc5725de`
  （RTL `78a6e809`，`bugs_from_pr` 序号 69；已用 `git merge-base --is-ancestor`
  确认它是修复提交的**直接父提交**，也就是修复前的精确状态）
- 反向验证 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-03459344a42cb5769a45896f71fb0a5b82d3e038`
  （RTL `03459344a4`；`git rev-list --count 78a6e809..03459344a` = 4，
  除 `7acf8b76a` 外的 3 个提交分别只动 Zicbom 解码/CSR CBIE、make 的
  difftest 开关、`XSNoCTop` 复位，均不触及 `cache/mmu/`，本程序也不含 CBO 指令）
- 测试程序：`pr3553_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3553_repro.baseline.log`（FAIL）、`pr3553_repro.fixed.log`（PASS）
- 类别：`mmu`（`cache/mmu/TLB.scala` 的 `perm_check` + `PageTableWalker.scala`
  的 `fake_pte`，RVH 两阶段翻译）

## 缺陷（来自 diff）

修复前，PTW 的 `fake_pte` 是“**V=0、但 R/W/X/A/D 全部硬写 1、U=0**”的占位 PTE，
专门用来告诉 L1TLB “这张 PTE 是假的，不要拿它做 stage-1 检查”：

```scala
// PageTableWalker.scala:185-194（改前）
val pte_valid = RegInit(false.B) // avoid l1tlb pf from stage1 when gpf happens in the first s2xlate in PTW
val fake_pte = 0.U.asTypeOf(new PteBundle())
fake_pte.perm.v := false.B // tell L1TLB this is fake pte
fake_pte.perm.r := true.B
fake_pte.perm.w := true.B
fake_pte.perm.x := true.B
fake_pte.perm.a := true.B
fake_pte.perm.d := true.B
fake_pte.ppn := ppn(ppnLen - 1, 0)
...
ptw_resp.apply(..., Mux(pte_valid, pte, fake_pte), ...)   // 没取到 PTE 时回 fake_pte
```

但 L1TLB 的 `perm_check` 并没有识别“fake pte”这件事。改前 `TlbPermBundle`
里没有 `v` 字段，`perm_check` 只看 R/W/X/A/D/U：

```scala
// TLB.scala（改前）
val mode = (0 until Width).map(i => Mux(isHyperInst(i), csr.priv.spvp, mode_tmp)) // :81
val modeCheck = !(mode(idx) === ModeU && !perm.u || mode(idx) === ModeS && perm.u && (!sum(idx) || ifecth)) // :291
val ldPf = (ldPermFail || pf) && (TlbCmd.isRead(cmd) && !TlbCmd.isAmo(cmd))        // :295
val s1_valid = portTranslateEnable(idx) && !onlyS2                                 // :298
val hasPf = (ldPf || ldUpdate || stPf || stUpdate || instrPf || instrUpdate) && s1_valid && !af // :316
resp(idx).bits.excp(nDups).gpf.ld := (ldGpf || g_ldUpdate) && s2_valid && !af && !hasPf        // :324
```

注意改前已经有一个 `isFakePte` 线（`TLB.scala:214`，来自
`PtwSectorResp.isFakePte() = !pf && !entry.v`），但它只用于算 guest page address
（`vpn_idx`），**没有**用来抑制 stage-1 权限检查——这就是缺陷的关键。

修复做了三件事：

```scala
// 1) PageTableWalker.scala：fake_pte 只保留 V=0，其余权限位留在 0
val fake_pte = 0.U.asTypeOf(new PteBundle())
fake_pte.perm.v := false.B // tell L1TLB this is fake pte

// 2) MMUBundle.scala / MMUConst.scala / TLBStorage.scala：把 pte 的 v 带进 L1TLB
val v = Bool() // if stage1 pte is fake_pte, v is false
tp.v := ptwResp.entry.v        // hptw 路径 tp.v := DontCare
rp.bits.perm(d).v := p.bits.perm(d).v

// 3) TLB.scala：识别 fake_pte，不让它参与 stage-1 检查；hasGpf 只在真命中时有意义
val isFakePte = !perm.v && !pf && !perm.af
val s1_valid = portTranslateEnable(idx) && !onlyS2 && !isFakePte
hasGpf(i) := hitVec(i) && (resp(i).bits.excp(0).gpf.ld || ...)

// 另外 PtwSectorResp.isFakePte() 补上 && !af（access fault 时 entry.v 也是 0，但不是 fake）
```

## 机制

1. **mode 取的是 SPVP**：在 M 模式直接执行 hyperinst（`hlv.d`）时
   `isHyperInst=1`，`perm_check` 的 `mode(i)` 取 `hstatus.SPVP`
   （`TLB.scala:81`），而不是当前特权级 M。
2. **G 阶段在第一个 s2xlate 就 fault**：`vsatp` 为 Sv39，VA `0x40000000`
   （VPN[2]=1）的 VS 根 PTE 在 GPA `0x8010_4008`。PTW 为了取这张 stage-1
   PTE，先做 G 阶段翻译；`hgatp` 为 Sv39x4，G 根表 `G_ROOT[2]` 的 1GiB 叶
   flags 为 `0xCF`（R/W/X/A/D/V=1，**U=0**）。H 扩展规定 G 阶段的所有访问
   都按 U 级检查（G 叶的 U 必须为 1），这里 U=0 → guest page fault。
   由于 fault 发生在取第一张 stage-1 PTE 之前，`pte_valid=0`，PTW 回
   `fake_pte`。
3. **改前 fake_pte 被当成正常 PTE 做 stage-1 检查**（V=0、U=0、R/W/X/A/D=1）：
   - `perm.a=1` → `ldUpdate=0`；
   - SPVP=0（模拟 U）：`mode==U && !perm.u` → `modeCheck=0` →
     `ldPermFail=1` → `ldPf=1` → `s1_valid=1` → `hasPf=1` →
     `gpf.ld` 被 `&& !hasPf` 压掉 → 报 **stage-1 load page fault
     `mcause=0xd`，`mtval2=0`**；
   - SPVP=1（模拟 S）：`mode==S && perm.u` 不成立 → `modeCheck=1`，
     `perm.r=1` → `ldPermFail=0` → `hasPf=0` → 正确报
     **guest page fault `0x15`**。
4. **改后**：fake_pte 的 R/W/X/A/D 全为 0，`perm.v=0` 带进 TLB 条目，
   `isFakePte=1` 抑制 `s1_valid` → `hasPf=0` → 无论 SPVP 是多少都保留
   `gpf.ld`。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4 ∧ C5 ∧ C6

共 6 个条件必须同时成立。

- **C1**：特权级 = M 模式执行 `hlv.d`（hyperinst），`perm_check` 的 mode = `hstatus.SPVP`
- **C2**：访存 VA = `0x4000_0000`（VPN = 1/0/0）
- **C3**：vsatp = Sv39，`VS_ROOT[1]` 为非叶 → `VS_L1`（stage-1 walk 在根表项处就因 G 阶段 fault 中止）
- **C4**：hgatp = Sv39x4，`G_ROOT[2]` = 1GiB 恒等映射 @`0x8000_0000`，叶 flags `0xCF`（U=0）
- **C5**：触发点 = VS 根 PTE 所在 GPA `0x8010_4008` 的 G 阶段翻译失败（G 叶 U=0）→ PTW 在第一个 s2xlate 就 gpf、`pte_valid=0` → 回 fake_pte
- **C6**：SPVP=0（触发） = 改前：`modeCheck` 失败 → `0xd`（`mtval2=0`）；改后：`0x15`（`mtval2=0x20041002`）

以下条目是对照/排除项，不参与 Trigger：

- SPVP=1（阴性对照） = 两版都是 `0x15`（`mtval2=0x20041002`）

### 原始说明

| 项 | 值 |
|---|---|
| 特权级 | M 模式执行 `hlv.d`（hyperinst），`perm_check` 的 mode = `hstatus.SPVP` |
| 访存 VA | `0x4000_0000`（VPN = 1/0/0） |
| vsatp | Sv39，`VS_ROOT[1]` 为非叶 → `VS_L1`（stage-1 walk 在根表项处就因 G 阶段 fault 中止） |
| hgatp | Sv39x4，`G_ROOT[2]` = 1GiB 恒等映射 @`0x8000_0000`，叶 flags `0xCF`（U=0） |
| 触发点 | VS 根 PTE 所在 GPA `0x8010_4008` 的 G 阶段翻译失败（G 叶 U=0）→ PTW 在第一个 s2xlate 就 gpf、`pte_valid=0` → 回 fake_pte |
| SPVP=0（触发） | 改前：`modeCheck` 失败 → `0xd`（`mtval2=0`）；改后：`0x15`（`mtval2=0x20041002`） |
| SPVP=1（阴性对照） | 两版都是 `0x15`（`mtval2=0x20041002`） |

`mtval2 = 0x2004_1002 = 0x8010_4008 >> 2`，正好是那张 stage-1 根 PTE 的 GPA
（RTL 写 `out.mtval2.bits.ALL := tval2 >> 2`），直接证明 gpf 发生在隐式
stage-1 PTE 读取上。

## 测试程序

`pr3553_repro.S` 全程在 M 模式，先布页表，再发 5 条 HLV.D：

| 地址 | 内容 |
|---|---|
| `0x8010_0000` | `G_ROOT`（Sv39x4）：`[2]` = `(0x80000<<10)|0xCF`，1GiB 恒等叶，U=0 |
| `0x8010_4000` | `VS_ROOT`（Sv39）：`[1]` = `(VS_L1>>12)<<10|0x1`（非叶） |
| `0x8010_5000` | `VS_L1`：`[512]` = 2MiB 叶 → GPA `0x1_0000_0000`（walk 在根表项处已经 gpf，此表项实际到不了，只用于说明意图） |
| `0x8020_1000` | `TLOG`：每条 trap 记 (`mcause`, `mtval2`, `mepc`) 24 字节 |

- `vsatp = (8<<60)|(VS_ROOT>>12)`，`hgatp = (8<<60)|(G_ROOT>>12)`，
  随后 `sfence.vma zero, zero` + `.word 0x62000073`（`hfence.gvma zero, zero`）。
- 五个 case（`hlv.d` 的助记符在 `-march=rv64gcv` 下不被 binutils 接受，
  用 `.insn r 0x73, 0x4, 0x36, rd, rs1, x0` 编码）：

| case | `hstatus` | SPVP | 指令 | 期望 |
|---|---|---|---|---|
| A | `0x200`（HU=1） | 0 | `hlv.d s2,(a0)` @`0x800000f4` | 改前 `0xd`，改后 `0x15` |
| A | `0x200` | 0 | `hlv.d s3,(a0)` @`0x800000fc` | 改前 `0xd`，改后 `0x15` |
| B | `0x300` | 1 | `hlv.d s4,(a0)` @`0x8000010c` | 两版都 `0x15`（对照） |
| B | `0x300` | 1 | `hlv.d s5,(a0)` @`0x80000114` | 两版都 `0x15`（对照） |
| C | `0x200` | 0 | `hlv.d s6,(a0)` @`0x80000124` | 改前 `0xd`，改后 `0x15` |

`m_trap` 把 (`mcause`, CSR `0x34b`, `mepc`) 写进 `TLOG`，`s11++`，`mepc += 4`
（HLV.D 是 4 字节指令）后 `mret`。最后打印 `NTRAP` 和每条 trap，只有
“恰好 5 条 trap 且全部 `0x15`”才打印 `PASS pr3553`，否则 `FAIL pr3553`。

**三个坑（都踩过）：**

- `hlv.d` 助记符在 `-march=rv64gcv` 下汇编报 “extension 'h' required”，
  只能用 `.insn` 编码；
- 本版本 RTL（`CSRConst.scala`）把 **`Mtval2` 定义在 `0x34B`、`Mtinst` 在
  `0x34A`**（与常见 spec 文档的 0x343/0x34A 相反，但与本机 binutils 的
  `mtval2`=0x34b 一致）；最初读 `0x34a` 得到的 mtval2 恒为 0，与校准程序不符；
- 造 G 叶时把 U 位写成 0 才是触发点：H 扩展要求 G 阶段访问按 U 级检查，
  U=0 的叶在 G 阶段一定 gpf（写成 `0xDF` 就不触发）。


## 复现结果


| emu | 含 7acf8b76a | instrCnt | cycleCnt | 关键输出 | 结论 |
|---|---|---|---|---|---|
| `78a6e809` | 否（恰为修复的父提交） | 2,700 | 21,747 | `NTRAP 5`；T0 `0xd/0x0/0x800000f4`、T1 `0xd/0x0/0x800000fc`、T2 `0x15/0x20041002/0x8000010c`、T3 `0x15/0x20041002/0x80000114`、T4 `0xd/0x0/0x80000124`；**`FAIL pr3553`** | BUG |
| `03459344a` | 是 | 2,696 | 21,856 | `NTRAP 5`；T0..T4 全部 `0x15/0x20041002`（mepc 同上）；**`PASS pr3553`** | PASS |

两版都正常 `HIT GOOD TRAP`（pc=`0x8000035e`），不是超时。日志摘录：

```
NTRAP 5
T 0
0x000000000000000d
0x0000000000000000
0x00000000800000f4
...
FAIL pr3553
[PERF ...] HIT GOOD TRAP at pc = 0x8000035e
Core-0 instrCnt = 2,700, cycleCnt = 21,747, IPC = 0.124155
```

```
NTRAP 5
T 0
0x0000000000000015
0x0000000020041002
0x00000000800000f4
...
PASS pr3553
[PERF ...] HIT GOOD TRAP at pc = 0x8000035e
Core-0 instrCnt = 2,696, cycleCnt = 21,856, IPC = 0.123353
```

说明：

- 改前的 `0xd` 只出现在 SPVP=0 的三个 case（T0/T1/T4），SPVP=1 的 T2/T3
  原本就是 `0x15`——这正是 `modeCheck` 用 fake_pte 的 `perm.u=0` 参与判断的
  结果；改后五个 case 统一为 `0x15`。
- `mtval2=0x20041002` 只在 `0x15` 时非零（`0xd` 时 mtval2=0），对应
  `0x8010_4008>>2`，即 G 阶段 fault 的那张 stage-1 PTE 的 GPA。

## 波形证据

直接用最终 bin 采波形，窗口 `8300–9300`（VCD 时间戳是周期的 2 倍，
即 `#16600–#18600`；每份约 330 MB，分析完已删除）：


| emu | t | 实例.信号 | 值 | 含义 |
|---|---|---|---|---|
| 两版 | 17219 | `memBlock.dtlb_ld_tlb_ld.io_requestor_{0,1}_req_bits_vaddr` / `_req_bits_hyperinst` | `0x40000000` / `1` | 两笔 HLV.D 进入 DTLB（端口 0/1） |
| 改前 | **17311** | `memBlock.ptw.ptw.io_tlb_1_resp_bits_s1_entry_perm_{r,w,x,a,d,u}` | **`1/1/1/1/1/0`** | PTW 回 **fake_pte**：R/W/X/A/D=1、U=0 |
| 改后 | **17311** | 同上 | **`0/0/0/0/0/0`** | 修复后 fake_pte 其余权限位保持 0 |
| 两版 | 17311 | `..._s1_entry_v` / `..._s1_entry_tag` / `..._s2_gpf` / `..._s2xlate` | `0` / `0x8000` / `1` / `3` | V=0（fake）、tag 对应 VA `0x40000000`（VPN `0x40000`>>3=`0x8000`）、G 阶段 gpf、allStage |
| 两版 | 17311 | `..._s1_entry_ppn` / `..._s1_entry_level` | `0x10020` / `0` | `0x80104>>3`，即 stage-1 根 PTE 所在 GPA `0x8010_4008` 的页号（扇区粒度） |
| 改前 | 17315→**17323** | `dtlb_ld_tlb_ld.io_ptw_resp_valid` → `io_requestor_{0,1}_resp_bits_excp_0_{pf_ld,gpf_ld}`（`miss=0`） | `1` → **`pf=1 / gpf=0`** | 同一 fake_pte 被 stage-1 `perm_check` 判成 page fault |
| 改后 | 17315→**17323** | 同上 | `1` → **`pf=0 / gpf=1`** | `isFakePte` 抑制 `s1_valid`，gpf 保留 |
| 改前 | 17323 | `memBlock.LoadUnit_{0,1}.io_tlb_resp_bits_excp_0_{pf_ld,gpf_ld}` | **`1 / 0`** | 交给 load 的是 stage-1 page fault |
| 改后 | 17323 | 同上 | **`0 / 1`** | 交给 load 的是 guest-page fault |
| 改前（SPVP=1 对照） | 17657 | `LoadUnit_{0,1}..._gpf_ld` | `1` | 同一 VA 在 SPVP=1 下 `modeCheck` 通过 → gpf（与日志 T2/T3=`0x15` 一致） |

结论对应关系：

- **改动点取错误值**：两版 PTW 在同一个请求（tag `0x8000`、allStage、
  `s2_gpf=1`、`V=0`）上回的 stage-1 权限位分别是 `RWXAD=11111` 和
  `00000`——差异精确落在 `PageTableWalker.scala` 被删掉的五行
  `fake_pte.perm.{r,w,x,a,d} := true.B`；
- **因果**：改前 fake_pte 的 `perm.u=0` 参与 `modeCheck`，SPVP=0 时
  `ldPermFail=1` → `hasPf=1`，`gpf.ld` 被 `&& !hasPf` 压掉，LoadUnit 收到
  `pf_ld=1, gpf_ld=0`；改后 `perm.v=0` → `isFakePte=1` → `s1_valid=0` →
  `hasPf=0` → `gpf_ld=1`，与 `TLB.scala` 的 diff 行逐位对应；
- **排除“G 阶段没 fault”**：两版 PTW 响应的 `s2_gpf` 都是 1，说明 G 阶段
  确实 fault，问题只在 stage-1 响应内容；
- **排除恒错**：SPVP=1 的 case（T2/T3）两版都 `0x15`，只有 SPVP=0 的三个
  case 出现差异。

一点诚实的说明：`#17221` 是同一笔请求的 fast-miss 响应（`miss=1`），
其 excp 位不是最终交付，最终交付是 PTW 响应（`io_ptw_resp_valid=1`，
`#17315`）之后 `miss=0` 的 `#17323` 那一拍；上面表格以 `#17323` 为准。

## 结论

**`reproduced`**：

- 正向：`78a6e809`（修复的直接父提交，不含修复）上打印
  `FAIL pr3553`：T0/T1/T4 为 `mcause=0xd`（`mtval2=0`），T2/T3 为
  `mcause=0x15`（`mtval2=0x20041002`），正常 `HIT GOOD TRAP`；
- 反向：`03459344a`（含 `7acf8b76a`）上同一个 bin 打印 `PASS pr3553`：
  五条 trap 全部 `0x15`，正常 `HIT GOOD TRAP`；
- 机制：波形显示 PTW 在“G 阶段第一个 s2xlate 就 fault”时改前回
  `V=0/RWXAD=1/U=0` 的 fake_pte，L1TLB 用它做 stage-1 权限检查并把 gpf
  压成 pf；改后 fake_pte 权限全 0，`perm.v` 使 `isFakePte` 抑制 `s1_valid`，
  gpf 保留；
- 版本归属：bug emu 正是修复提交 `7acf8b76a` 的**直接父提交**；反向 emu
  `03459344a` 与它之间另有 3 个提交（Zicbom/CBO、make difftest 开关、
  XSNoCTop 复位），都 `git show --stat` 过，没有一条触及 `cache/mmu/`，
  且本程序不含 CBO 指令，“fake_pte vs 全 0 权限”的差异与 diff 改动行
  逐位对应。
