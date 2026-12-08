# difftest 判定说明（issue7132 口径）

本套件收录 **34 个用例**：**33 个 PR 用例**与 **issue7132**，全部把
「缺陷版 emu 带 `--diff` 运行出现架构分叉」作为复现判据。

判定边界分析覆盖 87 个已知用例（复现工作区 86 个，加上仅在套件中的
`pr3399`）。其余 53 个由于 NEMU 参考模型
与本机老 RTL 的模型差异，无法用同一判据独立判定，仍沿用各用例
`复现说明.md` 中的 `BUG`/`FAIL`/`PASS` 判定串、波形 oracle 或 JTAG，
**暂未收录**到本套件。本文件记录判据、转换结果和边界，
**不把“difftest 无法判定”写成“difftest 通过”**。

## 1. 判据

与 `01_前端_Frontend/issue7132-icache-mainpipe-ecc-stall` 相同：

```bash
REF=/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024   # md5 72140ab829961cf8ed8ba10692813d1c
<缺陷版 emu> -i testcase/<prog>.bin --diff=$REF -C 500000 --force-dump-result
```

- 缺陷版 emu 在缺陷的架构可见后果处出现 `different at pc = ...` 并 `ABORT`
  → 复现成立；`right` 是 REF（NEMU），`wrong` 是 DUT。
- 对照版 emu 用同一个 REF 运行，不分叉并 `HIT GOOD TRAP` → 判据闭合。
- `--no-diff` 下的 `BUG`/`FAIL`/`PASS` 判定串保留为**辅助**证据；
  单凭 `HIT GOOD TRAP` 仍不构成复现。
- ECC 注入类（issue7132）不要求对照版：NEMU 不建模 ECC，缺陷版上的分叉
  本身就是判据。

33 个 PR 用例统一使用上面的 `…-so-xs2024`（612800 字节，已 strip）。
`issue7132` 是例外：它使用
`/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so`
（md5 `52ecddd64dc0ba81b94cb615370c78f4`），因为 `…-so-xs2024` 在该程序上
启动阶段即分叉（flash 启动预设不同，pc `0xfffe…`，首个分叉为 `t0`），缺陷
还没执行到。无论用哪个 REF，**同一用例
的缺陷版与对照版必须用同一个 REF**。直接运行 emu 时用 `--diff` 指向 REF，
不需要重新编译 NEMU。

## 2. 总览

下表统计 87 个已知用例；本套件只收录第一行（difftest 独立判定）。

| 判定方式 | 数量 | 用例 |
|---|---:|---|
| difftest 独立判定 | 34 | 33 个 PR 用例 + `issue7132` |
| marker 判定（difftest 不适用） | 51 | 见 §4.1–§4.5 |
| 外部判据（JTAG / 波形 oracle） | 2 | `pr3422`、`pr4048` |

2026-12-08 按 §1 判据对套件 34 个用例全量复跑，34/34 通过（33 个 PR 用例
双边闭合，`issue7132` 单边 `ABORT`）。

## 3. 可以用 difftest 独立判定的用例

### 3.1 PR 用例（33）

这些用例的 `复现说明.md` 均有 difftest 判定一节（统一编号 `§3b`；
`pr4094` 为紧随判定口径的 `§2b`），`log/` 下有
`<prog>.baseline.difftest.log` 与 `<prog>.fixed.difftest.log`。

| 分类 | 用例 | 缺陷版首个分叉 | 对照版 |
|---|---|---|---|
| 向量 | `pr3399-vfalu-fflagsmask` | `fcsr different at pc = 0x008000005c, right= 0x0000000000000000, wrong = 0x0000000000000010` | `HIT GOOD TRAP` |
| 前端 | `pr3492-icache-mshr-meta-codes` | `t3 different at pc = 0x00800000b8, right= 0x0000000000000017, wrong = 0x0000000000000018` | `HIT GOOD TRAP` |
| 前端 | `pr3719-icache-waylookup-gpf` | `htval different at pc = 0x0080000ffe, right= 0x0000000020000400, wrong = 0x0000000000000000` | `HIT GOOD TRAP` |
| 前端 | `pr3859-fp-predecode-fs-off` | `mtval different at pc = 0x008000007a, right= 0x0000000000002180, wrong = 0x000000000005b407` | `HIT GOOD TRAP` |
| 前端 | `pr3721-rvcdecoder-zcb-arith-illegal` | `a0 different at pc = 0x0080000022, right= 0x00000000000000ff, wrong = 0x00000000000001ff` | `HIT GOOD TRAP` |
| 前端 | `pr3886-rvcdecoder-zcb-reserved` | `mtval different at pc = 0x00800000cc, right= 0x0000000000009d79, wrong = 0x0000000000000000` | `HIT GOOD TRAP` |
| 后端执行 | `pr3803-atomics-trigger-aligned-amo` | `mtval different at pc = 0x00800000fc, right= 0x0000000080100000, wrong = 0x458eda4a17db053b` | `HIT GOOD TRAP` |
| 后端执行 | `pr3845-aes64ks1i-rnum` | `a0 different at pc = 0x0080000048, right= 0x7c266e857c266e85, wrong = 0x857c266f857c266f` | `HIT GOOD TRAP` |
| 访存与缓存 | `pr3502-mmu-tagmatch-length` | `s3 different at pc = 0x00800002bc, right= 0x6666666666666666, wrong = 0x5555555555555555` | `HIT GOOD TRAP` |
| 访存与缓存 | `pr3512-ptw-gstage-pte-load-perm` | `mode different at pc = 0x0080000130, right= 0x0000000000000001, wrong = 0x0000000000000003` | `HIT GOOD TRAP` |
| 访存与缓存 | `pr3629-tlb-pre-exception-enable` | `mstatus different at pc = 0x008000021c, right= 0x0000000a00000080, wrong = 0x0000000a00000180` | `HIT GOOD TRAP` |
| 访存与缓存 | `pr3639-exception-vaddr` | `stval different at pc = 0x0080000206, right= 0xffffffc000001000, wrong = 0x0003ffc000001000` | `HIT GOOD TRAP` |
| 访存与缓存 | `pr3871-tlb-igpf-tval2-offset` | `mtval2 different at pc = 0x0080000086, right= 0x0000000014000002, wrong = 0x0000000014000000` | `HIT GOOD TRAP` |
| 访存与缓存 | `pr3674-tlb-highaddr-gpaddr` | `stval different at pc = 0x0080000282, right= 0x8000000000000000, wrong = 0x0000000000000000` | `HIT GOOD TRAP` |
| 控制与系统 | `pr3515-newcsr-vsip-hvien-alias` | `mstatus different at pc = 0x00800000c0, right= 0x0000000a00002200, wrong = 0x0000000a00003a00` | `HIT GOOD TRAP` |
| 控制与系统 | `pr3547-aia-iprio-read-clobber` | `s4 different at pc = 0x0080000074, right= 0x000000005a000000, wrong = 0x0000000000001100` | `HIT GOOD TRAP` |
| 控制与系统 | `pr3577-csr-mpp-mnpp-legalize` | `mstatus different at pc = 0x0080000070, right= 0x0000000a00000000, wrong = 0x0000000a00001000` | `HIT GOOD TRAP` |
| 控制与系统 | `pr3795-csr-pc-gpaddr-width` | `htval different at pc = 0x008000011c, right= 0x0000800000000800, wrong = 0x3fff800000000800` | `HIT GOOD TRAP` |
| 控制与系统 | `pr3827-mip-seip-mvien-ssie` | `mip different at pc = 0x0080000030, right= 0x0000000000000200, wrong = 0x0000000000000000` | `HIT GOOD TRAP` |
| 控制与系统 | `pr3955-dbltrp-sdt-dte-mstatus` | `mstatus different at pc = 0x008000004c, right= 0x0000000a01000000, wrong = 0x0000000a00000000` | `HIT GOOD TRAP` |
| 控制与系统 | `pr3966-csr-pma-shadow-write` | `mtval different at pc = 0x00800000b0, right= 0x0000000000000000, wrong = 0x0000000080100000` | `HIT GOOD TRAP` |
| 控制与系统 | `pr3978-smstateen-custom-csr` | `t0 different at pc = 0x00800000d0, right= 0x0000000200000000, wrong = 0x00000000800000d4` | `HIT GOOD TRAP` |
| 向量单元 | `pr3208-vlsu-masked-unitstride-split` | `v1_high different at pc = 0x008000005a, right= 0xaaaaaaaaaaaaaa18, wrong = 0xaaaaaaaaaaaaaaaa` | `HIT GOOD TRAP` |
| 向量单元 | `pr3384-yunsuan-vfalu-fflags` | `fcsr different at pc = 0x008000005a, right= 0x0000000000000000, wrong = 0x0000000000000010` | `HIT GOOD TRAP` |
| 向量单元 | `pr3430-vector-vfwredsum-lmul8` | `v8_low different at pc = 0x0080000038, right= 0x4040000000000000, wrong = 0x4038000000000000` | `HIT GOOD TRAP` |
| 向量单元 | `pr3495-vec-vwredsum-oldvd` | `v4_high different at pc = 0x0080000098, right= 0x0000000002000000, wrong = 0x30f7d1cf671a9ce8` | `HIT GOOD TRAP` |
| 向量单元 | `pr3494-yunsuan-cvt32-negof` | `fcsr different at pc = 0x00800000a6, right= 0x0000000000000000, wrong = 0x0000000000000010` | `HIT GOOD TRAP` |
| 向量单元 | `pr3894-vnclip-wi-uimm` | `t2 different at pc = 0x0080000084, right= 0x0000000000000001, wrong = 0x0000000000000000` | `HIT GOOD TRAP` |
| 向量单元 | `pr3658-vfalu-fflags-vl0` | `fcsr different at pc = 0x0080000064, right= 0x0000000000000000, wrong = 0x0000000000000001` | `HIT GOOD TRAP` |
| 向量单元 | `pr3948-vstart-oldvd` | `v1_low different at pc = 0x0080000064, right= 0x7777777777777777, wrong = 0x0000000000000000` | `HIT GOOD TRAP` |
| 向量单元 | `pr4024-uopsplit-vec-mask-simple-split` | `mstatus different at pc = 0x0080000048, right= 0x8000000a00000680, wrong = 0x0000000a00000280` | `HIT GOOD TRAP` |
| 向量单元 | `pr3965-vector-dirtyvs-scalar-dest` | `mstatus different at pc = 0x0080000050, right= 0x0000000a00000280, wrong = 0x8000000a00000680` | `HIT GOOD TRAP` |
| 其他 | `pr4094_store_misalign_pmp` | `mcause different at pc = 0x0080000098, right= 0x0000000000000007, wrong = 0x0000000000000006` | `HIT GOOD TRAP` |


### 3.2 issue7132

`issue7132-icache-mainpipe-ecc-stall` 只有缺陷版，判据是缺陷版上的
difftest 分叉：毒化后的 ICache 行被执行，DUT 在 `pc = 0x80010040` 执行
`0x00000000`，`mcause` 分叉为 2。日志与说明见该用例目录；
该用例从一开始就按此口径编写，运行时必须带 `--diff`（或用 `run_one.sh` 的
`DIFF=` 模式），`--no-diff` 不产生判定。

## 4. 不能改用 difftest、暂未收录的用例（53）

下列用例的两个版本在 difftest 下**首个分叉完全相同**（或缺陷版根本不分叉），
说明分叉来自 REF 与老 RTL 的模型差异，而不是修复本身。它们在复现工作区
仍按 marker/oracle/JTAG 判定，但暂不放入本套件。逐例对照见下表。

### 4.1 `mstatus.SDT` 单项差异（16）

官方 REF 打开了 `Ssdbtrp`，在 S 态 trap 入口置 `mstatus.SDT`（bit 42）；
这些用例都涉及 trap 入口，老 RTL 不实现该位，于是两侧 `mstatus` 恰好
异或 `1<<42`，分叉发生在缺陷可观测之前。

| 用例 | 缺陷版首个分叉 |
|---|---|
| `pr3570-ifu-zcmop-rvc-legal` | `mstatus different at pc = 0x008000015e, right= 0x0000040a00001800, wrong = 0x0000000a00001800` |
| `pr3695-rob-enq-vecexcp` | `mstatus different at pc = 0x00800000b4, right= 0x8000040a00002e00, wrong = 0x8000000a00002e00` |
| `pr3442-mmu-tlb-gpaddr` | `mstatus different at pc = 0x00800004d0, right= 0x000004ca00000820, wrong = 0x000000ca00000820` |
| `pr3453-l2tlb-exception-priority` | `mstatus different at pc = 0x008000010a, right= 0x0000040a00000820, wrong = 0x0000000a00000820` |
| `pr3524-mmu-invalid-pte-highbits` | `mstatus different at pc = 0x00800000ca, right= 0x0000040a00000820, wrong = 0x0000000a00000820` |
| `pr3553-l1tlb-fakepte-perm-pf` | `mstatus different at pc = 0x00800000f0, right= 0x0000044a00001800, wrong = 0x0000004a00001800` |
| `pr3434-csr-henvcfg-stce-roz` | `mstatus different at pc = 0x008000004a, right= 0x0000040a00000800, wrong = 0x0000000a00000800` |
| `pr3644-csr-seip-interrupt` | `mstatus different at pc = 0x00800001d6, right= 0x8000040a00006e02, wrong = 0x8000000a00006e02` |
| `pr3701-csr-shadow-write-pmp` | `mstatus different at pc = 0x008000005e, right= 0x0000040a00000880, wrong = 0x0000000a00000880` |
| `pr3703-csr-illegal-distribute` | `mstatus different at pc = 0x0080000216, right= 0x0000040a00000800, wrong = 0x0000000a00000800` |
| `pr3714-excgen-vecinfo` | `mstatus different at pc = 0x00800000e8, right= 0x8000040a00002e00, wrong = 0x8000000a00002e00` |
| `pr3762-breakpoint-mem-trigger-tval` | `mstatus different at pc = 0x008000006c, right= 0x0000040a00001880, wrong = 0x0000000a00001880` |
| `pr3769-ebreak-pc-tval` | `mstatus different at pc = 0x00800000a6, right= 0x0000040a00001800, wrong = 0x0000000a00001800` |
| `pr3778-enqexcp-fetch-bkpt` | `mstatus different at pc = 0x00800000d8, right= 0x0000040a00001880, wrong = 0x0000000a00001880` |
| `pr3696-vector-fs-off-opfvf-opfvv` | `mstatus different at pc = 0x0080000042, right= 0x8000040a00001e00, wrong = 0x8000000a00001e00` |
| `pr3772-vlnrex-excp-merge` | `mstatus different at pc = 0x0080000168, right= 0x8000040a00002e00, wrong = 0x8000000a00002e00` |

尝试过的规避：用本机 NEMU（`~/xs-env/NEMU`）关闭 `SMRNMI`/`SSDBLTRP`/`MDT`
并改成 8 GiB、旧 3 指令 flash 预设重编 REF。结果是启动阶段又有新的分叉
（`mode`：REF S 态、DUT M 态；以及 PMP/`medeleg` 等），23 个候选的 46 次
重跑 **0 个**变成可判定，因此这些实验 REF 没有晋级为正式判据。

### 4.2 REF 启动/特权级/两阶段翻译模型差异（24）

| 用例 | 缺陷版首个分叉 | 原因 |
|---|---|---|
| `issue7137-mcontrol6-xlen` | `t0 different at pc = 0xfffe33b0093748fe, right = 0x0000000000000001, wrong = 0x0000000000000000` | REF 在本机 flash 启动预设下即分叉（pc 0xfffe…，t0），与 mcontrol6 缺陷无关 |
| `issue7134-vsstatus-sdt-dte0` | `t0 different at pc = 0xfffe33b0093748fe, right = 0x0000000000000001, wrong = 0x0000000000000000` | 同上，启动阶段即分叉；SDT/双陷阱需要 REF 与 RTL 配置匹配 |
| `pr3963-ifu-doubleline-pma` | `s11 different at pc = 0x0080000154, right= 0x0000000000000001, wrong = 0x0000000000000000` | PMP/PMA 设备区访问与双行取指行为 NEMU 不建模 |
| `pr3298-mmu-llptw-s2xlate-on-pf` | `t0 different at pc = 0x0080000040, right= 0x0000000000000014, wrong = 0x0000000000040003` | VS 入口 GPR 状态分叉，REF 对 guest page fault 的处理路径与 RTL 不同 |
| `pr3331-mmu-af-refill-page-cache` | `t0 different at pc = 0x0080000040, right= 0x0000000000000080, wrong = 0x0000000000040003` | 同上（AF/页缓存填充分支在缺陷触发前即分叉） |
| `pr3342-mmu-gpf-fake-pte` | `t0 different at pc = 0x0080000040, right= 0x0000000000000080, wrong = 0x0000000000040003` | 同上（VS 入口 t0 已不同） |
| `pr3343-mmu-llptw-stage1-overwrite` | `t0 different at pc = 0x0080000040, right= 0x0000000000000080, wrong = 0x0000000000008041` | 同上 |
| `pr3385-mmu-tlb-onlystage1-gpf` | `t0 different at pc = 0x0080000080, right= 0x0000000000000080, wrong = 0x0000000000004001` | 同上（mmu_enter_vs 返回后 t0 不同） |
| `pr3424-pma-mmu-pa48` | `mode different at pc = 0x00800000e6, right= 0x0000000000000001, wrong = 0x0000000000000003` | 特权级不同（REF S / DUT M），PMA+两阶段翻译组合不建模 |
| `pr3428-mmu-unaligned-superpage` | `t1 different at pc = 0x0080013006, right= 0x8000000000000000, wrong = 0x1111222233334444` | 非对齐超级页的 PTE 读取，NEMU 取到的值不同 |
| `pr3447-mmu-pte-reserved-pbmt` | `t0 different at pc = 0x00800000d2, right= 0x000000008000014c, wrong = 0x0000000000000001` | PTE reserved/PBMT 位 NEMU 不检查 |
| `pr3510-ptw-gpaddr-highbits` | `medeleg different at pc = 0x0080000038, right= 0x0000000000a0b00c, wrong = 0x0000000000a0b004` | medeleg 保留位（bit 3）WARL 行为不同 |
| `pr3525-ptw-gperm-hptw-resp` | `a3 different at pc = 0x0040000000, right= 0x0000000000000000, wrong = 0x0000000000000525` | HPTW 响应与 G 权限位（a3/htinst）不建模 |
| `pr3624-ptw-gpa-high-last-s2xlate` | `medeleg different at pc = 0x008000003c, right= 0x0000000000a0b00c, wrong = 0x0000000000a0b004` | medeleg 保留位（bit 3）WARL 行为不同 |
| `pr3657-ptw-gvpn-gpf-priority` | `medeleg different at pc = 0x008000003c, right= 0x0000000000a0b0ac, wrong = 0x0000000000a0b0a4` | medeleg 保留位（bit 3/5）WARL 行为不同 |
| `pr3660-hptw-gstage-a-bit` | `medeleg different at pc = 0x0080000040, right= 0x0000000000b0b4ac, wrong = 0x0000000000b0b4a4` | medeleg 保留位（bit 3/5）WARL 行为不同 |
| `pr3679-ptw-gpaddr-highbits` | `htval different at pc = 0x0048000000, right= 0x0004000000000000, wrong = 0x0000000020080400` | htval 高位（GPA 高位）语义不同 |
| `pr3699-misalign-highaddr-vaddr` | `htval different at pc = 0x00800002b2, right= 0x0000000020080001, wrong = 0x000094dd3693a400` | htval 非对齐高地址语义不同 |
| `pr4090-ptw-fullgvpn-gpf` | `a1 different at pc = 0x0040003008, right= 0x0000000000000000, wrong = 0x00000000600ddeef` | htval 全 GVPN 语义不同 |
| `pr3450-rvh-hlvs-hu` | `t1 different at pc = 0x0080000088, right= 0x0000000000000078, wrong = 0x00000000deadbeef` | hlv/hsv 路径 NEMU 未实现，t1 直接不同 |
| `pr3717-csr-stimecmp-exii` | `scause different at pc = 0x0080000140, right= 0x0000000000000002, wrong = 0x0000000000000016` | S 态定时器中断的原因/优先级不同（scause 2 vs 0x16） |
| `pr3812-intr-mode-priority` | `mode different at pc = 0x00800000cc, right= 0x0000000000000003, wrong = 0x0000000000000001` | 中断模式优先级不同（mode/vstart） |
| `pr3462-vlsu-vec-unitstride-misalign` | `（无分叉打印）` | REF 在非对齐向量访存异常场景先行 abort，未打印分叉行 |
| `pr3535-vecexception-zvfhmin-e16` | `mstatus different at pc = 0x0080000272, right= 0x8000000a00006600, wrong = 0x8000000a00007e00` | zvfhmin 异常时 mstatus 的 VS/FS 位组合与老 RTL 不同 |

### 4.3 架构上不可见（4）

| 用例 | 说明 |
|---|---|
| `pr3469-csr-mhpmevent-write-lost` | 缺陷版与对照版都 `HIT GOOD TRAP`，diff 不分叉；缺陷只体现在内部信号/类型/时序，NEMU 不可见 |
| `pr3496-csr-hvictl-inject` | 缺陷版与对照版都 `HIT GOOD TRAP`，diff 不分叉；缺陷只体现在内部信号/类型/时序，NEMU 不可见 |
| `pr3557-interruptfilter-csrbundle-astypeof` | 缺陷版与对照版都 `HIT GOOD TRAP`，diff 不分叉；缺陷只体现在内部信号/类型/时序，NEMU 不可见 |
| `pr3558-envcfg-pbmte-rw` | 缺陷版与对照版都 `HIT GOOD TRAP`，diff 不分叉；缺陷只体现在内部信号/类型/时序，NEMU 不可见 |

### 4.4 NEMU 与缺陷版一致、与修复版分叉（REVERSED，5）

| 用例 | 缺陷版 | 对照版首个分叉 |
|---|---|---|
| `pr3873-ifu-mmio-doubleline-mismatch` | `HIT GOOD TRAP` | `mtval different at pc = 0x00800001c2, right= 0x0000000000000000, wrong = 0x0000000080000ff8` |
| `pr3458-sq-simmmio-void-addr` | `HIT GOOD TRAP` | `mstatus different at pc = 0x0080000068, right= 0x0000040a00001800, wrong = 0x0000000a00001800` |
| `pr3580-tlb-s1-nonleaf-pf` | `HIT GOOD TRAP` | `htinst different at pc = 0x00800000ec, right= 0x0000000000003000, wrong = 0x0000000000000000` |
| `pr4085-loadunit-mmio-misalign` | `HIT GOOD TRAP` | `mcause different at pc = 0x0080000078, right= 0x0000000000000004, wrong = 0x0000000000000005` |
| `pr3989-csr-imsic-access-sync` | `HIT GOOD TRAP` | `t1 different at pc = 0x008000010c, right= 0x0000000000000000, wrong = 0x0000000000000005` |

这些用例的修复改变了 NEMU 未建模的行为；若反过来用“缺陷版分叉”作判据会得到
相反结论，因此保留原 marker/oracle 判定。

### 4.5 无法完成判定（2）

| 用例 | 说明 |
|---|---|
| `pr3759-misalign-hlv-fuopt` | 缺陷版首个分叉是 t1；对照版未触发 trap（NOTRAP），两侧不可比；保留原 marker 判定，并标注 difftest 不可用 |
| `pr4064-vs-intr-vectored-pc` | 缺陷版 ABORT 但分叉发生在 REF 侧（无 different 行），不能作为 DUT 分叉证据；保留原 marker 判定，并标注 difftest 不可用 |

### 4.6 需要外部判据（2）

| 用例 | 判据 |
|---|---|
| `pr3422-debug-trap-in-dmode` | 程序等待主机侧 JTAG/DMI 客户端写入 done 标志，直接跑 emu 会挂起；用 `tool/run_jtag_test.sh` |
| `pr4048-ras-bos-updatemeta` | 架构上不可见，用 `oracle/check_wave.py` 检查波形 |

## 5. 复跑方法

```bash
cd <用例目录>
REF=/nfs/home/yaoliping/rv-sims/riscv64-nemu-interpreter-so-xs2024
<缺陷版 emu> -i testcase/<prog>.bin --diff=$REF -C 500000 --force-dump-result \
  > log/<prog>.baseline.difftest.log 2>&1
<对照版 emu> -i testcase/<prog>.bin --diff=$REF -C 500000 --force-dump-result \
  > log/<prog>.fixed.difftest.log 2>&1
```

`issue7132` 把 `REF` 换成 §1 列出的原始 REF；它没有对照版，只跑缺陷版。
emu 绝对路径与 `-C` 取值见各 `复现说明.md`；不要用同一个 SHA 的结论去推断
另一个 SHA。日志里保留完整的分叉寄存器列表与 `ABORT` 行。

## 6. 边界

- difftest 只在“缺陷后果在架构状态上可见、且 NEMU 建模了触发路径”时成立。
  87 个已知用例里 34 个可判定（套件收录数）；复现工作区 86 个里 33 个可判定
  （32 个 PR + `issue7132`），其余用例需要 RTL 层次的内部信号、波形或
  主机侧调试器。
- 本节列出的边界来自实测：除 `issue7132`（本就按此口径单跑）和
  `pr3422`/`pr4048`（外部判据）外，复现工作区其余 83 个用例的缺陷版与对照版都用
  `--diff` 跑过；逐例结论见各用例 `复现说明.md`（可判定的 32 个）与本节表格。

