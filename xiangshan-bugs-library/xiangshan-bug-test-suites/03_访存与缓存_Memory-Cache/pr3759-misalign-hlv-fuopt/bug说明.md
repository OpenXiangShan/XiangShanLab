# #3759 非对齐 HLV/HLVX/HSV 拆分后丢失 H 扩展信息，跳过两阶段翻译

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`4c5e04f23413d186b8dcd23827f01fed3d0fa9aa`
  （2024-10-19，happy-lx，“fix(misalign): fix misaligned HLV and HLVX
  (#3759)”），2 个文件、+9/−0：
  `mem/lsqueue/LoadMisalignBuffer.scala`、
  `mem/lsqueue/StoreMisalignBuffer.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3759
- 清单条目（`build/index_101_200.tsv` 序号 136）：
  “misaligned HLV ∨ HLVX ∨ HSV access (A) ∧ split instruction fuOpType loses
  H-extension info (B) ⇒ split instruction skips two-stage address translation
  ⇒ wrong address accessed or wrong data returned; temporal relation not
  specified”
- Bug 版本 emu：`emu-c3d1dc24af7d1b7a6b7969fb3605428c0f1563b6`
  （292,327,776 B，md5 `e5bade3f068367a2707ae83c7c4f0d3c`）
- 修复版本 emu：`emu-4c5e04f23413d186b8dcd23827f01fed3d0fa9aa`
  （293,058,048 B，md5 `a6358768b0c9f3755dd8d3600b1489d6`；2026-11-30 构建完成）
- 测试程序：`pr3759_repro.S`（`.elf/.bin/.disasm.txt` 同目录，已构建）
- 类别：`hypervisor` / MMU / 非对齐访存拆分

## 缺陷（来自 diff）

`LoadMisalignBuffer.scala:482`（Store 版在 `StoreMisalignBuffer.scala:446`）：

```scala
// 改前：split 请求的 fuOpType 只由 splitLoadReqs 拷贝而来，
//       而 splitLoadReqs 构造时 fuOpType 只剩 | unsigned | size(2bit) |
io.splitLoadReq.bits := splitLoadReqs(curPtr)
// 改后：把原指令的 HLV/HLVX 位重新拼回去
val reqIsHlv  = LSUOpType.isHlv(req.uop.fuOpType)
val reqIsHlvx = LSUOpType.isHlvx(req.uop.fuOpType)
io.splitLoadReq.bits.uop.fuOpType :=
  Cat(reqIsHlv, reqIsHlvx, 0.U(1.W), splitLoadReqs(curPtr).uop.fuOpType(1, 0))
```

（Store 版恢复的是 `hsv` 位：`Cat(reqIsHsv, 0.U(2.W), ...fuOpType(1,0))`。）

非对齐 HLV/HLVX/HSV 在 LoadMisalignBuffer / StoreMisalignBuffer 里被拆成
两个普通访存请求。拆分前，`fuOpType` 的 H 位被丢掉（拆分请求的编码只保留
`unsigned/size`），下游 LSU 把子请求当成普通 HS 标量 load/store，只走
`satp` 一级翻译（或 bare），不再走 `vsatp + hgatp` 两阶段翻译。于是本应
按 GPA→PA 两阶段映射的地址，被按 HS 的第一级页表翻译到了另一个物理页。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3

共 3 个条件必须同时成立。

- **C1**：HS 模式（V=0）执行非对齐的 `hlv.d`，访问 `0x5000_0FFC`，跨 4KB 页；
- **C2**：`vsatp`（Sv39）把 VA `0x5000_0FFC/1000` 映射到 GPA `0x8000_0FFC / 0x9000_0000`；`hgatp`（Sv39x4）再把两段 GPA 分别 映射到 PA `0x8120_0FFC / 0x8140_0000`；
- **C3**：正确两阶段翻译读到 `0x12345678_CAFEBABE`； 拆分后按 `satp` 翻译的 PA 是 `0x8020_0FFC / 0x8020_1000`， 读到 `0x0BADF00D_0BAD0BAD`。

### 原始说明

1. HS 模式（V=0）执行非对齐的 `hlv.d`，访问 `0x5000_0FFC`，跨 4KB 页；
2. `vsatp`（Sv39）把 VA `0x5000_0FFC/1000` 映射到 GPA
   `0x8000_0FFC / 0x9000_0000`；`hgatp`（Sv39x4）再把两段 GPA 分别
   映射到 PA `0x8120_0FFC / 0x8140_0000`；
3. 正确两阶段翻译读到 `0x12345678_CAFEBABE`；
   拆分后按 `satp` 翻译的 PA 是 `0x8020_0FFC / 0x8020_1000`，
   读到 `0x0BADF00D_0BAD0BAD`。

## 测试程序

`pr3759_repro.S`：

1. M 建立 `hgatp`（Sv39x4 root PA `0x8001_0000`，g_l1 两项 2MB leaf：
   GPA `0x8000_0000`→PA `0x8120_0000`、GPA `0x9000_0000`→PA `0x8140_0000`）
   和 `vsatp`（Sv39，root GPA `0x8000_1000`，l0[0]/l0[1] 分别指向
   GPA `0x8000_0000`/`0x9000_0000`）；
2. 在正确 PA（`0x8120_0FFC`/`0x8140_0000`）和错误 PA
   （`0x8020_0FFC`/`0x8020_1000`）写入不同的哨兵值
   （`0xCAFEBABE`/`0x12345678` vs `0x0BAD0BAD`/`0x0BADF00D`）；
3. `mret` 进 HS，写 `satp`（root PA `0x8001_5000`，root[2] 1GB leaf →
   PA `0x8000_0000` 恒等映射代码/栈，root[1]→s_l1，s_l1[0x80] 2MB leaf
   → PA `0x8020_0000` 作为“错误路径”数据页），
   `hfence.gvma`，对 `0x5000_0FFC` 执行 `.word 0x6c02c373`（`hlv.d t1,(t0)`），
   结果存 s7，`ecall` 进 M 判定；
4. 判定：`0x12345678CAFEBABE` → `PASS pr3759`；
   `0x0BADF00D0BAD0BAD` → `BUG pr3759`；其他 → ERROR。

## 复现结果

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `c3d1dc24` | `IN_M`、`IN_HS`、`HLV_D 0x0badf00d0bad0bad`、`BUG pr3759 misaligned HLV.D used the HS satp translation (split uop lost H bits)` | HIT GOOD TRAP，pc 0x80000410，instrCnt=9,024，cycleCnt=15,975 |
| fix emu `4c5e04f2` | `IN_M`、`IN_HS`、`HLV_D 0x12345678cafebabe`、`PASS pr3759 misaligned HLV.D used vsatp+hgatp two-stage translation` | HIT GOOD TRAP，pc 0x80000410，instrCnt=8,947，cycleCnt=15,558 |

bug 版读回的是 HS 一级 `satp` 映射下的数据（哨兵 `0x0badf00d0bad0bad`），
而不是 VS 两阶段翻译应得的 `0x12345678cafebabe`；fix 版两半都正确，
证明同一份程序在修复后确实走了 `vsatp+hgatp` 两阶段翻译。
`IN_M`/`IN_HS` 证明程序确实进入了 HS 模式并执行到 `hlv.d`。

## 结论

**`reproduced`**（已复现）。

- 改前 `c3d1dc24`：非对齐 `hlv.d` 拆分出的子请求 `fuOpType` 丢了 H 位，
  按 HS `satp` 一级翻译读到 `0x8020_xxxx` 的哨兵 `0x0badf00d0bad0bad`；
- 改后 `4c5e04f2`：`LoadMisalignBuffer` 用
  `Cat(reqIsHlv, reqIsHlvx, 0, size)` 重建 `fuOpType`，子请求恢复 H 位，
  按 `vsatp+hgatp` 两阶段翻译读到 `0x12345678cafebabe`；
- 其余可观测字段（`IN_M`/`IN_HS`、结束 pc）两版相同。

## 备注

- 选 `hlv.d` 是因为 8 字节访问天然跨 4KB 页，避免依赖任意非对齐拆分；
- `hgatp` 用 Sv39x4，root 必须 16KB 对齐（程序里放在 `0x8001_0000`）；
- bug/fix emu 的 RTL 差异只有这两个文件，无其他功能改动。
