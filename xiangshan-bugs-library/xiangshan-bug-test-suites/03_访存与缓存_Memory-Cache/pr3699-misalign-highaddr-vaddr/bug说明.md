# #3699 LoadMisalignBuffer：非跨 16B 的 misalign 访存也必须用 split 结果覆盖异常缓冲

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`9abad712596b38217be5d18dd9d58f699066b33e`
  （2024-10-05 09:32:03 +0800，Haoyuan Feng，
  “fix(LoadMisalignBuffer): all exception from misalignbuffer should overwrite (#3699)”），
  2 个文件、+17/−8：
  `mem/lsqueue/LoadMisalignBuffer.scala`、`mem/pipeline/LoadUnit.scala`
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3699
- 清单条目（`build/index_101_200.tsv` 序号 116）：
  “出现 Bug 时的 RTL 版本号 `be3320d9dd86182875aeb6f333a96fb99febd660`”
- Bug 版本 emu：`emu-be3320d9dd86182875aeb6f333a96fb99febd660`
  （292,397,296 B，md5 `6ee11c76233f516ba33f742380375ef2`）
- 反向对照 emu：`emu-9abad712596b38217be5d18dd9d58f699066b33e`
  （292,307,080 B，md5 `fa33b795fe2789fa5c9a03cf82ff2224`）
- 测试程序：`pr3699_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3699_repro.baseline.log`、`pr3699_repro.fixed.log`
  （保留 emu 的 `[PERF ]` 输出，未做删减）
- 类别：`mem` / LSU / LoadMisalignBuffer + LoadUnit / RVH 两阶段翻译（VS Bare over G Sv39x4）

## 缺陷（来自 diff）

改前（`be3320d9`）`LoadMisalignBuffer` 只在“跨 16 字节块且 curPtr==1”时用
split 请求的异常信息覆盖 load-exception buffer：

```scala
val overwriteExpBuf = GatedValidRegNext(req_valid && cross16BytesBoundary && globalException && (curPtr === 1.U))
val overwriteVaddr  = GatedRegNext(splitLoadResp(curPtr).vaddr)
```

而且 split 请求从来没被赋过 `fullva`：

```scala
new128Load.vaddr := aligned16BytesAddr
// new128Load.fullva 未赋值 -> 0
lowAddrLoad.fullva / highAddrLoad.fullva 同样未赋值 -> 0
```

`LoadUnit` 在 misalign-buffer 端口上把 `fullva` 接成了对齐后的
`s0_dcache_vaddr`：

```scala
s0_tlb_fullva := Mux(s0_src_select_vec(vec_iss_idx), io.vecldin.bits.vaddr,
                  Mux(s0_src_select_vec(int_iss_idx), ..., s0_dcache_vaddr))
```

修复（`9abad712`）：

```scala
new128Load.fullva  := req.fullva
lowAddrLoad.fullva := req.fullva
highAddrLoad.fullva := req.fullva
...
val overwriteExpBuf = GatedValidRegNext(req_valid && globalException)   // 去掉跨块条件
val overwriteVaddr  = GatedRegNext(Mux(
  cross16BytesBoundary && (curPtr === 1.U), splitLoadResp(curPtr).vaddr,
                                            splitLoadResp(curPtr).fullva))
```

`LoadUnit` 给 misalign-buffer 端口单独加了一级：

```scala
s0_tlb_fullva := Mux(s0_src_valid_vec(mab_idx), io.misalign_ldin.bits.fullva, ...)
```

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3 ∧ C4

共 4 个条件必须同时成立。

- **C1**：执行一次 misaligned load，且不跨 16 字节块（`cross16BytesBoundary=0`）
- **C2**：原始请求发出时 TLB 查表 miss，`resp.gpaddr` 是残留的 `gvpn` 拼接值
- **C3**：misalign buffer 的 split 请求重新 walk 并产生 guest page fault
- **C4**：检查最终 `htval` 是否来自 split 请求的正确 `gpaddr`

跨 16 字节块的 misaligned load 走另一条覆盖路径，不触发本差异。

### 原始说明

提交信息点明了根因：“exception messages such as **gpaddr, which require a
TLB hit to return**, need to be written back from the misalignbuffer instead.”

1. 一次 **misaligned load**，但**不跨 16 字节块**（`cross16BytesBoundary=0`），
   因此改前 `overwriteExpBuf` 恒为 0，异常最终采用 **exception buffer** 里
   在“原始请求发出时”记下的值；
2. 原始请求发出时 **TLB 查表 miss**：这时 `resp.gpaddr` 只是表中残留的
   `gvpn` 寄存器拼出来的垃圾值（本例实测 `0x94dd3693a400`），
   真正的翻译要等 misalign buffer 的 split 请求（对齐的 128bit load）
   才第一次做 walk；
3. split 请求的 walk 失败并产生 **guest page fault** 时，只有 split 的
   `resp` 带着正确的 `gpaddr`；它经 `overwriteGpaddr` 写进异常缓冲，
   再由 `GenExceptionVa`/CSR 变成 `htval`。

改前非跨块请求丢掉了这次覆盖，`htval` 用的是 miss 时刻的垃圾 `gpaddr`；
改后所有 misalign-buffer 异常都覆盖，`htval` 来自 split 的翻译结果。
`stval` 两版都等于原始 VA（改后的 `overwriteVaddr` 在非跨块时取
`splitLoadResp.fullva = req.fullva`）。

## 测试程序

`pr3699_repro.S`（M → HS → VS；VS 用 Bare，G 用 Sv39x4）：

1. M：PMP 全放行；`medeleg` 只委派 load guest page fault（21），
   `mstatus.MPP=S`，`mret` 进 HS；
2. HS：`hstatus.SPVP=1`；`hgatp=Sv39x4`，16 KiB 根表在 `g_root`（0x80010000）：
   - `root[1] → g_l1u`：GPA 0x40000000–0x407FFFFF → PA 同名（UART，2 MB 叶）；
   - `root[2] → g_l1`：GPA 0x80000000–0x801FFFFF → PA 同名（代码/数据，
     2 MB 叶 `0x200000DF`，**U=1**）；
   - `g_l1[1] = 0`：GPA 0x80200000–0x803FFFFF **无效**；
   `vsatp` 保持 Bare；`sfence.vma`；`hstatus.SPV=1`、`sstatus.SPP=1`，
   `sret` 进 VS-mode S；
3. VS：先 `puts`（走 UART 的 G 映射），再执行
   ```asm
   li s6, 0x80200004
   ld t1, 0(s6)          # 8 字节 load，offset 4：misaligned 但不跨 16B 块
   ```
   - 原始请求 TLB miss（该 GPA 页第一次访问），`addrMisaligned` 保留，
     请求进 LoadMisalignBuffer，exception buffer 记下 miss 时刻的 `gpaddr`；
   - split 的 16B 对齐 load（VA 0x80200000）做第一次真实翻译，G walk 打到
     `g_l1[1]=0`（无效 PTE）→ load guest page fault。

## 复现结果

| 运行 | 关键输出 | 结果 |
|---|---|---|
| bug emu `be3320d9` | `IN_VS`；`addr 0x80200004`；`H_TRAP scause 0x15`，`sepc 0x80000130`，`stval 0x80200004`，**`htval 0x94dd3693a400`**；`BUG pr3699 non-crossing misalign-buffer fault reuses the stale exception-buffer gpaddr` | HIT GOOD TRAP，pc 0x8000039e，instrCnt 2,105 / cycleCnt 21,136 / IPC 0.099593 |
| fix emu `9abad712` | `IN_VS`；`addr 0x80200004`；`H_TRAP scause 0x15`，`sepc 0x80000130`，`stval 0x80200004`，**`htval 0x20080000`**；`PASS pr3699 misalign-buffer guest page fault reports htval from the split translation` | HIT GOOD TRAP，pc 0x8000039e，instrCnt 2,097 / cycleCnt 21,097 / IPC 0.099398 |

- 两版 HS 阶段与 `IN_VS`/`addr` 输出完全相同，唯一差异是 `htval`；
- 修复版 `htval = 0x20080000` = split 请求地址 `0x80200000 >> 2`，与
  `scause 0x15`（load guest page fault）和 `stval = 0x80200004`
  （原始 VA，非跨块时取 `splitLoadResp.fullva`）自洽；
- bug 版 `0x94dd3693a400` 既不是 `0x80200004>>2` 也不是 `0x80200000>>2`，
  高位明显是 TLB 表中残留的 `gvpn` 拼接（miss 时刻的 `resp.gpaddr`），
  正是提交信息所说“需要一个 TLB hit 才能给出的 gpaddr”；
- `instrCnt` 差 8 = 打印串长度差（`PASS` 串比 `BUG` 串长 2 字符）等分支差异。

## 波形证据

本项没有取波形：`htval` 就是 diff 改动点的直接结果。信号路径是

split load 的 TLB 响应 `resp.gpaddr` → `LoadMisalignBuffer.overwriteGpaddr`
（改前被 `cross16BytesBoundary && curPtr===1` 门控，本例不成立）→
`LqExceptionBuffer.gpaddr` → MemBlock 的异常覆盖路径
（`exceptionVaddr/gpaddr/isHyper/isForVSnonLeafPTE`，强制 `vaNeedExt=1`）→
`GenExceptionVa` 重建 `mtval` → CSR `htval = gpaddr >> 2`。

## 结论

**`reproduced`**（已复现）。

- bug 版本：非跨 16B 的 misaligned load 在 split 翻译出 guest page fault 时，
  异常缓冲沿用 miss 时刻的垃圾 `gpaddr`，`htval = 0x94dd3693a400`；
- 修复版本：同一个 bin、同一异常（`scause 0x15`、`stval 0x80200004`），
  `htval` 取自 split 响应，等于 `0x20080000`；
- 机制与 diff 逐字对应：`overwriteExpBuf` 去掉跨块门控 + split 请求带上
  `fullva` + LoadUnit mab 端口接 `misalign_ldin.bits.fullva`。

## 备注

- `be3320d9..9abad712` 之间只有这一个提交，`be3320d9` 即其父提交。
- **G-stage 叶项必须 U=1**：最初表的叶项写成 `0x...CF`（U=0），两版 emu 都在
  VS 第一次取指报 `M_TRAP scause 0x14`（instruction guest page fault）。
  原因在 `MMUBundle.PteBundle.isGpf`：除 `#3660` 新增的 `!perm.a` 外，
  长期保留 `!perm.u → gpf`，对最终翻译和 HPTW 读页表同样生效，所以
  G 叶项一律要带 U=1（与 `pr3660` 的 `0x...FF/0x...9F` 构造一致）。
  改成 `0x200000DF` / `0x101800DF` 后一次通过。
- 另外两个被排除的观测载体（探针均未归档）：
  - **PMP 边界**：`PlatformGrain = log2Ceil(4096)`，PMP/PMA 是 4 KiB 粒度，
    同页内改访问大小不会改变 PMP 匹配，做不出“miss 时刻无翻译结果”；
  - **HLV**：`HLV/HSV` 由 HybridUnit 执行，而 HybridUnit 结构上没有
    misalign buffer（只有 LoadUnit 接 `misalign_ldin`，且只有 loadUnit 0
    有 split 请求/响应），无法进入 LoadMisalignBuffer。必须用 VS-mode 的
    真正 load。
- 两版 emu 均启用 `EMU_TRACE=1`，日志末尾带约 4.8 MB `[PERF ]` 段，属正常输出。
