# #3298 LLPTW：memory 返回的 PTE 带 page-fault 时，仍继续做 last-stage（G-stage）翻译

> 复现步骤见 [`复现说明.md`](复现说明.md)。

- 修复提交：`cf41a6ee6134eab1f0108aeedb985e4388c4a0c7`（2024-07-26 15:43，
  “LLPTW, RVH: fix the bug that llptw continue s2xlate when the pte that mem resp has pf (#3298)”）
- 上游 PR：https://github.com/OpenXiangShan/XiangShan/pull/3298
- Bug 版本 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-10b493796be56fff4e480bef1d6f7c2e0600823f`
  （RTL `10b49379`，`bugs_from_pr` 序号 3；已用 `git merge-base --is-ancestor`
  确认不含 `cf41a6ee6`）
- 反向验证 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-9dd6371e6cfd1ffc29c023f2519a04826466800d`
  （RTL `9dd6371e`，已确认含 `cf41a6ee6`；就是 manifest 序号 4 的基线 emu）
- 测试程序：`pr3298_repro.S`（`.elf/.bin/.disasm.txt` 同目录）
- 运行日志：`pr3298_repro.baseline.log`（FAIL）、`pr3298_repro.fixed.log`（PASS）
- 类别：`mmu`（`cache/mmu/PageTableWalker.scala` 的 `class LLPTW` 状态机，功能缺陷）

## 缺陷（来自 diff）

只改 `class LLPTW`，共 2 行。LLPTW 在 `state_mem_waiting` 收到 memory 返回的
stage-1 PTE 后，原来只要 `s2xlate === allStage` 就去请求一次 last-stage
（G-stage）walk，并用刚读到的 PTE 的 PPN 当 GPA：

```scala
// 改前
state(i) := Mux(entries(i).req_info.s2xlate === allStage, state_last_hptw_req, state_mem_out)
```

问题是：如果这个 PTE 本身就有 page fault（`isPf`）、不是叶（`!isLeaf`）或是
`isAf`，这一次 G-stage 翻译是**多余且非法**的（PTE 上的 PPN 不可用），正确行为
是直接把 fault 交给上层：

```scala
// 改后
state(i) := Mux(entries(i).req_info.s2xlate === allStage &&
                !(ptes(index).isPf(2.U) || !ptes(index).isLeaf() || ptes(index).isAf()),
                state_last_hptw_req, state_mem_out)
entries(i).ppn := ptes(index).getPPN()   // for last stage 2 translation
```

对架构的可观测差别：`TLB.scala` 里 `af` 优先于 `pf`（`pf` 要求 `!af`，`gpf` 还要求
`!hasPf`）。pf PTE 的 PPN 指向的 GPA 在 G-stage 返回 `gaf` 时，改前会把这次虚假
walk 的 `gaf` 合并进响应，最终 `mcause` 报成 5（access fault）；改后直接交出
带 `V=0` 的 stage-1 响应，正确报 13（page fault）。若 G-stage walk 成功，PTE 仍带
`V=0`，改前也只是多做一次无用 walk，最终仍是 page fault。

## 触发条件（合取形式）

Trigger = C1 ∧ C2 ∧ C3

共 3 个条件必须同时成立。

- **C1**：VS 模式（`hgatp` + `vsatp` 两段翻译），该 load 的 `s2xlate === allStage`；
- **C2**：该 load 的 stage-1 walk 由 **LLPTW** 承担（LLPTW 负责最后一级 PTE 的批量取）；
- **C3**：LLPTW 读到的叶级 PTE 带 pf（本程序用 `V=0`），且它写的 PPN 指向的 GPA 在 G-stage 命中一个 `ppn_high != 0` 的叶（`isAf()`）→ 返回 `gaf`。

### 原始说明

1. VS 模式（`hgatp` + `vsatp` 两段翻译），该 load 的 `s2xlate === allStage`；
2. 该 load 的 stage-1 walk 由 **LLPTW** 承担（LLPTW 负责最后一级 PTE 的批量取）；
3. LLPTW 读到的叶级 PTE 带 pf（本程序用 `V=0`），且它写的 PPN 指向的 GPA 在
   G-stage 命中一个 `ppn_high != 0` 的叶（`isAf()`）→ 返回 `gaf`。

| 项 | 值 |
|---|---|
| VA（触发） | `0x80008000` |
| stage-1 PTE | `vs_l0[8]` 无效（`V=0`），`PPN=0x40000` → GPA `0x40000000`；PTE 地址 `0x80012040` |
| G-stage | `g_root[1]` = 1G 叶，`(1<<46)` 使 `ppn_high != 0` → `gaf` |
| 改前 | `mem_waiting` → `last_hptw_req` → 拿到 `gaf` → 响应合并成 af → `mcause=5` |
| 改后 | `mem_waiting` → `mem_out` → 直接交出 `V=0` 的 stage-1 响应 → `mcause=13` |

## 测试程序

`pr3298_repro.S` 在 VS 模式发两个 load，用 `mcause` 区分：

| case | VA | stage-1 PTE | G-stage | 期望 |
|---|---|---|---|---|
| case1（预热/对照） | `0x80006000` | 正常 4K 叶（identity） | identity | load 成功，`ecall` 回 M 打印 `PASS case1`，再重入 VS |
| case2（触发） | `0x80008000` | `vs_l0[8]` 非法（`V=0`），PPN=`0x40000` | `g_root[1]` → `gaf` | 改前 `FAIL ... access-fault`；改后 `PASS ... page-fault` |

`trap_m` 按 `mcause` 分支：13 → 打印 `PASS pr3298 page-fault ...`；5 → 打印
`FAIL pr3298 access-fault ...`；10 → 用 `mepc` 核对是 case1 的 `ecall` 再重入 VS。
打印后 `j halt` 正常退出。

页表：`vs_root 0x80010000` → `vs_l1 0x80011000` → `vs_l0 0x80012000`（512 项中只有
index 8 是非法 PTE）；`g_root 0x80014000`（Sv39x4，16 KiB，`[1]` 是 gaf 叶、
`[2]` 是 `0x80000000` identity 叶，代码/数据/页表都靠它）。

**重要坑：`trap_m` 必须 4 字节对齐。** 早期版本把 `trap_m` 放在 `0x...8e`，
`mtvec` 低两位（MODE）= 2 非法，trap 直接跳飞：程序停在任意指令处、无任何打印，
看起来像“改前改后都挂死”。现在用 `.balign 64` 把 `trap_m` 放到 `0x...c0`，
双向差异立刻出来——之前基于该现象写的“死锁”结论作废。


## 复现结果


| emu | 含 cf41a6ee6 | instrCnt | cycleCnt | 关键输出 | 结论 |
|---|---|---|---|---|---|
| `10b49379` | 否 | 723 | 13,692 | `PASS case1 llptw-load-ok` + **`FAIL pr3298 access-fault from spurious last-stage G-stage walk, mtval=0x80008000`** | BUG |
| `9dd6371e` | 是 | 751 | 13,884 | `PASS case1 llptw-load-ok` + **`PASS pr3298 page-fault on faulting PTE (no spurious last-stage walk), mtval=0x80008000`** | PASS |

两版都正常 `HIT GOOD TRAP`（pc=`0x800002be`），不是超时。

## 波形证据

为了把 VCD 窗口压小，波形用 `/tmp` 下的等价探针 `q.bin`（与最终程序相同的两段
load 序列，去掉 UART 打印、trap 只 `j halt`），探针不归档，分析完删除 VCD。


实例：`TOP.SimTop.l_soc.core_with_l2.core.memBlock.ptw.ptw.llptw`
（`#N` 即仿真周期）。

| emu | t | 信号 | 含义 |
|---|---|---|---|
| 改前 | 8807 | `io_in_valid=1` | case1 请求进入 LLPTW |
| 改前 | 8808 | `io_hptw_req_valid=1` | case1 的 stage-1 级 walk 请求 |
| 改前 | 8813 | `io_mem_req_valid=1` | 取 PTE |
| 改前 | 8864 | `io_mem_resp_valid=1` | PTE 返回（正常叶） |
| 改前 | 8866 | `io_hptw_req_valid=1` | 合法叶之后**应当**做的 last-stage walk（对照） |
| 改前 | 8870 | `io_out_valid=1` | case1 响应输出 |
| 改前 | 8894 | `io_in_valid=1` | **case2（VA `0x80008000`）请求** |
| 改前 | 8895 | `io_hptw_req_valid=1` | case2 的 stage-1 级 walk 请求 |
| 改前 | 8900 | `io_mem_req_valid=1` | 取 PTE（地址 `0x80012040`，即 `vs_l0[8]`） |
| 改前 | 8948 | `io_mem_resp_valid=1` | PTE 返回：`V=0` 的 pf PTE |
| 改前 | **8950** | **`io_hptw_req_valid=1`** | **缺陷：pf PTE 之后仍发起 last-stage G-stage walk** |
| 改前 | 8968 | `io_hptw_resp_bits_h_resp_gaf=1`、`io_hptw_resp_valid=1` | 虚假 walk 返回 `gaf` |
| 改前 | 8969 | `entries_0_hptw_resp_gaf=1`、`io_out_valid=1` | 把 `gaf` 合并进响应 → 最终 af |
| 改后 | 8807–8948 | 同改前 | case1 与 case2 的 stage-1 walk 完全一致 |
| 改后 | **8949** | **`io_out_valid=1`（无 `io_hptw_req_valid`）** | **修复：pf PTE 直接进 `mem_out`，交出 page fault** |

结论对应关系：

- **改动点取错误值**：改前在 t=8950 对 pf PTE 仍发 `io_hptw_req_valid`，改后同一
  请求在 t=8949 直接 `io_out_valid`，中间没有 last-stage 请求；
- **因果**：改前 t=8968 的 `gaf` 响应被 entry 合并（t=8969 `entries_0_hptw_resp_gaf=1`），
  同一拍输出 af 响应，对应程序里的 `mcause=5`；改后没有这次 walk，输出的是带
  `V=0` 的 stage-1 响应，对应 `mcause=13`；
- **排除恒错**：case1 是合法叶，两版在 t=8866 **都**发起了 last-stage walk（这是
  RW 两段翻译的正常要求），说明 `io_hptw_req_valid` 不是恒 0/恒 1，
  差异只出现在 pf PTE 这一条路径上。

## 结论

**`reproduced`**：

- 正向：`10b49379`（不含修复）上同一个 bin 打印
  `FAIL pr3298 access-fault ...`（mcause=5），正常 `HIT GOOD TRAP`；
- 反向：`9dd6371e`（含 `cf41a6ee6`）上同一个 bin 打印 `PASS pr3298 page-fault ...`
  （mcause=13），正常 `HIT GOOD TRAP`；
- 机制：波形显示改前在 pf PTE 的 `mem_resp` 之后仍进入 `last_hptw_req` 并拿到
  `gaf`，改后同一拍直接 `mem_out`；
- 版本归属：`10b49379..9dd6371e` 只有 7 个提交，其中动
  `src/main/scala/xiangshan/cache/mmu/` 的只有 `cf41a6ee6` 和 `7be7e7814`
  （“MMU: replace RRArbiter with RRArbiterInit”，只改仲裁器的**初始优先级**，
  不改变 `mem_waiting` 的状态转移；本程序每次只有一个 LLPTW entry 在走，
  与仲裁优先级无关），功能性变化只有 `cf41a6ee6`。
