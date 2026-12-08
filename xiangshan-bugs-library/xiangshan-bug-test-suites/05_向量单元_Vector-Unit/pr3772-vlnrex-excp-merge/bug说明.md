# #3772 整寄存器向量加载异常时，VecExcpDataMergeModule 用 nf 计算合并范围导致 vreg1 不与旧值合并

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`71c0165fa5c2925e0bf31c3cf0e308e3292f71e9`
  （2024-10-22，chengguanghui，
  “fix(VSegmentUnit): fix VSegment trigger logic (#3772)”），
  1 个文件、+5/−1：`backend/VecExcpDataMergeModule.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3772
- 清单条目（`build/index_101_200.tsv` 序号 140）：标题为
  “fix(VSegmentUnit): fix VSegment trigger logic”，描述指向 segment 触发；
  但本行 bug/fix 这一对提交的实际 RTL 差异只有
  `VecExcpDataMergeModule` 的 `sNoExcp_idxRangeVec`（见下）。
- Bug 版本 emu：`emu-4598028fd3a49714a3ebf6d03ca7edfec440cf6c`
  （292,651,152 B，md5 `2f6ed63bc40136dd67928d9b90b02939`）
- 修复版本 emu：`emu-71c0165fa5c2925e0bf31c3cf0e308e3292f71e9`
  （292,835,152 B，md5 `6d787fc54b6750d3186c598fb1d74534`）
- 测试程序：`pr3772_repro.S`（`.elf/.bin/.disasm.txt` 同目录，已构建）
- 运行日志：`pr3772_repro.baseline.log`、`pr3772_repro.fixed.log`
  （保留 `[PERF ]` 输出）
- 类别：`vector` / 向量异常写回 / old-new vreg 合并

## 缺陷（来自 diff）

`VecExcpDataMergeModule.scala:89-93`：

```scala
// 改前：整寄存器加载（vlNreX）也直接用指令的 nf
private val sNoExcp_idxRangeVec: Vec[HWRange] =
  Module(new NfMappedElemIdx(VLEN))(sNoExcp_vecExcpInfo.bits.nf, sNoExcp_deewOH)
// 改后：整寄存器加载时 nf 视为 0，只按“出错元素所在的 vreg”映射
private val sNoExcp_idxRangeVec: Vec[HWRange] =
  Module(new NfMappedElemIdx(VLEN))(
    Mux(!sNoExcp_vecExcpInfo.bits.isWhole, sNoExcp_vecExcpInfo.bits.nf, 0.U),
    sNoExcp_deewOH)
```

向量指令异常写回时，出错元素之前的 vreg 写新数据，之后的元素保持旧值。
`NfMappedElemIdx(nf)` 把元素下标映射到 vreg 下标，传入的 `nf` 应该表示
“一条指令跨几个 vreg”；整寄存器加载（`vl2re8.v` 等）的 vreg 组宽度由
LMUL 决定，不是 `nf+1`。改前直接传 `nf`，对一个 `nf=1` 的
`vl2re8.v`：当出错元素落在第二个寄存器（vstart=16）时，
`inRangeVec` 全为 0，`useNewVdUntil=0`，`needMergeUntil` 只覆盖 vreg0，
vreg1 不参与 old/new 合并，异常写回后第二个目的寄存器内容错误。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4 ∧ C5 ∧ C6

共 6 个条件必须同时成立。

- **C1**：`VLEN=128`，`vsetvli e8, m2` → `vl=32`，v2/v3 各 16 字节；
- **C2**：`vmv.v.x v2, 0xA5` 把 v2/v3 预置为 0xA5；
- **C3**：`vl2re8.v v2, (0x8020_0FF0)`：
- **C4**：v2 读 `0x8020_0FF0..0FFF`（有效页，16 字节 0x11）；
- **C5**：v3 读 `0x8020_1000..100F`（无效页）→ 元素 16（v3 首元素）page fault， `vstart=16`；
- **C6**：fixed：v2 = 0x11×16，v3 保持 0xA5×16； buggy：vreg1 未合并旧值，v3 内容错误。

### 原始说明

1. `VLEN=128`，`vsetvli e8, m2` → `vl=32`，v2/v3 各 16 字节；
2. `vmv.v.x v2, 0xA5` 把 v2/v3 预置为 0xA5；
3. `vl2re8.v v2, (0x8020_0FF0)`：
   - v2 读 `0x8020_0FF0..0FFF`（有效页，16 字节 0x11）；
   - v3 读 `0x8020_1000..100F`（无效页）→ 元素 16（v3 首元素）page fault，
     `vstart=16`；
4. fixed：v2 = 0x11×16，v3 保持 0xA5×16；
   buggy：vreg1 未合并旧值，v3 内容错误。

## 测试程序

`pr3772_repro.S`：

1. M：`mtvec=m_trap`、PMP 全开、`medeleg=0`、`mstatus.FS/VS=Initial`；
   Sv39 4KB 页表（root `0x8002_0000`）：
   `l1[0]` 2MB leaf→PA `0x8000_0000`（代码/栈），`l1[1]`→l0，
   l0 除 `l0[1]=0`（VA `0x8020_1000` 无效）外全部 4KB 恒等叶子；
   有效页 `0x8020_0FF0..0FFF` 预填 16 字节 0x11；`satp` 打开后 `mret` 进 S；
2. S：`vsetvli e8,m2` → `vmv.v.x v2,0xA5` → `vl2re8.v v2,(0x8020_0FF0)`；
   指令未抛异常才走到 `ecall`；
3. M `m_trap`：保存 `mcause/mepc/mtval/vstart` 到 s4-s7，**先清 vstart**
   （否则后面的 `vse8.v` 从元素 16 开始），要求 `mcause==13`；
   用 `vse8.v v2,(out_buf)` 把 32 字节存出，打印 vstart 和 4 个 dword；
4. 判定：`d0==d1==0x1111111111111111` 且 `d2==d3==0xA5A5A5A5A5A5A5A5`
   → `PASS pr3772`；否则 `BUG pr3772`。

## 复现结果

两版同一份 `.bin`，`-C 3000000`：

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `4598028f` | `TRAP cause/mepc/mtval:` `0xd` / `0x8000016c` / `0x80201000`；`VSTART 0x10`；`D0 0x1111111111111111`、`D1 0x1111111111111111`、`D2 0xe757c43f330d7121`、`D3 0xb72a7d9d004975b8`；`BUG pr3772 whole-register load merged the wrong vreg range` | HIT GOOD TRAP，pc 0x80000400 |
| fix emu `71c0165f` | 同上 trap 三元组与 vstart；`D2 0xa5a5a5a5a5a5a5a5`、`D3 0xa5a5a5a5a5a5a5a5`；`PASS pr3772 whole-register load merged the faulting vreg with its old value` | HIT GOOD TRAP，pc 0x80000400 |

- 两版 trap 完全一致：`mcause=13`（S 模式 load page fault）、
  `mepc=0x8000016c`（`vl2re8.v` 指令）、`mtval=0x80201000`（v3 首元素地址）、
  `vstart=16`——故障点与预期相同，不是跑飞；
- v2 在两版都正确装入 0x11×16（`D0/D1` 一致），差异只在 v3：
  - buggy：vreg1 没有和旧值合并，存出的是无关数据（`0xe757c43f330d7121`、
    `0xb72a7d9d004975b8`，两次运行内容可能不同，但不等于 0xA5 旧值）；
  - fixed：vreg1 保持旧值 0xA5×16（`0xa5a5...`）；
- 这正是 `NfMappedElemIdx(nf)` 把整寄存器加载当成 `nf+1=2` 个 vreg 范围
  之外、`inRangeVec` 漏掉 vreg1 的直接后果。

## 结论

**`reproduced`**（已复现）。

- 改前 `4598028f`：`vl2re8.v` 在 vreg1 首元素被异常打断时，vreg1 未参与
  old/new 合并，异常写回后 v3 内容损坏；
- 改后 `71c0165f`：`isWhole` 时 `nf` 取 0，vreg1 保持旧值，写回正确；

## 备注

- 页表布局与 `pr3733-fof-vl-min` 相同，均用 `l0[1]=0` 制造 VA
  `0x8020_1000` 的页错误；
- 页表注意事项：S 模式代码所在的 2MB 叶必须是 `0xCF`（V|R|W|X|A|D，U=0）。
  最初写成了 `0xC7`（少 X 位），S 模式第一条取指 `s_entry=0x80000154`
  就报 `mcause=12`（instruction page fault），到不了 `vl2re8.v`；
  数据页的 4KB 叶只需要 R|W|A|D（`0xC7`），不需要 X；
- 本行清单标题写的是 VSegment trigger，但本行 bug/fix 的实际差异
  只有 `VecExcpDataMergeModule` 这一处，README 以 diff 为准；
- 两个 emu 均已构建完成。
