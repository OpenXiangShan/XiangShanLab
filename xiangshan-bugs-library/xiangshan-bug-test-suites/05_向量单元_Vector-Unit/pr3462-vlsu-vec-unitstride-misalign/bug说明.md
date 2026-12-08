# #3462 VSplit / LoadUnit / StoreUnit：向量单元步长访存的非对齐异常按“拆分块地址”重算，异常位被吞

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`4a84d160903ae9d6c287bb94d8c15aea49430265`
  （2024-09-02 09:55，“fix(VLSU): Vector Unit-Stride instr should trigger
  misaligned exception (#3462)”）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3462
- 清单条目（`bugs_from_pr.xlsx` 第 42 行 / 序号 41）：
  “vector unit-stride inst (A) ∧ split uop address misaligned (B) ⇒
  exception recomputed from current uop address only ∧ !issuePreIsSplit
  suppresses it ∧ store path checks wrong FuType ⇒ misaligned exception
  lost; temporal relation not specified”
- Bug 版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-9f9e2fe1d87d493907fe7b39b9a542259975c173`
  （RTL `9f9e2fe1`，即 `4a84d160` 的父提交；用 `emu-4a84d160` 亦可，见“备注”）
- 修复版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-8966a895c9652ae49e4a40de98391f8647322290`
  （RTL `8966a895`，包含 `4a84d160`）
- 测试程序：`pr3462_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3462_repro.baseline.log`（改前）、`pr3462_repro.fixed.log`
  （改后）；ANSI 颜色转义与 `[PERF ]` 行已去除，其余原样
- 类别：`mem` / `VLSU` / `VSplit` / `LoadUnit` / `StoreUnit`
  （**架构可见**：本应报 load/store address misaligned，实测为不报异常）

## 缺陷

`4a84d160` 共改 4 个文件 14 行，是三处错误的叠加：

1. **`VSplit.scala`（根因）**：unit-stride 访存被按 16 字节块拆成多个 LSU
   uop，它们的 `vaddr` 是**块地址**（`0x8010_0000` / `0x8010_0010`），
   块地址恒对齐；而“是否非对齐”应按该条指令的**元素起点**
   （`issueBaseAddr`，本例 `0x8010_0004`）与 `issueEew` 判。改前 VSplit
   根本不产出异常位：

   ```scala
   // 改前（9f9e2fe1）VSSplitBufferImp / VLSplitBufferImp 只做：
   io.out.bits.uop.exceptionVec := issueUop.exceptionVec   // 或 selectByFu 筛选
   // 改后（4a84d160）新增：
   val addrAligned = LookupTree(issueEew, List(
     "b11".U -> (issueBaseAddr(2, 0) === 0.U)))           // d: 8 字节对齐？
   io.out.bits.uop.exceptionVec(storeAddrMisaligned) :=
     !addrAligned && !issuePreIsSplit && io.out.bits.mask.orR
   ```

   `!issuePreIsSplit` 表示“只有该指令的第一个拆分 uop 负责报异常”，
   避免一条指令报两次。

2. **`LoadUnit.scala` / `StoreUnit.scala`（覆盖）**：s0 级用**当前拆分 uop
   的 vaddr** 重算非对齐异常，并直接**覆盖** `exceptionVec`：

   ```scala
   // 改前
   s0_out.uop.exceptionVec(loadAddrMisaligned)  := !s0_addr_aligned && ...
   s0_out.uop.exceptionVec(storeAddrMisaligned) := Mux(..., !s0_addr_aligned, false.B)
   // 改后：OR 上拆分 uop 自带的异常位（&& vecActive）
   ... := (!s0_addr_aligned || s0_sel_src.uop.exceptionVec(...)) && ...
   ```

   16 字节块地址在 e64 下恒对齐 → `s0_addr_aligned = true` → 改前恒不报。
   也就是说，即便 VSplit 算出了异常位，也会在这里被覆盖掉；两侧必须同时修。

3. **`VSegmentUnit.scala`（FuType 判错）**：segment 侧 store 异常用
   `!FuType.isVLoad(fuType)` 判定。`isVLoad = vldu|vsegldu`，而 segment
   store 是 `vsegstu`，`!isVLoad` 为真，所以 **`vsegldu` 会落进 store 分支**
   （报 cause 6 而不是 cause 4）。改为 `FuType.isVStore(fuType)`。

## 触发条件（合取形式）

Trigger = C1 ∧ C2

共 2 个条件必须同时成立。

- **C1**：`mstatus.VS = Dirty`（否则 `vsetvli` 触发 illegal instruction）；
- **C2**：`vsetvli e64, m1, ta, ma`，vl=4（元素 8 字节；基地址 `BASE+4` 满足 `base % 8 ≠ 0`，而 16 字节拆分块地址 `BASE` / `BASE+16` 仍对齐）；

### 原始说明

- `mstatus.VS = Dirty`（否则 `vsetvli` 触发 illegal instruction）；
- `vsetvli e64, m1, ta, ma`，vl=4（元素 8 字节；基地址 `BASE+4`
  满足 `base % 8 ≠ 0`，而 16 字节拆分块地址 `BASE` / `BASE+16` 仍对齐）；
- 对该地址做一条 **unit-stride** `vse64.v`（期望 cause 6）和一条
  `vle64.v`（期望 cause 4）。segment 指令不走 VSplit，不适用。

## 测试程序

`BASE = 0x8010_0000`（64B 清零），`CTL = 0x8010_1000`（对齐对照区）。

| 段 | 内容 | 目的 |
|---|---|---|
| 前置 | 寄存器全 7；对齐 `vse64.v` 到 `CTL` → `fence` → 回读首元素 | `ctl_res` 应为 7；两版都通过 |
| 打印 | `PRE pr3462`（UART） | 改前侧最后一条可见输出 |
| 阶段 1 | `phase=1`，`li a1,BASE+4`；`p1_st: vse64.v v1,(a1)`（PC `0x8000_00a4`） | 期望 cause 6 / mtval `0x8010_0004` / mepc `p1_st` |
| 阶段 2 | `phase=2`，`li a1,BASE+4`；`p2_ld: vle64.v v2,(a1)`（PC `0x8000_00d0`） | 期望 cause 4 / mtval `0x8010_0004` / mepc `p2_ld` |
| 汇总 | 打印 `ctl_res` 与 `s6`（失败计数），据此打印 `PASS`/`BUG` | 两项都对才算通过 |

handler（`trap_m`）先做一条 cached store 释放 uncache FSM，再打印
`mcause/mepc/mtval/phase` 四个值，按 `phase` 校验后跳到各自的
`p*_resume`；校验失败只加 `s6`，继续。注意：进入 trap 时 x8(s0) 会被
覆盖，失败计数只能放 `s6`/内存。

## 复现结果

| 项目 | 改前 (`9f9e2fe1`) | 改后 (`8966a895`) |
|------|-------------------|-------------------|
| UART 输出 | `PRE pr3462` + `WB` + `NOFAULT vector-store` + `NOFAULT vector-load` + `SUM ctl/err: 0x7 0x2` + `BUG pr3462 fails!=0` | `PRE pr3462` + `WB` + `TRAP cause/mepc/mtval/phase: 0x6 0x8000_00a4 0x8010_0004 0x1` + 第二次 `TRAP …: 0x4 0x8000_00d0 0x8010_0004 0x2` + `SUM ctl/err: 0x7 0x0` + `PASS pr3462` |
| mcause / mepc / mtval | ——（两次访存都没有 trap） | 阶段 1：`0x6` / `0x8000_00a4` / `0x8010_0004`；阶段 2：`0x4` / `0x8000_00d0` / `0x8010_0004` |
| ctl / err | `0x7` / `0x2`（两条“NOFAULT”） | `0x7` / `0x0` |
| 结束状态 | `HIT GOOD TRAP` @ `0x8000_031e` | `HIT GOOD TRAP` @ `0x8000_031e` |
| instrCnt / cycleCnt | 1,161 / 14,885 | 2,384 / 21,097 |

两版都能正常跑完并 `HIT GOOD TRAP`（`--no-diff` 模式下不论 a0 取值），
差别只在程序自己打印的 `BUG` vs `PASS` 与是否进入 trap——这正是“异常
丢失”的最直接证据。

## 波形证据

窗口 `-b 8000 -e 10500`（`SimTop.l_soc.core_with_l2.core.memBlock.*`）。
改后侧 UART 打印极慢（每字符 20–50 拍），按 emu 周期对齐时注意日志行
滞后于指令执行；下表时间均为 emu 周期。

**store 路径**

| 信号 | 改前 (`9f9e2fe1`) | 改后 (`8966a895`) |
|---|---|---|
| `vsSplit_0.io_out_valid` | 9280 起脉冲（`PRE` 后的对齐对照在 8327） | 9280 |
| `vsSplit_0.io_out_bits_vaddr` | 9280 `0x8010_0000`，9281 `0x8010_0010`（**块地址**） | 同左 |
| `vsSplit_0.io_out_bits_mask` | 9280 `0xfff0`，9281 `0x000f` | 同左 |
| `vsSplit_0.io_out_bits_uop_exceptionVec_6` | **恒 0**（整个窗口无一次变化） | **9280 = 1** |
| `StoreUnit_0.io_vecstin_bits_uop_exceptionVec_6` | 该信号在改前 VCD 中被裁剪（未出现） | 9281 = 1 |
| `StoreUnit_0.io_vecstout_bits_exceptionVec_6` | **恒 0** | 9285 = 1 → 9857 = 0 |

**load 路径**（改后侧负载在 12990，窗口 `-b 12500 -e 13100`）

| 信号 | 改前 (`9f9e2fe1`) | 改后 (`8966a895`) |
|---|---|---|
| `vlSplit_0.io_out_valid` | 9910 起脉冲 | 12990 |
| `vlSplit_0.io_out_bits_vaddr` | 9910 `0x8010_0000`，9911 `0x8010_0010` | 12990 `0x8010_0000`，12991 `0x8010_0010` |
| `vlSplit_0.io_out_bits_mask` | 9910 `0xfff0`，9911 `0x000f` | 同左 |
| `vlSplit_0.io_out_bits_uop_exceptionVec_4` | **恒 0** | **12990 = 1** |
| `LoadUnit_0.io_vecldin_bits_uop_exceptionVec_4` | 信号被裁剪 | 12991 = 1 |
| `LoadUnit_0.io_vecldout_bits_exceptionVec_4` | 8437 起恒 0（9914 两次 valid 期间仍 0） | 12994 = 1（随 `valid=1`）→ 13023 归 0 |

要点：拆分后的两条 uop 地址分别是 `0x8010_0000` / `0x8010_0010`，
**在 e64 下都对齐**——这就是 Load/StoreUnit 的 s0 重算恒为“对齐”的原因；
改前 VSplit 交付的 `exceptionVec_6/4` 恒 0，改后第一个拆分块上带着 1，
并经 `vecstin/vecldin` OR 进 s0、从 `vecstout/vecldout` 送到 merge buffer。

## 结论

**`reproduced`**：

- 同一份 bin，改前两条 unit-stride 非对齐访存都不触发异常，程序自己打印
  `NOFAULT` ×2、`err=2`、`BUG pr3462`；
- 改后两条指令分别以 `cause 6` / `cause 4` 进入 handler，
  `mepc` 指向该向量访存指令、`mtval` 为元素起点 `0x8010_0004`，
  打印 `PASS pr3462`；
- 波形把差别定位在 `VSplit` 输出的异常位（恒 0 vs 首个拆分块 = 1）
  以及它经 `StoreUnit`/`LoadUnit` 的 `vecstin`/`vecldin` →
  `vecstout`/`vecldout` 的传递，与补丁的三个 hunk 一一对应。

## 备注

- **emu 选择**：bug 侧用 `9f9e2fe1`（`4a84d160` 的父提交），
  改后侧用 `8966a895`。`emu-4a84d160` 本身含 #3462 但**不含 #3460**，
  本程序第一阶段就在它上面死锁（见下），不能当改后侧。
- **为什么不用 `4a84d160` 做改后侧**：`4a84d160` 让非对齐向量 store 带上
  `storeAddrMisaligned`，而“向量不进入硬件非对齐缓冲区”是 #3460
  （`885ce8ef`，晚 27 分钟）才修的。在 `4a84d160` 上，本程序的 non-aligned
  `vse64.v` 会带着异常位进入 `StoreMisalignBuffer` → StoreQueue 死锁：
  实测 `PRE pr3462` 之后 `instrCnt` 停在 290，12 万拍不增长。
  因此改后侧必须选一个同时含 #3460 与 #3462 的 emu，即 `8966a895`。
- **两侧之间有 #3463/#3464**（详见 `pr3460` 目录的备注）：前者只影响
  segment 指令的 difftest arbiter，后者只影响 SQ 向 dataBuffer 写异常
  标志的时序，二者都不产生/清除 `exceptionVec`，也不影响本程序的
  unit-stride 路径；另有两个 CI/ICache 提交与本模块无关。
  因此 `cause 6/4` 只能由 `4a84d160` 带来。
- **`VSegmentUnit` 的 hunk 在本程序里不可观测**：`isVLoad = vldu|vsegldu`、
  `isVStore = vstu|vsegstu`，segment 指令的 fuType 只可能是
  `vsegldu/vsegstu` 两种，`!isVLoad` 与 `isVStore` 对它们等价，所以
  `b11` 与否都不改变可触发的行为；本目录只测 unit-stride 路径。
- **`!issuePreIsSplit` 的语义**：VSplit 的拆分 uop 序列里只有
  “非拆分继承块”（`issuePreIsSplit=0`）带 `robIdx` 等原始信息，其余是
  派生 uop。异常位只放第一个块上，靠 Load/StoreUnit 的 OR 传递到所有
  后续块，避免同一条指令报两次异常。
- **地址按元素宽度判**：`addrAligned` 的 `LookupTree` 直接比较
  `issueBaseAddr(eew-1,0)`，与块地址无关——这正是改前“按块地址重算”
  错误的对照。
- **`rdcycle` 在本 build 中返回固定伪值** `0x22f2_1364_318b_xxxx`
  （日志里的 `WB`/`WE` 只是窗口标记），不要拿它做时间判据。
- **波形窗口**：store `-b 8000 -e 10500`（store 9280–9286、load 9910–9915 都在内），load `-b 12500 -e 13100`。VCD 分析后已删除。
