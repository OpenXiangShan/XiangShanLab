# ACT4 PR 评审任务拆分

[返回社区贡献全局汇总](01-ACT4-社区贡献全局汇总.md) · [上游 PR](https://github.com/riscv/riscv-arch-test/pulls) · [全部 PR 索引](#任务索引) · 核对时间 2026 年 12 月 17 日 18:30（北京时间）

本轮逐项阅读 138 个开放 PR 的差异、相关源码及讨论，对 346 个任务校正代码入口和核查范围。237 项待评审任务由三个 Agent 分方向核查，其余 109 项逐项核查。任务拆分和分配建议属于本报告判断，尚未指定负责人，任务均未标为完成。仅做静态审校和部分 Python 函数隔离核验，未运行 DUT、Sail 或 Spike，也未向上游发送消息。

已有批准记录的 47 项进一步比较批准提交与当前提交，其中 8 项有实质相关增量、4 项需映射复核、2 项需迁移复核、33 项为原逻辑复核。156 项是可分配的评审检查点，包含这些可选的原逻辑复核。

## 可直接分配的评审任务

**55 个 PR，共 156 项可直接认领。** 其中初审 **27 个 PR、75 项**，复审 **11 个 PR、36 项**，已有批准记录的已有批准记录评审 **17 个 PR、45 项**。点击 PR 编号即可查看代码、核查要点和负责人栏。

### 香山组首批建议

建议先分配以下 **7 个 PR 的 19 项初审**。其中 [#3117](#pr-3117) 直接涉及昆明湖配置，其余 6 个是全局汇总中标有 ★ 的初审 PR。每个编号可以单独认领。

| PR | 方向 | 任务编号 | 按编号顺序核查 |
|---|---|---|---|
| [#3117](#pr-3117) | 香山昆明湖 | `3117-01` 至 `3117-02` | 核对 `TDATA3_IMPLEMENTED=false` 和移除的 TEXTRA 字段，区分 CI 中缺少 tdata3 与向量触发地址差异两类原因。 |
| [#3254](#pr-3254) | Sdtrig | `3254-01` 至 `3254-04` | 分别检查 mcontext 位宽、scontext 掩码、双上下文匹配、中断与异常触发。 |
| [#3458](#pr-3458) | PMP / Zca | `3458-01` 至 `3458-03` | 检查 NAPOT 对齐宏、区域起点跳转、跨界跳转及覆盖情况。 |
| [#3432](#pr-3432) | 虚拟化异常 | `3432-01` 至 `3432-02` | 核对 HS 转发时的 stval 取值，再检查非法指令等相邻异常路径。 |
| [#2338](#pr-2338) | 位操作覆盖 | `2338-01` 至 `2338-03` | 检查 pack / packw 的 rs2 约束、zext.h 别名采样、测试计划与汇编结果。 |
| [#3418](#pr-3418) | 测试选择与 CI | `3418-01` 至 `3418-03` | 核对扩展覆盖判定、未选中测试的告警、CI 静默范围。 |
| [#3439](#pr-3439) | 测试头文档 | `3439-01` 至 `3439-02` | 核对 NEEDS_SIGNATURE 默认值，对比开关前后的构建产物。 |

**可并行补充复审**　[#3342](#pr-3342) 的 `3342-01` 至 `3342-05` 分别检查 AMO 共用生成器、Zabha 字节、Zabha 半字、Zaamo 字操作和 Zacas 比较交换。[作者已请原评审人复看](https://github.com/riscv/riscv-arch-test/pull/3342#issuecomment-7302847025)，组内可独立验证相邻字节误写能否被检出。计入这 5 项后，共 **8 个 PR、24 项**。

### 按技术方向分配

括号内为任务数。每个 PR 只列一次，已含上面的 8 个 PR。技术方向与优先级为分工建议，负责人尚未指定。

| 技术方向 | 初审 | 复审 | 已有批准记录评审 | 合计（项） |
|---|---|---|---|---:|
| 香山配置与调试触发 | [#3117](#pr-3117)（2） [#3254](#pr-3254)（4） [#3317](#pr-3317)（3） [#3259](#pr-3259)（2） | — | [#3257](#pr-3257)（2） | 13 |
| 特权寄存器与中断 | [#3273](#pr-3273)（3） [#3256](#pr-3256)（3） [#3168](#pr-3168)（3） [#3033](#pr-3033)（2） | [#3290](#pr-3290)（3） [#3066](#pr-3066)（3） | [#3289](#pr-3289)（2） [#3204](#pr-3204)（3） | 22 |
| 异常与虚拟化 | [#3432](#pr-3432)（2） | [#3475](#pr-3475)（4） | [#3318](#pr-3318)（4） [#3316](#pr-3316)（3） [#3160](#pr-3160)（3） [#3100](#pr-3100)（2） | 18 |
| 页表与地址翻译 | [#3464](#pr-3464)（3） [#3445](#pr-3445)（3） [#3274](#pr-3274)（3） [#3037](#pr-3037)（2） | [#3064](#pr-3064)（2） | [#3161](#pr-3161)（2） [#2990](#pr-2990)（3） [#2650](#pr-2650)（2） | 20 |
| PMP、缓存与内存属性 | [#3458](#pr-3458)（3） [#3026](#pr-3026)（3） [#2752](#pr-2752)（2） | [#3255](#pr-3255)（3） [#2690](#pr-2690)（3） | [#3065](#pr-3065)（4） [#3005](#pr-3005)（3） [#2887](#pr-2887)（2） | 23 |
| 标量指令与原子操作 | [#2338](#pr-2338)（3） | [#3342](#pr-3342)（5） | — | 8 |
| 影子栈 | [#3473](#pr-3473)（2） [#3443](#pr-3443)（3） [#3061](#pr-3061)（3） | — | — | 8 |
| 向量与浮点 | [#3477](#pr-3477)（3） [#3388](#pr-3388)（3） | [#3226](#pr-3226)（3） [#2897](#pr-2897)（3） | [#2620](#pr-2620)（3） | 15 |
| 测试框架与文档 | [#3418](#pr-3418)（3） [#3439](#pr-3439)（2） [#3225](#pr-3225)（3） [#3030](#pr-3030)（3） [#1943](#pr-1943)（4） | [#3156](#pr-3156)（4） | — | 19 |
| 其他处理器配置 | — | [#2652](#pr-2652)（3） | [#3110](#pr-3110)（3） [#3108](#pr-3108)（2） [#3105](#pr-3105)（2） | 10 |
| **合计** | **27 个 PR，75 项** | **11 个 PR，36 项** | **17 个 PR，45 项** | **156** |

- **直接认领**　上游标有 `status: needs-review` 的非草稿 PR，组内任务为“待认领”，且任务表未注明需先对照前置 PR。可直接开展代码评审。[#3117](#pr-3117) 和 [#3037](#pr-3037) 仍分别带有 UDB、Sail 支持标签，复现时需核对版本。
- **评审类型**　逐条核对 GitHub 人工评审记录。未见批准或修改请求的列为初审，有修改请求的优先列为复审，有批准且无修改请求的列为已有批准记录评审，先对比批准时的提交与当前提交。若改动没有涉及所领任务，记录结果即可。
- **其余 81 项待评审任务**　19 个 PR 的 59 项需先对照前置 PR，7 个 PR 的 17 项需协调，[#3394](#pr-3394) 的 3 项先查重，[#3375](#pr-3375) 的 2 项等规范明确。另外 55 个 PR 的 109 项暂不排期。

## 任务索引

一行是一项可单独认领、单独给结论的任务。点击评审部分查看对应提交的代码，点击“文件差异”查看上游改动。认领时填写负责人和状态，完成后在最后一列附代码行、复现记录或评审链接。不同任务可以涉及同一文件。

| 分组 | PR 数 | 任务数 | 点击编号跳转 |
|---|---:|---:|---|
| ★ 重点评审 | 7 | 22 | [#3342](#pr-3342) · [#3254](#pr-3254) · [#3418](#pr-3418) · [#2338](#pr-2338) · [#3458](#pr-3458) · [#3432](#pr-3432) · [#3439](#pr-3439) |
| 新增待评审 | 2 | 7 | [#3477](#pr-3477) · [#3475](#pr-3475) |
| 其余初审 | 42 | 120 | [#3473](#pr-3473) · [#3464](#pr-3464) · [#3445](#pr-3445) · [#3443](#pr-3443) · [#3394](#pr-3394) · [#3388](#pr-3388) · [#3387](#pr-3387) · [#3375](#pr-3375) · [#3321](#pr-3321) · [#3320](#pr-3320) · [#3317](#pr-3317) · [#3294](#pr-3294) |
| ↳ 续 |  |  | [#3281](#pr-3281) · [#3274](#pr-3274) · [#3273](#pr-3273) · [#3259](#pr-3259) · [#3256](#pr-3256) · [#3253](#pr-3253) · [#3244](#pr-3244) · [#3235](#pr-3235) · [#3234](#pr-3234) · [#3233](#pr-3233) · [#3225](#pr-3225) · [#3197](#pr-3197) |
| ↳ 续 |  |  | [#3186](#pr-3186) · [#3182](#pr-3182) · [#3181](#pr-3181) · [#3170](#pr-3170) · [#3168](#pr-3168) · [#3117](#pr-3117) · [#3111](#pr-3111) · [#3102](#pr-3102) · [#3061](#pr-3061) · [#3042](#pr-3042) · [#3037](#pr-3037) · [#3033](#pr-3033) |
| ↳ 续 |  |  | [#3030](#pr-3030) · [#3026](#pr-3026) · [#2818](#pr-2818) · [#2752](#pr-2752) · [#2409](#pr-2409) · [#1943](#pr-1943) |
| 其余复审 | 14 | 41 | [#3290](#pr-3290) · [#3280](#pr-3280) · [#3255](#pr-3255) · [#3228](#pr-3228) · [#3226](#pr-3226) · [#3206](#pr-3206) · [#3156](#pr-3156) · [#3066](#pr-3066) · [#3064](#pr-3064) · [#2897](#pr-2897) · [#2690](#pr-2690) · [#2652](#pr-2652) |
| ↳ 续 |  |  | [#2250](#pr-2250) · [#2113](#pr-2113) |
| 已有批准记录仍待评审 | 18 | 47 | [#3326](#pr-3326) · [#3318](#pr-3318) · [#3316](#pr-3316) · [#3289](#pr-3289) · [#3257](#pr-3257) · [#3204](#pr-3204) · [#3161](#pr-3161) · [#3160](#pr-3160) · [#3110](#pr-3110) · [#3108](#pr-3108) · [#3105](#pr-3105) · [#3100](#pr-3100) |
| ↳ 续 |  |  | [#3065](#pr-3065) · [#3005](#pr-3005) · [#2990](#pr-2990) · [#2887](#pr-2887) · [#2650](#pr-2650) · [#2620](#pr-2620) |
| 受阻 | 6 | 13 | [#3107](#pr-3107) · [#3106](#pr-3106) · [#3264](#pr-3264) · [#1166](#pr-1166) · [#1528](#pr-1528) · [#2567](#pr-2567) |
| 暂缓 | 2 | 4 | [#2931](#pr-2931) · [#2873](#pr-2873) |
| 待作者更新 | 1 | 2 | [#3367](#pr-3367) |
| 其他草稿 | 34 | 66 | [#3389](#pr-3389) · [#3359](#pr-3359) · [#3220](#pr-3220) · [#3200](#pr-3200) · [#3190](#pr-3190) · [#3162](#pr-3162) · [#3096](#pr-3096) · [#3095](#pr-3095) · [#3094](#pr-3094) · [#3093](#pr-3093) · [#3092](#pr-3092) · [#3090](#pr-3090) |
| ↳ 续 |  |  | [#3089](#pr-3089) · [#3087](#pr-3087) · [#3086](#pr-3086) · [#3085](#pr-3085) · [#3084](#pr-3084) · [#3083](#pr-3083) · [#3082](#pr-3082) · [#3081](#pr-3081) · [#3080](#pr-3080) · [#3079](#pr-3079) · [#3078](#pr-3078) · [#3077](#pr-3077) |
| ↳ 续 |  |  | [#3076](#pr-3076) · [#3075](#pr-3075) · [#3038](#pr-3038) · [#2944](#pr-2944) · [#2169](#pr-2169) · [#2156](#pr-2156) · [#3099](#pr-3099) · [#3098](#pr-3098) · [#3097](#pr-3097) · [#3091](#pr-3091) |
| 上游已批准 | 12 | 24 | [#3403](#pr-3403) · [#3343](#pr-3343) · [#3341](#pr-3341) · [#3329](#pr-3329) · [#3325](#pr-3325) · [#3236](#pr-3236) · [#3166](#pr-3166) · [#2971](#pr-2971) · [#2970](#pr-2970) · [#2870](#pr-2870) · [#2619](#pr-2619) · [#2442](#pr-2442) |

前五组共 83 个待评审 PR，合计 237 项。★ 沿用全局汇总的组内标记，重点组的 [#3342](#pr-3342) 和新增组的 [#3475](#pr-3475) 均按复审处理。后五组暂不排期，其中 4 个受阻草稿只计入受阻组。

与 [12 月 16 日独立历史快照](ACT4-PR-Review-2026-12-16.md) 相比，本表新增 [#3477](#pr-3477)、[#3475](#pr-3475)。[#3468](https://github.com/riscv/riscv-arch-test/pull/3468)、[#3469](https://github.com/riscv/riscv-arch-test/pull/3469)、[#3470](https://github.com/riscv/riscv-arch-test/pull/3470)、[#3471](https://github.com/riscv/riscv-arch-test/pull/3471) 已合并，[#3431](https://github.com/riscv/riscv-arch-test/pull/3431) 已关闭未合并，均不再派发任务。

## ★ 重点评审

### PR 3342

**[AMO 对齐测试检查相邻字节](https://github.com/riscv/riscv-arch-test/pull/3342)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3342/files) · 汇总第 87 项 · `60dbd26e` · 直接认领 · 复审 · [原修改意见](https://github.com/riscv/riscv-arch-test/pull/3342#pullrequestreview-6123099977) · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　Zaamo-1、Zaamo-2、Zabha-1、Zacas-5。

共用逻辑单列，其余四项可并行。场景数来自 RV32 和 RV64 汇编差异的 cp_align 标签。对照 [#3040 的 Zabha-1、Zaamo-1、Zacas-5](https://github.com/riscv/riscv-arch-test/issues/3040#issuecomment-6484685028) 及[作者的复测记录](https://github.com/riscv/riscv-arch-test/pull/3342#issuecomment-7302847025)。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3342-01` | 共用生成器　[代码](https://github.com/riscv/riscv-arch-test/blob/60dbd26ee3da8fe56657ecad0556c963b15973ca/generators/testgen/src/testgen/coverpoints/special/cp_align.py#L81-L123) | 对照原评审确认复用 AC 格式并移除随机 mem_val。核查每次偏移先填满 8 字节，操作后分别检查 rd 和整个内存区，再确认重新生成的汇编一致。 | — | 待认领 | — |
| `3342-02` | Zabha 字节 RV32 / RV64　[代码](https://github.com/riscv/riscv-arch-test/blob/60dbd26ee3da8fe56657ecad0556c963b15973ca/tests/rv32i/Zabha/Zabha-amoadd.b-00.S#L3206-L3225) · [补充 1](https://github.com/riscv/riscv-arch-test/blob/60dbd26ee3da8fe56657ecad0556c963b15973ca/tests/rv64i/Zabha/Zabha-amoadd.b-00.S#L3280) | 核查 RV32、RV64 的 144 个对齐场景。抽查偏移 0 和 7，分别改变相邻字节，确认能报出对应场景。 | — | 待认领 | — |
| `3342-03` | Zabha 半字 RV32 / RV64　[代码](https://github.com/riscv/riscv-arch-test/blob/60dbd26ee3da8fe56657ecad0556c963b15973ca/tests/rv32i/Zabha/Zabha-amoadd.h-00.S#L3201-L3220) · [补充 1](https://github.com/riscv/riscv-arch-test/blob/60dbd26ee3da8fe56657ecad0556c963b15973ca/tests/rv64i/Zabha/Zabha-amoadd.h-00.S#L3278) | 核查 72 个场景的偏移 0、2、4、6。确认半字两侧的非目标字节均受检查。 | — | 待认领 | — |
| `3342-04` | Zaamo 字操作 RV32 / RV64　[代码](https://github.com/riscv/riscv-arch-test/blob/60dbd26ee3da8fe56657ecad0556c963b15973ca/tests/rv32i/Zaamo/Zaamo-amoadd.w-00.S#L3209-L3228) · [补充 1](https://github.com/riscv/riscv-arch-test/blob/60dbd26ee3da8fe56657ecad0556c963b15973ca/tests/rv64i/Zaamo/Zaamo-amoadd.w-00.S#L3284) | 核查 36 个场景。分别写入偏移 0 和 4，确认另一半的误写可被检出。 | — | 待认领 | — |
| `3342-05` | Zacas 比较交换 RV32 / RV64　[代码](https://github.com/riscv/riscv-arch-test/blob/60dbd26ee3da8fe56657ecad0556c963b15973ca/tests/rv32i/Zacas/Zacas-amocas.w-00.S#L3439-L3459) · [补充 1](https://github.com/riscv/riscv-arch-test/blob/60dbd26ee3da8fe56657ecad0556c963b15973ca/tests/rv64i/Zacas/Zacas-amocas.w-00.S#L3516) · [补充 2](https://github.com/riscv/riscv-arch-test/blob/60dbd26ee3da8fe56657ecad0556c963b15973ca/tests/rv32i/Zacas/ZacasZabha-amocas.b-00.S) · [补充 3](https://github.com/riscv/riscv-arch-test/blob/60dbd26ee3da8fe56657ecad0556c963b15973ca/tests/rv32i/Zacas/ZacasZabha-amocas.h-00.S) · [补充 4](https://github.com/riscv/riscv-arch-test/blob/60dbd26ee3da8fe56657ecad0556c963b15973ca/tests/rv64i/Zacas/ZacasZabha-amocas.b-00.S) · [补充 5](https://github.com/riscv/riscv-arch-test/blob/60dbd26ee3da8fe56657ecad0556c963b15973ca/tests/rv64i/Zacas/ZacasZabha-amocas.h-00.S) | 核查 AMOCAS 的 .b、.h、.w 各 16、8、4 个场景，含 ZacasZabha 两种窄操作。检查 AC 分支让 rd 等于初值、rs2 与初值低位不同，并保留非目标字节。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/60dbd26ee3da8fe56657ecad0556c963b15973ca/generators/testgen/src/testgen/coverpoints/special/cp_align.py#L100-L116) | — | 待认领 | — |

### PR 3254

**[按实际上下文位宽约束 Sdtrig 匹配值](https://github.com/riscv/riscv-arch-test/pull/3254)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3254/files) · 汇总第 16 项 · `6fe5bf8a` · 直接认领 · 初审 · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　SP-6。

三份计划分别覆盖 S、Sm、U。各项都要对照匹配与失配两种结果，特别留意上下文窄于比较字段的配置。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3254-01` | mcontext 位宽　[代码](https://github.com/riscv/riscv-arch-test/blob/6fe5bf8a8de3451367b77030b86e21709cdfd1e8/generators/testgen/src/testgen/priv/extensions/Sdtrig.py#L927-L940) | 令 DBG_HCONTEXT_WIDTH 为 7，逐项对照 mcontext 回读与 mhvalue，验证匹配和失配都能发生。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/6fe5bf8a8de3451367b77030b86e21709cdfd1e8/generators/testgen/src/testgen/priv/extensions/Sdtrig.py#L4354-L4366) | — | 待认领 | — |
| `3254-02` | scontext 掩码　[代码](https://github.com/riscv/riscv-arch-test/blob/6fe5bf8a8de3451367b77030b86e21709cdfd1e8/generators/testgen/src/testgen/priv/extensions/Sdtrig.py#L235-L258) | 令 DBG_SCONTEXT_WIDTH 为 8，改变被屏蔽和未被屏蔽的字节，检查 sbytemask 的匹配结果。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/6fe5bf8a8de3451367b77030b86e21709cdfd1e8/generators/testgen/src/testgen/priv/extensions/Sdtrig.py#L4385-L4410) | — | 待认领 | — |
| `3254-03` | 双上下文组合　[代码](https://github.com/riscv/riscv-arch-test/blob/6fe5bf8a8de3451367b77030b86e21709cdfd1e8/testplans/priv/Sdtrig_S.yaml#L895-L909) | 对照 S、Sm、U 的双上下文计划。覆盖两侧匹配、仅一侧匹配和均失配，检查失配值按位取反后只保留已实现的 mhvalue 或 svalue 位。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/6fe5bf8a8de3451367b77030b86e21709cdfd1e8/testplans/priv/Sdtrig_Sm.yaml#L1270-L1271) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/6fe5bf8a8de3451367b77030b86e21709cdfd1e8/testplans/priv/Sdtrig_U.yaml#L756-L757) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/6fe5bf8a8de3451367b77030b86e21709cdfd1e8/generators/testgen/src/testgen/priv/extensions/Sdtrig.py#L4424-L4444) | — | 待认领 | — |
| `3254-04` | 中断与异常触发　[代码](https://github.com/riscv/riscv-arch-test/blob/6fe5bf8a8de3451367b77030b86e21709cdfd1e8/generators/testgen/src/testgen/priv/extensions/Sdtrig.py#L1107-L1148) | 令 scontext 回读为 0，分别核对 itrigger、etrigger 的 scontext ^ 1 失配场景及陷阱次数。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/6fe5bf8a8de3451367b77030b86e21709cdfd1e8/testplans/priv/Sdtrig_Sm.yaml#L1358-L1361) | — | 待认领 | — |

### PR 3418

**[已实现扩展未选中测试时发出警告](https://github.com/riscv/riscv-arch-test/pull/3418)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3418/files) · 汇总第 9 项 · `68daac4c` · 直接认领 · 初审 · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。相关 Issue　#1041。

前两项位于同一函数，分别判断覆盖集合与告警行为。第三项跨 CI 调用和测试选择两个文件。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3418-01` | 扩展覆盖判定　[代码](https://github.com/riscv/riscv-arch-test/blob/68daac4caf9f4a12b4aadcc7c92b6d67c20adf03/framework/src/act/select_tests.py#L110-L118) | 分别输入单个扩展和 OR 组。对照 [#1041](https://github.com/riscv/riscv-arch-test/issues/1041)，记录 A 与 Zaamo、Zalrsc 同时声明时是否有多余告警。 | — | 待认领 | — |
| `3418-02` | 告警条件与输出　[代码](https://github.com/riscv/riscv-arch-test/blob/68daac4caf9f4a12b4aadcc7c92b6d67c20adf03/framework/src/act/select_tests.py#L118-L129) | 对比完整、空集合、手动筛选和证书过滤，确认告警发生在证书过滤前。核对 stderr 的配置名、排序后的扩展名和禁用特权测试时的排除范围。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/68daac4caf9f4a12b4aadcc7c92b6d67c20adf03/framework/src/act/select_tests.py#L166-L173) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/68daac4caf9f4a12b4aadcc7c92b6d67c20adf03/framework/src/act/select_tests.py#L268-L277) | — | 待认领 | — |
| `3418-03` | CI 静默范围　[代码](https://github.com/riscv/riscv-arch-test/blob/68daac4caf9f4a12b4aadcc7c92b6d67c20adf03/.github/scripts/ci_config.py#L73-L75) | 分别检查权重计算与 UDB 预热。跟踪 warn_untested 传递，确认正常运行仍能告警且选中的用例不变。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/68daac4caf9f4a12b4aadcc7c92b6d67c20adf03/.github/scripts/ci_config.py#L165-L169) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/68daac4caf9f4a12b4aadcc7c92b6d67c20adf03/framework/src/act/select_tests.py#L138-L141) | — | 待认领 | — |

### PR 2338

**[排除 pack / packw 的 rs2=x0 别名以启用比较覆盖](https://github.com/riscv/riscv-arch-test/pull/2338)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/2338/files) · 汇总第 26 项 · `d6033c09` · 直接认领 · 初审 · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　Zbkb-2。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `2338-01` | 生成器约束　[代码](https://github.com/riscv/riscv-arch-test/blob/d6033c0904447c7dd19357a6244b66bdf9a6ed26/generators/testgen/src/testgen/formatters/types/r_type.py#L15-L26) | 检查 R_RS2_NX0 的 rs2 排除规则，确认其他 R 型指令仍可生成原有操作数。 | — | 待认领 | — |
| `2338-02` | 别名与采样　[代码](https://github.com/riscv/riscv-arch-test/blob/d6033c0904447c7dd19357a6244b66bdf9a6ed26/coverpoints/unpriv/Zbkb_coverage.svh#L299-L304) | 对照 RV32 pack、RV64 packw 的 zext.h 别名，检查 sample_R 和 cmp_rd_rs1 是否采到目标指令。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/d6033c0904447c7dd19357a6244b66bdf9a6ed26/generators/coverage/src/covergroupgen/generate.py#L292) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/d6033c0904447c7dd19357a6244b66bdf9a6ed26/coverpoints/unpriv/Zbkb_coverage.svh#L1120-L1125) | — | 待认领 | — |
| `2338-03` | 计划与生成结果　[代码](https://github.com/riscv/riscv-arch-test/blob/d6033c0904447c7dd19357a6244b66bdf9a6ed26/testplans/Zbkb.csv#L5-L7) | 比对 CSV 与三个汇编文件，确认启用目标覆盖点后，禁用的 rs2=x0 组合没有重新出现。 | — | 待认领 | — |

### PR 3458

**[PMP_Zca 的 NAPOT 区域起点对齐](https://github.com/riscv/riscv-arch-test/pull/3458)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3458/files) · 汇总第 4 项 · `6fb04c33` · 直接认领 · 初审 · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　PMP-17。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3458-01` | NAPOT 对齐宏　[代码](https://github.com/riscv/riscv-arch-test/blob/6fb04c33cbf596e848ccefb2571017bd351d0a81/tests/env/rvtest_pmp_macros.h#L12-L21) | 以 G=0、4、10 对应的 UDB_PMP_GRANULARITY=2、6、12 展开宏，核对 PMP_NAPOT_ALIGN 为 3、6、12，起点分别按 8、64、4096 字节对齐。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/5207ef91c903d0cf9b3f51661e64ca2463fd74df/config/sail/sail-rv64-max/sail-rv64-max.yaml#L435) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/5207ef91c903d0cf9b3f51661e64ca2463fd74df/config/imperas/imperas-rv64-max/imperas-rv64-max.yaml#L430) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/5207ef91c903d0cf9b3f51661e64ca2463fd74df/config/whisper/whisper-rv64-max/whisper-rv64-max.yaml#L423) | — | 待认领 | — |
| `3458-02` | 区域起点跳转　[代码](https://github.com/riscv/riscv-arch-test/blob/6fb04c33cbf596e848ccefb2571017bd351d0a81/tests/priv/PMP/PMP_Zca_aligned_napot-00.S#L93-L103) | 核对前两个区域的目标地址，确认跳转都落在区域起点，记录命中的覆盖项。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/6fb04c33cbf596e848ccefb2571017bd351d0a81/tests/priv/PMP/PMP_Zca_aligned_napot-00.S#L113-L125) | — | 待认领 | — |
| `3458-03` | 跨界跳转　[代码](https://github.com/riscv/riscv-arch-test/blob/6fb04c33cbf596e848ccefb2571017bd351d0a81/tests/priv/PMP/PMP_Zca_misaligned_napot-00.S#L19-L21) | 核对删除的两个跳转及 SIGUPD_COUNT 从 14 减至 12。确认无跳转误入 jalr 高半，对齐文件的 2 个起点和跨界文件的 2 个目标合计覆盖 4 个覆盖项。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/6fb04c33cbf596e848ccefb2571017bd351d0a81/tests/priv/PMP/PMP_Zca_misaligned_napot-00.S#L93-L103) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/6fb04c33cbf596e848ccefb2571017bd351d0a81/tests/priv/PMP/PMP_Zca_misaligned_napot-00.S#L117-L132) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/6fb04c33cbf596e848ccefb2571017bd351d0a81/tests/priv/PMP/PMP_Zca_aligned_napot-00.S#L93-L103) | — | 待认领 | — |

### PR 3432

**[隐式陷阱处理器对虚拟指令写入 stval](https://github.com/riscv/riscv-arch-test/pull/3432)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3432/files) · 汇总第 8 项 · `7dfc6f1e` · 直接认领 · 初审 · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3432-01` | HS 转发取值　[代码](https://github.com/riscv/riscv-arch-test/blob/7dfc6f1edf91955b10a9f5cea4588fa7e1570d60/tests/env/rvtest_invisible_trap_handler.h#L205-L214) | 令 STVAL 与 VSTVAL 两个上报参数取相反值，展开两组宏，确认虚拟指令异常按 STVAL 参数写入编码或 0。 | — | 待认领 | — |
| `3432-02` | 相邻异常路径　[代码](https://github.com/riscv/riscv-arch-test/blob/7dfc6f1edf91955b10a9f5cea4588fa7e1570d60/tests/env/rvtest_invisible_trap_handler.h#L205-L222) | 核对非法指令和虚拟指令的共同路径，检查无 H 配置及 HS 转发时的 sepc、scause、htval 和 htinst。 | — | 待认领 | — |

### PR 3439

**[说明 NEEDS_SIGNATURE 测试头字段](https://github.com/riscv/riscv-arch-test/pull/3439)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3439/files) · 汇总第 7 项 · `68c9ad78` · 直接认领 · 初审 · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3439-01` | 字段定义　[代码](https://github.com/riscv/riscv-arch-test/blob/68c9ad78596c2eb81f69f710b47279121e8761c0/docs/DeveloperGuide.md#L132) | 核对测试头解析器，确认 NEEDS_SIGNATURE 是可选布尔值，省略时等价于 true。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/5207ef91c903d0cf9b3f51661e64ca2463fd74df/framework/src/act/parse_test_constraints.py#L52) | — | 待认领 | — |
| `3439-02` | 构建产物　[代码](https://github.com/riscv/riscv-arch-test/blob/68c9ad78596c2eb81f69f710b47279121e8761c0/docs/DeveloperGuide.md#L192-L204) | 在干净目录对比默认值和 false。核对 .sig.elf、.sig、.results、最终 ELF 与 RVTEST_NOSIG 的说明。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/5207ef91c903d0cf9b3f51661e64ca2463fd74df/framework/src/act/build_plan.py#L203-L214) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/5207ef91c903d0cf9b3f51661e64ca2463fd74df/framework/src/act/build_plan.py#L288-L315) | — | 待认领 | — |

## 新增待评审

### PR 3477

**[向量测试被排除时同步跳过对应数据](https://github.com/riscv/riscv-arch-test/pull/3477)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3477/files) · 汇总第 1 项 · `a0ae0d44` · 直接认领 · 初审 · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3477-01` | 跳过数据槽　[代码](https://github.com/riscv/riscv-arch-test/blob/a0ae0d44ec01d2e0ba8ef9cbe8f0494e21d4a840/generators/testgen/src/testgen/asm/vector_helpers.py#L705-L713) | 让同一 TestChunk 含多条用例，分别跳过 0、1、多个数据项。检查 #else 仅按本次调用新增项数乘 SIG_STRIDE 推进，避免重复跳过前序数据。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/a0ae0d44ec01d2e0ba8ef9cbe8f0494e21d4a840/generators/testgen/src/testgen/data/state.py#L157-L161) | — | 待认领 | — |
| `3477-02` | 浮点标量操作数　[代码](https://github.com/riscv/riscv-arch-test/blob/a0ae0d44ec01d2e0ba8ef9cbe8f0494e21d4a840/generators/testgen/src/testgen/formatters/types/fvvf_type.py#L189) | 在 ELEN=32 下跳过一条 .vf 用例，核对后续第一条和末条 fs1 与生成数据对应。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/a0ae0d44ec01d2e0ba8ef9cbe8f0494e21d4a840/generators/testgen/src/testgen/formatters/types/fvvf_type.py#L142) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/a0ae0d44ec01d2e0ba8ef9cbe8f0494e21d4a840/generators/testgen/src/testgen/formatters/types/fvvf_type.py#L216) | — | 待认领 | — |
| `3477-03` | 未跳过的路径　[代码](https://github.com/riscv/riscv-arch-test/blob/a0ae0d44ec01d2e0ba8ef9cbe8f0494e21d4a840/generators/testgen/src/testgen/asm/vector_helpers.py#L702-L713) | 让全部 ELEN、VLEN 条件满足，检查正常分支仅由加载指令推进数据指针。对照生成数据和实际 fs1 序列，确认没有重复推进。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/a0ae0d44ec01d2e0ba8ef9cbe8f0494e21d4a840/generators/testgen/src/testgen/data/state.py#L157-L161) | — | 待认领 | — |

### PR 3475

**[按异常类型判定 mtval、stval、vstval 的零值是否合法](https://github.com/riscv/riscv-arch-test/pull/3475)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3475/files) · 汇总第 86 项 · `f40c9c64` · 直接认领 · 复审 · [原修改意见](https://github.com/riscv/riscv-arch-test/pull/3475#pullrequestreview-6380983988) · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　U-4。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3475-01` | 签名比较　[代码](https://github.com/riscv/riscv-arch-test/blob/f40c9c647b438680d7f30a8db8cf143420482a12/tests/env/signature.h#L151-L188) | 比较精确相等、允许置零、错误非零值及合法的无效地址转换。xEPC 不新增置零特例，仍保留地址转换规则。核对直接通过的比较前缀均执行四条指令。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/f40c9c647b438680d7f30a8db8cf143420482a12/tests/env/rvtest_trap_handler.h#L2504) | — | 待认领 | — |
| `3475-02` | 断点与强制上报　[代码](https://github.com/riscv/riscv-arch-test/blob/f40c9c647b438680d7f30a8db8cf143420482a12/tests/env/rvtest_trap_handler.h#L2598-L2625) | 按 Sstvala、Shvstvala 和 SDTRIG_IMPRECISE_XEPC 的组合，对照 ebreak、c.ebreak、mcontrol6 命中及软件检查异常，确认不能用零值掩盖必须上报的信息。 | — | 待认领 | — |
| `3475-03` | 虚拟化状态　[代码](https://github.com/riscv/riscv-arch-test/blob/f40c9c647b438680d7f30a8db8cf143420482a12/tests/env/signature.h#L367-L396) | 对 M、HS 入口列出 xtval 与 GVA 的真值表。参考值非零而 DUT 省略地址时要求 GVA=0，参考地址也为零时允许 0 或参考 GVA。核对能否简化判断并保持相同结果。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/f40c9c647b438680d7f30a8db8cf143420482a12/tests/env/rvtest_trap_handler.h#L2474) | — | 待认领 | — |
| `3475-04` | 配置回归　[代码](https://github.com/riscv/riscv-arch-test/blob/f40c9c647b438680d7f30a8db8cf143420482a12/config/cores/veer-el2/ci.yaml#L10-L17) | 比对 VeeR-EL2 的排除项，确认重新启用的测试由本次 xtval 修改覆盖。 | — | 待认领 | — |

## 其余初审

### PR 3473

**[Zicfiss 的 ssp 读值与 SSRDP 状态转换](https://github.com/riscv/riscv-arch-test/pull/3473)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3473/files) · 汇总第 2 项 · `42224447` · 直接认领 · 初审 · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3473-01` | ssp 的读改写　[代码](https://github.com/riscv/riscv-arch-test/blob/422244476c14445e8ae021be86df850769ce50e7/generators/testgen/src/testgen/priv/extensions/Zicfiss.py#L1668-L1693) | 检查 U 态六种 CSR 读改写，确认返回的旧 ssp 先写入签名，再独立回读更新值。对低位写 1 的变体检查相应低位读零。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/422244476c14445e8ae021be86df850769ce50e7/generators/testgen/src/testgen/priv/extensions/Zicfiss.py#L1699-L1713) | — | 待认领 | — |
| `3473-02` | SSRDP 状态转换　[代码](https://github.com/riscv/riscv-arch-test/blob/422244476c14445e8ae021be86df850769ce50e7/generators/testgen/src/testgen/priv/extensions/Zicfiss.py#L183-L205) | 对照 S/U 的零指针、未映射指针及配对压栈、出栈，核对每次 SSRDP 的 rd 与 ssp。禁用时预置 rd 非零，确认指令确实写零。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/422244476c14445e8ae021be86df850769ce50e7/generators/testgen/src/testgen/priv/extensions/Zicfiss.py#L1074) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/422244476c14445e8ae021be86df850769ce50e7/generators/testgen/src/testgen/priv/extensions/Zicfiss.py#L1311) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/422244476c14445e8ae021be86df850769ce50e7/generators/testgen/src/testgen/priv/extensions/Zicfiss.py#L1872) | — | 待认领 | — |

### PR 3464

**[清理测试无意设置的页表项保留位](https://github.com/riscv/riscv-arch-test/pull/3464)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3464/files) · 汇总第 3 项 · `2074e2a7` · 直接认领 · 初审 · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3464-01` | 页表构造　[代码](https://github.com/riscv/riscv-arch-test/blob/2074e2a74308aa82b234eaa9aad5749c7eaf74d5/generators/testgen/src/testgen/priv/extensions/sv/page_tables.py#L269-L275) | 用 PA[63:56] 非零的地址比对 PTE_SETUP_RV64 和 Python 生成路径。检查 PPN 只保留 PA[55:12]，再合入权限位，RV32 不受影响。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/2074e2a74308aa82b234eaa9aad5749c7eaf74d5/tests/env/rvtest_macros.h#L83-L89) | — | 待认领 | — |
| `3464-02` | 保留位专测　[代码](https://github.com/riscv/riscv-arch-test/blob/2074e2a74308aa82b234eaa9aad5749c7eaf74d5/generators/testgen/src/testgen/priv/extensions/sv/Sv.py#L501-L514) | 核查末级非叶项及 Zicfiss 的 XWR=000 路径清除意外的 U 位。确认 D/A/U、保留位、Svpbmt、Svnapot 和 H 的专测仍能触发目标异常。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/2074e2a74308aa82b234eaa9aad5749c7eaf74d5/generators/testgen/src/testgen/priv/extensions/sv/Sv.py#L480-L498) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/2074e2a74308aa82b234eaa9aad5749c7eaf74d5/generators/testgen/src/testgen/priv/extensions/Zicfiss.py#L1992-L1995) | — | 待认领 | — |
| `3464-03` | 采样与平台回归　[代码](https://github.com/riscv/riscv-arch-test/blob/2074e2a74308aa82b234eaa9aad5749c7eaf74d5/coverpoints/priv/Sv_coverage.svh#L143-L148) | 对照修改后的 Sv 与 Zicbo 计划和覆盖，区分页表改动和 #3462 更新 BlackParrot 带来的结果变化。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/2074e2a74308aa82b234eaa9aad5749c7eaf74d5/coverpoints/general/RISCV_coverage_sv_zicbo_coverpoints.svh#L30-L31) | — | 待认领 | — |

### PR 3445

**[修复指针掩码测试中用户态签名区访问与框架异常处理](https://github.com/riscv/riscv-arch-test/pull/3445)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3445/files) · 汇总第 5 项 · `1d05d254` · 直接认领 · 初审 · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3445-01` | 用户页边界　[代码](https://github.com/riscv/riscv-arch-test/blob/1d05d2548a57edf6c543b1767cd837f95df2e9e1/generators/testgen/src/testgen/priv/extensions/ZpmCommon.py#L368-L375) | 对照页首与范围中途重叠两种布局，确认 fp_sigupd_temp 在 U 态和 MPRV 模拟 U 态下可读写。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/1d05d2548a57edf6c543b1767cd837f95df2e9e1/generators/testgen/src/testgen/priv/extensions/ZpmCommon.py#L1305-L1312) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/1d05d2548a57edf6c543b1767cd837f95df2e9e1/generators/testgen/src/testgen/priv/extensions/Ssnpm.py#L140) | — | 待认领 | — |
| `3445-02` | 框架数据故障　[代码](https://github.com/riscv/riscv-arch-test/blob/1d05d2548a57edf6c543b1767cd837f95df2e9e1/framework/src/act/trap_report.py#L154-L171) | 用 RV32、RV64 参考签名核对临时区、失败暂存区及签名区的首尾地址。确认框架数据故障阻断构建，测试主动触发的 scratch 故障保留。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/1d05d2548a57edf6c543b1767cd837f95df2e9e1/framework/src/act/trap_report.py#L104-L116) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/1d05d2548a57edf6c543b1767cd837f95df2e9e1/framework/src/act/build_plan.py#L84-L87) | — | 待认领 | — |
| `3445-03` | 平台排除项　[代码](https://github.com/riscv/riscv-arch-test/blob/1d05d2548a57edf6c543b1767cd837f95df2e9e1/config/qemu/ci.yaml#L169-L181) | 核对 QEMU 排除项保持不变。区分 pmm00 的 SSPUSH 故障后 htinst 非零和 pmm10 额外涉及的 ssp 指针掩码错误，核查注释所引补丁。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/1d05d2548a57edf6c543b1767cd837f95df2e9e1/config/qemu/ci.yaml#L240-L241) | — | 待认领 | — |

### PR 3443

**[Zicfiss 异常与 S/U 态陷阱恢复](https://github.com/riscv/riscv-arch-test/pull/3443)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3443/files) · 汇总第 6 项 · `d51bde9d` · 直接认领 · 初审 · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3443-01` | 故障恢复与重试　[代码](https://github.com/riscv/riscv-arch-test/blob/d51bde9d3bb48d81e8a6b461b7d92dc49025dfee/generators/testgen/src/testgen/priv/extensions/ZicfissRecovery.py#L176-L190) | 检查 SSPUSH、SSPOPCHK 故障时 ssp 不变，修复并回读 mepc 后重试同一指令。核对寄存器、栈内容与 ssp 仅更新一次，并检查自定义 M 态处理程序能否恢复。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/d51bde9d3bb48d81e8a6b461b7d92dc49025dfee/generators/testgen/src/testgen/priv/extensions/ZicfissRecovery.py#L203-L214) | — | 待认领 | — |
| `3443-02` | 访客地址翻译　[代码](https://github.com/riscv/riscv-arch-test/blob/d51bde9d3bb48d81e8a6b461b7d92dc49025dfee/generators/testgen/src/testgen/priv/extensions/ZicfissPmp.py#L276-L291) | 在 VS、VU 中分别拒绝 VS 阶段和 G 阶段页表访问，再检查启用 Svadu 时更新 A 位遇只读 PMP 的分支。核对陷阱目标、异常码和恢复路径。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/d51bde9d3bb48d81e8a6b461b7d92dc49025dfee/generators/testgen/src/testgen/priv/extensions/ZicfissPmp.py#L306-L323) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/d51bde9d3bb48d81e8a6b461b7d92dc49025dfee/generators/testgen/src/testgen/priv/extensions/ZicfissGuestVm.py#L7-L11) | — | 待认领 | — |
| `3443-03` | PMP 与覆盖　[代码](https://github.com/riscv/riscv-arch-test/blob/d51bde9d3bb48d81e8a6b461b7d92dc49025dfee/coverpoints/priv/Zicfiss_coverage.svh#L171-L186) | 核对栈数据或页表被 PMP 拒绝时，SSPOPCHK 也报异常码 7。另查作者报告未命中的 6 项，分别是页首的 3 种弹栈和页尾的 3 种压栈。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/d51bde9d3bb48d81e8a6b461b7d92dc49025dfee/coverpoints/priv/Zicfiss_coverage.svh#L320) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/d51bde9d3bb48d81e8a6b461b7d92dc49025dfee/generators/testgen/src/testgen/priv/extensions/ZicfissPmp.py#L282-L290) | — | 待认领 | — |

### PR 3394

**[Vls 带掩码跨步加载的不访问场景](https://github.com/riscv/riscv-arch-test/pull/3394)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3394/files) · 汇总第 28 项 · `9baefb4b` · 先查重 · 初审 · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　ExceptionsVls-4、ExceptionsVls-6。相关 Issue　#3379。

先对照 [#3040](https://github.com/riscv/riscv-arch-test/issues/3040) 和[维护者意见](https://github.com/riscv/riscv-arch-test/pull/3394#issuecomment-7518838159)，确认哪些掩码访存场景尚缺验证。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3394-01` | 掩码关闭访存　[代码](https://github.com/riscv/riscv-arch-test/blob/9baefb4b84faae9225af9c12854061576b730a95/generators/testgen/src/testgen/coverpoints/vector/cp_exceptionsv_masked_no_access.py#L31-L44) | 先确认 vlse32.v 实际 vl=2 且平台定义加载故障地址。令元素 1 指向该地址、v0[1:0]=01，核对元素 0 的值并确认无异常。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/9baefb4b84faae9225af9c12854061576b730a95/generators/testgen/src/testgen/coverpoints/vector/cp_exceptionsv_masked_no_access.py#L53-L57) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/9baefb4b84faae9225af9c12854061576b730a95/generators/testgen/src/testgen/coverpoints/vector/cp_exceptionsv_masked_no_access.py#L63-L86) | — | 先查重 | — |
| `3394-02` | 掩码开启访存　[代码](https://github.com/riscv/riscv-arch-test/blob/9baefb4b84faae9225af9c12854061576b730a95/generators/testgen/src/testgen/coverpoints/vector/cp_exceptionsv_masked_no_access.py#L63-L85) | 保持基址与步长不变，改 v0[1:0]=10。核对加载访问故障、恢复路径及 vstart 从 0 变为 1，确认在下一条向量指令前已保存该值。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/9baefb4b84faae9225af9c12854061576b730a95/generators/coverage/src/covergroupgen/templates/vector/priv/cp_exceptionsv_masked_no_access.sv#L54-L69) | — | 先查重 | — |
| `3394-03` | 覆盖采样　[代码](https://github.com/riscv/riscv-arch-test/blob/9baefb4b84faae9225af9c12854061576b730a95/generators/coverage/src/covergroupgen/templates/vector/priv/cp_exceptionsv_masked_no_access.sv#L43-L69) | 检查执行前掩码、向量状态和元素 1 地址，与执行后的异常码及 vstart 属于同一条指令。用 csr_wb 区分本次写入的 mcause、scause 和历史值。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/9baefb4b84faae9225af9c12854061576b730a95/generators/coverage/src/covergroupgen/templates/vector/priv/cp_exceptionsv_masked_no_access.sv#L72-L88) | — | 先查重 | — |

### PR 3388

**[从 vl_lmul_max 生成 cr_vl_lmul 覆盖点](https://github.com/riscv/riscv-arch-test/pull/3388)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3388/files) · 汇总第 10 项 · `45bf5a65` · 直接认领 · 初审 · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3388-01` | LMUL 上限　[代码](https://github.com/riscv/riscv-arch-test/blob/45bf5a651a89a5c5d8498a4e546d60d8ba467450/generators/testgen/src/testgen/coverpoints/vector/cr_vl_lmul.py#L82-L93) | 按后缀和 SEW 复算 LMUL 上限，检查 EEW 大于 SEW 时的 EMUL 换算。再独立核对 ELEN、VLEN 对分数 LMUL 和元素组的限制。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/45bf5a651a89a5c5d8498a4e546d60d8ba467450/generators/coverage/src/covergroupgen/generate.py#L230-L254) | — | 待认领 | — |
| `3388-02` | 模板替换　[代码](https://github.com/riscv/riscv-arch-test/blob/45bf5a651a89a5c5d8498a4e546d60d8ba467450/generators/coverage/src/covergroupgen/generate.py#L250-L282) | 从旧模板抽查普通、受限 LMUL、受限 EMUL 和 EGS 四类交叉。对比条件宏、bins 及 VLMAX 不足以区分多个 vl 时的 ignore_bins。 | — | 待认领 | — |
| `3388-03` | 构建依赖　[代码](https://github.com/riscv/riscv-arch-test/blob/45bf5a651a89a5c5d8498a4e546d60d8ba467450/Makefile#L202-L212) | 先做干净构建，再只改上限函数，检查测试与覆盖是否同时重建。结合评审意见，检查 covergroupgen 直接依赖 testgen 的影响及解耦方案。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/45bf5a651a89a5c5d8498a4e546d60d8ba467450/generators/coverage/pyproject.toml#L23-L27) | — | 待认领 | — |

### PR 3387

**[LMUL=8 时的向量加宽归约](https://github.com/riscv/riscv-arch-test/pull/3387)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3387/files) · 汇总第 29 项 · `8014fc22` · 先协调 · 初审 · [返回索引](#任务索引)

上游已邀请其他评审人，先看尚未解决的意见。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3387-01` | 整数加宽归约　[代码](https://github.com/riscv/riscv-arch-test/blob/8014fc22be1c82aa4528c336ae3396aaded20cd3/testplans/Zve32x.csv#L172-L173) | 对照 Zve32x、Zve64x 的 vwredsum 和 vwredsumu，检查 LMUL=8 时 vs2 分组与单元素源、目的寄存器。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/8014fc22be1c82aa4528c336ae3396aaded20cd3/testplans/Zve64x.csv#L166-L167) | — | 先协调 | — |
| `3387-02` | 浮点加宽归约　[代码](https://github.com/riscv/riscv-arch-test/blob/8014fc22be1c82aa4528c336ae3396aaded20cd3/testplans/Zve64d.csv#L60-L62) | 分别抽查 Zvfh、Zve64d 的有序和无序加宽归约，确认实际运行 LMUL=8 时 cr_vl_lmul 与 cr_vtype_agnostic 都新增并命中对应覆盖项。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/8014fc22be1c82aa4528c336ae3396aaded20cd3/testplans/Zvfh.csv#L60-L62) | — | 先协调 | — |

### PR 3375

**[SsstrictV 索引段存储重叠场景中区分 SEW 与索引 EEW](https://github.com/riscv/riscv-arch-test/pull/3375)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3375/files) · 汇总第 30 项 · `ecf99044` · 等规范 · 初审 · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　SsstrictV-6。相关 Issue　#2628。

等待 [ISA 手册讨论 #3258](https://github.com/riscv/riscv-isa-manual/issues/3258) 明确适用条件，先记录两类编码的差异。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3375-01` | 同宽重叠　[代码](https://github.com/riscv/riscv-arch-test/blob/ecf99044d49c40747c746b31451999b156936ab7/generators/testgen/scripts/priv/cp_ssstrictv_ls_seg_idx_overlap_family.py#L1-L10) | 按 [#2628](https://github.com/riscv/riscv-arch-test/issues/2628) 用同宽的 vs3、vs2 重叠作合法对照，区分段加载的目的寄存器重叠限制。异宽保留编码是否必须触发异常，待规范讨论确认。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/ecf99044d49c40747c746b31451999b156936ab7/generators/testgen/scripts/priv/cp_ssstrictv_ls_seg_idx_overlap_family.py#L30-L37) | — | 等规范 | — |
| `3375-02` | 异宽重叠　[代码](https://github.com/riscv/riscv-arch-test/blob/ecf99044d49c40747c746b31451999b156936ab7/generators/testgen/scripts/priv/cp_ssstrictv_ls_seg_idx_overlap_family.py#L30-L37) | 分别按 LMUL=1、2 展开段数和寄存器范围。索引 EEW=32 时取 SEW=16，其余取 32，复算 EMUL 并检查重叠寄存器确实以两种宽度读取。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/ecf99044d49c40747c746b31451999b156936ab7/generators/testgen/scripts/priv/cp_ssstrictv_ls_seg_idx_overlap_family.py#L44-L64) | — | 等规范 | — |

### PR 3321

**[补充双重陷阱、计数器溢出及 Zicfilp_H 等测试](https://github.com/riscv/riscv-arch-test/pull/3321)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3321/files) · 汇总第 31 项 · `55c5e51d` · 先对照前置 PR · 初审 · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　Zicfilp-4。评论补充　SR-5。

先对照 [#3197](#pr-3197)，只评本 PR 新增的改动。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3321-01` | 双重陷阱　[代码](https://github.com/riscv/riscv-arch-test/blob/55c5e51d4bdbcc1643daa3b4a71f757f34b6de9a/generators/testgen/src/testgen/priv/extensions/Ssdbltrp.py#L441-L460) | 相对 #3197 分别跟踪 S/HS 和 VS 的 SDT、DTE 和委托。用断点与加载故障核对双陷阱进 M 时 mcause=16、mtval2 保留原异常码，并对照未委托时的普通陷阱。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/55c5e51d4bdbcc1643daa3b4a71f757f34b6de9a/generators/testgen/src/testgen/priv/extensions/Ssdbltrp.py#L540-L549) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/55c5e51d4bdbcc1643daa3b4a71f757f34b6de9a/generators/testgen/src/testgen/priv/extensions/Ssdbltrp.py#L725-L730) | — | 待认领 | — |
| `3321-02` | 计数器溢出　[代码](https://github.com/riscv/riscv-arch-test/blob/55c5e51d4bdbcc1643daa3b4a71f757f34b6de9a/generators/testgen/src/testgen/priv/extensions/Sscofpmf.py#L1350-L1364) | 对照 CDE=0 时 VS 读 scountovf 受 mcounteren、hcounteren 屏蔽，CDE=1 时读触发虚拟指令，写均报非法指令。再核对 VSINH、VUINH 不抑制 HS/U 计数。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/55c5e51d4bdbcc1643daa3b4a71f757f34b6de9a/generators/testgen/src/testgen/priv/extensions/Sscofpmf.py#L1302-L1323) | — | 待认领 | — |
| `3321-03` | 落点状态　[代码](https://github.com/riscv/riscv-arch-test/blob/55c5e51d4bdbcc1643daa3b4a71f757f34b6de9a/generators/testgen/src/testgen/priv/extensions/Zicfilp.py#L1107-L1127) | 关闭各级 LPE，预置 SPELP=1。令 VS、VU 的断点分别进入 VS 和 HS，核对陷阱入口已将 SPELP 覆写为 0，并在 SRET 前采样。 | — | 待认领 | — |

### PR 3320

**[Exceptions_H 的压缩、Zcb 及 AMO 指令 xtinst](https://github.com/riscv/riscv-arch-test/pull/3320)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3320/files) · 汇总第 32 项 · `92a3fa9f` · 先对照前置 PR · 初审 · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　DM-8。

先对照 [#3061](#pr-3061)，只评本 PR 新增的改动。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3320-01` | 压缩指令转换　[代码](https://github.com/riscv/riscv-arch-test/blob/92a3fa9f03ea8f1a7107541e654f3544a1bb3fa1/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsHCommon.py#L389-L409) | 对照 #3061 的新增项，检查 c.ld、c.sd 仅在 RV64 生成，Zcb 字节和半字指令归入相应加载、存储组。核对 htinst 为零或合法转换编码。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/92a3fa9f03ea8f1a7107541e654f3544a1bb3fa1/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsH.py#L223-L224) | — | 待认领 | — |
| `3320-02` | AMO 转换　[代码](https://github.com/riscv/riscv-arch-test/blob/92a3fa9f03ea8f1a7107541e654f3544a1bb3fa1/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsHCommon.py#L324-L384) | 分别核对 AMOSWAP、LR/SC 和 AMOCAS 的宽度条件、寄存器及 aq、rl 位。非零转换须保留排序位，并确认本次未把 AMOCAS.D 的 RV64 单寄存器写法用于 RV32。 | — | 待认领 | — |
| `3320-03` | M 与 HS 路由　[代码](https://github.com/riscv/riscv-arch-test/blob/92a3fa9f03ea8f1a7107541e654f3544a1bb3fa1/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsHCommon.py#L437-L454) | 以 #3061 的路由为基线，令新增指令在 VS、hedeleg=0 下故障。按 medeleg 区分 HS 和 M，检查预写非零后 xtval2 清零，htinst、mtinst 为零或转换值。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/92a3fa9f03ea8f1a7107541e654f3544a1bb3fa1/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsH.py#L223-L224) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/92a3fa9f03ea8f1a7107541e654f3544a1bb3fa1/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsHSm.py#L196-L197) | — | 待认领 | — |

### PR 3317

**[VS/VU 态 Sdtrig 触发器测试](https://github.com/riscv/riscv-arch-test/pull/3317)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3317/files) · 汇总第 11 项 · `eb43e05b` · 直接认领 · 初审 · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　SdtrigS-3。评论补充　SP-9、SL-11。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3317-01` | 访客断点路由　[代码](https://github.com/riscv/riscv-arch-test/blob/eb43e05b44e8cdad4e8f40edf52e29288655c6d3/testplans/priv/Sdtrig_H.yaml#L39-L54) | 切换 VS/VU 使能与 hedeleg[3]，核对 mcontrol6、icount 断点进入 HS 或 VS。检查 HS 入口在 icount 的 stval=0 时 GVA 清零，写访客地址时 GVA 置位。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/eb43e05b44e8cdad4e8f40edf52e29288655c6d3/testplans/priv/Sdtrig_H.yaml#L26-L38) | — | 待认领 | — |
| `3317-02` | 上下文选择　[代码](https://github.com/riscv/riscv-arch-test/blob/eb43e05b44e8cdad4e8f40edf52e29288655c6d3/generators/testgen/src/testgen/priv/extensions/Sdtrig.py#L5107-L5124) | 对 mcontext、VMID、访客 ASID 分别构造匹配与失配，核对实现位宽与选择字段。另在 HS、M 检查写 hcontext 后与 mcontext 对应字段的别名关系。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/eb43e05b44e8cdad4e8f40edf52e29288655c6d3/generators/testgen/src/testgen/priv/extensions/Sdtrig.py#L5155-L5166) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/eb43e05b44e8cdad4e8f40edf52e29288655c6d3/generators/testgen/src/testgen/priv/extensions/Sdtrig.py#L5250-L5265) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/eb43e05b44e8cdad4e8f40edf52e29288655c6d3/testplans/priv/Sdtrig_HSm.yaml#L49-L54) | — | 待认领 | — |
| `3317-03` | 机器态触发　[代码](https://github.com/riscv/riscv-arch-test/blob/eb43e05b44e8cdad4e8f40edf52e29288655c6d3/testplans/priv/Sdtrig_HSm.yaml#L26-L47) | 分别跟踪 SSI 的 itrigger 和虚拟指令的 etrigger。原陷阱从 VS/VU 进入 HS，断点应在首条 HS 处理指令前进入 M。只置其他模式位时不应触发。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/eb43e05b44e8cdad4e8f40edf52e29288655c6d3/generators/testgen/src/testgen/priv/extensions/Sdtrig.py#L4987-L5012) | — | 待认领 | — |

### PR 3294

**[用共享数据槽支持 4096 位向量](https://github.com/riscv/riscv-arch-test/pull/3294)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3294/files) · 汇总第 33 项 · `2db7bf93` · 先对照前置 PR · 初审 · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。相关 Issue　#2804。

先对照 [#2970](#pr-2970)、[#2971](#pr-2971)，只评本 PR 新增的改动。 作者指定只看 5aaf7742fd 之后的改动。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3294-01` | 数据槽边界　[代码](https://github.com/riscv/riscv-arch-test/blob/2db7bf933324752b333432ee956c8fe2355b9412/generators/testgen/src/testgen/data/vector_data.py#L25-L36) | 只看 5aaf7742fd 后的增量。按每个操作数最大实际加载量复算 8 字节对齐偏移，核对 VLEN=4096 时整寄存器和加宽加载的末字节不越过各自 4 KiB 槽。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/2db7bf933324752b333432ee956c8fe2355b9412/generators/testgen/src/testgen/constants.py#L106-L110) | — | 待认领 | — |
| `3294-02` | 签名预留　[代码](https://github.com/riscv/riscv-arch-test/blob/2db7bf933324752b333432ee956c8fe2355b9412/generators/testgen/src/testgen/io/writer.py#L84-L91) | 对比 VLEN 128、1024、4096 时的 UDB_VLEN 表达式和签名末地址，确认没有重叠。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/2db7bf933324752b333432ee956c8fe2355b9412/generators/testgen/src/testgen/constants.py#L101-L110) | — | 待认领 | — |
| `3294-03` | 超限与诊断　[代码](https://github.com/riscv/riscv-arch-test/blob/2db7bf933324752b333432ee956c8fe2355b9412/generators/testgen/src/testgen/data/vector_data.py#L28-L36) | 分别测试单次加载超过 4 KiB 与配置 UDB_VLEN 大于 4096，检查各自在哪一层被拒绝，避免把加载量断言当作配置上限校验。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/2db7bf933324752b333432ee956c8fe2355b9412/generators/testgen/src/testgen/constants.py#L101-L110) | — | 待认领 | — |
| `3294-04` | 归约源寄存器　[代码](https://github.com/riscv/riscv-arch-test/blob/2db7bf933324752b333432ee956c8fe2355b9412/generators/testgen/src/testgen/formatters/types/fvvsr_type.py#L122-L129) | 对 vfredusum.vs 检查随机选择 vs1 时的装载和尾部填充不会破坏 vs2。再固定两源，确认 cmp_vs1_vs2 与三寄存器重合用例仍可生成。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/2db7bf933324752b333432ee956c8fe2355b9412/generators/testgen/src/testgen/instructions/vector_params.py#L430-L437) | — | 待认领 | — |

### PR 3281

**[限制三种 Sail 配置仅启用 Profile 必需扩展](https://github.com/riscv/riscv-arch-test/pull/3281)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3281/files) · 汇总第 34 项 · `3a4ac560` · 先协调 · 初审 · [返回索引](#任务索引)

上游已邀请其他评审人，先看尚未解决的意见。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3281-01` | Profile 扩展集合　[代码](https://github.com/riscv/riscv-arch-test/blob/3a4ac5609b7bee3ffbf305e24464701c4eedccf8/config/sail/sail-RVA20S64/sail-RVA20S64.yaml#L38-L40) | 对照 YAML 与 sail.json，检查 RVA20S64 默认关闭 Zihpm 和 Sv48，RVI20U32/U64 保留 I 和配置所需的 Sm，并确认未误启特权测试。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/3a4ac5609b7bee3ffbf305e24464701c4eedccf8/config/sail/sail-RVI20U32/sail-RVI20U32.yaml#L9-L11) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/3a4ac5609b7bee3ffbf305e24464701c4eedccf8/config/sail/sail-RVI20U64/sail-RVI20U64.yaml#L9-L11) | — | 先协调 | — |
| `3281-02` | 配置与实际测试　[代码](https://github.com/riscv/riscv-arch-test/blob/3a4ac5609b7bee3ffbf305e24464701c4eedccf8/config/sail/sail-RVI20U64/sail-RVI20U64.yaml#L65-L72) | 核对三组默认配置实际选中的套件。按 README 在 RVI20U64 恢复 Zicclsm，检查 MISALIGNED_LDST、异常优先级、拆分参数及 Sail 设置可一起通过验证。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/3a4ac5609b7bee3ffbf305e24464701c4eedccf8/config/sail/README.md#L7) | — | 先协调 | — |

### PR 3274

**[掩码地址符号位边界的未对齐访问](https://github.com/riscv/riscv-arch-test/pull/3274)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3274/files) · 汇总第 12 项 · `19266c9e` · 直接认领 · 初审 · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3274-01` | 跨界地址计算　[代码](https://github.com/riscv/riscv-arch-test/blob/19266c9e84bafbd421cf543be8bae8dabe2e5e80/generators/testgen/src/testgen/priv/extensions/ZpmCommon.py#L1069-L1094) | 分别用 Sv57 配 PMLEN=7、Sv48 配 PMLEN=16，逐字节复算掩码地址。对照有标签和无标签访问，核实跨到不相邻物理页后的两端数据。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/19266c9e84bafbd421cf543be8bae8dabe2e5e80/generators/testgen/src/testgen/priv/extensions/ZpmCommon.py#L1178-L1185) | — | 待认领 | — |
| `3274-02` | 权限与异常　[代码](https://github.com/riscv/riscv-arch-test/blob/19266c9e84bafbd421cf543be8bae8dabe2e5e80/generators/testgen/src/testgen/priv/extensions/SsnpmH.py#L1473-L1514) | 对照 U、S、MPRV 及 VS/VU 的 PMM 来源。两页有效时跨界访问应成功，清除高页叶项后应报页故障且 xtval 指向高页，区分只掩码起始地址造成的误报。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/19266c9e84bafbd421cf543be8bae8dabe2e5e80/generators/testgen/src/testgen/priv/extensions/ZpmCommon.py#L1178-L1185) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/19266c9e84bafbd421cf543be8bae8dabe2e5e80/generators/testgen/src/testgen/priv/extensions/ZpmCommon.py#L1202-L1213) | — | 待认领 | — |
| `3274-03` | 覆盖条件　[代码](https://github.com/riscv/riscv-arch-test/blob/19266c9e84bafbd421cf543be8bae8dabe2e5e80/coverpoints/priv/Ssnpm_coverage.svh#L60-L78) | 在允许硬件未对齐访存的配置下，按指令宽度计算末字节。检查首末字节的位 56 或位 47 是否翻转，确认普通未对齐访问不会误计入跨界覆盖。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/19266c9e84bafbd421cf543be8bae8dabe2e5e80/coverpoints/general/RISCV_coverage_pmm_coverpoints.svh#L293-L314) | — | 待认领 | — |

### PR 3273

**[遍历 scounteren 并从 Sm 检查性能计数器](https://github.com/riscv/riscv-arch-test/pull/3273)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3273/files) · 汇总第 13 项 · `3550603a` · 直接认领 · 初审 · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　Sscounterenw-2、Sscounterenw-3。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3273-01` | CSR 遍历上限　[代码](https://github.com/riscv/riscv-arch-test/blob/3550603aa5dc80b6f0450e9c92d1ea13403a63e1/generators/testgen/src/testgen/asm/csr.py#L277-L278) | 复核 end_bit 包含末位，确认 scounteren 到位 31 停止，其他调用者仍使用原范围。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/3550603aa5dc80b6f0450e9c92d1ea13403a63e1/generators/testgen/src/testgen/asm/csr.py#L380) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/3550603aa5dc80b6f0450e9c92d1ea13403a63e1/generators/testgen/src/testgen/asm/csr.py#L401) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/3550603aa5dc80b6f0450e9c92d1ea13403a63e1/generators/testgen/src/testgen/priv/extensions/Sscounterenw.py#L29) | — | 待认领 | — |
| `3273-02` | 计数器探测　[代码](https://github.com/riscv/riscv-arch-test/blob/3550603aa5dc80b6f0450e9c92d1ea13403a63e1/generators/testgen/src/testgen/priv/extensions/SscounterenwSm.py#L16-L30) | 确认探测仅在独立的 Sm 套件执行。RV32 合并两半读数，读零时跳过约束，非零时进入 S 态检查使能位。核对卡死位记录编号，返回 M 后再清零。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/3550603aa5dc80b6f0450e9c92d1ea13403a63e1/generators/testgen/src/testgen/priv/extensions/SscounterenwSm.py#L40-L74) | — | 待认领 | — |
| `3273-03` | 覆盖采样　[代码](https://github.com/riscv/riscv-arch-test/blob/3550603aa5dc80b6f0450e9c92d1ea13403a63e1/coverpoints/priv/SscounterenwSm_coverage.svh#L13-L35) | 抽查位 3 与 31，核对 S 态连续 SLLI、AND 的移位数及 scounteren 位。RV32 分别测试仅高半非零和两半全零，后者不应命中。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/3550603aa5dc80b6f0450e9c92d1ea13403a63e1/generators/testgen/src/testgen/priv/extensions/SscounterenwSm.py#L51-L58) | — | 待认领 | — |

### PR 3259

**[Sdtrig 跳过由模拟路径改道的 etrigger 场景](https://github.com/riscv/riscv-arch-test/pull/3259)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3259/files) · 汇总第 14 项 · `3222c25d` · 直接认领 · 初审 · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3259-01` | 转入 M 态的判定　[代码](https://github.com/riscv/riscv-arch-test/blob/3222c25d1715a5396d931c6ba04307f68dc9c664/tests/env/riscv_arch_test.h#L18-L28) | 分别启用 time CSR 模拟和不可见陷阱处理器，检查仅支持 S 时定义 RVTEST_ILLEGAL_THROUGH_M。核对读取 sail_macros.h 前已保存条件，两种构建跳过同一组用例。 | — | 待认领 | — |
| `3259-02` | 跳过的用例范围　[代码](https://github.com/riscv/riscv-arch-test/blob/3222c25d1715a5396d931c6ba04307f68dc9c664/generators/testgen/src/testgen/priv/extensions/SdtrigCommon.py#L4062-L4074) | 在 S/U 同时切换 tdata1.priv 和重入策略。检查经 M 改道且使用 Use_tcontrol 时，仅跳过目标和实际异常码同为 2 的匹配用例，Use_interrupt_enables 路径仍保留。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/3222c25d1715a5396d931c6ba04307f68dc9c664/generators/testgen/src/testgen/priv/extensions/SdtrigCommon.py#L4103-L4107) | — | 待认领 | — |

### PR 3256

**[适配部分 medeleg 位不可委托的实现](https://github.com/riscv/riscv-arch-test/pull/3256)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3256/files) · 汇总第 15 项 · `71f0826a` · 直接认领 · 初审 · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　Exceptions-47。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3256-01` | 不可委托异常　[代码](https://github.com/riscv/riscv-arch-test/blob/71f0826a0842271f7c4041e56026a6d766008435/coverpoints/general/RISCV_coverage_hypervisor.svh#L41-L54) | 区分 medeleg 位只读零与可委托但当前写零。核对 s_trap 仅在本条写 mcause、异常码小于 32 且对应位不可委托时采用 M 态记录，其余检查 scause 写回。 | — | 待认领 | — |
| `3256-02` | 实际陷阱记录　[代码](https://github.com/riscv/riscv-arch-test/blob/71f0826a0842271f7c4041e56026a6d766008435/coverpoints/priv/Sv_coverage.svh#L387-L395) | 连续执行一次故障和一次正常访问，确认采样不会沿用上条记录留下的 scause。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/71f0826a0842271f7c4041e56026a6d766008435/coverpoints/general/RISCV_coverage_hypervisor.svh#L49-L54) | — | 待认领 | — |
| `3256-03` | 覆盖可达性　[代码](https://github.com/riscv/riscv-arch-test/blob/71f0826a0842271f7c4041e56026a6d766008435/coverpoints/priv/Sv_coverage.svh#L1383-L1389) | 抽查新增 medeleg=0、单位置位和全部启用三类场景。核对位 12、13、15 与取指、加载、存储页故障的覆盖条件，确认只排除配置不可达项。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/71f0826a0842271f7c4041e56026a6d766008435/generators/testgen/src/testgen/priv/extensions/sv/Sv_Exceptions.py#L24) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/71f0826a0842271f7c4041e56026a6d766008435/generators/testgen/src/testgen/priv/extensions/sv/Sv_Exceptions.py#L285) | — | 待认领 | — |

### PR 3253

**[避免等待 mideleg 无法委托的中断](https://github.com/riscv/riscv-arch-test/pull/3253)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3253/files) · 汇总第 35 项 · `61fa7c98` · 先对照前置 PR · 初审 · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　InterruptsSm-1、InterruptsSm-6。

先对照 [#3156](#pr-3156)，只评本 PR 新增的改动。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3253-01` | WFI 唤醒路径　[代码](https://github.com/riscv/riscv-arch-test/blob/61fa7c98e12f363f8d0ace7698384e57e7038434/generators/testgen/src/testgen/priv/extensions/Interrupts.py#L53-L60) | 分别使 mideleg[5] 可写和只读零，检查 S/VS 的 WFI 不等待永远不可见的 STI。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/61fa7c98e12f363f8d0ace7698384e57e7038434/generators/testgen/src/testgen/priv/extensions/Interrupts.py#L210-L213) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/61fa7c98e12f363f8d0ace7698384e57e7038434/generators/testgen/src/testgen/priv/extensions/Interrupts.py#L256-L259) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/61fa7c98e12f363f8d0ace7698384e57e7038434/coverpoints/priv/Interrupts_coverage.svh#L653-L661) | — | 待认领 | — |
| `3253-02` | 计数器定时等待　[代码](https://github.com/riscv/riscv-arch-test/blob/61fa7c98e12f363f8d0ace7698384e57e7038434/generators/testgen/src/testgen/priv/extensions/ZicntrCommon.py#L481-L498) | 对 S_Zicntr 分别切换 mideleg[1] 和 [5]。核对 SSIP 已挂起的 pending 用例与 Sstc 定时唤醒的 wake 用例各自跳过或执行，互不误排。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/61fa7c98e12f363f8d0ace7698384e57e7038434/coverpoints/priv/S_coverage.svh#L1439-L1450) | — | 待认领 | — |
| `3253-03` | 覆盖与选择　[代码](https://github.com/riscv/riscv-arch-test/blob/61fa7c98e12f363f8d0ace7698384e57e7038434/coverpoints/priv/Interrupts_coverage.svh#L84-L123) | 按 INTR_S_DELEG 核对 SSI、STI、SEI、LCOFI 的全委托和全使能覆盖。关闭某位后对照实际指令与覆盖门槛，标出仍选中但没有目标指令的文件。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/61fa7c98e12f363f8d0ace7698384e57e7038434/tests/env/derived_config.svh#L206-L211) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/61fa7c98e12f363f8d0ace7698384e57e7038434/coverpoints/priv/Interrupts_coverage.svh#L653-L661) | — | 待认领 | — |

### PR 3244

**[CSR 写入或 xRET 使能后立即响应中断](https://github.com/riscv/riscv-arch-test/pull/3244)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3244/files) · 汇总第 36 项 · `42495da4` · 先对照前置 PR · 初审 · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。评论补充　X10。

先对照 [#3156](#pr-3156)，只评本 PR 新增的改动。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3244-01` | 陷阱记录格式　[代码](https://github.com/riscv/riscv-arch-test/blob/42495da447b95ceeb2112e4e1a5baa7bd3785654/tests/env/rvtest_trap_handler.h#L2727-L2745) | 分别检查普通与 H 配置下的 5 字和 7 字中断记录，确认取消采样后填零，异常记录长度不变。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/42495da447b95ceeb2112e4e1a5baa7bd3785654/tests/env/rvtest_trap_handler.h#L2335-L2336) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/42495da447b95ceeb2112e4e1a5baa7bd3785654/generators/testgen/src/testgen/priv/extensions/InterruptsCommon.py#L221-L236) | — | 待认领 | — |
| `3244-02` | CSR 使能时机　[代码](https://github.com/riscv/riscv-arch-test/blob/42495da447b95ceeb2112e4e1a5baa7bd3785654/generators/testgen/src/testgen/priv/extensions/Interrupts.py#L223-L242) | 分别以写 sie、sstatus 打开使能和写 sip 挂起中断，检查保存的 xEPC 指向紧随其后的标签。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/42495da447b95ceeb2112e4e1a5baa7bd3785654/generators/testgen/src/testgen/priv/extensions/Interrupts.py#L253-L257) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/42495da447b95ceeb2112e4e1a5baa7bd3785654/generators/testgen/src/testgen/priv/extensions/InterruptsCommon.py#L221-L236) | — | 待认领 | — |
| `3244-03` | 返回指令时机　[代码](https://github.com/riscv/riscv-arch-test/blob/42495da447b95ceeb2112e4e1a5baa7bd3785654/generators/testgen/src/testgen/priv/extensions/InterruptsCommon.py#L539-L546) | 令 xPIE 分别为 0 和 1，检查 mret、sret 同模式返回时中断是否恰在目标地址被接收，排除延迟一条指令。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/42495da447b95ceeb2112e4e1a5baa7bd3785654/generators/testgen/src/testgen/priv/extensions/InterruptsCommon.py#L590-L595) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/42495da447b95ceeb2112e4e1a5baa7bd3785654/generators/testgen/src/testgen/priv/extensions/InterruptsSm.py#L363) | — | 待认领 | — |
| `3244-04` | 报告解析　[代码](https://github.com/riscv/riscv-arch-test/blob/42495da447b95ceeb2112e4e1a5baa7bd3785654/framework/src/act/trap_report.py#L205-L207) | 混排异常与中断记录，检查 4、5、6、7 字长度、零值占位和标签定位，拒绝非整字的伪长度。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/42495da447b95ceeb2112e4e1a5baa7bd3785654/framework/src/act/trap_report.py#L226-L229) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/42495da447b95ceeb2112e4e1a5baa7bd3785654/framework/src/act/trap_report.py#L236-L237) | — | 待认领 | — |

### PR 3235

**[向量基础访存测试随机化起始偏移](https://github.com/riscv/riscv-arch-test/pull/3235)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3235/files) · 汇总第 37 项 · `76f19b8f` · 先对照前置 PR · 初审 · [返回索引](#任务索引)

先对照 [#3228](#pr-3228)、[#3206](#pr-3206)，只评本 PR 新增的改动。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3235-01` | 加载基址偏移　[代码](https://github.com/riscv/riscv-arch-test/blob/76f19b8fedb1e4cb6890171efcc853c92aa7ef01/generators/testgen/src/testgen/instructions/vector_params.py#L592-L603) | 抽查 0 和 511 两个端点，按 EEW 换算字节偏移，确认显式偏移、索引访存和长度套件不被改写。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/76f19b8fedb1e4cb6890171efcc853c92aa7ef01/generators/testgen/src/testgen/asm/vector_helpers.py#L231-L235) | — | 待认领 | — |
| `3235-02` | 负步长与整组边界　[代码](https://github.com/riscv/riscv-arch-test/blob/76f19b8fedb1e4cb6890171efcc853c92aa7ef01/generators/testgen/src/testgen/instructions/vector_params.py#L592-L603) | 按 vl=4、步长 −128 字节和八寄存器整组访问计算两端地址，与数据区和前置缓冲大小对照。 | — | 待认领 | — |
| `3235-03` | 漏写检测　[代码](https://github.com/riscv/riscv-arch-test/blob/76f19b8fedb1e4cb6890171efcc853c92aa7ef01/generators/testgen/src/testgen/asm/vector_helpers.py#L638-L642) | 在步长边界用例里令 vl=4，依次跳过一个活动元素的写回，确认预填、存储和回读指向同一偏移且签名可检出漏写。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/76f19b8fedb1e4cb6890171efcc853c92aa7ef01/generators/testgen/src/testgen/formatters/types/strided_store_vector_type.py#L108) | — | 待认领 | — |

### PR 3234

**[增强比较、裁剪及浮转整的随机向量数据](https://github.com/riscv/riscv-arch-test/pull/3234)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3234/files) · 汇总第 38 项 · `ad0ad3dc` · 先对照前置 PR · 初审 · [返回索引](#任务索引)

先对照 [#3226](#pr-3226)，只评本 PR 新增的改动。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3234-01` | 向量相等比较　[代码](https://github.com/riscv/riscv-arch-test/blob/ad0ad3dcf539d1979bf363d18f0e47e8545f7b35/generators/testgen/src/testgen/instructions/vector_data.py#L48-L65) | 用固定种子抽样整数、浮点比较的向量和标量形式及整数立即数形式，确认真、假两种结果都出现且显式边界保持原值。 | — | 待认领 | — |
| `3234-02` | 窄化裁剪　[代码](https://github.com/riscv/riscv-arch-test/blob/ad0ad3dcf539d1979bf363d18f0e47e8545f7b35/generators/testgen/src/testgen/coverpoints/vector/cr_vxrm_vs_reg_edges.py#L45-L47) | 对照三种移位来源，核对 vnclip 与 vnclipu 在各 vxrm 下的结果和饱和标志，保留非随机边界值。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/ad0ad3dcf539d1979bf363d18f0e47e8545f7b35/generators/testgen/src/testgen/coverpoints/vector/cr_vxrm_vs_reg_edges.py#L92-L93) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/ad0ad3dcf539d1979bf363d18f0e47e8545f7b35/generators/testgen/src/testgen/coverpoints/vector/cr_vxrm_vs_reg_edges.py#L136-L137) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/ad0ad3dcf539d1979bf363d18f0e47e8545f7b35/generators/testgen/src/testgen/instructions/vector_data.py#L76-L98) | — | 待认领 | — |
| `3234-03` | 浮点转整数　[代码](https://github.com/riscv/riscv-arch-test/blob/ad0ad3dcf539d1979bf363d18f0e47e8545f7b35/generators/testgen/src/testgen/data/shaped.py#L16-L20) | 抽查带小数、临近上限及溢出的输入，区分舍入与饱和，核对与 #3236 共用的转换函数。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/ad0ad3dcf539d1979bf363d18f0e47e8545f7b35/generators/testgen/src/testgen/data/shaped.py#L56-L64) | — | 待认领 | — |

### PR 3233

**[让 slide、vcompress 和 viota 实际搬移数据](https://github.com/riscv/riscv-arch-test/pull/3233)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3233/files) · 汇总第 39 项 · `c46475b7` · 先对照前置 PR · 初审 · [返回索引](#任务索引)

先对照 [#3234](#pr-3234)，只评本 PR 新增的改动。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3233-01` | 滑动偏移　[代码](https://github.com/riscv/riscv-arch-test/blob/c46475b7b39094ec7c6e5eaf517d3331c211e046/generators/testgen/src/testgen/coverpoints/vector/cp_custom_slide.py#L20-L27) | 对照 0、1、2、VLMAX/2、VLMAX−1 和 VLMAX，检查上滑未覆盖位置保持原值、下滑越界元素归零。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/c46475b7b39094ec7c6e5eaf517d3331c211e046/generators/testgen/src/testgen/coverpoints/vector/cp_custom_slide.py#L31-L39) | — | 待认领 | — |
| `3233-02` | 单元素移入与前缀计数　[代码](https://github.com/riscv/riscv-arch-test/blob/c46475b7b39094ec7c6e5eaf517d3331c211e046/generators/testgen/src/testgen/instructions/vector.py#L130-L139) | 比较 vl=1 与 VLMAX 下 slide1 和 viota 的输出，确认改变 vs2 会影响签名。 | — | 待认领 | — |
| `3233-03` | 向量压缩　[代码](https://github.com/riscv/riscv-arch-test/blob/c46475b7b39094ec7c6e5eaf517d3331c211e046/generators/testgen/src/testgen/instructions/vector_data.py#L158-L161) | 先核对基础用例确实选中元素 0，再用 VLMAX 下的稀疏掩码确认压缩后的顺序和未选元素的处理。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/c46475b7b39094ec7c6e5eaf517d3331c211e046/generators/testgen/src/testgen/instructions/vector.py#L140-L141) | — | 待认领 | — |

### PR 3225

**[提议引入 ACTBot 静态评审流程](https://github.com/riscv/riscv-arch-test/pull/3225)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3225/files) · 汇总第 17 项 · `0bd8b8dc` · 直接认领 · 初审 · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3225-01` | 评审范围　[代码](https://github.com/riscv/riscv-arch-test/blob/0bd8b8dc2db7e25105462f23501f6bc939223767/docs/ACTBot.md#L5-L6) | 用文档改动、生成器改动和混合改动对照评审层级，检查静态步骤与 CI 的职责是否清楚。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/0bd8b8dc2db7e25105462f23501f6bc939223767/docs/ACTBot.md#L37-L46) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/0bd8b8dc2db7e25105462f23501f6bc939223767/docs/ACTBot.md#L66-L68) | — | 待认领 | — |
| `3225-02` | 规则与证据　[代码](https://github.com/riscv/riscv-arch-test/blob/0bd8b8dc2db7e25105462f23501f6bc939223767/docs/ReviewRules.md#L103-L106) | 抽查一条覆盖规则和一条结果检查规则，核对每条意见能否定位到实际改动及可验证行为。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/0bd8b8dc2db7e25105462f23501f6bc939223767/docs/ReviewRules.md#L125-L127) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/0bd8b8dc2db7e25105462f23501f6bc939223767/docs/ReviewRules.md#L153-L155) | — | 待认领 | — |
| `3225-03` | 触发与适用范围　[代码](https://github.com/riscv/riscv-arch-test/blob/0bd8b8dc2db7e25105462f23501f6bc939223767/.claude/hooks/actbot-before-pr.sh#L5-L15) | 静态核对同一提交首次与再次创建 PR 的行为，检查仅在参数中出现命令字符串时是否误触发，区分提醒和强制评审。 | — | 待认领 | — |

### PR 3197

**[将规则驱动测试发现的缺口补入正式测试与覆盖点](https://github.com/riscv/riscv-arch-test/pull/3197)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3197/files) · 汇总第 40 项 · `400e3c28` · 先对照前置 PR · 初审 · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　PMP-2、Sscofpmf-1、Sv-6、Sv-9。相关 Issue　#740。

先对照 [#3030](#pr-3030)，只评本 PR 新增的改动。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3197-01` | PMP 边界　[代码](https://github.com/riscv/riscv-arch-test/blob/400e3c28c8d3d92f75fcf5f702622b480088d47d/testplans/priv/PMP_Sm.yaml#L74-L82) | 对照保留 XWR 与未实现的 A 模式，检查 RV64 的 NA4、TOR 半匹配在锁定位两种取值下都报访问故障，关闭 NAPOT 后保留独立场景。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/400e3c28c8d3d92f75fcf5f702622b480088d47d/testplans/priv/PMP_Sm.yaml#L263-L271) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/400e3c28c8d3d92f75fcf5f702622b480088d47d/testplans/priv/PMP_Sm.yaml#L10) | — | 待认领 | — |
| `3197-02` | 计数器禁止条件　[代码](https://github.com/riscv/riscv-arch-test/blob/400e3c28c8d3d92f75fcf5f702622b480088d47d/generators/testgen/src/testgen/priv/extensions/Sscofpmf.py#L337-L343) | 分别以 xINH 和 mcountinhibit 暂停计数，核对暂停期间原值保留，再验证 UINH 不会错误屏蔽 VU。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/400e3c28c8d3d92f75fcf5f702622b480088d47d/generators/testgen/src/testgen/priv/extensions/Sscofpmf.py#L374-L381) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/400e3c28c8d3d92f75fcf5f702622b480088d47d/generators/testgen/src/testgen/priv/extensions/Sscofpmf.py#L1265-L1277) | — | 待认领 | — |
| `3197-03` | 双重陷阱状态　[代码](https://github.com/riscv/riscv-arch-test/blob/400e3c28c8d3d92f75fcf5f702622b480088d47d/generators/testgen/src/testgen/priv/extensions/Ssdbltrp.py#L11-L14) | 比较从 HS、VS 执行 SRET 的返回目标，核对两级 SDT 应清除或保持的条件。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/400e3c28c8d3d92f75fcf5f702622b480088d47d/generators/testgen/src/testgen/priv/extensions/Ssdbltrp.py#L66-L75) | — | 待认领 | — |
| `3197-04` | 影子栈　[代码](https://github.com/riscv/riscv-arch-test/blob/400e3c28c8d3d92f75fcf5f702622b480088d47d/generators/testgen/src/testgen/priv/extensions/Zicfiss.py#L1908-L1915) | 核对 rd=rs2 时读回旧值与写入新值，再遍历 S、U 的四种 A/D 组合，确认影子栈写访问故障优先于页故障。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/400e3c28c8d3d92f75fcf5f702622b480088d47d/generators/testgen/src/testgen/priv/extensions/Zicfiss.py#L2123-L2136) | — | 待认领 | — |
| `3197-05` | 落点保护　[代码](https://github.com/riscv/riscv-arch-test/blob/400e3c28c8d3d92f75fcf5f702622b480088d47d/generators/testgen/src/testgen/priv/extensions/Zicfilp.py#L453-L455) | 检查相近编码不能充当 LPAD，关闭 LPE 后的陷阱能清掉旧 xPELP，再核对 VS 写 SPELP 时 henvcfg.LPE 的限制。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/400e3c28c8d3d92f75fcf5f702622b480088d47d/generators/testgen/src/testgen/priv/extensions/Zicfilp.py#L547-L554) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/400e3c28c8d3d92f75fcf5f702622b480088d47d/generators/testgen/src/testgen/priv/extensions/Zicfilp.py#L1285) | — | 待认领 | — |
| `3197-06` | 虚拟内存与栅栏　[代码](https://github.com/riscv/riscv-arch-test/blob/400e3c28c8d3d92f75fcf5f702622b480088d47d/generators/testgen/src/testgen/priv/extensions/sv/Sv.py#L282-L289) | 分别核对写入不支持的 satp.MODE 后整个寄存器保持不变，以及只置未实现 ASID 位时 SFENCE.VMA 仍使新映射生效。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/400e3c28c8d3d92f75fcf5f702622b480088d47d/generators/testgen/src/testgen/priv/extensions/Sm.py#L497-L514) | — | 待认领 | — |
| `3197-07` | 虚拟化访问　[代码](https://github.com/riscv/riscv-arch-test/blob/400e3c28c8d3d92f75fcf5f702622b480088d47d/generators/testgen/src/testgen/priv/extensions/H.py#L165-L179) | 核对 VS 访问 HS、VS 的八种 CSR 形式，再对照 TVM 与 VTVM，检查 HLV、HSV 对 A/D 更新及 PBMT 保留值的处理。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/400e3c28c8d3d92f75fcf5f702622b480088d47d/generators/testgen/src/testgen/priv/extensions/H.py#L320) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/400e3c28c8d3d92f75fcf5f702622b480088d47d/generators/testgen/src/testgen/priv/extensions/Sm.py#L2098-L2102) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/400e3c28c8d3d92f75fcf5f702622b480088d47d/generators/testgen/src/testgen/priv/extensions/sv/SvaduH.py#L106-L116) · [依据 4](https://github.com/riscv/riscv-arch-test/blob/400e3c28c8d3d92f75fcf5f702622b480088d47d/generators/testgen/src/testgen/priv/extensions/sv/SvpbmtH.py#L99-L104) | — | 待认领 | — |

### PR 3186

**[无物理地址轨迹时检查未对齐异常优先级](https://github.com/riscv/riscv-arch-test/pull/3186)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3186/files) · 汇总第 41 项 · `c364d618` · 先对照前置 PR · 初审 · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　Sv-5。原表已有处置　Sv-30。

先对照 [#3037](#pr-3037)，只评本 PR 新增的改动。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3186-01` | 访存地址重建　[代码](https://github.com/riscv/riscv-arch-test/blob/c364d61893ee5514a04e0860f6c718dccea7ef9c/framework/src/act/fcov/coverage/RISCV_instruction_base.svh#L620-L626) | 按 Sv32、Sv39 各取有效和无效顶层叶子，核对从 PTE 与 VA 重建的地址，记录无页表遍历时不能推断的场景。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/c364d61893ee5514a04e0860f6c718dccea7ef9c/coverpoints/priv/Sv_coverage.svh#L1231) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/c364d61893ee5514a04e0860f6c718dccea7ef9c/coverpoints/priv/Sv_coverage.svh#L1255) | — | 待认领 | — |
| `3186-02` | 取指优先级　[代码](https://github.com/riscv/riscv-arch-test/blob/c364d61893ee5514a04e0860f6c718dccea7ef9c/coverpoints/priv/Sv_coverage.svh#L1280-L1295) | 核对取指目标对齐和异常原因能区分的组合，记录缺少取指 PTE 时无法单独统计的场景。 | — | 待认领 | — |

### PR 3182

**[按已实现权限调整计数器测试与覆盖](https://github.com/riscv/riscv-arch-test/pull/3182)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3182/files) · 汇总第 42 项 · `3e1b35ed` · 先对照前置 PR · 初审 · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　S-14、Zicntr-3、Zihpm-1。

先对照 [#3181](#pr-3181)，只评本 PR 新增的改动。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3182-01` | 计数器访问条件　[代码](https://github.com/riscv/riscv-arch-test/blob/3e1b35ed0272adcc38fa273378695b11ebfab7c1/generators/testgen/src/testgen/priv/extensions/ZicntrCommon.py#L26-L27) | 对照 S 与 U 下两级 IR 位的四种组合，核对 instret 差值测试受控且拒绝访问测试仍执行。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/3e1b35ed0272adcc38fa273378695b11ebfab7c1/generators/testgen/src/testgen/priv/extensions/ZicntrCommon.py#L175) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/3e1b35ed0272adcc38fa273378695b11ebfab7c1/generators/testgen/src/testgen/priv/extensions/ZicntrCommon.py#L318) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/3e1b35ed0272adcc38fa273378695b11ebfab7c1/generators/testgen/src/testgen/priv/extensions/ZicntrCommon.py#L453) | — | 待认领 | — |
| `3182-02` | 权限与覆盖　[代码](https://github.com/riscv/riscv-arch-test/blob/3e1b35ed0272adcc38fa273378695b11ebfab7c1/generators/coverage/src/covergroupgen/templates/cp_cntr_hpm.sv#L3-L10) | 对照 Zicntr 和 Zihpm 的生成条件与覆盖模板，检查无 U、只读零及 RV32 高半计数器，避免重审 #3181 的只读 CSR 改动。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/3e1b35ed0272adcc38fa273378695b11ebfab7c1/generators/coverage/src/covergroupgen/templates/cp_cntr_hpm.sv#L324-L330) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/3e1b35ed0272adcc38fa273378695b11ebfab7c1/generators/coverage/src/covergroupgen/templates/cp_cntr.sv#L12-L17) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/3e1b35ed0272adcc38fa273378695b11ebfab7c1/generators/coverage/src/covergroupgen/templates/cp_cntr.sv#L40-L45) | — | 待认领 | — |

### PR 3181

**[计数器只读位、Svvptc 取指及 Zicsr 覆盖](https://github.com/riscv/riscv-arch-test/pull/3181)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3181/files) · 汇总第 43 项 · `032e3f00` · 先对照前置 PR · 初审 · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　Svvptc-1、Zicsr-2。原表已有处置　S-4、U-3。相关 Issue　#2898。

先对照 [#3037](#pr-3037)，只评本 PR 新增的改动。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3181-01` | 只读计数位　[代码](https://github.com/riscv/riscv-arch-test/blob/032e3f008cbc37e9e9c120e3d5639e8bdb4d5bcf/coverpoints/priv/Sm_coverage.svh#L1030-L1031) | 对照全可写、部分可写和只读零三个掩码，检查启用、禁用及全一覆盖项。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/032e3f008cbc37e9e9c120e3d5639e8bdb4d5bcf/coverpoints/priv/Sm_coverage.svh#L1129) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/032e3f008cbc37e9e9c120e3d5639e8bdb4d5bcf/coverpoints/priv/Sm_coverage.svh#L1526) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/032e3f008cbc37e9e9c120e3d5639e8bdb4d5bcf/coverpoints/priv/S_coverage.svh#L588) | — | 待认领 | — |
| `3181-02` | 取指故障轨迹　[代码](https://github.com/riscv/riscv-arch-test/blob/032e3f008cbc37e9e9c120e3d5639e8bdb4d5bcf/coverpoints/priv/Svvptc_coverage.svh#L25-L27) | 分别输入 jalr 同条记录与独立陷阱记录，要求同一故障只采样一次。 | — | 待认领 | — |
| `3181-03` | 只读 CSR 指令　[代码](https://github.com/riscv/riscv-arch-test/blob/032e3f008cbc37e9e9c120e3d5639e8bdb4d5bcf/coverpoints/unpriv/Zicsr_coverage.svh#L17) | 确认只读配置排除 csrrw、csrrwi 和非零源写入，检查置位与清位形式在 rd=x0 且 rs1 或立即数为零时仍执行。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/032e3f008cbc37e9e9c120e3d5639e8bdb4d5bcf/coverpoints/unpriv/Zicsr_coverage.svh#L89) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/032e3f008cbc37e9e9c120e3d5639e8bdb4d5bcf/generators/testgen/src/testgen/formatters/types/csr_type.py#L20) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/032e3f008cbc37e9e9c120e3d5639e8bdb4d5bcf/generators/testgen/src/testgen/formatters/types/csri_type.py#L23) | — | 待认领 | — |
| `3181-04` | 唤醒采样　[代码](https://github.com/riscv/riscv-arch-test/blob/032e3f008cbc37e9e9c120e3d5639e8bdb4d5bcf/coverpoints/priv/S_coverage.svh#L1400) | 用 WFI 退休时 STIP 已变化和未变化的轨迹检查交叉，确认测试在进入 WFI 前仍要求 sip.STIP 为零。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/032e3f008cbc37e9e9c120e3d5639e8bdb4d5bcf/coverpoints/priv/S_coverage.svh#L1463-L1465) | — | 待认领 | — |

### PR 3170

**[覆盖 x4 模式多出的两个客户物理地址位](https://github.com/riscv/riscv-arch-test/pull/3170)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3170/files) · 汇总第 44 项 · `4bb8dbe6` · 先对照前置 PR · 初审 · [返回索引](#任务索引)

先对照 [#3256](#pr-3256)，只评本 PR 新增的改动。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3170-01` | GPA 高两位　[代码](https://github.com/riscv/riscv-arch-test/blob/4bb8dbe670e277f182a4bacd1502f895bb222c6b/generators/testgen/src/testgen/priv/extensions/sv/SvH.py#L594-L600) | 核对三个非零高位组合进入对应根表区域，区分 Sv32x4、Sv39x4、Sv48x4 的两阶段路径与 Sv57x4 的 Bare 限制。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/4bb8dbe670e277f182a4bacd1502f895bb222c6b/generators/testgen/src/testgen/priv/extensions/sv/SvH.py#L1743) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/4bb8dbe670e277f182a4bacd1502f895bb222c6b/generators/testgen/src/testgen/priv/extensions/sv/SvH.py#L1748) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/4bb8dbe670e277f182a4bacd1502f895bb222c6b/generators/testgen/src/testgen/priv/extensions/sv/SvH.py#L1758) · [依据 4](https://github.com/riscv/riscv-arch-test/blob/4bb8dbe670e277f182a4bacd1502f895bb222c6b/generators/testgen/src/testgen/priv/extensions/sv/SvHFenceCommon.py#L282-L289) | — | 待认领 | — |
| `3170-02` | 访问路径　[代码](https://github.com/riscv/riscv-arch-test/blob/4bb8dbe670e277f182a4bacd1502f895bb222c6b/generators/testgen/src/testgen/priv/extensions/sv/SvH.py#L622-L634) | 检查 VS 和 HS 两轮访问各自的物理页回读，再对无效映射核对 guest-page fault 及 htval，避免高位截断后自读误通过。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/4bb8dbe670e277f182a4bacd1502f895bb222c6b/testplans/priv/Sv_H.yaml#L63-L65) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/4bb8dbe670e277f182a4bacd1502f895bb222c6b/testplans/priv/Sv_H.yaml#L144-L146) | — | 待认领 | — |
| `3170-03` | 栅栏地址　[代码](https://github.com/riscv/riscv-arch-test/blob/4bb8dbe670e277f182a4bacd1502f895bb222c6b/generators/testgen/src/testgen/priv/extensions/sv/SvHFenceCommon.py#L91-L98) | 在 Sv32x4、Sv39x4 检查 rs1 的 GPA 右移两位编码，并验证 HFENCE、HINVAL 后使用新映射。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/4bb8dbe670e277f182a4bacd1502f895bb222c6b/generators/testgen/src/testgen/priv/extensions/sv/SvHFenceCommon.py#L300-L303) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/4bb8dbe670e277f182a4bacd1502f895bb222c6b/generators/testgen/src/testgen/priv/extensions/sv/SvH.py#L1699-L1700) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/4bb8dbe670e277f182a4bacd1502f895bb222c6b/generators/testgen/src/testgen/priv/extensions/sv/SvH.py#L1709-L1710) · [依据 4](https://github.com/riscv/riscv-arch-test/blob/4bb8dbe670e277f182a4bacd1502f895bb222c6b/generators/testgen/src/testgen/priv/extensions/sv/Svinval.py#L300-L301) · [依据 5](https://github.com/riscv/riscv-arch-test/blob/4bb8dbe670e277f182a4bacd1502f895bb222c6b/generators/testgen/src/testgen/priv/extensions/sv/Svinval.py#L313-L314) | — | 待认领 | — |

### PR 3168

**[通过别名 CSR 写入 VS 级中断位](https://github.com/riscv/riscv-arch-test/pull/3168)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3168/files) · 汇总第 18 项 · `b821a5d9` · 直接认领 · 初审 · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。评论补充　X5。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3168-01` | M 态别名写入　[代码](https://github.com/riscv/riscv-arch-test/blob/b821a5d98b4f1e26784141e192cc6dd11e9a79c2/generators/testgen/src/testgen/priv/extensions/InterruptsSmH.py#L26-L34) | 固定 hideleg=0x444，逐项对照各待决位和使能位的写、置位、清位及整组回读，尤其检查 mip 写入不能改动 VSTIP、VSEIP。 | — | 待认领 | — |
| `3168-02` | HS 态委托　[代码](https://github.com/riscv/riscv-arch-test/blob/b821a5d98b4f1e26784141e192cc6dd11e9a79c2/generators/testgen/src/testgen/priv/extensions/InterruptsH.py#L25-L26) | 切换 hideleg 核对未委托的 vsip、vsie 位只读零，再检查 VS 写 sip、sie 后 HS 侧别名和本级 SSIP。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/b821a5d98b4f1e26784141e192cc6dd11e9a79c2/generators/testgen/src/testgen/priv/extensions/InterruptsH.py#L36-L41) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/b821a5d98b4f1e26784141e192cc6dd11e9a79c2/generators/testgen/src/testgen/priv/extensions/InterruptsH.py#L212) | — | 待认领 | — |
| `3168-03` | 采样与模型差异　[代码](https://github.com/riscv/riscv-arch-test/blob/b821a5d98b4f1e26784141e192cc6dd11e9a79c2/coverpoints/priv/Interrupts_coverage.svh#L759-L765) | 对照写入矩阵与命中的覆盖组合，单列 QEMU 尚受限制的 VSTIP、VSEIP 行为。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/b821a5d98b4f1e26784141e192cc6dd11e9a79c2/coverpoints/priv/Interrupts_coverage.svh#L1507) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/b821a5d98b4f1e26784141e192cc6dd11e9a79c2/coverpoints/priv/Interrupts_coverage.svh#L1521) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/b821a5d98b4f1e26784141e192cc6dd11e9a79c2/config/qemu/ci.yaml#L87-L89) | — | 待认领 | — |

### PR 3117

**[调整 XiangShan 的 tdata3 配置声明](https://github.com/riscv/riscv-arch-test/pull/3117)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3117/files) · 汇总第 19 项 · `33b96c15` · 直接认领 · 初审 · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

结合 [UDB #2839](https://github.com/riscv/riscv-unified-db/pull/2839) 与 [Sail #2139](https://github.com/riscv/sail-riscv/pull/2139) 核对实际接入的版本。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3117-01` | 香山配置声明　[代码](https://github.com/riscv/riscv-arch-test/blob/33b96c153d878de427436ba64d69b34a8a28d48a/config/cores/xiangshan/xiangshan-kmhv2/xiangshan-kmhv2.yaml#L711-L714) | 核对 TDATA3_IMPLEMENTED=false 后移除的 TEXTRA 字段，检查 UDB 校验和 Sdtrig 用例选择。 | — | 待认领 | — |
| `3117-02` | CI 排除原因　[代码](https://github.com/riscv/riscv-arch-test/blob/33b96c153d878de427436ba64d69b34a8a28d48a/config/cores/xiangshan/ci.yaml#L66-L69) | 对照当前版本核实 tdata3 访问是否仍失败。复现 vle8.v 第 8 号元素命中时 xtval 报基址或元素地址的差异，检查能否将整组 Sdtrig 排除缩至 vector_mask 和 vector_accesses。 | — | 待认领 | — |

### PR 3111

**[增加 BOOM v3 配置](https://github.com/riscv/riscv-arch-test/pull/3111)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3111/files) · 汇总第 45 项 · `212101f3` · 先对照前置 PR · 初审 · [返回索引](#任务索引)

先对照 [#2652](#pr-2652)，只评本 PR 新增的改动。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3111-01` | BOOM 硬件配置　[代码](https://github.com/riscv/riscv-arch-test/blob/212101f31f0f54052e1dbffd07d3bafdc9388a17/config/cores/boom/boom-v3-medium-rv64gc/boom-v3-medium-rv64gc.yaml#L384-L390) | 对照 MediumBoomV3Config 核实 Sv39、6 个 40 位 HPM 计数器和 CLINT 取时，区分 16 个 PMP 编址条目与 8 个可用条目。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/212101f31f0f54052e1dbffd07d3bafdc9388a17/config/cores/boom/boom-v3-medium-rv64gc/boom-v3-medium-rv64gc.yaml#L395-L400) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/212101f31f0f54052e1dbffd07d3bafdc9388a17/config/cores/boom/boom-v3-medium-rv64gc/boom-v3-medium-rv64gc.yaml#L435-L440) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/212101f31f0f54052e1dbffd07d3bafdc9388a17/config/cores/boom/boom-v3-medium-rv64gc/boom-v3-medium-rv64gc.yaml#L55-L57) · [依据 4](https://github.com/riscv/riscv-arch-test/blob/212101f31f0f54052e1dbffd07d3bafdc9388a17/config/cores/boom/boom-v3-medium-rv64gc/boom-v3-medium-rv64gc.yaml#L43-L44) · [依据 5](https://github.com/riscv/riscv-arch-test/blob/212101f31f0f54052e1dbffd07d3bafdc9388a17/config/cores/boom/boom-v3-medium-rv64gc/boom-v3-medium-rv64gc.yaml#L105) | — | 待认领 | — |
| `3111-02` | Chipyard 共用脚本　[代码](https://github.com/riscv/riscv-arch-test/blob/212101f31f0f54052e1dbffd07d3bafdc9388a17/.github/scripts/install-chipyard.sh#L32-L33) | 对照 #2652 分别构建 Rocket 和 BOOM，核对两套子模块版本、安装目录及 CHIPYARD_SIM 覆盖后的仿真路径。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/212101f31f0f54052e1dbffd07d3bafdc9388a17/.github/scripts/install-chipyard.sh#L47) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/212101f31f0f54052e1dbffd07d3bafdc9388a17/.github/scripts/install-chipyard.sh#L54-L64) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/212101f31f0f54052e1dbffd07d3bafdc9388a17/.github/scripts/run-chipyard.sh#L20-L30) | — | 待认领 | — |

### PR 3102

**[添加 tcontrol 复位值检查](https://github.com/riscv/riscv-arch-test/pull/3102)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3102/files) · 汇总第 46 项 · `78f66813` · 先对照前置 PR · 初审 · [返回索引](#任务索引)

先对照 [#3066](#pr-3066)，只评本 PR 新增的改动。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3102-01` | 复位取样时间　[代码](https://github.com/riscv/riscv-arch-test/blob/78f66813079ce7c770e784e993a7d5007efe1f05/tests/env/rvtest_setup.h#L1117) | 核对 #3066 的复位快照第 19 号槽，确认初始化前保存 tcontrol，未实现该 CSR 时不读取。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/78f66813079ce7c770e784e993a7d5007efe1f05/tests/env/rvtest_setup.h#L1389-L1391) | — | 待认领 | — |
| `3102-02` | 复位值与采样　[代码](https://github.com/riscv/riscv-arch-test/blob/78f66813079ce7c770e784e993a7d5007efe1f05/generators/testgen/src/testgen/priv/extensions/Sm.py#L1802) | 切换 UDB_TCONTROL_IMPLEMENTED，核实复位签名只在支持时校验零值，覆盖只计 M 态首次读取。区分 Whisper 的可写位差异。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/78f66813079ce7c770e784e993a7d5007efe1f05/coverpoints/priv/Sm_coverage.svh#L2658-L2662) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/78f66813079ce7c770e784e993a7d5007efe1f05/config/whisper/ci.yaml#L9-L11) | — | 待认领 | — |

### PR 3061

**[增加 Zicfiss_H 测试及 Vx 状态映射](https://github.com/riscv/riscv-arch-test/pull/3061)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3061/files) · 汇总第 20 项 · `fd455fc2` · 直接认领 · 初审 · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　Zicfiss-1。评论补充　SP-13。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3061-01` | SSE 使能链　[代码](https://github.com/riscv/riscv-arch-test/blob/fd455fc2084df743eadd2e7f11319cd6f1d5ee4f/testplans/priv/Zicfiss_H.yaml#L52-L61) | 先核对描述与 bins 中 henvcfg、senvcfg 的顺序，再逐项验证 101 和 110 下 VS、VU 的 ssp 访问及 SSAMOSWAP 陷阱类型。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/fd455fc2084df743eadd2e7f11319cd6f1d5ee4f/generators/testgen/src/testgen/priv/extensions/Zicfiss.py#L2942) | — | 待认领 | — |
| `3061-02` | 两阶段页权限　[代码](https://github.com/riscv/riscv-arch-test/blob/fd455fc2084df743eadd2e7f11319cd6f1d5ee4f/generators/testgen/src/testgen/priv/extensions/Zicfiss.py#L3175-L3187) | 分开检查 VS 阶段影子栈页上的 HLV、HLVX、HSV，以及 G 阶段权限不足、保留编码和 vsatp=Bare 的异常码与 htval。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/fd455fc2084df743eadd2e7f11319cd6f1d5ee4f/generators/testgen/src/testgen/priv/extensions/Zicfiss.py#L3259-L3266) | — | 待认领 | — |
| `3061-03` | Vx 规则映射　[代码](https://github.com/riscv/riscv-arch-test/blob/fd455fc2084df743eadd2e7f11319cd6f1d5ee4f/coverpoints/norm/Vx.yaml#L95-L99) | 将 Vx 新增映射追到已有的 H_V_cg/cp_vsstatus_vs_set_dirty_vcsr，核实 V=1 时写向量 CSR 可命中该项。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/5207ef91c903d0cf9b3f51661e64ca2463fd74df/coverpoints/priv/H_coverage.svh#L979) | — | 待认领 | — |

### PR 3042

**[按实际失败原因更新 QEMU CI 的 Ssstrict 排除项](https://github.com/riscv/riscv-arch-test/pull/3042)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3042/files) · 汇总第 47 项 · `cb74e7bf` · 先对照前置 PR · 初审 · [返回索引](#任务索引)

先对照 [#3030](#pr-3030)，只评本 PR 新增的改动。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3042-01` | QEMU 排除项　[代码](https://github.com/riscv/riscv-arch-test/blob/cb74e7bf8b3b1ef19ca65aa9d3cca0cf147420de/config/qemu/ci.yaml#L25-L33) | 在 #3030 基础上逐项核对 QEMU 的 RV32 ENVCFG、保留 Zalasr、U 态 sctrclr 的 stval 和无 S 配置下的 cbo.inval。 | — | 待认领 | — |
| `3042-02` | 排除清单增量　[代码](https://github.com/riscv/riscv-arch-test/blob/cb74e7bf8b3b1ef19ca65aa9d3cca0cf147420de/config/qemu/ci.yaml#L28-L33) | 对比 #3030 的 QEMU 排除清单，确认移除 SsstrictV 后的实际选测范围，核实 Smstateen、Ssstateen 新注释中的 MPV 与 RV32 限制。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/cb74e7bf8b3b1ef19ca65aa9d3cca0cf147420de/config/qemu/ci.yaml#L110-L122) | — | 待认领 | — |

### PR 3037

**[按实现可观察行为覆盖非规范虚拟地址](https://github.com/riscv/riscv-arch-test/pull/3037)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3037/files) · 汇总第 21 项 · `05e82bb8` · 直接认领 · 初审 · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　Sv-10、Sv-20。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3037-01` | 非规范地址　[代码](https://github.com/riscv/riscv-arch-test/blob/05e82bb8114d11be3e22bfc3f4fc85f6e9c0c08b/coverpoints/priv/Sv_coverage.svh#L639-L643) | 区分加载、存储和取指，检查页表遍历前出现故障时不依赖未产生的 PTE 或页类型。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/05e82bb8114d11be3e22bfc3f4fc85f6e9c0c08b/coverpoints/priv/Sv_coverage.svh#L671-L676) | — | 待认领 | — |
| `3037-02` | 取指目标识别　[代码](https://github.com/riscv/riscv-arch-test/blob/05e82bb8114d11be3e22bfc3f4fc85f6e9c0c08b/framework/src/act/fcov/coverage/RISCV_instruction_base.svh#L602-L611) | 分别用 jalr 同条记录和下一条独立异常记录检查故障地址与 cause，另用无关异常验证不会误计取指故障。 | — | 待认领 | — |

### PR 3033

**[按 Sail 可预测范围检查端序位与 mhpmevent](https://github.com/riscv/riscv-arch-test/pull/3033)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3033/files) · 汇总第 22 项 · `3392fc02` · 直接认领 · 初审 · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　Sm-32。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3033-01` | 端序位　[代码](https://github.com/riscv/riscv-arch-test/blob/3392fc02b6432215e1843280b4b90568468a4b6e/generators/testgen/src/testgen/priv/extensions/Sm.py#L485-L500) | 在固定小端配置核对 RV32 mstatush、RV64 mstatus 的 MBE 位，确认清位前无数据访存，端序可切换时跳过该测试。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/3392fc02b6432215e1843280b4b90568468a4b6e/generators/testgen/src/testgen/priv/extensions/Sm.py#L506-L513) | — | 待认领 | — |
| `3033-02` | 事件选择器　[代码](https://github.com/riscv/riscv-arch-test/blob/3392fc02b6432215e1843280b4b90568468a4b6e/coverpoints/priv/Sm_coverage.svh#L297-L298) | 切换 HPM 计数器配置，确认仅对缺失的计数器检查 mhpmevent3–31 读零，已实现计数器的相应覆盖仍显示未命中。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/3392fc02b6432215e1843280b4b90568468a4b6e/generators/testgen/src/testgen/priv/extensions/Sm.py#L604-L608) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/3392fc02b6432215e1843280b4b90568468a4b6e/generators/testgen/src/testgen/priv/extensions/Sm.py#L645-L649) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/3392fc02b6432215e1843280b4b90568468a4b6e/generators/testgen/src/testgen/priv/extensions/Sm.py#L769-L773) | — | 待认领 | — |

### PR 3030

**[按模式跳过 Sail 缺失指令及行为未指定的间接 CSR 访问](https://github.com/riscv/riscv-arch-test/pull/3030)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3030/files) · 汇总第 23 项 · `7676af70` · 直接认领 · 初审 · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3030-01` | 指令筛选　[代码](https://github.com/riscv/riscv-arch-test/blob/7676af7061866c3669c6658d13e22477cbf64a96/generators/testgen/src/testgen/priv/extensions/Ssstrict.py#L92-L108) | 用非零 rs2 的 Zalasr 加载、非零 rd 的存储和 RV32 的双字形式复查保留编码，确认 U、VU 仍测 sctrclr 异常。 | — | 待认领 | — |
| `3030-02` | 间接 CSR　[代码](https://github.com/riscv/riscv-arch-test/blob/7676af7061866c3669c6658d13e22477cbf64a96/generators/testgen/src/testgen/priv/extensions/PrivCommon.py#L523-L537) | 在 select 选中未实现值时核对 S、VS 的 sireg 与 HS 的 vsireg 跳过条件，逐项检查 VU 的八种 CSR 访问形式仍在。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/7676af7061866c3669c6658d13e22477cbf64a96/generators/testgen/src/testgen/priv/extensions/H.py#L165-L179) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/7676af7061866c3669c6658d13e22477cbf64a96/generators/testgen/src/testgen/priv/extensions/H.py#L389-L393) | — | 待认领 | — |
| `3030-03` | 模型差异　[代码](https://github.com/riscv/riscv-arch-test/blob/7676af7061866c3669c6658d13e22477cbf64a96/tests/env/rvtest_setup.h#L1563-L1566) | 对比签名、覆盖与 DUT 构建，确认 RVTEST_SAIL_MACROS 只抑制 Sail 的 mnstatus 写入，并核对 Whisper 仍启用 Smctr、Ssctr。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/7676af7061866c3669c6658d13e22477cbf64a96/config/whisper/whisper-rv64-max/whisper.json#L6) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/7676af7061866c3669c6658d13e22477cbf64a96/generators/testgen/src/testgen/priv/extensions/Ssstrict.py#L103-L108) | — | 待认领 | — |

### PR 3026

**[PBMT 别名页上的缓存块操作与 NC/IO 访问](https://github.com/riscv/riscv-arch-test/pull/3026)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3026/files) · 汇总第 24 项 · `61e89ff8` · 直接认领 · 初审 · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　Sv-14。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3026-01` | 缓存属性别名　[代码](https://github.com/riscv/riscv-arch-test/blob/61e89ff8d61dcd70ba8326ddccfd387a8e602b2a/testplans/priv/Svpbmt_Zicbom.yaml#L5-L8) | 将同一页分别映射为可缓存及 NC 或 IO，核对脏块冲刷、干净块失效和前后栅栏顺序。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/61e89ff8d61dcd70ba8326ddccfd387a8e602b2a/generators/testgen/src/testgen/priv/extensions/sv/Svpbmt.py#L239-L243) | — | 待认领 | — |
| `3026-02` | 非缓存页清零　[代码](https://github.com/riscv/riscv-arch-test/blob/61e89ff8d61dcd70ba8326ddccfd387a8e602b2a/testplans/priv/Svpbmt_Zicboz.yaml#L5-L8) | 在 S、U 的 NC 和 IO 页检查 cbo.zero 后紧接的加载与存储，核实整块归零、相邻双字不变及后续写入生效。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/61e89ff8d61dcd70ba8326ddccfd387a8e602b2a/testplans/priv/Svpbmt_Zicboz.yaml#L12-L15) | — | 待认领 | — |
| `3026-03` | 别名覆盖　[代码](https://github.com/riscv/riscv-arch-test/blob/61e89ff8d61dcd70ba8326ddccfd387a8e602b2a/coverpoints/priv/Svpbmt_coverage.svh#L140-L149) | 核对两种别名确实指向同一物理页，确认 S、U 下 NC 到 IO 和 IO 到 NC 的连续存取间无栅栏，前后 PTE 均被采样。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/61e89ff8d61dcd70ba8326ddccfd387a8e602b2a/generators/testgen/src/testgen/priv/extensions/sv/Svpbmt.py#L168-L172) | — | 待认领 | — |

### PR 2818

**[修复 #2511 汇总的测试计划问题](https://github.com/riscv/riscv-arch-test/pull/2818)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/2818/files) · 汇总第 48 项 · `89f4ef7a` · 先对照前置 PR · 初审 · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　Exceptions-25、InterruptsS-3、InterruptsSm-4、PMP-39、Sv-19、Zicfiss-2、Zicntr-2。相关 Issue　#2511。

先对照 [#2990](#pr-2990)，只评本 PR 新增的改动。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `2818-01` | 名称与覆盖映射　[代码](https://github.com/riscv/riscv-arch-test/blob/89f4ef7adafad8a3259cb0457062370623231dbe/testplans/priv/Exceptions_Sm.yaml#L120-L128) | 对照 [#2511](https://github.com/riscv/riscv-arch-test/issues/2511) 核实 Exceptions_Sm、Exceptions_Zalrsc 和 Zama16b 的覆盖项命名，检查 Zicntr 的 time 重试说明。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/89f4ef7adafad8a3259cb0457062370623231dbe/testplans/priv/Exceptions_Zalrsc.yaml#L18-L21) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/89f4ef7adafad8a3259cb0457062370623231dbe/testplans/priv/Zama16b.yaml#L4-L11) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/89f4ef7adafad8a3259cb0457062370623231dbe/docs/ctp/src/zi.adoc#L155) | — | 待认领 | — |
| `2818-02` | 异常预期　[代码](https://github.com/riscv/riscv-arch-test/blob/89f4ef7adafad8a3259cb0457062370623231dbe/testplans/priv/Exceptions_F.yaml#L34) | 核对浮点存储的未对齐与访问故障类型，检查影子栈页上 LR 成功、SC 和 AMOCAS 触发存储访问故障。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/89f4ef7adafad8a3259cb0457062370623231dbe/testplans/priv/Exceptions_F.yaml#L39) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/89f4ef7adafad8a3259cb0457062370623231dbe/testplans/priv/Zicfiss_U.yaml#L162) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/89f4ef7adafad8a3259cb0457062370623231dbe/testplans/priv/Zicfiss_U.yaml#L170-L171) | — | 待认领 | — |
| `2818-03` | PMP 与中断顺序　[代码](https://github.com/riscv/riscv-arch-test/blob/89f4ef7adafad8a3259cb0457062370623231dbe/testplans/priv/PMP_Sm.yaml#L227-L229) | 核对 NAPOT 基址、六种合法 XWR 和 pmpcfg 逐位遍历，确认写 sie、mie 之前已分别记录 sip、mip 的挂起位。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/89f4ef7adafad8a3259cb0457062370623231dbe/testplans/priv/PMP_S.yaml#L13) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/89f4ef7adafad8a3259cb0457062370623231dbe/testplans/priv/PMP_U.yaml#L13) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/89f4ef7adafad8a3259cb0457062370623231dbe/testplans/priv/Interrupts.yaml#L149-L150) · [依据 4](https://github.com/riscv/riscv-arch-test/blob/89f4ef7adafad8a3259cb0457062370623231dbe/testplans/priv/Interrupts_Sm.yaml#L125-L126) | — | 待认领 | — |
| `2818-04` | 分页计划增量　[代码](https://github.com/riscv/riscv-arch-test/blob/89f4ef7adafad8a3259cb0457062370623231dbe/testplans/priv/Sv_Sm.yaml#L7) | 核对 satp 和 MPRV 覆盖、预取不依赖 PTE，以及非叶 PPN 不存在时的缓存块操作故障，单独比对 #2990 已删除的跨页条目。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/89f4ef7adafad8a3259cb0457062370623231dbe/testplans/priv/Sv_Sm.yaml#L59-L60) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/89f4ef7adafad8a3259cb0457062370623231dbe/testplans/priv/Sv.yaml#L28) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/89f4ef7adafad8a3259cb0457062370623231dbe/testplans/priv/Sv_Zicbop.yaml#L8) · [依据 4](https://github.com/riscv/riscv-arch-test/blob/89f4ef7adafad8a3259cb0457062370623231dbe/testplans/priv/Sv_Zicbom.yaml#L147) · [依据 5](https://github.com/riscv/riscv-arch-test/blob/89f4ef7adafad8a3259cb0457062370623231dbe/testplans/priv/Sv_Zicboz.yaml#L143) | — | 待认领 | — |

### PR 2752

**[无生效 PMP 条目时 M 态缓存块指令的行为](https://github.com/riscv/riscv-arch-test/pull/2752)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/2752/files) · 汇总第 25 项 · `63df9ddf` · 直接认领 · 初审 · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　PMP-11。原表已有处置　PMP-31、PMP-32。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `2752-01` | 未锁定条目　[代码](https://github.com/riscv/riscv-arch-test/blob/63df9ddf68d5eea456a87ab5b69572a611fdcd10/generators/testgen/src/testgen/priv/extensions/pmp/Zicbo.py#L49-L53) | 对照 L=0、XWR 为 000 和 001 的 NAPOT 条目，确认 M 态四种缓存块操作均不触发异常，cbo.zero 后读回零。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/63df9ddf68d5eea456a87ab5b69572a611fdcd10/generators/testgen/src/testgen/priv/extensions/pmp/Zicbo.py#L59-L65) | — | 待认领 | — |
| `2752-02` | 无条目命中　[代码](https://github.com/riscv/riscv-arch-test/blob/63df9ddf68d5eea456a87ab5b69572a611fdcd10/testplans/priv/PMP_Zicbo.yaml#L33-L40) | 检查全关闭和上下邻区各设一条目的无命中场景，确认上锁下不锁、无背景映射，缺少 NAPOT 时仍测全关闭。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/63df9ddf68d5eea456a87ab5b69572a611fdcd10/generators/testgen/src/testgen/priv/extensions/pmp/Zicbo.py#L76-L77) | — | 待认领 | — |

### PR 2409

**[强化 HSV 存储边界和两阶段物理目标检查](https://github.com/riscv/riscv-arch-test/pull/2409)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/2409/files) · 汇总第 49 项 · `a9652d31` · 先协调 · 初审 · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　DM-1。

上游已邀请其他评审人，先看尚未解决的意见。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `2409-01` | HSV 写入边界　[代码](https://github.com/riscv/riscv-arch-test/blob/a9652d31225419a0fdeca89f74b56fae78714e26/generators/testgen/src/testgen/priv/extensions/HCommon.py#L363-L364) | 核实 HSV 各宽度存储前目标及两侧均预填源值的按位取反，存储后逐字检查越界和目标字内过宽写入。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/a9652d31225419a0fdeca89f74b56fae78714e26/generators/testgen/src/testgen/priv/extensions/HCommon.py#L434-L445) | — | 先协调 | — |
| `2409-02` | 两阶段物理目标　[代码](https://github.com/riscv/riscv-arch-test/blob/a9652d31225419a0fdeca89f74b56fae78714e26/generators/testgen/src/testgen/priv/extensions/sv/SvH.py#L225) | 追踪 check_physical_store 的启用范围，确认两阶段存储后从 svh_page+8 独立读取预期物理字并计入签名，能检出写错目标。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/a9652d31225419a0fdeca89f74b56fae78714e26/generators/testgen/src/testgen/priv/extensions/sv/SvH.py#L247-L256) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/a9652d31225419a0fdeca89f74b56fae78714e26/generators/testgen/src/testgen/priv/extensions/sv/SvH.py#L1020-L1031) | — | 先协调 | — |

### PR 1943

**[集成驱动式 RVMODEL 宏](https://github.com/riscv/riscv-arch-test/pull/1943)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/1943/files) · 汇总第 27 项 · `feaf512f` · 直接认领 · 初审 · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `1943-01` | 对象与驱动分离　[代码](https://github.com/riscv/riscv-arch-test/blob/feaf512f31a61e5dd68d7042dbe54765564eba12/tests/env/rvmodel_driver.S#L6-L14) | 确认签名对象链接参考驱动，认证对象不含私有宏并链接 DUT 驱动，NEEDS_SIGNATURE 为 false 时跳过参考模型。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/feaf512f31a61e5dd68d7042dbe54765564eba12/framework/src/act/build_plan.py#L241-L248) | — | 待认领 | — |
| `1943-02` | 构建入口　[代码](https://github.com/riscv/riscv-arch-test/blob/feaf512f31a61e5dd68d7042dbe54765564eba12/Makefile#L39-L41) | 比较无私有宏时 make、objects 和 coverage 的产物，检查 kit 文件改动或返回日志缺少签名时是否报错。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/feaf512f31a61e5dd68d7042dbe54765564eba12/Makefile#L222-L224) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/feaf512f31a61e5dd68d7042dbe54765564eba12/Makefile#L226-L232) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/feaf512f31a61e5dd68d7042dbe54765564eba12/framework/src/act/build_plan.py#L241-L248) · [依据 4](https://github.com/riscv/riscv-arch-test/blob/feaf512f31a61e5dd68d7042dbe54765564eba12/framework/src/act/package.py#L125-L127) · [依据 5](https://github.com/riscv/riscv-arch-test/blob/feaf512f31a61e5dd68d7042dbe54765564eba12/framework/src/act/verify_logs.py#L81-L86) | — | 待认领 | — |
| `1943-03` | 设备参数迁移　[代码](https://github.com/riscv/riscv-arch-test/blob/feaf512f31a61e5dd68d7042dbe54765564eba12/framework/src/act/dut_environment.py#L40-L48) | 核对地址、时序、HPM 计数器和事件选择值的迁移，分别测试遗留宏未迁移及开启 STANDARD_SM_SUPPORTED 后缺必填项的报错。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/feaf512f31a61e5dd68d7042dbe54765564eba12/framework/src/act/dut_environment.py#L115-L129) | — | 待认领 | — |
| `1943-04` | 驱动调用约定　[代码](https://github.com/riscv/riscv-arch-test/blob/feaf512f31a61e5dd68d7042dbe54765564eba12/tests/env/rvtest_driver.h#L17-L18) | 分开核对普通钩子与中断例程允许改写的寄存器，检查返回时恢复其余寄存器，确认通过和失败路径都停机。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/feaf512f31a61e5dd68d7042dbe54765564eba12/tests/env/rvtest_driver.h#L176-L189) | — | 待认领 | — |

## 其余复审

### PR 3290

**[WLRL 原因码筛选与合法 VGEIN 穷举](https://github.com/riscv/riscv-arch-test/pull/3290)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3290/files) · 汇总第 88 项 · `d9400a95` · 直接认领 · 复审 · [原修改意见](https://github.com/riscv/riscv-arch-test/pull/3290#pullrequestreview-6236651311) · [批准记录](https://github.com/riscv/riscv-arch-test/pull/3290#pullrequestreview-6236154819) · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　Sm-2。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3290-01` | 机器态原因码　[代码](https://github.com/riscv/riscv-arch-test/blob/d9400a956bd39278f3571e533cf1fdbfb616d82d/generators/testgen/src/testgen/priv/extensions/PrivCommon.py#L394-L418) | 按特权、中断、翻译支持核对 mcause 写入集合。查 Zca 下是否跳过 0、是否排除 19，以及始终支持未对齐访存的配置能否合法写入 4 和 6。 | — | 待认领 | — |
| `3290-02` | S 与 VS 原因码　[代码](https://github.com/riscv/riscv-arch-test/blob/d9400a956bd39278f3571e533cf1fdbfb616d82d/generators/testgen/src/testgen/priv/extensions/PrivCommon.py#L420-L437) | 核对 Ss1p12 起 scause、vscause 的异常和中断码是否完整覆盖 0–31。旧版排除机器专有码，并检查启用 Zca 时生成器跳过异常码 0 与覆盖组仍采 0 的差异。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/d9400a956bd39278f3571e533cf1fdbfb616d82d/coverpoints/priv/S_coverage.svh#L58-L81) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/d9400a956bd39278f3571e533cf1fdbfb616d82d/coverpoints/priv/S_coverage.svh#L104-L110) | — | 待认领 | — |
| `3290-03` | VGEIN 全范围　[代码](https://github.com/riscv/riscv-arch-test/blob/d9400a956bd39278f3571e533cf1fdbfb616d82d/generators/testgen/src/testgen/priv/extensions/H.py#L163-L185) | 选取 GEILEN=5，逐一核查 0 至 5 的读写及覆盖，特别检查中间值 2 和 3。 | — | 待认领 | — |

### PR 3280

**[写 mtime 后轮询 time，容许同步延迟](https://github.com/riscv/riscv-arch-test/pull/3280)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3280/files) · 汇总第 97 项 · `14ba75a1` · 先协调 · 复审 · [原修改意见](https://github.com/riscv/riscv-arch-test/pull/3280#pullrequestreview-6026933699) · [返回索引](#任务索引)

上游已邀请其他评审人，先看尚未解决的意见。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3280-01` | 延迟同步　[代码](https://github.com/riscv/riscv-arch-test/blob/14ba75a120cf55601a0d727b3b44604752fca486/generators/testgen/src/testgen/priv/extensions/Sm.py#L1874-L1894) | 对照立即与延迟同步，检查种子取自旧 time 加 2²⁴，等待期间只读 CSR。核对 RV32 清低字、写高字的顺序，以及低字进位对 timeh 精确匹配的影响。 | — | 先协调 | — |
| `3280-02` | 轮询终止条件　[代码](https://github.com/riscv/riscv-arch-test/blob/14ba75a120cf55601a0d727b3b44604752fca486/generators/testgen/src/testgen/priv/extensions/Sm.py#L1843-L1854) | 分别模拟 time 停滞和忽略写入却继续计数，检查超时和误通过。对照评审建议，核查能否以 RVMODEL_INTERRUPT_LATENCY 限制轮询并通过签名报告失败。 | — | 先协调 | — |

### PR 3255

**[强制升级 CBO 操作时避免写 CBIE=11](https://github.com/riscv/riscv-arch-test/pull/3255)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3255/files) · 汇总第 89 项 · `bd19b807` · 直接认领 · 复审 · [原修改意见](https://github.com/riscv/riscv-arch-test/pull/3255#pullrequestreview-5916858938) · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　Exceptions-16、Zicbom-1。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3255-01` | 启动配置　[代码](https://github.com/riscv/riscv-arch-test/blob/bd19b80777ff700c9b7c783b10724ed83e0554d4/tests/env/derived_config.h#L61-L70) | 用合成配置分别打开和关闭强制升级。核对启动时 MENVCFG_CBIE_ENABLE 依次展开成 01、11，确认测试不依赖向 WARL 字段写入不支持值的回读行为。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/bd19b80777ff700c9b7c783b10724ed83e0554d4/tests/env/rvtest_setup.h#L1396) | — | 待认领 | — |
| `3255-02` | 访存测试遍历　[代码](https://github.com/riscv/riscv-arch-test/blob/bd19b80777ff700c9b7c783b10724ed83e0554d4/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsZicboCommon.py#L168-L178) | 强制升级时只跳过 menvcfg.CBIE=11，确认 senvcfg 和 henvcfg 不受影响。检查 Exceptions、SvHZicbo 的遍历，以及 PMP、Sv、Zicfiss 的全使能写入。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/bd19b80777ff700c9b7c783b10724ed83e0554d4/generators/testgen/src/testgen/priv/extensions/sv/SvHZicbo.py#L523-L526) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/bd19b80777ff700c9b7c783b10724ed83e0554d4/generators/testgen/src/testgen/priv/extensions/Zicfiss.py#L2177) | — | 待认领 | — |
| `3255-03` | 覆盖与剩余路径　[代码](https://github.com/riscv/riscv-arch-test/blob/bd19b80777ff700c9b7c783b10724ed83e0554d4/coverpoints/priv/Exceptions_coverage_handwritten.svh#L1058-L1065) | 检查 Sv 覆盖中过滤 menvcfg.CBIE=11，并在 Exceptions 覆盖中对照强制升级开启时的 1101 和关闭时的 1111。单列通用 Sm CSR 遍历仍写 11 的例外。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/bd19b80777ff700c9b7c783b10724ed83e0554d4/coverpoints/priv/Sv_coverage.svh#L2464-L2477) | — | 待认领 | — |

### PR 3228

**[在 vl=4 下检验跨步访存步长边界](https://github.com/riscv/riscv-arch-test/pull/3228)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3228/files) · 汇总第 98 项 · `df5fea4b` · 先对照前置 PR · 复审 · [原修改意见](https://github.com/riscv/riscv-arch-test/pull/3228#pullrequestreview-5882422458) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　Vls-7。

先对照 [#3226](#pr-3226)，只评本 PR 新增的改动。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3228-01` | 跨步加载　[代码](https://github.com/riscv/riscv-arch-test/blob/df5fea4ba1aa87d992ddccec0492f5554f46ab11/generators/testgen/src/testgen/coverpoints/cp_reg_edges.py#L94-L99) | 先按 VLEN、SEW、LMUL 算 VLMAX，检查请求 vl=4 时的实际 vl。再展开负、零、正步长的地址和加载值，确认四个元素都能被检验。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/df5fea4ba1aa87d992ddccec0492f5554f46ab11/generators/testgen/src/testgen/coverpoints/cp_reg_edges.py#L118-L125) | — | 待认领 | — |
| `3228-02` | 跨步存储　[代码](https://github.com/riscv/riscv-arch-test/blob/df5fea4ba1aa87d992ddccec0492f5554f46ab11/generators/testgen/src/testgen/coverpoints/cp_reg_edges.py#L118-L129) | 按 EEW 和段数算段字节数，核对非零整段倍数步长取 vl=4，零步长或非整倍数取 vl=1。正、负步长各抽一例。 | — | 待认领 | — |
| `3228-03` | 多元素签名　[代码](https://github.com/riscv/riscv-arch-test/blob/df5fea4ba1aa87d992ddccec0492f5554f46ab11/generators/testgen/src/testgen/asm/vector_helpers.py#L62-L83) | 核对整数 vl 时签名按 max(egs, vl) 分配并校验，其他情况保留 egs。用 vl=8 的掩码用例检查签名步长和实际比较元素数。 | — | 待认领 | — |

### PR 3226

**[给 gather 与 slide-down 各可读索引提供不同数据](https://github.com/riscv/riscv-arch-test/pull/3226)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3226/files) · 汇总第 90 项 · `e682b7d5` · 直接认领 · 复审 · [原修改意见](https://github.com/riscv/riscv-arch-test/pull/3226#pullrequestreview-6008294112) · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　Vx-7。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3226-01` | 基础数据标签　[代码](https://github.com/riscv/riscv-arch-test/blob/e682b7d511633688687bd35f6a9904cd8c4e0b4b/generators/testgen/src/testgen/instructions/vector_params.py#L520-L547) | 核对普通数据按 max(vl, EGS)、指定源按 VLMAX 分配。确认短边界数据能补齐，过短的预设标签会报错，加载不会越到下一标签。 | — | 待认领 | — |
| `3226-02` | 索引源数据　[代码](https://github.com/riscv/riscv-arch-test/blob/e682b7d511633688687bd35f6a9904cd8c4e0b4b/generators/testgen/src/testgen/formatters/types/vvx_type.py#L222-L239) | 抽查 vrgatherei16、vrgather、vslidedown 的 vs2 全长加载。令 vd 或 vs1 与 vs2 别名，检查源数据未被覆盖，并确认 vslide1 的 rs1 保留为数据。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/e682b7d511633688687bd35f6a9904cd8c4e0b4b/generators/testgen/src/testgen/formatters/types/vvv_type.py#L263-L281) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/e682b7d511633688687bd35f6a9904cd8c4e0b4b/generators/testgen/src/testgen/formatters/registry.py#L57-L72) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/e682b7d511633688687bd35f6a9904cd8c4e0b4b/generators/testgen/src/testgen/coverpoints/vector/helpers.py#L34-L38) | — | 待认领 | — |
| `3226-03` | 有效索引分布　[代码](https://github.com/riscv/riscv-arch-test/blob/e682b7d511633688687bd35f6a9904cd8c4e0b4b/generators/testgen/src/testgen/asm/vector_helpers.py#L893-L909) | 检查随机索引落在 [0, 2×VLMAX)，保留预设边界，并在约束后恢复 vtype 和 vl。用已知互异值区分选错索引与越界读零。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/e682b7d511633688687bd35f6a9904cd8c4e0b4b/generators/testgen/src/testgen/instructions/vector_params.py#L432-L436) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/e682b7d511633688687bd35f6a9904cd8c4e0b4b/generators/testgen/src/testgen/coverpoints/vector/helpers.py#L34-L38) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/5207ef91c903d0cf9b3f51661e64ca2463fd74df/generators/testgen/src/testgen/data/state.py#L250-L258) | — | 待认领 | — |

### PR 3206

**[向量存储完整写入范围、随机数据及高位索引](https://github.com/riscv/riscv-arch-test/pull/3206)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3206/files) · 汇总第 99 项 · `53fa8e47` · 先协调 · 复审 · [原修改意见](https://github.com/riscv/riscv-arch-test/pull/3206#pullrequestreview-6008500368) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　ExceptionsVls-1。原表已有处置　Vls-1、Vls-6。评论补充　X1。

上游已邀请其他评审人，先看尚未解决的意见。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3206-01` | 非活动元素与尾部　[代码](https://github.com/riscv/riscv-arch-test/blob/53fa8e47fce3582036fa38eebeda060cbb89b65c/generators/testgen/src/testgen/asm/vector_helpers.py#L593-L605) | 在长度套件用全零掩码、短 vl 和 vl=0，检查按数据 EEW、EMUL 以 −6 预填并无掩码回读 VLMAX 范围。确认非活动和尾部误写能被检出。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/53fa8e47fce3582036fa38eebeda060cbb89b65c/generators/testgen/src/testgen/asm/vector_helpers.py#L619-L624) | — | 先协调 | — |
| `3206-02` | 乱序索引与数据　[代码](https://github.com/riscv/riscv-arch-test/blob/53fa8e47fce3582036fa38eebeda060cbb89b65c/generators/testgen/src/testgen/formatters/types/indexed_store_vector_type.py#L30-L45) | 核对 vs2 的索引约束与 vs3 的随机数据，单列 SEW=8 的索引碰撞。只在存在有效写入且会改变内存的样例中，验证漏执行整条存储能被检出。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/53fa8e47fce3582036fa38eebeda060cbb89b65c/generators/testgen/src/testgen/formatters/types/indexed_store_vector_type.py#L190-L208) | — | 先协调 | — |
| `3206-03` | 索引最高位　[代码](https://github.com/riscv/riscv-arch-test/blob/53fa8e47fce3582036fa38eebeda060cbb89b65c/generators/testgen/src/testgen/formatters/types/indexed_store_vector_type.py#L203-L211) | 分别给 EI8、EI16 索引置最高位，核算零扩展与符号扩展地址之差。对照基础套件的标量算址、单位步长回读和覆盖交叉，检查错误地址不会被读写抵消。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/53fa8e47fce3582036fa38eebeda060cbb89b65c/generators/coverage/src/covergroupgen/templates/vector/cp_custom_ls_indexed_msb_ei16.sv#L5-L10) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/53fa8e47fce3582036fa38eebeda060cbb89b65c/generators/testgen/src/testgen/coverpoints/vector/cp_custom_vls.py#L461-L466) | — | 先协调 | — |

### PR 3156

**[仅选择条件编译后确有测试内容的特权测试文件](https://github.com/riscv/riscv-arch-test/pull/3156)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3156/files) · 汇总第 91 项 · `9ee9a6e2` · 直接认领 · 复审 · [原修改意见](https://github.com/riscv/riscv-arch-test/pull/3156#pullrequestreview-5788044824) · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　Exceptions-17。相关 Issue　#3153。

对照 [#3153](https://github.com/riscv/riscv-arch-test/issues/3153) 的空测试报告，记录每种配置下选中的文件数和有效用例数。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3156-01` | 测试选择与空跑　[代码](https://github.com/riscv/riscv-arch-test/blob/9ee9a6e235cf4c840fc9c0ffaa55028ea243eba9/generators/testgen/src/testgen/asm/helpers.py#L65-L72) | 按 [#3153](https://github.com/riscv/riscv-arch-test/issues/3153) 抽测特性开关和 H 隐含 S 的选择。单列 RV32 Sm1.11 无 mseccfg 时 Sm_mcsr_walk_rv32 仍会空跑的已知例外。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/9ee9a6e235cf4c840fc9c0ffaa55028ea243eba9/generators/testgen/src/testgen/priv/extensions/Sm.py#L1109-L1120) | — | 待认领 | — |
| `3156-02` | 位宽与特权　[代码](https://github.com/riscv/riscv-arch-test/blob/9ee9a6e235cf4c840fc9c0ffaa55028ea243eba9/generators/testgen/src/testgen/priv/extensions/Sm.py#L1770-L1792) | 核对 RV32 高半与 S 态 CSR 选择，确认 RV64 不生成高半用例。分别关闭 Zca 和 MUTABLE_MISA_C 检查 Sm_H 的 vsepc，再核对 Zicfiss 的 Sv32、Sv39 条件。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/9ee9a6e235cf4c840fc9c0ffaa55028ea243eba9/generators/testgen/src/testgen/priv/extensions/Sm.py#L2227-L2234) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/9ee9a6e235cf4c840fc9c0ffaa55028ea243eba9/generators/testgen/src/testgen/coverpoints/special/cp_cntr.py#L36) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/9ee9a6e235cf4c840fc9c0ffaa55028ea243eba9/generators/testgen/src/testgen/priv/extensions/Zicfiss.py#L2486-L2487) | — | 待认领 | — |
| `3156-03` | 中断选择　[代码](https://github.com/riscv/riscv-arch-test/blob/9ee9a6e235cf4c840fc9c0ffaa55028ea243eba9/generators/testgen/src/testgen/priv/extensions/Interrupts.py#L196-L215) | 按 MTI、Sstc、H 组合检查 WFI、委托和 VS 触发用例的选择。重点验证 U 态 WFI 同时受无 S 和 WFI_U_MODE 限制。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/9ee9a6e235cf4c840fc9c0ffaa55028ea243eba9/generators/testgen/src/testgen/priv/extensions/InterruptsSm.py#L362) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/9ee9a6e235cf4c840fc9c0ffaa55028ea243eba9/generators/testgen/src/testgen/priv/extensions/InterruptsSm.py#L435-L436) | — | 待认领 | — |
| `3156-04` | 地址掩码组合　[代码](https://github.com/riscv/riscv-arch-test/blob/9ee9a6e235cf4c840fc9c0ffaa55028ea243eba9/generators/testgen/src/testgen/priv/extensions/Ssnpm.py#L69-L90) | 在 Smnpm、Ssnpm 中交叉核对 Bare、Sv39/48/57 与 PMM=00/10/11。分别检查 PMLEN 为 7 和 16 时是否漏选或重复生成。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/9ee9a6e235cf4c840fc9c0ffaa55028ea243eba9/generators/testgen/src/testgen/priv/extensions/Smnpm.py#L84-L87) | — | 待认领 | — |

### PR 3066

**[Sm_reset 的 CSR 复位值检查](https://github.com/riscv/riscv-arch-test/pull/3066)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3066/files) · 汇总第 92 项 · `b3ec1a3c` · 直接认领 · 复审 · [原修改意见](https://github.com/riscv/riscv-arch-test/pull/3066#pullrequestreview-5741942363) · [批准记录](https://github.com/riscv/riscv-arch-test/pull/3066#pullrequestreview-5861543923) · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　Sm-22。评论补充　SL-12。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3066-01` | 复位快照　[代码](https://github.com/riscv/riscv-arch-test/blob/b3ec1a3c7660ded8d0eaaf9697f6eeea0c028853/tests/env/rvtest_setup.h#L47-L50) | 核对 RVMODEL_BOOT 结束时平台已保留或恢复规定的复位字段。开关 RESET_TEST 检查快照早于框架改写，并验证新 trace 开始时清空首次访问记录。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/b3ec1a3c7660ded8d0eaaf9697f6eeea0c028853/tests/env/rvtest_setup.h#L1311-L1338) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/b3ec1a3c7660ded8d0eaaf9697f6eeea0c028853/docs/ctp/src/abstraction.adoc#L248) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/b3ec1a3c7660ded8d0eaaf9697f6eeea0c028853/framework/src/act/fcov/coverage/RISCV_coverage_rvvi.svh#L147-L155) | — | 待认领 | — |
| `3066-02` | 固定字段与掩码　[代码](https://github.com/riscv/riscv-arch-test/blob/b3ec1a3c7660ded8d0eaaf9697f6eeea0c028853/generators/testgen/src/testgen/priv/extensions/Sm.py#L1779-L1796) | 核对 mstatus、hgatp 等固定复位字段及扩展条件。检查 misa、mstateen 整值比较能否排除未知保留位，另核对首读 MPP 是否为实现支持的特权模式。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/b3ec1a3c7660ded8d0eaaf9697f6eeea0c028853/generators/testgen/src/testgen/priv/extensions/Sm.py#L1863-L1882) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/b3ec1a3c7660ded8d0eaaf9697f6eeea0c028853/testplans/priv/Sm.yaml#L688-L690) | — | 待认领 | — |
| `3066-03` | 向量与触发器　[代码](https://github.com/riscv/riscv-arch-test/blob/b3ec1a3c7660ded8d0eaaf9697f6eeea0c028853/testplans/priv/Sm.yaml#L698-L719) | 检查先改写 vl、vtype 后用一次 vsetvl 恢复并分别报告。按触发器类型核对 tdata1，仅在实现 tdata3 且类型为 2–6 时检查其复位零值。tcontrol 另见 #3102。 | — | 待认领 | — |

### PR 3064

**[增加 Svrsw60t59b 页表项位测试](https://github.com/riscv/riscv-arch-test/pull/3064)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3064/files) · 汇总第 93 项 · `4ac31afa` · 直接认领 · 复审 · [原修改意见](https://github.com/riscv/riscv-arch-test/pull/3064#pullrequestreview-5724995129) · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3064-01` | S/U 页表项　[代码](https://github.com/riscv/riscv-arch-test/blob/4ac31afa5de025c339c9e01dae11a79a2502c91b/generators/testgen/src/testgen/priv/extensions/sv/Svrsw60t59b.py#L43-L60) | 在 Sv39、Sv48、Sv57 下分别设置 PTE 第 59 位、第 60 位及两位。核对 S/U 的读、写、取指。各级叶项查覆盖，4 KiB 页上方的非叶项查签名。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/4ac31afa5de025c339c9e01dae11a79a2502c91b/generators/testgen/src/testgen/priv/extensions/sv/Svrsw60t59b.py#L72-L86) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/4ac31afa5de025c339c9e01dae11a79a2502c91b/coverpoints/priv/Svrsw60t59b_coverage.svh#L13-L16) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/4ac31afa5de025c339c9e01dae11a79a2502c91b/coverpoints/priv/Svrsw60t59b_coverage.svh#L32-L41) | — | 待认领 | — |
| `3064-02` | G 阶段与规则映射　[代码](https://github.com/riscv/riscv-arch-test/blob/4ac31afa5de025c339c9e01dae11a79a2502c91b/testplans/priv/Svrsw60t59b_H.yaml#L6-L25) | 在 VS、VU 分别令 G 或 VS 阶段为 Bare，核对另一阶段的读、写、取指和规范映射。区分签名通过与 TLB 命中后缺少 PTE 采样，检查是否仍有仅为覆盖添加的 fence。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/4ac31afa5de025c339c9e01dae11a79a2502c91b/generators/testgen/src/testgen/priv/extensions/sv/Svrsw60t59b.py#L118-L145) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/4ac31afa5de025c339c9e01dae11a79a2502c91b/coverpoints/priv/Svrsw60t59b_coverage.svh#L119-L124) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/4ac31afa5de025c339c9e01dae11a79a2502c91b/coverpoints/norm/Svrsw60t59b.yaml#L7-L18) · [依据 4](https://github.com/riscv/riscv-arch-test/blob/5207ef91c903d0cf9b3f51661e64ca2463fd74df/framework/src/act/sail_to_rvvi.py#L126-L140) | — | 待认领 | — |

### PR 2897

**[按合法归约树检查无序浮点归约结果范围](https://github.com/riscv/riscv-arch-test/pull/2897)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/2897/files) · 汇总第 94 项 · `0ae334bf` · 直接认领 · 复审 · [原修改意见](https://github.com/riscv/riscv-arch-test/pull/2897#pullrequestreview-5631748840) · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。相关 Issue　#1675。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `2897-01` | 合法归约结果　[代码](https://github.com/riscv/riscv-arch-test/blob/0ae334bf4e9f194eb6c8711617aa529974085f83/generators/testgen/src/testgen/coverpoints/vector/_redusum_model.py#L285-L300) | 小规模枚举加法树与中间精度，验证可达结果均在区间内，必置和可置标志无误。单列有符号零、UF 和区间额外放行的组合。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/0ae334bf4e9f194eb6c8711617aa529974085f83/generators/testgen/tests/test_redusum_model.py#L10-L16) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/0ae334bf4e9f194eb6c8711617aa529974085f83/generators/testgen/tests/test_redusum_model.py#L145-L163) | — | 待认领 | — |
| `2897-02` | 生成与判定　[代码](https://github.com/riscv/riscv-arch-test/blob/0ae334bf4e9f194eb6c8711617aa529974085f83/generators/testgen/src/testgen/coverpoints/vector/cp_custom_vfredusum.py#L12-L17) | 对普通与加宽归约分别注入 vd 越界和非法 fflags，检查诊断能区分两类失败，零只表示通过，标志失败值已置 0x100 位。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/0ae334bf4e9f194eb6c8711617aa529974085f83/generators/testgen/src/testgen/coverpoints/vector/cp_custom_vfredusum.py#L317-L330) | — | 待认领 | — |
| `2897-03` | 边界回归　[代码](https://github.com/riscv/riscv-arch-test/blob/0ae334bf4e9f194eb6c8711617aa529974085f83/generators/testgen/src/testgen/coverpoints/vector/cp_custom_vfredusum.py#L560) | 分别检查模型单测和生成用例的 vl=0、全掩码、NaN 传播及 OF 必置和可置边界。在相同 vtype、vl 和输入下重复执行，核对确定性。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/0ae334bf4e9f194eb6c8711617aa529974085f83/generators/testgen/src/testgen/coverpoints/vector/cp_custom_vfredusum.py#L611) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/0ae334bf4e9f194eb6c8711617aa529974085f83/generators/testgen/tests/test_redusum_model.py#L165-L195) | — | 待认领 | — |

### PR 2690

**[统一 PMP 测试计划](https://github.com/riscv/riscv-arch-test/pull/2690)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/2690/files) · 汇总第 95 项 · `ba9635f5` · 直接认领 · 复审 · [原修改意见](https://github.com/riscv/riscv-arch-test/pull/2690#pullrequestreview-5400841066) · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　PMP-7、PMP-21、PMP-34、PMP-35。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `2690-01` | 特权模式计划　[代码](https://github.com/riscv/riscv-arch-test/blob/ba9635f5eaa008332b8bdbcf8070282ff4255b42/testplans/priv/PMP_Sm.yaml#L434-L449) | 逐项比对 Sm、S、U 的 OFF、无背景项和未对齐部分匹配场景。核对两条 PMP 规则恢复后，计划和生成器对例外的处理一致。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/ba9635f5eaa008332b8bdbcf8070282ff4255b42/coverpoints/norm/PMP.yaml#L84) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/ba9635f5eaa008332b8bdbcf8070282ff4255b42/coverpoints/norm/PMP.yaml#L99) | — | 待认领 | — |
| `2690-02` | 部分匹配　[代码](https://github.com/riscv/riscv-arch-test/blob/ba9635f5eaa008332b8bdbcf8070282ff4255b42/generators/testgen/src/testgen/priv/extensions/pmp/partial.py#L35-L47) | 用 8 项和 9 项 PMP 配置核对选择边界。对照全匹配、部分匹配、未命中和最低编号优先，检查不精确地址时跳过 xtval，mtinst、htinst 仅屏蔽位 19:15。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/ba9635f5eaa008332b8bdbcf8070282ff4255b42/coverpoints/priv/PMP_partial.svh#L23-L34) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/ba9635f5eaa008332b8bdbcf8070282ff4255b42/coverpoints/priv/PMP_partial.svh#L43-L49) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/ba9635f5eaa008332b8bdbcf8070282ff4255b42/tests/env/rvtest_trap_handler.h#L2561-L2570) | — | 待认领 | — |
| `2690-03` | 扩展套件　[代码](https://github.com/riscv/riscv-arch-test/blob/ba9635f5eaa008332b8bdbcf8070282ff4255b42/testplans/priv/PMP_Zacas.yaml#L5-L10) | 对照浮点、Zca、Zicbo 和原子套件。重点检查宽于 XLEN 的 AMOCAS.D/Q、LR、无保留的 SC 和 Zama16b 未对齐半字，排除单字节部分匹配。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/ba9635f5eaa008332b8bdbcf8070282ff4255b42/testplans/priv/PMP_Zacas.yaml#L17-L28) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/ba9635f5eaa008332b8bdbcf8070282ff4255b42/coverpoints/priv/PMP_coverage.svh#L3054) | — | 待认领 | — |

### PR 2652

**[增加 Rocket 搭配 Saturn 向量单元及 H 扩展的配置](https://github.com/riscv/riscv-arch-test/pull/2652)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/2652/files) · 汇总第 96 项 · `400f0fd5` · 直接认领 · 复审 · [原修改意见](https://github.com/riscv/riscv-arch-test/pull/2652#pullrequestreview-6252221355) · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `2652-01` | Rocket 与 Saturn 配置　[代码](https://github.com/riscv/riscv-arch-test/blob/400f0fd5f602a6db1e2177a05c693ca679e0af32/config/cores/rocket/rocket-saturn-rv64gcvh/rocket-saturn-rv64gcvh.yaml#L413) | 核对 VLEN=128、H 和 Sail 声明。检查新版向量套件名，以及启用 Zicntr 且无 TIME CSR 时的排除规则，避免误排 Zicntr_H 和 mtime。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/400f0fd5f602a6db1e2177a05c693ca679e0af32/config/cores/rocket/rocket-saturn-rv64gcvh/rocket-saturn-rv64gcvh.yaml#L337) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/400f0fd5f602a6db1e2177a05c693ca679e0af32/config/cores/rocket/rocket-saturn-rv64gcvh/sail.json#L556) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/400f0fd5f602a6db1e2177a05c693ca679e0af32/config/cores/rocket/ci.yaml#L342-L346) | — | 待认领 | — |
| `2652-02` | 构建与运行　[代码](https://github.com/riscv/riscv-arch-test/blob/400f0fd5f602a6db1e2177a05c693ca679e0af32/.github/scripts/install-chipyard.sh#L25-L43) | 比对 Chipyard 1.14.0 固定的 rocket-chip、Saturn 提交与配置注释。核对脚本参数，并与 #3111 的 BOOM 分支交叉检查构建目录和模拟器选择。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/400f0fd5f602a6db1e2177a05c693ca679e0af32/config/cores/rocket/rocket-saturn-rv64gcvh/rocket-saturn-rv64gcvh.yaml#L9-L14) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/400f0fd5f602a6db1e2177a05c693ca679e0af32/.github/scripts/run-chipyard.sh#L18-L30) | — | 待认领 | — |
| `2652-03` | 仿真结果　[代码](https://github.com/riscv/riscv-arch-test/blob/400f0fd5f602a6db1e2177a05c693ca679e0af32/tests/env/rvtest_setup.h#L1823-L1833) | 检查共用 Zve32x 启动代码对 vstart、vcsr 的初始化及其他核回归。核对 HTIF 成败、仿真周期上限和宿主超时能否分别识别。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/400f0fd5f602a6db1e2177a05c693ca679e0af32/config/cores/rocket/rocket-saturn-rv64gcvh/rvmodel_macros.h#L41-L46) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/400f0fd5f602a6db1e2177a05c693ca679e0af32/config/cores/rocket/rocket-saturn-rv64gcvh/rvmodel_macros.h#L50-L64) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/400f0fd5f602a6db1e2177a05c693ca679e0af32/.github/scripts/run-chipyard.sh#L9-L11) | — | 待认领 | — |

### PR 2250

**[添加 Zilx 索引整数加载测试](https://github.com/riscv/riscv-arch-test/pull/2250)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/2250/files) · 汇总第 100 项 · `7ba8d97e` · 先协调 · 复审 · [原修改意见](https://github.com/riscv/riscv-arch-test/pull/2250#pullrequestreview-5779728330) · [返回索引](#任务索引)

上游已邀请其他评审人，先看尚未解决的意见。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `2250-01` | 索引寻址　[代码](https://github.com/riscv/riscv-arch-test/blob/7ba8d97e2a20f1ca66ef690fba0dc3b2a4205137/generators/testgen/src/testgen/coverpoints/special/cp_custom_zilx.py#L46-L66) | 在 RV32、RV64 抽查缩放和非缩放寻址，另在 RV64 核对无符号字索引。令源寄存器重合、三寄存器相同或基址为 x0，复算有效地址。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/7ba8d97e2a20f1ca66ef690fba0dc3b2a4205137/generators/testgen/src/testgen/formatters/types/xl_type.py#L77-L95) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/7ba8d97e2a20f1ca66ef690fba0dc3b2a4205137/testplans/priv/Ssstrict_Zilx.yaml#L19-L25) | — | 先协调 | — |
| `2250-02` | 原始编码与识别　[代码](https://github.com/riscv/riscv-arch-test/blob/7ba8d97e2a20f1ca66ef690fba0dc3b2a4205137/tests/env/rvtest_experimental.h#L136-L142) | 从 rvtest_experimental.h 的 .insn 核对 rs1 为索引、rs2 为基址，再对照生成的汇编、反汇编和采样解码，防止源字段互换。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/7ba8d97e2a20f1ca66ef690fba0dc3b2a4205137/generators/testgen/src/testgen/formatters/types/xl_type.py#L66) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/7ba8d97e2a20f1ca66ef690fba0dc3b2a4205137/coverpoints/coverage/RISCV_instruction_sample.svh#L1323) | — | 先协调 | — |
| `2250-03` | 异常与权限　[代码](https://github.com/riscv/riscv-arch-test/blob/7ba8d97e2a20f1ca66ef690fba0dc3b2a4205137/testplans/priv/Exceptions_Zilx.yaml#L4-L13) | 按 rd=x0 和非零分别核对访问故障、非字节未对齐故障与目的寄存器保持。分别检查 PMP 读权限及 Ssstrict 的保留编码覆盖。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/7ba8d97e2a20f1ca66ef690fba0dc3b2a4205137/testplans/priv/PMP_Zilx.yaml#L4) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/7ba8d97e2a20f1ca66ef690fba0dc3b2a4205137/testplans/priv/Ssstrict_Zilx.yaml#L5-L25) | — | 先协调 | — |

### PR 2113

**[增加 Svukte 测试](https://github.com/riscv/riscv-arch-test/pull/2113)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/2113/files) · 汇总第 101 项 · `35652cc8` · 先协调 · 复审 · [原修改意见](https://github.com/riscv/riscv-arch-test/pull/2113#pullrequestreview-5524963913) · [返回索引](#任务索引)

上游已邀请其他评审人，先看尚未解决的意见。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `2113-01` | 非访客访问　[代码](https://github.com/riscv/riscv-arch-test/blob/35652cc8f525be37f737d980e478ec913f40a04f/generators/testgen/src/testgen/priv/extensions/SvukteS.py#L97-L132) | 切换 UKTE、地址位 63 和页映射状态，核对 S/U 访存与取指结果。对照 Sm 组中 MPRV=1、MPP=U 的读写，检查以有效权限判定。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/35652cc8f525be37f737d980e478ec913f40a04f/generators/testgen/src/testgen/priv/extensions/SvukteSm.py#L41-L52) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/35652cc8f525be37f737d980e478ec913f40a04f/coverpoints/priv/Svukte_coverage.svh#L92-L100) | — | 先协调 | — |
| `2113-02` | 访客访问　[代码](https://github.com/riscv/riscv-arch-test/blob/35652cc8f525be37f737d980e478ec913f40a04f/generators/testgen/src/testgen/priv/extensions/SvukteH.py#L281-L316) | 对照 HLV、HLVX、HSV 的有效权限。另在 VU 置 UKTE、vsatp=Bare、hgatp 分页时，核对低地址正常访问，高位地址触发访客页故障，并区分普通页故障。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/35652cc8f525be37f737d980e478ec913f40a04f/generators/testgen/src/testgen/priv/extensions/SvukteH.py#L109-L124) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/35652cc8f525be37f737d980e478ec913f40a04f/testplans/priv/Svukte_H.yaml#L56-L69) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/35652cc8f525be37f737d980e478ec913f40a04f/coverpoints/priv/Svukte_coverage.svh#L421-L425) | — | 先协调 | — |
| `2113-03` | 轨迹字段缺失　[代码](https://github.com/riscv/riscv-arch-test/blob/35652cc8f525be37f737d980e478ec913f40a04f/coverpoints/priv/Svukte_coverage.svh#L117-L126) | 从当前 Sail 轨迹抽查一个读写或取指覆盖项，逐层对照访问标志、虚拟地址位 63 和陷阱类型。若未命中，再判断是未执行、缺字段还是采样表达式有误。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/35652cc8f525be37f737d980e478ec913f40a04f/coverpoints/priv/Svukte_coverage.svh#L171-L180) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/35652cc8f525be37f737d980e478ec913f40a04f/coverpoints/priv/Svukte_coverage.svh#L421-L425) | — | 先协调 | — |

## 已有批准记录仍待评审

### PR 3326

**[PMP_H 从 M 态发起两阶段页表遍历](https://github.com/riscv/riscv-arch-test/pull/3326)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3326/files) · 汇总第 125 项 · `6d1ee849` · 先对照前置 PR · 已有批准记录评审 · [批准记录](https://github.com/riscv/riscv-arch-test/pull/3326#pullrequestreview-6236157810) · [返回索引](#任务索引)

批准版本 `6740cc91db87` 对照当前 `6d1ee849aa1b`。下表区分实质增量、映射或迁移复核，以及未发生相关变化的原逻辑复核。原逻辑复核可按组内需要抽查。

先对照 [#3005](#pr-3005)，只评本 PR 新增的改动。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3326-01` | M 态访客访存　[代码](https://github.com/riscv/riscv-arch-test/blob/6d1ee849aa1b55d066c247cf41b1027b9c6f4aa0/testplans/priv/PMP_H.yaml#L61-L65) | 切换 SPVP 和对应的 VS 叶项 U 位，在 PMP 未锁定时检查 M 态 HLV、HLVX、HSV 的页表读取与最终访问，并保留全部放行的对照。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/6d1ee849aa1b55d066c247cf41b1027b9c6f4aa0/generators/testgen/src/testgen/priv/extensions/pmp/H.py#L465-L473) 批准后核对为原逻辑复核。审批后 PMP_H.yaml 仅移除旧来源和规则字段。SPVP 访存矩阵及对应代码相同。 | — | 待认领 | — |
| `3326-02` | MPRV 路径　[代码](https://github.com/riscv/riscv-arch-test/blob/6d1ee849aa1b55d066c247cf41b1027b9c6f4aa0/generators/testgen/src/testgen/priv/extensions/pmp/H.py#L465-L489) | 固定 MPRV=MPV=1，分别设 MPP=S/U。逐级拒绝 VS、G 页表或最终地址，核对 lw/sw 的访问错误及 MPRV 清理，另查 RV32 的 mstatush.MPV。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/6d1ee849aa1b55d066c247cf41b1027b9c6f4aa0/generators/testgen/src/testgen/priv/extensions/sv/SvHSm.py#L60-L70) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/6d1ee849aa1b55d066c247cf41b1027b9c6f4aa0/testplans/priv/PMP_H.yaml#L66-L70) 批准后核对为原逻辑复核。pmp/H.py 的 MPRV 循环与 SvHSm.py 辅助函数均相同。#3005 依赖仍应独立核对。 | — | 待认领 | — |

### PR 3318

**[补齐多个套件的虚拟化覆盖](https://github.com/riscv/riscv-arch-test/pull/3318)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3318/files) · 汇总第 108 项 · `b83ae510` · 直接认领 · 已有批准记录评审 · [批准记录](https://github.com/riscv/riscv-arch-test/pull/3318#pullrequestreview-6236155575) · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　EndianH-2。原表已有处置　Ssnpm-2。评论补充　X7、X9。

批准版本 `6cef66040e66` 对照当前 `b83ae5102df7`。下表区分实质增量、映射或迁移复核，以及未发生相关变化的原逻辑复核。原逻辑复核可按组内需要抽查。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3318-01` | 虚拟指令与异常　[代码](https://github.com/riscv/riscv-arch-test/blob/b83ae5102df7b41bee34a5292b81b7b65ae907b2/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsHSm.py#L160-L175) | 令 TSR=1、VTSR=0 执行 VU sret，另在 VTVM=1 时执行 VS 的六种 satp 访问。核对两者均触发虚拟指令异常，后者保留 rd。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/b83ae5102df7b41bee34a5292b81b7b65ae907b2/generators/testgen/src/testgen/priv/extensions/H.py#L482-L506) 批准后核对为原逻辑复核。ExceptionsHSm.py 相同，H.py 新增的 H CSR 写保护不改变 VTVM 下的六种 satp 访问。 | — | 待认领 | — |
| `3318-02` | 状态使能　[代码](https://github.com/riscv/riscv-arch-test/blob/b83ae5102df7b41bee34a5292b81b7b65ae907b2/generators/testgen/src/testgen/priv/extensions/Smstateen.py#L80-L123) | 逐个清除 mstateen0 至 3 的 SE，检查 VS/VU 读 hstateen、VU 读 sstateen 均触发非法指令异常且 rd 不变，含 RV32 高半部。 批准后核对为原逻辑复核。Smstateen.py 增加 M 态与 CSR 间接访问检查，当前 PR 的 SE 清零后 VS/VU 路径逐行相同。 | — | 待认领 | — |
| `3318-03` | 计数器写权限　[代码](https://github.com/riscv/riscv-arch-test/blob/b83ae5102df7b41bee34a5292b81b7b65ae907b2/generators/testgen/src/testgen/priv/extensions/Shcounterenw.py#L44-L91) | 在 M 态写全一探测 mhpmcounter3 至 31，RV32 合并两个半部。只对非零计数器检查 HS 能否写置对应 hcounteren 位，卡零时签名应记录编号。 批准后核对为原逻辑复核。探测计数器编号、RV32 高低位合并和 HS 写回检查全部相同。 | — | 待认领 | — |
| `3318-04` | 访客扩展访存　[代码](https://github.com/riscv/riscv-arch-test/blob/b83ae5102df7b41bee34a5292b81b7b65ae907b2/coverpoints/norm/Exceptions.yaml#L867-L885) | 对 VS 浮点及压缩浮点加载、存储故障，按 HS/M 陷阱去向检查 htinst/mtinst 为零或对应转换编码，核对陷阱进入 HS 或 VS 时另一侧寄存器保持不变。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/b83ae5102df7b41bee34a5292b81b7b65ae907b2/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsHCommon.py#L270-L322) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/b83ae5102df7b41bee34a5292b81b7b65ae907b2/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsH.py#L224-L233) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/b83ae5102df7b41bee34a5292b81b7b65ae907b2/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsHCommon.py#L376-L425) · [依据 4](https://github.com/riscv/riscv-arch-test/blob/b83ae5102df7b41bee34a5292b81b7b65ae907b2/generators/testgen/src/testgen/priv/extensions/SsnpmH.py#L1726-L1738) · [依据 5](https://github.com/riscv/riscv-arch-test/blob/b83ae5102df7b41bee34a5292b81b7b65ae907b2/generators/testgen/src/testgen/priv/extensions/SsnpmH.py#L1790-L1803) 批准后核对为映射复核。浮点异常及隔离代码相同。vstvec_sz_acc_op 与 H_trap_vs_csrwrites 分行后仍需确认 cp_vs_trap_isolation 两处映射。 | — | 待认领 | — |

### PR 3316

**[Sv_H 单独启用 VS 阶段翻译及 hgatp=Bare](https://github.com/riscv/riscv-arch-test/pull/3316)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3316/files) · 汇总第 109 项 · `02668c83` · 直接认领 · 已有批准记录评审 · [批准记录](https://github.com/riscv/riscv-arch-test/pull/3316#pullrequestreview-6236155209) · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

批准版本 `128e5f23cb71` 对照当前 `02668c83aa55`。下表区分实质增量、映射或迁移复核，以及未发生相关变化的原逻辑复核。原逻辑复核可按组内需要抽查。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3316-01` | 单阶段分页　[代码](https://github.com/riscv/riscv-arch-test/blob/02668c83aa55ed627d1dde4765c7d6d5d8ee6274/generators/testgen/src/testgen/priv/extensions/sv/SvH.py#L406-L435) | 在仅支持 hgatp=Bare 的配置核对 Sv32/Sv39 的 VS 测试仍入选。复核重构后 HS 的 SUM 不放宽 VS 用户页访问，HS 的 MXR 仍可放宽只执行页读取。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/02668c83aa55ed627d1dde4765c7d6d5d8ee6274/generators/testgen/src/testgen/priv/extensions/sv/SvH.py#L1899-L1924) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/02668c83aa55ed627d1dde4765c7d6d5d8ee6274/generators/testgen/src/testgen/priv/extensions/sv/SvH.py#L412-L430) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/02668c83aa55ed627d1dde4765c7d6d5d8ee6274/testplans/priv/Sv_H.yaml#L26-L35) 批准后核对为实质增量。入口标出的生成开关相同，同文件中 SUM、MXR、SPVP 从位置元组改为 _StatusCase，页表异常用例也改写生成循环。 | — | 待认领 | — |
| `3316-02` | 地址空间隔离　[代码](https://github.com/riscv/riscv-arch-test/blob/02668c83aa55ed627d1dde4765c7d6d5d8ee6274/testplans/priv/Sv_H.yaml#L64-L74) | 让 satp 与 vsatp 将相同虚拟地址映射到不同页，核对切换 V 后的加载和取指。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/02668c83aa55ed627d1dde4765c7d6d5d8ee6274/generators/testgen/src/testgen/priv/extensions/sv/SvH.py#L613-L637) 批准后核对为原逻辑复核。隔离场景的唯一行内改动为未测场景的文字说明，生成器对应位置仅变更注释。 | — | 待认领 | — |
| `3316-03` | 虚拟化栅栏　[代码](https://github.com/riscv/riscv-arch-test/blob/02668c83aa55ed627d1dde4765c7d6d5d8ee6274/generators/testgen/src/testgen/priv/extensions/sv/SvHFenceCommon.py#L54-L64) | hgatp=Bare 时令 VMID=0，把 VS 叶项从 A 页切到 B 页。核对 HFENCE.VVMA 和 VS 的 SFENCE.VMA 生效，支持 Svinval 时再测 HINVAL.VVMA 与 SINVAL.VMA。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/02668c83aa55ed627d1dde4765c7d6d5d8ee6274/generators/testgen/src/testgen/priv/extensions/sv/SvHFenceCommon.py#L166-L193) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/02668c83aa55ed627d1dde4765c7d6d5d8ee6274/generators/testgen/src/testgen/priv/extensions/sv/Svinval.py#L291-L312) 批准后核对为原逻辑复核。HFENCE、HINVAL 与 SINVAL 的 Bare 路径在辅助函数和调用点均保持原样。 | — | 待认领 | — |

### PR 3289

**[跨写入编码及地址范围的 CSR 权限检查](https://github.com/riscv/riscv-arch-test/pull/3289)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3289/files) · 汇总第 110 项 · `7325eccc` · 直接认领 · 已有批准记录评审 · [批准记录](https://github.com/riscv/riscv-arch-test/pull/3289#pullrequestreview-6236154495) · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　S-2、U-1、Zicsr-3。

批准版本 `d67f97b97819` 对照当前 `7325eccce9b4`。下表区分实质增量、映射或迁移复核，以及未发生相关变化的原逻辑复核。原逻辑复核可按组内需要抽查。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3289-01` | 地址类别边界　[代码](https://github.com/riscv/riscv-arch-test/blob/7325eccce9b43bbf100698a824d1e0dfc5809f0f/generators/testgen/src/testgen/priv/extensions/PrivCommon.py#L557-L565) | 按 CSR 位 9 到 8 及只读编码对指定范围分组，核对各组首尾地址、单地址去重，以及已在全量扫描执行的读写形式是否避免重复。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/7325eccce9b43bbf100698a824d1e0dfc5809f0f/generators/testgen/src/testgen/priv/extensions/PrivCommon.py#L580-L605) 批准后核对为原逻辑复核。PrivCommon.py 增加 htimedelta 存在性门控，但权限分组、首尾地址选择和读写变体保持不变。 | — | 待认领 | — |
| `3289-02` | 读写形式　[代码](https://github.com/riscv/riscv-arch-test/blob/7325eccce9b43bbf100698a824d1e0dfc5809f0f/generators/testgen/src/testgen/priv/extensions/H.py#L336-L361) | 区分 rs1 非 x0 但值为零的 CSRRS/CSRRC 写入和零立即数的 CSRRSI/CSRRCI 纯读。核对 VS/VU 越权变体仅取 M 地址，另查只读写入陷阱与 rd 保持。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/7325eccce9b43bbf100698a824d1e0dfc5809f0f/generators/testgen/src/testgen/priv/extensions/H.py#L266-L278) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/7325eccce9b43bbf100698a824d1e0dfc5809f0f/generators/testgen/src/testgen/priv/extensions/PrivCommon.py#L542-L554) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/7325eccce9b43bbf100698a824d1e0dfc5809f0f/generators/testgen/src/testgen/priv/extensions/PrivCommon.py#L588-L605) 批准后核对为原逻辑复核。H.py 增加 scountinhibit 和拒绝 H CSR 写入等公共逻辑。VU 的 M 地址筛选、只读范围与旧版相同。 | — | 待认领 | — |

### PR 3257

**[Sdtrig 的 NAPOT 合法范围与边界](https://github.com/riscv/riscv-arch-test/pull/3257)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3257/files) · 汇总第 111 项 · `bbc90c5b` · 直接认领 · 已有批准记录评审 · [批准记录](https://github.com/riscv/riscv-arch-test/pull/3257#pullrequestreview-6236146348) · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　SL-10。

批准版本 `cc0c994c14fe` 对照当前 `bbc90c5b83d7`。下表区分实质增量、映射或迁移复核，以及未发生相关变化的原逻辑复核。原逻辑复核可按组内需要抽查。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3257-01` | 合法 NAPOT 范围　[代码](https://github.com/riscv/riscv-arch-test/blob/bbc90c5b83d737eb8d9b034ef687f9ea733ff946/generators/testgen/src/testgen/priv/extensions/Sdtrig.py#L3046-L3058) | 取 maskmax6 为 1 和 16，确认 match 与 size 交叉仅用 2 字节。另查合法范围内外的数据匹配，以及 Sm 独有的相邻地址匹配和反匹配。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/bbc90c5b83d737eb8d9b034ef687f9ea733ff946/generators/testgen/src/testgen/priv/extensions/Sdtrig.py#L3008-L3039) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/bbc90c5b83d737eb8d9b034ef687f9ea733ff946/generators/testgen/src/testgen/priv/extensions/Sdtrig.py#L3046-L3074) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/bbc90c5b83d737eb8d9b034ef687f9ea733ff946/generators/testgen/src/testgen/priv/extensions/Sdtrig.py#L3414-L3418) · [依据 4](https://github.com/riscv/riscv-arch-test/blob/cc0c994c14fea1cf998b0f8a40040742450afba8/generators/testgen/src/testgen/priv/extensions/SdtrigCommon.py#L3038-L3051) 批准后核对为迁移复核。SdtrigCommon.py 并到 Sdtrig.py。范围边界和固定 2 字节用例保持，地址用例的注释从 SdtrigSm 改为 Sdtrig_Sm。 | — | 待认领 | — |
| `3257-02` | 覆盖门控　[代码](https://github.com/riscv/riscv-arch-test/blob/bbc90c5b83d737eb8d9b034ef687f9ea733ff946/coverpoints/general/RISCV_coverage_sdtrig_functions.svh#L244-L265) | 对照 match=1、9 的配置与范围上限，检查 S、Sm、U 的数据匹配覆盖。地址匹配仅应由 Sm 的 lb 采样，避免产生无法命中的组合。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/bbc90c5b83d737eb8d9b034ef687f9ea733ff946/coverpoints/general/RISCV_coverage_sdtrig_mcontrol6_coverpoints.svh#L113-L139) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/bbc90c5b83d737eb8d9b034ef687f9ea733ff946/coverpoints/priv/Sdtrig_coverage.svh#L479-L481) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/bbc90c5b83d737eb8d9b034ef687f9ea733ff946/coverpoints/priv/Sdtrig_coverage.svh#L514) · [依据 4](https://github.com/riscv/riscv-arch-test/blob/bbc90c5b83d737eb8d9b034ef687f9ea733ff946/coverpoints/priv/Sdtrig_coverage.svh#L897) · [依据 5](https://github.com/riscv/riscv-arch-test/blob/bbc90c5b83d737eb8d9b034ef687f9ea733ff946/coverpoints/priv/Sdtrig_coverage.svh#L1225) 批准后核对为实质增量。主入口中的范围和匹配覆盖相同。辅助文件中的两个函数将 tdata2 改为按 hart、issue 的 SAMPLE_AFTER 读取，范围编号仍直接读当前 CSR。 | — | 待认领 | — |

### PR 3204

**[收紧 WARL 字段检查](https://github.com/riscv/riscv-arch-test/pull/3204)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3204/files) · 汇总第 112 项 · `c55f4060` · 直接认领 · 已有批准记录评审 · [批准记录](https://github.com/riscv/riscv-arch-test/pull/3204#pullrequestreview-6236211382) · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　S-5、Sm-4、Sm-13。评论补充　X4。

批准版本 `df133740061d` 对照当前 `c55f4060f298`。下表区分实质增量、映射或迁移复核，以及未发生相关变化的原逻辑复核。原逻辑复核可按组内需要抽查。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3204-01` | 基本模式合法值　[代码](https://github.com/riscv/riscv-arch-test/blob/c55f4060f298f84575267d91d6fa1460187018a5/generators/testgen/src/testgen/priv/extensions/Sm.py#L1078-L1096) | 检查 misa 不允许 H/E 同为 1 或 I/E 同为 0，MPP 保留写后只能读回已实现模式，并核对 RV64 的 SXL/UXL 是否随支持模式限定读回集合。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/c55f4060f298f84575267d91d6fa1460187018a5/generators/testgen/src/testgen/priv/extensions/Sm.py#L726-L738) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/c55f4060f298f84575267d91d6fa1460187018a5/generators/testgen/src/testgen/priv/extensions/Sm.py#L1803-L1828) 批准后核对为原逻辑复核。Sm.py 其他通用测试有调整，misa.H/E、I/E、MPP、SXL 和 UXL 的目标行均相同。 | — | 待认领 | — |
| `3204-02` | WARL 通用判定　[代码](https://github.com/riscv/riscv-arch-test/blob/c55f4060f298f84575267d91d6fa1460187018a5/generators/testgen/src/testgen/priv/extensions/HCommon.py#L327-L345) | 对照单值和多值 legal_values 输入，验证多个合法读回都可通过，集合外值仍会被拒绝。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/c55f4060f298f84575267d91d6fa1460187018a5/generators/testgen/src/testgen/asm/csr.py#L237-L258) 批准后核对为实质增量。csr.py 合法值位图逻辑相同。HCommon.py 的 H CSR 立即数及旧值读取路径新增 access_unchecked 条件掩码，需验证与合法值检查的分工。 | — | 待认领 | — |
| `3204-03` | 指针掩码字段　[代码](https://github.com/riscv/riscv-arch-test/blob/c55f4060f298f84575267d91d6fa1460187018a5/coverpoints/norm/Ssnpm.yaml#L42-L53) | 分别检查 PMM=01 与未实现的 10/11 是否读回合法值。对写 01 后的 MPRV 访问，核对无标签加载值及状态恢复，不能据此推断具体 PMLEN。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/c55f4060f298f84575267d91d6fa1460187018a5/generators/testgen/src/testgen/priv/extensions/ZpmCommon.py#L1478-L1508) 批准后核对为映射复核。ZpmCommon.py 写入与加载用例一致。henvcfg_pmm_op 新挂接 cp_henvcfg_pmm_rsv，可附在 3204-02 核对。 | — | 待认领 | — |

### PR 3161

**[按需生成根页表与恒等映射](https://github.com/riscv/riscv-arch-test/pull/3161)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3161/files) · 汇总第 113 项 · `b3cd3c76` · 直接认领 · 已有批准记录评审 · [批准记录](https://github.com/riscv/riscv-arch-test/pull/3161#pullrequestreview-6236141322) · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

批准版本 `fabed9629488` 对照当前 `b3cd3c76aa86`。下表区分实质增量、映射或迁移复核，以及未发生相关变化的原逻辑复核。原逻辑复核可按组内需要抽查。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3161-01` | 生成条件　[代码](https://github.com/riscv/riscv-arch-test/blob/b3cd3c76aa860136559fbe8fb9dbc0abf5996167/generators/testgen/src/testgen/io/writer.py#L95-L107) | 分别用代码、原始数据、PTE_SETUP 和 SATP_SETUP 宏引用 S 根页表，另测仅引用 H 或 V 根页表及完全不引用，核对两项 RVTEST_USES 宏。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/b3cd3c76aa860136559fbe8fb9dbc0abf5996167/generators/testgen/src/testgen/io/writer.py#L23-L29) 批准后核对为原逻辑复核。writer.py 变更涉及向量参数与输出路径，S/H 页表使用宏的探测逻辑相同。 | — | 待认领 | — |
| `3161-02` | 启动和内存布局　[代码](https://github.com/riscv/riscv-arch-test/blob/b3cd3c76aa860136559fbe8fb9dbc0abf5996167/tests/env/rvtest_setup.h#L1179-L1193) | 比较无页表、仅 S、仅 H/V 和两者并用的链接结果。核对 S/V 根按 4 KiB、H 根按 16 KiB 对齐，仅使用 S 根且支持 S 时生成恒等映射。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/b3cd3c76aa860136559fbe8fb9dbc0abf5996167/tests/env/rvtest_setup.h#L368-L379) 批准后核对为原逻辑复核。rvtest_setup.h 其他启动逻辑有变化，根页表分配、对齐及恒等映射启用条件保持原样。 | — | 待认领 | — |

### PR 3160

**[修正用例标签、检查 MPRV 取指并移除 tcontrol 测试](https://github.com/riscv/riscv-arch-test/pull/3160)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3160/files) · 汇总第 114 项 · `f7978dd2` · 直接认领 · 已有批准记录评审 · [批准记录](https://github.com/riscv/riscv-arch-test/pull/3160#pullrequestreview-6236147103) · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　I-3。

批准版本 `463997505617` 对照当前 `f7978dd2613f`。下表区分实质增量、映射或迁移复核，以及未发生相关变化的原逻辑复核。原逻辑复核可按组内需要抽查。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3160-01` | 用例标签　[代码](https://github.com/riscv/riscv-arch-test/blob/f7978dd2613feab0277257db1d1d86f234f7ad3a/generators/testgen/src/testgen/priv/extensions/sv/Svadu.py#L262-L272) | 核对 Svadu 读、写、取指各自的 fault_no_update 覆盖项，Sscofpmf 的 OF 模式应进入 bin 名。再查 jalr、c.jr、c.jalr 负偏移统一标为 cp_offset。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/f7978dd2613feab0277257db1d1d86f234f7ad3a/generators/testgen/src/testgen/priv/extensions/Sscofpmf.py#L627-L654) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/f7978dd2613feab0277257db1d1d86f234f7ad3a/generators/testgen/src/testgen/coverpoints/special/cp_offset.py#L56) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/f7978dd2613feab0277257db1d1d86f234f7ad3a/generators/testgen/src/testgen/coverpoints/special/cp_offset.py#L81) · [依据 4](https://github.com/riscv/riscv-arch-test/blob/f7978dd2613feab0277257db1d1d86f234f7ad3a/generators/testgen/src/testgen/coverpoints/special/cp_offset.py#L102) 批准后核对为原逻辑复核。Svadu、Sscofpmf 与 cp_offset 的标签修复在审批版本已存在。 | — | 待认领 | — |
| `3160-02` | MPRV 取指　[代码](https://github.com/riscv/riscv-arch-test/blob/f7978dd2613feab0277257db1d1d86f234f7ad3a/generators/testgen/src/testgen/priv/extensions/sv/access.py#L157-L176) | 在 MPRV=1、MPP=S/U 时清除恒等映射根项 X，核对 M 态取指仍成功且随后恢复 X。另查误对齐用例只保留加载与存储。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/f7978dd2613feab0277257db1d1d86f234f7ad3a/generators/testgen/src/testgen/priv/extensions/sv/Sv_Exceptions.py#L165-L171) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/f7978dd2613feab0277257db1d1d86f234f7ad3a/generators/testgen/src/testgen/priv/extensions/sv/access.py#L189-L204) 批准后核对为原逻辑复核。access.py 改为 load_constant 装地址，MPRV 取指前后清除和恢复 X 位的逻辑不变。 | — | 待认领 | — |
| `3160-03` | 移除无效检查　[代码](https://github.com/riscv/riscv-arch-test/blob/f7978dd2613feab0277257db1d1d86f234f7ad3a/generators/testgen/src/testgen/priv/extensions/Sdtrig.py#L4564-L4575) | 确认 tcontrol 仅在 Sm 生成并采样。核对 S 组新增的 cp_tselect_nonexistent 与现有用例相符，避免误删仍有意义的 M 态寄存器检查。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/f7978dd2613feab0277257db1d1d86f234f7ad3a/generators/testgen/src/testgen/priv/extensions/Sdtrig.py#L4602-L4611) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/f7978dd2613feab0277257db1d1d86f234f7ad3a/coverpoints/priv/Sdtrig_coverage.svh#L696-L707) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/f7978dd2613feab0277257db1d1d86f234f7ad3a/coverpoints/priv/Sdtrig_coverage.svh#L1345-L1356) · [依据 4](https://github.com/riscv/riscv-arch-test/blob/463997505617461cb3cb5e13d70da2c317bfc09e/generators/testgen/src/testgen/priv/extensions/SdtrigCommon.py#L4571-L4581) 批准后核对为迁移复核。旧版已仅在 Sm 生成 tcontrol。新 _in_group 追加分组前缀后再统计陷阱，需核对合并后的组名、生成名和 S 组 tselect 采样。 | — | 待认领 | — |

### PR 3110

**[增加 Shakti E/C 配置](https://github.com/riscv/riscv-arch-test/pull/3110)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3110/files) · 汇总第 115 项 · `babe5a30` · 直接认领 · 已有批准记录评审 · [批准记录](https://github.com/riscv/riscv-arch-test/pull/3110#pullrequestreview-6236151485) · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

批准版本 `73271c50e830` 对照当前 `babe5a306ced`。下表区分实质增量、映射或迁移复核，以及未发生相关变化的原逻辑复核。原逻辑复核可按组内需要抽查。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3110-01` | Shakti E 核　[代码](https://github.com/riscv/riscv-arch-test/blob/babe5a306cedffa2d0483925d0aca7d1c761ddc7/config/cores/shakti-eclass/shakti-eclass-rv32imac/sail.json#L187-L195) | 对照 E 核 RV32IMAC、U 态及 16 项 PMP 配置。核对 Sail 0.17.1 对 MPP=1/2 保留原值，并复查 Sm_xret 排除理由变化。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/babe5a306cedffa2d0483925d0aca7d1c761ddc7/config/cores/shakti-eclass/shakti-eclass-rv32imac/shakti-eclass-rv32imac.yaml#L130-L137) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/babe5a306cedffa2d0483925d0aca7d1c761ddc7/.github/scripts/install-shakti.sh#L242-L262) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/babe5a306cedffa2d0483925d0aca7d1c761ddc7/config/cores/shakti-eclass/ci.yaml#L10-L24) · [依据 4](https://github.com/riscv/riscv-arch-test/blob/73271c50e830c19b96db6b65d5178bf356549883/config/cores/shakti-eclass/ci.yaml#L65-L70) 批准后核对为实质增量。Sail 从 0.16 升至 0.17.1，新增 MPP 保留原值策略。Sm_xret 仍排除，但原因分组改变。 | — | 待认领 | — |
| `3110-02` | Shakti C 核　[代码](https://github.com/riscv/riscv-arch-test/blob/babe5a306cedffa2d0483925d0aca7d1c761ddc7/config/cores/shakti-cclass/ci.yaml#L49-L59) | 核对 C 核 RV64GC、Sv39 和 8 项可用 PMP。复查 Sm_xret 与 Sm_Zicntr_mtime 新排除，区分特权版本导致的 MPRV 差异和 CLINT 无 mtime 写路径。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/babe5a306cedffa2d0483925d0aca7d1c761ddc7/config/cores/shakti-cclass/shakti-cclass-rv64gc/shakti-cclass-rv64gc.yaml#L18-L20) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/babe5a306cedffa2d0483925d0aca7d1c761ddc7/config/cores/shakti-cclass/shakti-cclass-rv64gc/shakti-cclass-rv64gc.yaml#L414-L417) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/babe5a306cedffa2d0483925d0aca7d1c761ddc7/.github/scripts/install-shakti.sh#L345-L353) · [依据 4](https://github.com/riscv/riscv-arch-test/blob/babe5a306cedffa2d0483925d0aca7d1c761ddc7/config/cores/shakti-cclass/shakti-cclass-rv64gc/sail.json#L111-L112) 批准后核对为实质增量。C 核 CI 新排除 Sm_xret 与 Sm_Zicntr_mtime，需区分特权版本差异和 CLINT 硬件限制。 | — | 待认领 | — |
| `3110-03` | 共用仿真脚本　[代码](https://github.com/riscv/riscv-arch-test/blob/babe5a306cedffa2d0483925d0aca7d1c761ddc7/.github/scripts/run-shakti.sh#L25-L49) | 分别检查 E/C 核 ELF 转 code.mem 的 4/8 字节字宽、临时目录隔离和 app_log 输出。模拟器恒返回零，核对上层能否识别缺失或失败的 RVCP-SUMMARY 及超时。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/babe5a306cedffa2d0483925d0aca7d1c761ddc7/.github/scripts/run-shakti.sh#L9-L12) 批准后核对为原逻辑复核。共享仿真脚本完全相同，4/8 字节转换和依赖 UART 汇总的行为已存在。 | — | 待认领 | — |

### PR 3108

**[增加 VexRiscv 和 NaxRiscv 配置](https://github.com/riscv/riscv-arch-test/pull/3108)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3108/files) · 汇总第 116 项 · `1590dc81` · 直接认领 · 已有批准记录评审 · [批准记录](https://github.com/riscv/riscv-arch-test/pull/3108#pullrequestreview-6236151137) · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

批准版本 `fd80afb20f99` 对照当前 `1590dc81b2b9`。下表区分实质增量、映射或迁移复核，以及未发生相关变化的原逻辑复核。原逻辑复核可按组内需要抽查。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3108-01` | VexRiscv　[代码](https://github.com/riscv/riscv-arch-test/blob/1590dc81b2b91bbb9e8dd9bdec6be4c0a6030553/config/cores/vexriscv/ci.yaml#L23-L26) | 核对仅 M 态的 VexRiscv 在新版 Sail 下 MPP 固定为 M，确认 Interrupts_Sm_trigger_M 改名后仍命中预期测试，并区分平台退出和周期超时。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/fd80afb20f99d4522e2ee322e1ca95ab9d0e1fea/config/cores/vexriscv/ci.yaml#L23-L26) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/1590dc81b2b91bbb9e8dd9bdec6be4c0a6030553/config/cores/vexriscv/vexriscv-imac/sail.json#L108-L109) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/1590dc81b2b91bbb9e8dd9bdec6be4c0a6030553/config/cores/vexriscv/vexriscv-imac/vexriscv-imac.yaml#L23-L35) · [依据 4](https://github.com/riscv/riscv-arch-test/blob/1590dc81b2b91bbb9e8dd9bdec6be4c0a6030553/.github/scripts/vexriscv-tb.cpp#L27-L44) 批准后核对为实质增量。中断排除项改为 Interrupts_Sm_trigger_M。相关 Sail 配置升至 0.17.1，明确 M 态核的 MPP 非法写行为。 | — | 待认领 | — |
| `3108-02` | NaxRiscv　[代码](https://github.com/riscv/riscv-arch-test/blob/1590dc81b2b91bbb9e8dd9bdec6be4c0a6030553/config/cores/naxriscv/ci.yaml#L33-L46) | 核对 NaxRiscv 的四个中断优先级排除项和新增 Sm_xret 的特权版本依据。对照 ELF 起址、nax_pass 和 PASS 文件检查结果判定。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/1590dc81b2b91bbb9e8dd9bdec6be4c0a6030553/config/cores/naxriscv/naxriscv-rv64imafdc/sail.json#L108-L109) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/1590dc81b2b91bbb9e8dd9bdec6be4c0a6030553/config/cores/naxriscv/naxriscv-rv64imafdc/link.ld#L3-L8) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/1590dc81b2b91bbb9e8dd9bdec6be4c0a6030553/.github/scripts/run-naxriscv.sh#L25-L30) · [依据 4](https://github.com/riscv/riscv-arch-test/blob/1590dc81b2b91bbb9e8dd9bdec6be4c0a6030553/config/cores/naxriscv/naxriscv-rv64imafdc/naxriscv-rv64imafdc.yaml#L17-L19) 批准后核对为实质增量。四项中断优先级排除改名，新增 Sm_xret 排除，Sail 配置引入 MPP 保持策略。 | — | 待认领 | — |

### PR 3105

**[增加 NEORV32 配置](https://github.com/riscv/riscv-arch-test/pull/3105)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3105/files) · 汇总第 117 项 · `9ce897ef` · 直接认领 · 已有批准记录评审 · [批准记录](https://github.com/riscv/riscv-arch-test/pull/3105#pullrequestreview-6236150732) · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

批准版本 `5576fcbd0d16` 对照当前 `9ce897efccdd`。下表区分实质增量、映射或迁移复核，以及未发生相关变化的原逻辑复核。原逻辑复核可按组内需要抽查。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3105-01` | NEORV32 硬件参数　[代码](https://github.com/riscv/riscv-arch-test/blob/9ce897efccdd971a89d243da009fb828bacfcd41/config/cores/neorv32/neorv32-rv32imacbk-u-pmp/sail.json#L4-L12) | 优先核对新版 Sail 对 NEORV32 的 misa.X=1 及非法 MPP 写入后回读 U 的配置。再比对 UDB 与 RTL 的 16 项 PMP 和 4 个 64 位 HPM 计数器。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/9ce897efccdd971a89d243da009fb828bacfcd41/config/cores/neorv32/neorv32-rv32imacbk-u-pmp/sail.json#L186-L187) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/9ce897efccdd971a89d243da009fb828bacfcd41/.github/scripts/neorv32-act-top.vhd#L90-L96) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/9ce897efccdd971a89d243da009fb828bacfcd41/config/cores/neorv32/neorv32-rv32imacbk-u-pmp/neorv32-rv32imacbk-u-pmp.yaml#L233-L248) · [依据 4](https://github.com/riscv/riscv-arch-test/blob/5576fcbd0d16ac245090fb725975565c41389fd8/config/cores/neorv32/neorv32-rv32imacbk-u-pmp/sail.json#L4) 批准后核对为实质增量。12 个文件仅 sail.json 有变动。模式升至 0.17.1，新增 misa.X 与非法 MPP 写入回读 U 的选择。 | — | 待认领 | — |
| `3105-02` | 仿真与结果上报　[代码](https://github.com/riscv/riscv-arch-test/blob/9ce897efccdd971a89d243da009fb828bacfcd41/.github/scripts/neorv32-act-tb.sv#L69-L90) | 核对 ELF 转 32 位 HEX 后从 0x80000000 加载。向 0xF0000004 写零应通过，写非零应失败，超出周期应报超时，并查上层 RVCP-SUMMARY。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/9ce897efccdd971a89d243da009fb828bacfcd41/.github/scripts/neorv32-act-tb.sv#L53-L60) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/9ce897efccdd971a89d243da009fb828bacfcd41/.github/scripts/run-neorv32.sh#L23-L29) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/9ce897efccdd971a89d243da009fb828bacfcd41/.github/scripts/run-neorv32.sh#L4-L7) 批准后核对为原逻辑复核。仿真平台和运行脚本无变化。ELF 转 HEX、退出寄存器与周期超时仍按旧逻辑处理。 | — | 待认领 | — |

### PR 3100

**[使跨界测试的 xtval 检查兼容不同拆分顺序](https://github.com/riscv/riscv-arch-test/pull/3100)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3100/files) · 汇总第 118 项 · `7805b6dc` · 直接认领 · 已有批准记录评审 · [批准记录](https://github.com/riscv/riscv-arch-test/pull/3100#pullrequestreview-6236142245) · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

批准版本 `569ea5be2645` 对照当前 `7805b6dc9aaf`。下表区分实质增量、映射或迁移复核，以及未发生相关变化的原逻辑复核。原逻辑复核可按组内需要抽查。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3100-01` | 跨页访存宽度　[代码](https://github.com/riscv/riscv-arch-test/blob/7805b6dc9aafa12155edd4fb434f4ea854bceba6/generators/testgen/src/testgen/priv/extensions/Shtvala.py#L335-L354) | 在页偏移 0xFFF 测 lh、sh、hlv.h 和 hsv.h。支持误对齐时应仅第二页字节故障，非零 htinst 的地址偏移为 1。另查不支持时的未对齐异常。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/7805b6dc9aafa12155edd4fb434f4ea854bceba6/generators/testgen/src/testgen/priv/extensions/Shtvala.py#L226-L234) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/7805b6dc9aafa12155edd4fb434f4ea854bceba6/generators/testgen/src/testgen/priv/extensions/Shtvala.py#L184-L196) 批准后核对为原逻辑复核。Shtvala.py 全文相同。四条半字指令在页边界的偏移保持 1。 | — | 待认领 | — |
| `3100-02` | 异常地址记录　[代码](https://github.com/riscv/riscv-arch-test/blob/7805b6dc9aafa12155edd4fb434f4ea854bceba6/coverpoints/norm/H.yaml#L898-L907) | 核对半字访问的有效偏移为 0xFFF。HS/M 接收客体页故障时，stval/mtval 应指向下一页起始，htval/mtval2 为对应 GPA 右移两位或零，故障加载保持 rd。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/7805b6dc9aafa12155edd4fb434f4ea854bceba6/testplans/priv/Sv_H.yaml#L129-L134) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/7805b6dc9aafa12155edd4fb434f4ea854bceba6/testplans/priv/Sv_HSm.yaml#L49-L56) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/7805b6dc9aafa12155edd4fb434f4ea854bceba6/generators/testgen/src/testgen/priv/extensions/sv/SvH.py#L1069-L1079) · [依据 4](https://github.com/riscv/riscv-arch-test/blob/7805b6dc9aafa12155edd4fb434f4ea854bceba6/generators/testgen/src/testgen/priv/extensions/sv/SvH.py#L60-L65) 批准后核对为映射复核。Sv_H.yaml 仅删旧元数据。规范表 htval_trapval_other 关联三条新的跨页覆盖项，需核对名称和陷阱去向。 | — | 待认领 | — |

### PR 3065

**[CBO 块内偏移、xtinst、MPRV 及硬件 A/D 更新](https://github.com/riscv/riscv-arch-test/pull/3065)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3065/files) · 汇总第 119 项 · `2506395c` · 直接认领 · 已有批准记录评审 · [批准记录](https://github.com/riscv/riscv-arch-test/pull/3065#pullrequestreview-6236211790) · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　PMP-12、Sv-16、SP-11。

批准版本 `1d5d060fb125` 对照当前 `2506395c2204`。下表区分实质增量、映射或迁移复核，以及未发生相关变化的原逻辑复核。原逻辑复核可按组内需要抽查。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3065-01` | 块内偏移　[代码](https://github.com/riscv/riscv-arch-test/blob/2506395c2204ef5fc6ae5407390bb30711d6a67a/generators/testgen/src/testgen/priv/extensions/sv/SvHZicbo.py#L416-L466) | 取 rs1 为块首加 3，核对 VS/VU 下故障 stval 是否保留原始地址，并检查无故障对照。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/2506395c2204ef5fc6ae5407390bb30711d6a67a/testplans/priv/Sv_HZicbo.yaml#L103-L112) 批准后核对为原逻辑复核。块内偏移及故障 stval 生成代码相同。 | — | 待认领 | — |
| `3065-02` | 转换指令　[代码](https://github.com/riscv/riscv-arch-test/blob/2506395c2204ef5fc6ae5407390bb30711d6a67a/testplans/priv/Sv_HZicbo.yaml#L113-L119) | 分别检查陷入 HS 的 CBO 故障和 MPRV 访问陷入 M 的客体页故障。htinst、mtinst 应为零或原 CBO 清除 rs1 字段后的编码。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/2506395c2204ef5fc6ae5407390bb30711d6a67a/testplans/priv/Sv_HSm.yaml#L57-L70) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/2506395c2204ef5fc6ae5407390bb30711d6a67a/generators/testgen/src/testgen/priv/extensions/sv/SvHSm.py#L256-L269) 批准后核对为原逻辑复核。Sv_HZicbo.yaml 清理来源和旧规则，转换指令与零值判定不变。 | — | 待认领 | — |
| `3065-03` | MPRV 与配置恢复　[代码](https://github.com/riscv/riscv-arch-test/blob/2506395c2204ef5fc6ae5407390bb30711d6a67a/generators/testgen/src/testgen/priv/extensions/sv/SvHSm.py#L256-L310) | 组合 MPRV、MPV 和 MPP，核对 VS 页故障及 G 阶段客体页故障的触发条件。清空 menvcfg 的 CBO 控制位后不得误报非法指令，结束恢复原 CBIE、CBCFE、CBZE。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/2506395c2204ef5fc6ae5407390bb30711d6a67a/testplans/priv/Sv_HSm.yaml#L63-L70) 批准后核对为原逻辑复核。MPRV、MPV、MPP 组合及 menvcfg 的保存恢复逻辑完全相同。 | — | 待认领 | — |
| `3065-04` | A/D 更新　[代码](https://github.com/riscv/riscv-arch-test/blob/2506395c2204ef5fc6ae5407390bb30711d6a67a/generators/testgen/src/testgen/priv/extensions/sv/SvaduH.py#L96-L119) | 令 ADUE=1、叶项 A=D=0。先让 hgatp 为 Bare 测 VS，再让 vsatp 为 Bare 测 G，逐次回读叶项，所有 CBO 都应置 A，仅 cbo.zero 置 D。 批准后核对为原逻辑复核。VS、G 分别启用分页的 A/D 测试生成器全文相同。 | — | 待认领 | — |

### PR 3005

**[PMP 增加 VS、VU 与两阶段访问](https://github.com/riscv/riscv-arch-test/pull/3005)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3005/files) · 汇总第 120 项 · `d25aed38` · 直接认领 · 已有批准记录评审 · [批准记录](https://github.com/riscv/riscv-arch-test/pull/3005#pullrequestreview-6236144244) · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。评论补充　X8。

批准版本 `067ed3472bc4` 对照当前 `d25aed3816cf`。下表区分实质增量、映射或迁移复核，以及未发生相关变化的原逻辑复核。原逻辑复核可按组内需要抽查。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3005-01` | 直接访客访问　[代码](https://github.com/riscv/riscv-arch-test/blob/d25aed3816cf51b3242a328bf434c42b1ced8d5b/testplans/priv/PMP_H.yaml#L5-L10) | 在 vsatp 和 hgatp 均为 Bare 时，按实现能力检查 VS/VU 取指、加载与存储的锁定位及 OFF、NAPOT、NA4、TOR 组合，确认分别进入 PMP_S 和 PMP_U 覆盖组。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/d25aed3816cf51b3242a328bf434c42b1ced8d5b/coverpoints/priv/PMP_coverage.svh#L421-L445) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/d25aed3816cf51b3242a328bf434c42b1ced8d5b/generators/testgen/src/testgen/priv/extensions/pmp/_lower_mode.py#L45-L71) 批准后核对为原逻辑复核。PMP_H.yaml 清理旧出处与规则，直接访问及 S/U 组复用未变。 | — | 待认领 | — |
| `3005-02` | 有效特权切换　[代码](https://github.com/riscv/riscv-arch-test/blob/d25aed3816cf51b3242a328bf434c42b1ced8d5b/generators/testgen/src/testgen/priv/extensions/pmp/H.py#L117-L147) | 在双 Bare 下检查 MPRV、MPV 对访存和取指的不同影响，再核对 M 和 HS 发起的 HLV、HSV、HLVX 所用有效权限，HLVX 需要 PMP 同时允许 R 与 X。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/d25aed3816cf51b3242a328bf434c42b1ced8d5b/generators/testgen/src/testgen/priv/extensions/pmp/_lower_mode.py#L177-L195) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/d25aed3816cf51b3242a328bf434c42b1ced8d5b/testplans/priv/PMP_H.yaml#L15-L26) 批准后核对为原逻辑复核。pmp/H.py 相同，关联 _lower_mode.py 对应差异为注释和输出文案。 | — | 待认领 | — |
| `3005-03` | 两阶段页表　[代码](https://github.com/riscv/riscv-arch-test/blob/d25aed3816cf51b3242a328bf434c42b1ced8d5b/coverpoints/priv/PMP_coverage.svh#L3832-L3853) | 核对 4 KiB 页表和 16 KiB G 根的 NAPOT 编码与独立条目。区分拒绝页表、最终物理地址及仅拒绝访客地址，另查 Svadu 的 A/D 更新与异常优先级。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/d25aed3816cf51b3242a328bf434c42b1ced8d5b/generators/testgen/src/testgen/priv/extensions/pmp/H.py#L50-L67) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/d25aed3816cf51b3242a328bf434c42b1ced8d5b/testplans/priv/PMP_H.yaml#L9-L10) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/d25aed3816cf51b3242a328bf434c42b1ced8d5b/testplans/priv/PMP_H.yaml#L28-L32) · [依据 4](https://github.com/riscv/riscv-arch-test/blob/d25aed3816cf51b3242a328bf434c42b1ced8d5b/coverpoints/priv/PMP_coverage.svh#L3620-L3623) 批准后核对为原逻辑复核。覆盖文件改动集中在其他位置，包括 CBO 分组，PMP_H 两阶段交叉逻辑相同。 | — | 待认领 | — |

### PR 2990

**[Sv 跨页取指和访存的缺页异常](https://github.com/riscv/riscv-arch-test/pull/2990)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/2990/files) · 汇总第 121 项 · `47e48dde` · 直接认领 · 已有批准记录评审 · [批准记录](https://github.com/riscv/riscv-arch-test/pull/2990#pullrequestreview-6236147864) · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　Sv-2。

批准版本 `ce3fcd212d45` 对照当前 `47e48dde003b`。下表区分实质增量、映射或迁移复核，以及未发生相关变化的原逻辑复核。原逻辑复核可按组内需要抽查。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `2990-01` | 取指跨页　[代码](https://github.com/riscv/riscv-arch-test/blob/47e48dde003b2f5a32a99e8182235cc55363a0d9/coverpoints/norm/S.yaml#L383-L389) | 在支持 Zca 的 S/U 态，从页尾前两字节执行 32 位指令。比较两页可执行、首页无效、次页无效及次页不可执行，核对 xepc 指令起址和 xtval 故障半字地址。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/47e48dde003b2f5a32a99e8182235cc55363a0d9/generators/testgen/src/testgen/priv/extensions/sv/Sv.py#L1199-L1220) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/47e48dde003b2f5a32a99e8182235cc55363a0d9/testplans/priv/Sv_Exceptions.yaml#L35-L41) 批准后核对为映射复核。取指生成器相同。规范表中原空白的 stval_faulting_address_variable_instr 补上 S/U 跨页取指覆盖。 | — | 待认领 | — |
| `2990-02` | 加载与存储跨页　[代码](https://github.com/riscv/riscv-arch-test/blob/47e48dde003b2f5a32a99e8182235cc55363a0d9/generators/testgen/src/testgen/priv/extensions/sv/Sv.py#L1275-L1287) | 按整数与浮点宽度遍历偏移，比较两页有效、首页或次页无效及次页仅可执行。执行误对齐访问时，多字节落入故障页需顺序拆分，另查未对齐异常与 xtval。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/47e48dde003b2f5a32a99e8182235cc55363a0d9/generators/testgen/src/testgen/priv/extensions/sv/Sv.py#L1338-L1345) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/47e48dde003b2f5a32a99e8182235cc55363a0d9/testplans/priv/Sv_Exceptions.yaml#L22-L31) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/47e48dde003b2f5a32a99e8182235cc55363a0d9/testplans/priv/Sv_Exceptions.yaml#L58-L68) 批准后核对为原逻辑复核。加载和存储实现相同，关联计划删去旧规范字段。 | — | 待认领 | — |
| `2990-03` | 覆盖与轨迹　[代码](https://github.com/riscv/riscv-arch-test/blob/47e48dde003b2f5a32a99e8182235cc55363a0d9/coverpoints/priv/Sv_coverage.svh#L1231-L1238) | 按委托能力选择 stval 或 mtval。上报虚拟地址时区分首页和次页故障，否则合并故障覆盖，分别核对 S/U 取指、加载和存储采样。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/47e48dde003b2f5a32a99e8182235cc55363a0d9/coverpoints/priv/Sv_coverage.svh#L1274-L1290) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/47e48dde003b2f5a32a99e8182235cc55363a0d9/coverpoints/priv/Sv_coverage.svh#L1578-L1581) 批准后核对为原逻辑复核。覆盖文件其他段有同步，跨页采样、委托路径和故障分类保持原样。 | — | 待认领 | — |

### PR 2887

**[PMP 可用条目覆盖及高编号条目 NAPOT 回读](https://github.com/riscv/riscv-arch-test/pull/2887)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/2887/files) · 汇总第 122 项 · `d9bcdf0b` · 直接认领 · 已有批准记录评审 · [批准记录](https://github.com/riscv/riscv-arch-test/pull/2887#pullrequestreview-6236147470) · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　PMP-16。

批准版本 `1261df49bc40` 对照当前 `d9bcdf0b24fb`。下表区分实质增量、映射或迁移复核，以及未发生相关变化的原逻辑复核。原逻辑复核可按组内需要抽查。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `2887-01` | 可用 PMP 条目　[代码](https://github.com/riscv/riscv-arch-test/blob/d9bcdf0b24fbbf2f65e51c09bae1ccdffe319f90/tests/env/derived_config.svh#L165-L191) | 对照可用项数 N=8、16、17、64 的边界，排除背景项 N−1 及以上。只有 N 至少为 17 时才应生成 15 至 N−2 的 pmp64 编号覆盖。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/d9bcdf0b24fbbf2f65e51c09bae1ccdffe319f90/coverpoints/priv/PMP_coverage.svh#L1532-L1541) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/d9bcdf0b24fbbf2f65e51c09bae1ccdffe319f90/coverpoints/priv/PMP_coverage.svh#L1851-L1854) 批准后核对为原逻辑复核。derived_config.svh 其他宏有增加，可用 PMP 项数及背景项门控保持原样。 | — | 待认领 | — |
| `2887-02` | TOR 与 NAPOT 回读　[代码](https://github.com/riscv/riscv-arch-test/blob/d9bcdf0b24fbbf2f65e51c09bae1ccdffe319f90/coverpoints/priv/PMP_coverage.svh#L1834-L1842) | 核对 Sm、S、U 的 TOR 使用 5、3、1 号项，每次写 pmpcfg 前重装待测值。A 切为 NAPOT 时，仅按粒度补齐读回固定为一的低位，保留可写位。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/d9bcdf0b24fbbf2f65e51c09bae1ccdffe319f90/generators/testgen/src/testgen/priv/extensions/pmp/Sm.py#L139-L151) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/d9bcdf0b24fbbf2f65e51c09bae1ccdffe319f90/generators/testgen/src/testgen/priv/extensions/pmp/Sm.py#L747-L750) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/d9bcdf0b24fbbf2f65e51c09bae1ccdffe319f90/generators/testgen/src/testgen/priv/extensions/pmp/helpers.py#L162-L164) · [依据 4](https://github.com/riscv/riscv-arch-test/blob/d9bcdf0b24fbbf2f65e51c09bae1ccdffe319f90/generators/testgen/src/testgen/priv/extensions/pmp/_lower_mode.py#L190-L194) 批准后核对为原逻辑复核。PMP 覆盖文件有其他段落调整，NAPOT 固定低位回读和高编号选择均未改。 | — | 待认领 | — |

### PR 2650

**[从 M 态触发虚拟地址全零测试](https://github.com/riscv/riscv-arch-test/pull/2650)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/2650/files) · 汇总第 123 项 · `a98c16bd` · 直接认领 · 已有批准记录评审 · [批准记录](https://github.com/riscv/riscv-arch-test/pull/2650#pullrequestreview-6236148214) · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

批准版本 `cd825386a6e0` 对照当前 `a98c16bdc7ef`。下表区分实质增量、映射或迁移复核，以及未发生相关变化的原逻辑复核。原逻辑复核可按组内需要抽查。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `2650-01` | 零地址映射　[代码](https://github.com/riscv/riscv-arch-test/blob/a98c16bdc7ef06dc59de5b260af873fbb8723869/generators/testgen/src/testgen/priv/extensions/sv/Sv_Sm.py#L229-L260) | 用低地址镜像验证 M 态建表和写签名，S 态从 va_rvtest_code_begin 别名执行 VA 0 的加载、存储及 jalr，检查控制流能返回且陷阱入口仍可达。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/a98c16bdc7ef06dc59de5b260af873fbb8723869/generators/testgen/src/testgen/priv/extensions/sv/generate.py#L114-L132) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/a98c16bdc7ef06dc59de5b260af873fbb8723869/testplans/priv/Sv_Sm.yaml#L96-L109) 批准后核对为原逻辑复核。Sv_Sm.py 中 M 态驱动、S 态访问 VA 0 的生成代码相同。 | — | 待认领 | — |
| `2650-02` | 套件迁移　[代码](https://github.com/riscv/riscv-arch-test/blob/a98c16bdc7ef06dc59de5b260af873fbb8723869/coverpoints/priv/Sv_coverage.svh#L1088-L1123) | 对照两份计划和覆盖采样，确认 VA 0 仅在 Sv_Sm 生成，Sv 仍测全一地址。检查 c910 的 iuTLB 相关排除项是否随组名迁移。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/a98c16bdc7ef06dc59de5b260af873fbb8723869/coverpoints/priv/Sv_coverage.svh#L2549) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/a98c16bdc7ef06dc59de5b260af873fbb8723869/testplans/priv/Sv.yaml#L33-L42) · [依据 3](https://github.com/riscv/riscv-arch-test/blob/a98c16bdc7ef06dc59de5b260af873fbb8723869/testplans/priv/Sv_Sm.yaml#L96-L109) · [依据 4](https://github.com/riscv/riscv-arch-test/blob/a98c16bdc7ef06dc59de5b260af873fbb8723869/config/cores/c910/ci.yaml#L47-L49) 批准后核对为原逻辑复核。覆盖文件调整在其他段落，Sv_Sm_VA_cg 的地址和分页模式交叉相同。 | — | 待认领 | — |

### PR 2620

**[ZicsrF 微小性判定、保留舍入模式与 FMA 特例](https://github.com/riscv/riscv-arch-test/pull/2620)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/2620/files) · 汇总第 124 项 · `228dabf0` · 直接认领 · 已有批准记录评审 · [批准记录](https://github.com/riscv/riscv-arch-test/pull/2620#pullrequestreview-6236148946) · [返回分配表](#按技术方向分配) · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　F-1、F-10、ZicsrF-1。相关 Issue　#390。

批准版本 `5b9befb751df` 对照当前 `228dabf004b0`。下表区分实质增量、映射或迁移复核，以及未发生相关变化的原逻辑复核。原逻辑复核可按组内需要抽查。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `2620-01` | 微小性与下溢　[代码](https://github.com/riscv/riscv-arch-test/blob/228dabf004b0fa0ed46af0124f754c9b6b3e021c/generators/testgen/src/testgen/priv/extensions/ZicsrF.py#L228-L250) | 对照乘法与除法在五种静态舍入模式下的结果和 fflags，检查舍入后微小性边界。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/228dabf004b0fa0ed46af0124f754c9b6b3e021c/generators/testgen/src/testgen/priv/extensions/ZicsrF.py#L327-L365) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/228dabf004b0fa0ed46af0124f754c9b6b3e021c/testplans/priv/ZicsrF.yaml#L88-L109) 批准后核对为原逻辑复核。ZicsrF.py 全文相同，乘除法向量与静态舍入循环未改。 | — | 待认领 | — |
| `2620-02` | 保留舍入模式　[代码](https://github.com/riscv/riscv-arch-test/blob/228dabf004b0fa0ed46af0124f754c9b6b3e021c/generators/testgen/src/testgen/priv/extensions/ZicsrF.py#L389-L423) | 对每个保留 frm 值 5、6、7，用三组 fadd.s 区分全部五种静态舍入，核对 45 种组合都不应陷入，逐次清 fflags 并在结束后恢复 frm。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/228dabf004b0fa0ed46af0124f754c9b6b3e021c/testplans/priv/ZicsrF.yaml#L110-L116) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/228dabf004b0fa0ed46af0124f754c9b6b3e021c/coverpoints/priv/ZicsrF_coverage.svh#L134-L139) 批准后核对为原逻辑复核。保留 frm 与三组加法区分舍入模式的实现相同。 | — | 待认领 | — |
| `2620-03` | 融合乘加　[代码](https://github.com/riscv/riscv-arch-test/blob/228dabf004b0fa0ed46af0124f754c9b6b3e021c/generators/testgen/src/testgen/priv/extensions/ZicsrF.py#L451-L503) | 对四类 FMA 检查无穷乘零加 qNaN、sNaN 或 1 时的规范 NaN 和 NV。精确抵消只在 RDN 得到负零，并核对 S、D、H 的扩展开关。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/228dabf004b0fa0ed46af0124f754c9b6b3e021c/coverpoints/priv/ZicsrF_coverage.svh#L263-L290) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/228dabf004b0fa0ed46af0124f754c9b6b3e021c/testplans/priv/ZicsrF.yaml#L117-L131) 批准后核对为原逻辑复核。FMA 无穷乘零、NaN 与精确抵消的指令及签名路径相同。 | — | 待认领 | — |

## 暂不排期 · 受阻

### PR 3107

**[增加玄铁 OpenE906 配置](https://github.com/riscv/riscv-arch-test/pull/3107)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3107/files) · 汇总第 51 项 · `94bffbd0` · [返回索引](#任务索引)

同时为草稿。 先对照 [#3106](#pr-3106)，只评本 PR 新增的改动。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3107-01` | E906 配置　[代码](https://github.com/riscv/riscv-arch-test/blob/94bffbd0cbeecc01411ed70e325d13eac7d0578d/config/cores/e906/e906-rv32imafc-u-pmp/e906-rv32imafc-u-pmp.yaml#L26-L47) | 确认 E906 声明 I 2.1、M、A、F、C，CLIC 与 mtvec.MODE 一致。核对 16 项 PMP 地址可解码、8 项可用，和 E902 的 E 基础指令集分开验证。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/94bffbd0cbeecc01411ed70e325d13eac7d0578d/config/cores/e906/e906-rv32imafc-u-pmp/e906-rv32imafc-u-pmp.yaml#L211-L212) | — | 等依赖 | — |
| `3107-02` | 共用运行脚本　[代码](https://github.com/riscv/riscv-arch-test/blob/94bffbd0cbeecc01411ed70e325d13eac7d0578d/.github/scripts/run-e90x.sh#L13-L34) | 脚本与 #3106 相同。仅核对 E906 的 E90X_SIM 与镜像设置，确认报告缺失、仿真退出 0 但无整行 TEST PASS 时仍判失败。 | — | 等依赖 | — |

### PR 3106

**[增加玄铁 OpenE902 配置](https://github.com/riscv/riscv-arch-test/pull/3106)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3106/files) · 汇总第 52 项 · `8e87c964` · [返回索引](#任务索引)

同时为草稿。 跟踪 [UDB #2643](https://github.com/riscv/riscv-unified-db/pull/2643) 对 E 基础指令集的支持。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3106-01` | UDB 的 E 支持　[代码](https://github.com/riscv/riscv-arch-test/blob/8e87c964ca3cc75565481bb7512e5732bd8ba86a/config/cores/e902/e902-rv32emc-u-pmp/e902-rv32emc-u-pmp.yaml#L27-L42) | 核对 E 2.0.0 能否解析、misa.E/I 复位值及生成头文件。配置声明 16 个可解码 PMP 项，其中仅 8 个可用。分别记录 UDB 版本与失败步骤。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/8e87c964ca3cc75565481bb7512e5732bd8ba86a/config/cores/e902/e902-rv32emc-u-pmp/e902-rv32emc-u-pmp.yaml#L179-L191) | — | 等依赖 | — |
| `3106-02` | 构建与启动　[代码](https://github.com/riscv/riscv-arch-test/blob/8e87c964ca3cc75565481bb7512e5732bd8ba86a/.github/scripts/run-e90x.sh#L23-L34) | 核对 RV32E 镜像末尾补足 4 字节及字节顺序。脚本读取 run_case.report 中完整的 TEST PASS 行，另查 run_tests.py 的超时、退出码与 RVCP-SUMMARY。 | — | 等依赖 | — |

### PR 3264

**[Worlds / World-ID 扩展测试](https://github.com/riscv/riscv-arch-test/pull/3264)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3264/files) · 汇总第 50 项 · `ef8bff45` · [返回索引](#任务索引)

先对照 [UDB 和编码要求](https://github.com/riscv/riscv-arch-test/pull/3264#issuecomment-6923009417) 与 [Sail #2119](https://github.com/riscv/sail-riscv/pull/2119)。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3264-01` | 扩展定义与编码　[代码](https://github.com/riscv/riscv-arch-test/blob/ef8bff45ef42e5289624e43a29ff92783678e383/tests/env/encoding.h#L4145-L4147) | 核对 slwid、mlwid、mwiddeleg、mwid、mlwidlist 的五个手写编号。对照 riscv-opcodes 生成结果和 UDB 的扩展门槛，检查异常码与子原因的归属。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/ef8bff45ef42e5289624e43a29ff92783678e383/tests/env/encoding.h#L3967) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/ef8bff45ef42e5289624e43a29ff92783678e383/tests/env/encoding.h#L4063) | — | 等依赖 | — |
| `3264-02` | World ID 行为　[代码](https://github.com/riscv/riscv-arch-test/blob/ef8bff45ef42e5289624e43a29ff92783678e383/generators/testgen/src/testgen/priv/extensions/Worlds.py#L166-L225) | 检查复位 WID、已锁定与可写两种起始状态，确认置锁后不能解锁。再验证 mlwidlist 与委托范围，标明 Sail 尚不能交叉验证的部分。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/ef8bff45ef42e5289624e43a29ff92783678e383/generators/testgen/src/testgen/priv/extensions/Worlds.py#L342-L369) | — | 等依赖 | — |

### PR 1166

**[添加 Sspmp 测试套件](https://github.com/riscv/riscv-arch-test/pull/1166)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/1166/files) · 汇总第 53 项 · `52b6e428` · [返回索引](#任务索引)

[UDB #1817](https://github.com/riscv/riscv-unified-db/pull/1817) 已合入，继续跟踪 [Sail #1457](https://github.com/riscv/sail-riscv/pull/1457)。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `1166-01` | 模型支持　[代码](https://github.com/riscv/riscv-arch-test/blob/52b6e428218fa65e253bacecb0e6fe05cb34099b/generators/testgen/src/testgen/priv/extensions/SspmpSm.py#L737-L760) | 用相同物理区域分别执行 S、U 访问，记录间接寄存器选择、PMP 委托和权限。区分 UDB 可生成的配置与 Sail 实际支持的范围。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/52b6e428218fa65e253bacecb0e6fe05cb34099b/generators/testgen/src/testgen/priv/extensions/SspmpSm.py#L852-L876) | — | 等依赖 | — |
| `1166-02` | 规范映射　[代码](https://github.com/riscv/riscv-arch-test/blob/52b6e428218fa65e253bacecb0e6fe05cb34099b/coverpoints/priv/SspmpSm_coverage.svh#L176-L193) | 以 SPMP 版本和规范映射为准，核对越界读零、写忽略及零委托路径的测试与覆盖。先查现有映射更新，再判断旧评审意见是否仍适用。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/52b6e428218fa65e253bacecb0e6fe05cb34099b/coverpoints/priv/SspmpSm_coverage.svh#L237-L248) | — | 等依赖 | — |

### PR 1528

**[集成 Cover-Float 测试](https://github.com/riscv/riscv-arch-test/pull/1528)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/1528/files) · 汇总第 103 项 · `1428c3e1` · [返回索引](#任务索引)

同时为草稿。 [cover-float #248](https://github.com/cover-float/cover-float/pull/248#issuecomment-6810317077) 为打包前置项，先区分接入问题和生成数据问题。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `1528-01` | 依赖接入　[代码](https://github.com/riscv/riscv-arch-test/blob/1428c3e110c527f4c8d61a92c6554c019ec754ef/generators/testgen/pyproject.toml#L24-L28) | 核对当前 Git 依赖与锁定版本。待 #248 的 wheel 可用后，从空环境分别验证安装、导入及启用和关闭 --with-cover-float 两条路径。 | — | 等依赖 | — |
| `1528-02` | 模型枚举　[代码](https://github.com/riscv/riscv-arch-test/blob/1428c3e110c527f4c8d61a92c6554c019ec754ef/generators/testgen/src/testgen/io/testplans.py#L100-L104) | range(1, 29) 仅展开 B1 至 B28。froundnx.h、.s、.d 均选了 cp_ibm，核对三种精度的 B29 能否进入用例，并按舍入模式清点数量。 | — | 等依赖 | — |
| `1528-03` | 数据传递　[代码](https://github.com/riscv/riscv-arch-test/blob/1428c3e110c527f4c8d61a92c6554c019ec754ef/generators/testgen/src/testgen/coverpoints/cp_ibm.py#L50-L76) | 追踪 processed 目录。缺少模型文件时当前返回空列表，与缺少必要列的报错不同。分别检查无该模型、文件意外缺失、舍入字段非法和输出列未参与校验。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/1428c3e110c527f4c8d61a92c6554c019ec754ef/generators/testgen/src/testgen/generate/coverfloat.py#L19-L35) | — | 等依赖 | — |

### PR 2567

**[处理生成器删除后残留的过期测试](https://github.com/riscv/riscv-arch-test/pull/2567)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/2567/files) · 汇总第 138 项 · `55d01ecc` · [返回索引](#任务索引)

同时为草稿。 [维护者说明](https://github.com/riscv/riscv-arch-test/pull/2567#issuecomment-6040640316)涉及 ACT4 内部旧生成器的退出时机。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `2567-01` | 过期文件识别　[代码](https://github.com/riscv/riscv-arch-test/blob/55d01eccfd61ff46c958ba279ad019e4d1a1639e/generators/testgen/src/testgen/cli.py#L61-L83) | 现有逻辑按套件目录名清理。用隔离样例核对删除生成器、仅筛选部分扩展及含手写文件三种情况，确认仍有效的文件不会被一起删除。 | — | 等依赖 | — |
| `2567-02` | 构建顺序　[代码](https://github.com/riscv/riscv-arch-test/blob/55d01eccfd61ff46c958ba279ad019e4d1a1639e/Makefile#L75-L81) | 确认生成器目录也计入依赖，模拟旧向量脚本和新路径并存、旧路径退出两种状态，检查删除源文件后是否触发正确重建。 | — | 等依赖 | — |

## 暂不排期 · 暂缓

### PR 2931

**[增加 Zfinx 支持](https://github.com/riscv/riscv-arch-test/pull/2931)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/2931/files) · 汇总第 54 项 · `a6187cca` · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `2931-01` | 整数寄存器操作数　[代码](https://github.com/riscv/riscv-arch-test/blob/a6187cca31f5498058582191b924603fd0fd6dfa/generators/testgen/src/testgen/coverpoints/cp_finx.py#L49-L85) | 核对 Zfinx 使用整数寄存器。比较 RV32 和 RV64 的重叠组合，在 RV64 只改变源高 32 位，检查低位计算与结果符号扩展。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/a6187cca31f5498058582191b924603fd0fd6dfa/generators/testgen/src/testgen/data/finx.py#L5-L21) | — | 暂缓 | — |
| `2931-02` | 结果与覆盖　[代码](https://github.com/riscv/riscv-arch-test/blob/a6187cca31f5498058582191b924603fd0fd6dfa/generators/testgen/src/testgen/coverpoints/cp_finx.py#L88-L122) | 抽查正负中点、FMA 抵消及无穷乘零。核对预置的 32 种 fflags 组合是否保留既有位，并按运算追加应置位的标志。 | — | 暂缓 | — |

### PR 2873

**[增加 Zvdot4a8i 测试](https://github.com/riscv/riscv-arch-test/pull/2873)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/2873/files) · 汇总第 55 项 · `cfa03e10` · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `2873-01` | 套件名解析　[代码](https://github.com/riscv/riscv-arch-test/blob/cfa03e10deea9da4a81e31680788d00d0a1cb983/generators/testgen/src/testgen/generate/unpriv.py#L59-L65) | 核对只移除套件名末尾数字。比较 Zvdot4a8i 与带数字后缀的套件，检查解析、文件名和 32 位参数选择。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/cfa03e10deea9da4a81e31680788d00d0a1cb983/generators/testgen/src/testgen/generate/unpriv.py#L124-L130) | — | 暂缓 | — |
| `2873-02` | 点积指令　[代码](https://github.com/riscv/riscv-arch-test/blob/cfa03e10deea9da4a81e31680788d00d0a1cb983/tests/env/rvtest_experimental.h#L39-L61) | 逐项核对 .insn 的 funct6、funct3、vm 与向量或整数源字段。以带符号、无符号、混合符号的点积和累加结果交叉验证。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/cfa03e10deea9da4a81e31680788d00d0a1cb983/tests/env/rvtest_experimental.h#L78-L101) | — | 暂缓 | — |

## 暂不排期 · 待作者更新

### PR 3367

**[通过 RUN_JOBS 控制仿真并发](https://github.com/riscv/riscv-arch-test/pull/3367)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3367/files) · 汇总第 102 项 · `38d4f727` · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3367-01` | 并发参数　[代码](https://github.com/riscv/riscv-arch-test/blob/38d4f727a18bef809baa803ba21914af829457fa/Makefile#L257-L263) | 检查单配置和 regression 均只在 RUN_JOBS 非空时传 --jobs。比较未设置、1 和多任务情况，确保构建并发仍由原参数控制。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/38d4f727a18bef809baa803ba21914af829457fa/Makefile#L294-L300) | — | 等更新 | — |
| `3367-02` | 使用说明　[代码](https://github.com/riscv/riscv-arch-test/blob/38d4f727a18bef809baa803ba21914af829457fa/README.md#L360-L366) | 按作者更新后的说明核对 JOBS 与 RUN_JOBS。分别确认默认值、帮助输出和示例命令对构建及仿真并发的影响。 | — | 等更新 | — |

## 暂不排期 · 其他草稿

### PR 3389

**[各 VLEN 下合法 LMUL 与掩码边界](https://github.com/riscv/riscv-arch-test/pull/3389)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3389/files) · 汇总第 56 项 · `055a2eea` · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　Zvkg-2、Zvknhb-1、Zvknhb-2。

先对照 [#3388](#pr-3388)，只评本 PR 新增的改动。 作者指定只看 a85dc368fe 之后的改动。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3389-01` | 合法 LMUL 范围　[代码](https://github.com/riscv/riscv-arch-test/blob/055a2eea5327e5a51284c7b24e13077f1b400ec8/generators/testgen/src/testgen/coverpoints/vector/cr_vl_lmul.py#L82-L95) | 相对 #3388 核对段数对数据 LMUL 的限制和索引 EMUL 上限。对 vluxseg2ei64.v、SEW=8 复算最大 LMUL=1，再查最小 VLEN 下的中间长度是否可达。 | — | 等草稿完成 | — |
| `3389-02` | 掩码与零长度　[代码](https://github.com/riscv/riscv-arch-test/blob/055a2eea5327e5a51284c7b24e13077f1b400ec8/generators/testgen/src/testgen/coverpoints/vector/cp_masking_edges.py#L43-L63) | 复核随机掩码低两位为 10，VLMAX 至少为 2 或 8 时各边界掩码才可区分。检查最大合法 LMUL 和 vl=0 的独立条件。 | — | 等草稿完成 | — |

### PR 3359

**[延长慢速 Zicntr 计数器等待时间](https://github.com/riscv/riscv-arch-test/pull/3359)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3359/files) · 汇总第 57 项 · `f29ecdf7` · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　Zicntr-1。

虽然带有待审标签，上游仍标记为草稿。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3359-01` | 计时器等待　[代码](https://github.com/riscv/riscv-arch-test/blob/f29ecdf7dadd20e704c1b2a56b99a2ffdb9d9d30/generators/testgen/src/testgen/coverpoints/special/cp_cntr.py#L87-L105) | 比对慢计时器和停止计时器。核对默认 8192 次轮询中的第一次、最后一次和超时，区分等待计数器变化与 #1967 的定时中断等待。 | — | 等草稿完成 | — |
| `3359-02` | 平台覆盖参数　[代码](https://github.com/riscv/riscv-arch-test/blob/f29ecdf7dadd20e704c1b2a56b99a2ffdb9d9d30/tests/env/check_defines.h#L77-L81) | 在 RV32 上测试 0、1、0xffffffff 及更大值。核对拒绝条件、平台自定义值和默认值，另查 RV64 展开结果。 | — | 等草稿完成 | — |

### PR 3220

**[补充 TOR 版本测试，支持无 NAPOT 的 PMP](https://github.com/riscv/riscv-arch-test/pull/3220)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3220/files) · 汇总第 58 项 · `f355faf7` · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3220-01` | TOR 等价区域　[代码](https://github.com/riscv/riscv-arch-test/blob/f355faf7e6c337eea11358fe7a251a178f146110/generators/testgen/src/testgen/priv/extensions/pmp/Sm.py#L123-L126) | 比较 TOR 和 NAPOT 的同一探测地址，检查上下界及上界前一字节。确认 TOR 遍历 13 至 1 号项，未改写背景区域所需的 pmpaddr14。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/f355faf7e6c337eea11358fe7a251a178f146110/generators/testgen/src/testgen/priv/extensions/pmp/Sm.py#L307-L335) | — | 等草稿完成 | — |
| `3220-02` | 无 NAPOT 配置　[代码](https://github.com/riscv/riscv-arch-test/blob/f355faf7e6c337eea11358fe7a251a178f146110/testplans/priv/PMP_Zca.yaml#L11-L34) | 在仅支持 TOR 的配置下对照 #2904，分开核对新增等价测试和仍受 PMP_NAPOT_SUPPORTED 限制的 Zca 等测试，列出未覆盖的边界。 | — | 等草稿完成 | — |

### PR 3200

**[外部调试测试框架与 EDAL](https://github.com/riscv/riscv-arch-test/pull/3200)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3200/files) · 汇总第 59 项 · `59e673b5` · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3200-01` | 调试寄存器　[代码](https://github.com/riscv/riscv-arch-test/blob/59e673b5e8d425da7ecb7337fa21aaf0f2029d6a/generators/nonisa/extdebug/DM_regs.py#L15-L24) | 核对 dmstatus=0x11、dmcontrol=0x10、abstractcs=0x16 及 busy、cmderr 等字段，比较单比特与多比特字段的读写。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/59e673b5e8d425da7ecb7337fa21aaf0f2029d6a/generators/nonisa/extdebug/DM_regs.py#L37-L68) | — | 等草稿完成 | — |
| `3200-02` | 调试操作与超时　[代码](https://github.com/riscv/riscv-arch-test/blob/59e673b5e8d425da7ecb7337fa21aaf0f2029d6a/generators/nonisa/extdebug/DM_helpers.py#L141-L153) | dm_poll 超时记录调用行并返回最后一次读值。检查初读命中、最后一轮才命中和始终超时，尤其核对末轮命中是否仍被报错。 | — | 等草稿完成 | — |
| `3200-03` | 模型适配　[代码](https://github.com/riscv/riscv-arch-test/blob/59e673b5e8d425da7ecb7337fa21aaf0f2029d6a/generators/nonisa/extdebug/run_dm_tests.py#L45-L68) | 核对 EDAL 后端正常退出、能力不支持、连接失败和测试断言失败，分别对应 PASS、SKIP、ERROR、FAIL。检查已记录的错误不会被 PASS 覆盖。 | — | 等草稿完成 | — |

### PR 3190

**[仅在模型支持时声明 CTR、计数器委托及间接 CSR](https://github.com/riscv/riscv-arch-test/pull/3190)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3190/files) · 汇总第 60 项 · `78cd1f14` · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3190-01` | 模型能力声明　[代码](https://github.com/riscv/riscv-arch-test/blob/78cd1f14e41894677bcb58b51eab46178b05fd86/config/qemu/qemu-rv64-max/qemu-rv64-max.yaml#L29-L46) | 对照 QEMU 实际启动参数中关闭的 Smctr、Ssctr，查 sctrclr 与 Ssstrict 的预期，再核对计数器委托和间接 CSR 扩展是否仍被启用。 | — | 等草稿完成 | — |
| `3190-02` | 参考模型一致性　[代码](https://github.com/riscv/riscv-arch-test/blob/78cd1f14e41894677bcb58b51eab46178b05fd86/config/spike/spike-rv32-max/spike-rv32-max.yaml#L30-L47) | 核对 Spike 取消 CTR 声明并启用 smcdeleg_ssccfg。对照 Whisper 的单一名称和 Sail 版本，确认测试选择与模型实际能力一致。 | — | 等草稿完成 | — |

### PR 3162

**[规则驱动测试 tests_ai 与无签名构建的陷阱日志](https://github.com/riscv/riscv-arch-test/pull/3162)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3162/files) · 汇总第 61 项 · `91a30453` · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　PMP-5、PMP-28、S-3、SdtrigS-1、Sm-41、Sscofpmf-2、Sscofpmf-3、Ssnpm-1、SsstrictV-10、Sstc-1、Sstc-2、Sstc-3、Sstvala-2、Sstvala-4、Sstvala-5、Sstvecd-1、Sv-1、Sv-31、Sv-32、Sv-4、Sv-8、Sv-12、Sv-15、Sv-17、Sv-18、Sv-24、Sv-25、Svade-3。原表已有处置　Sstvala-3、Sv-7。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3162-01` | 规范到测试　[代码](https://github.com/riscv/riscv-arch-test/blob/91a30453e25629fb3321df993e3ed11f1e4bd311/tests_ai/gen/aigen.py#L137-L196) | 从 tests_ai 抽查规范 ID、来源、only_if 前置条件和自检结果，记录规范允许多种结果时的处理。单列草稿新增路径，避免误计为主干已有覆盖。 | — | 等草稿完成 | — |
| `3162-02` | 无签名陷阱记录　[代码](https://github.com/riscv/riscv-arch-test/blob/91a30453e25629fb3321df993e3ed11f1e4bd311/tests/env/rvtest_trap_handler.h#L2426-L2477) | 核对无签名分支如何记录异常原因、地址、非预期陷入和溢出。与原有签名比较路径对照，检查后一次陷入不会覆盖前一次失败证据。 | — | 等草稿完成 | — |

### PR 3096

**[Sm 测试按条件访问 S/U CSR 并修正 misa、mret 检查](https://github.com/riscv/riscv-arch-test/pull/3096)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3096/files) · 汇总第 62 项 · `cbebc2bd` · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　Sm-3、Sm-14、Sm-15。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3096-01` | 特权依赖　[代码](https://github.com/riscv/riscv-arch-test/blob/cbebc2bdb2a0540c266802e002c656be8abe5587/generators/testgen/src/testgen/priv/extensions/Sm.py#L189-L217) | 比较仅 M、M+U 和 M+S+U。核对 mret 返回到 M 时直接读 mstatus，返回到低特权时区分 ecall 覆写前后的 MPP、MPIE。检查 medeleg 不会在缺 S 时被访问。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/cbebc2bdb2a0540c266802e002c656be8abe5587/generators/testgen/src/testgen/priv/extensions/Sm.py#L589-L595) | — | 等草稿完成 | — |
| `3096-02` | 状态与采样　[代码](https://github.com/riscv/riscv-arch-test/blob/cbebc2bdb2a0540c266802e002c656be8abe5587/coverpoints/priv/Sm_coverage.svh#L245-L264) | 对照 Sm 版本、U 和 mseccfg 支持条件，逐项核对 menvcfg、RV32 高半寄存器和 CSR 遍历的测试与覆盖，排查不可达项。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/cbebc2bdb2a0540c266802e002c656be8abe5587/coverpoints/priv/Sm_coverage.svh#L575-L597) | — | 等草稿完成 | — |

### PR 3095

**[TVM=1 时从 VS/VU 测试地址转换 CSR](https://github.com/riscv/riscv-arch-test/pull/3095)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3095/files) · 汇总第 63 项 · `9f6b6af6` · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　Sm-21。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3095-01` | VS 访问　[代码](https://github.com/riscv/riscv-arch-test/blob/9f6b6af6d6f1bbeef1fe9398d29bf39277d3120e/generators/testgen/src/testgen/priv/extensions/Sm.py#L1985-L2018) | 对 TVM、VTVM 做四种组合。区分 HS 对 satp、hgatp 的限制，VS 访问 hgatp、vsatp 的虚拟指令异常，以及 VS 访问 satp 受 VTVM 控制的条件。 | — | 等草稿完成 | — |
| `3095-02` | VU 访问　[代码](https://github.com/riscv/riscv-arch-test/blob/9f6b6af6d6f1bbeef1fe9398d29bf39277d3120e/coverpoints/priv/Sm_coverage.svh#L2167-L2191) | 检查 VU 对 satp、hgatp、vsatp 的读写和虚拟指令异常交叉。用 VS 与 HS 轨迹作对照，避免把 TVM 和 VTVM 的作用混用。 | — | 等草稿完成 | — |

### PR 3094

**[在 S.yaml 映射 Zicntr 的 mcounteren 条款](https://github.com/riscv/riscv-arch-test/pull/3094)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3094/files) · 汇总第 64 项 · `06a02401` · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　S-12。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3094-01` | 条款归属　[代码](https://github.com/riscv/riscv-arch-test/blob/06a0240109f163aceebe0e887b263fd96d2719bb/coverpoints/norm/S.yaml#L601-L618) | 核对 mcounteren_clr_ill_inst_exc 与 mcounteren_set_nxt_priv 两条规则移到 S.yaml，并指向 S_Zicntr_cg。检查 U.yaml 未重复映射。 | — | 等草稿完成 | — |

### PR 3093

**[调整两种 RV32 配置下 VS 的合法值](https://github.com/riscv/riscv-arch-test/pull/3093)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3093/files) · 汇总第 65 项 · `95bd055a` · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3093-01` | Imperas 配置　[代码](https://github.com/riscv/riscv-arch-test/blob/95bd055a73050c476ec7e37828f3e365c8079b6e/config/imperas/imperas-rv32gck/imperas-rv32gck.yaml#L339-L345) | 确认 Imperas RV32GCK 无 V，核对 Sail 的 ExtContext_Off 和 MSTATUS_VS_LEGAL_VALUES=[0]，检查写非零值后能否只读回 0。 | — | 等草稿完成 | — |
| `3093-02` | Spike 配置　[代码](https://github.com/riscv/riscv-arch-test/blob/95bd055a73050c476ec7e37828f3e365c8079b6e/config/spike/spike-rv32g/spike-rv32g.yaml#L245-L251) | 在 Spike RV32G 上核对相同限制，确认无 V 时只改变 VS 可取值，未改动浮点状态或其他扩展的选测条件。 | — | 等草稿完成 | — |

### PR 3092

**[修正 Sm 参数覆盖点映射](https://github.com/riscv/riscv-arch-test/pull/3092)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3092/files) · 汇总第 66 项 · `c8130fda` · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　Sm-29。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3092-01` | 计数禁止映射　[代码](https://github.com/riscv/riscv-arch-test/blob/c8130fda6b08e15344cd5b923b988480d9e85dec/coverpoints/param/Sm.yaml#L152-L175) | 区分 MCOUNTINHIBIT_IMPLEMENTED 与 COUNTINHIBIT_EN。核对位 0、2 分别控制 cp_inhibit_mcycle、cp_inhibit_minstret 的置一覆盖。 | — | 等草稿完成 | — |
| `3092-02` | misa 参数映射　[代码](https://github.com/riscv/riscv-arch-test/blob/c8130fda6b08e15344cd5b923b988480d9e85dec/coverpoints/param/Sm.yaml#L11-L28) | 核对 MISA_CSR_IMPLEMENTED 已指向 MXL、依赖关系、清 C、B 和 V 五类专用覆盖项。检查不可写位和只读零实现的适用条件。 | — | 等草稿完成 | — |

### PR 3090

**[允许 QEMU RV64 最大配置使用 32/64 位 UXLEN](https://github.com/riscv/riscv-arch-test/pull/3090)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3090/files) · 汇总第 67 项 · `722363c7` · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　S-10。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3090-01` | UXLEN 合法集合　[代码](https://github.com/riscv/riscv-arch-test/blob/722363c72dfd5d79207396c379eda1cb661a245d/config/qemu/qemu-rv64-max/qemu-rv64-max.yaml#L320-L326) | 核查 QEMU RV64 max 的 UXLEN 从单一值扩成 [32, 64] 后，UXL=1、2 分别读回什么，记录是否仍需现有 S 套件排除项。 | — | 等草稿完成 | — |

### PR 3089

**[清理 CTP 中的 Sm.yaml 遗留 TODO](https://github.com/riscv/riscv-arch-test/pull/3089)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3089/files) · 汇总第 68 项 · `6b61b436` · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3089-01` | 文档待办边界　[代码](https://github.com/riscv/riscv-arch-test/blob/6b61b436b34c7513cf6c1b0f7d05afe9dff6275a/docs/ctp/src/priv_csr_instr.adoc#L22-L31) | 补丁仅删旧文档中 Sm 规则更新的待办。追踪主干迁移后的对应章节和 #2566，保留 WARL、WPRI、WLRL 待办，避免把旧路径删除视作任务完成。 | — | 等草稿完成 | — |

### PR 3087

**[检查目标寄存器为 x0 的加载仍会触发异常](https://github.com/riscv/riscv-arch-test/pull/3087)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3087/files) · 汇总第 69 项 · `4b10892f` · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　Exceptions-23。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3087-01` | 零目的寄存器访存　[代码](https://github.com/riscv/riscv-arch-test/blob/4b10892f8361ddf9490780eda0bcf8fd4dd09c96/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsCommon.py#L815-L831) | 分别核对 rd=x0 的故障地址加载和 scratch+1 加载。新函数仍用通用故障地址宏，奇地址分支未见能力判断，查上层是否按未对齐支持条件筛选。 | — | 等草稿完成 | — |
| `3087-02` | 特权与覆盖　[代码](https://github.com/riscv/riscv-arch-test/blob/4b10892f8361ddf9490780eda0bcf8fd4dd09c96/coverpoints/priv/Exceptions_coverage.svh#L303-L321) | 对照 M、S、U、VS、VU 的故障地址与奇地址覆盖。检查仅匹配指令、rd=x0 和地址的交叉，能否由陷阱记录排除实际未发起加载的错误实现。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/4b10892f8361ddf9490780eda0bcf8fd4dd09c96/coverpoints/priv/Exceptions_coverage.svh#L1634-L1658) | — | 等草稿完成 | — |

### PR 3086

**[向量陷阱入口模式下的同步异常](https://github.com/riscv/riscv-arch-test/pull/3086)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3086/files) · 汇总第 70 项 · `230bfd3a` · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　Exceptions-22。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3086-01` | 向量入口　[代码](https://github.com/riscv/riscv-arch-test/blob/230bfd3a4e022f55c861c3f454f1cf473be31c9e/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsCommon.py#L800-L818) | 在 Vectored 模式分别触发非法指令、ebreak、加载访问故障。核对陷阱记录首字来自 BASE，错误跳到 BASE+4×cause 时应能检出，并核对模式恢复。 | — | 等草稿完成 | — |
| `3086-02` | 多级陷阱向量　[代码](https://github.com/riscv/riscv-arch-test/blob/230bfd3a4e022f55c861c3f454f1cf473be31c9e/coverpoints/priv/Exceptions_coverage.svh#L287-L312) | 分别检查写入前的模式、实际生效的 mtvec、stvec、vstvec 和异常接收级。核查仅支持 Direct 或仅支持 Vectored 的配置不会误计。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/230bfd3a4e022f55c861c3f454f1cf473be31c9e/coverpoints/priv/Exceptions_coverage.svh#L516-L530) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/230bfd3a4e022f55c861c3f454f1cf473be31c9e/coverpoints/priv/Exceptions_coverage.svh#L1571-L1597) | — | 等草稿完成 | — |

### PR 3085

**[整理 Exceptions_S 的 stvec 测试及规范映射](https://github.com/riscv/riscv-arch-test/pull/3085)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3085/files) · 汇总第 71 项 · `2b041a81` · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　Exceptions-40。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3085-01` | stvec 测试流程　[代码](https://github.com/riscv/riscv-arch-test/blob/2b041a81021749653fa422ecfd9dae9e00f1cfc4/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsS.py#L68-L86) | 确认仅进入 U 时执行模式切换。分别以全零、全一非法编码触发委托异常，核对 S 和 U 均进入 stvec 指向的处理程序。 | — | 等草稿完成 | — |
| `3085-02` | 计划与计数　[代码](https://github.com/riscv/riscv-arch-test/blob/2b041a81021749653fa422ecfd9dae9e00f1cfc4/testplans/priv/Exceptions_S.yaml#L94-L104) | 对照 cp_stvec 的 2 个模式和 2 个编码共 4 项，以及 cp_xstatus_ie 的 2×2×2 共 8 项，核对 mstatus 的 xIE、xPIE。 | — | 等草稿完成 | — |

### PR 3084

**[合并 Exceptions 参数文件](https://github.com/riscv/riscv-arch-test/pull/3084)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3084/files) · 汇总第 72 项 · `893ae6f2` · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　Exceptions-18。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3084-01` | 参数文件合并　[代码](https://github.com/riscv/riscv-arch-test/blob/893ae6f216a24e815ba6dd769cb4f37a1bf25ff2/coverpoints/param/Exceptions.yaml#L1-L45) | 核对 CTP 按 Exceptions.yaml 查表。对照原 Sm 和 Zalrsc 两份参数文件，检查组名前缀、LRSC 未对齐参数、重复项及生成章节。 | — | 等草稿完成 | — |

### PR 3083

**[有效保留集下的未对齐 SC](https://github.com/riscv/riscv-arch-test/pull/3083)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3083/files) · 汇总第 73 项 · `fbd92d26` · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　Exceptions-11、Exceptions-36、Exceptions-37。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3083-01` | 有效保留集　[代码](https://github.com/riscv/riscv-arch-test/blob/fbd92d269996b1a944ac2e916219a998380c0099/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsZalrsc.py#L75-L88) | 核查 SC.W 的 6 个和 SC.D 的 7 个非对齐偏移。每次从同一对齐基址执行 LR 后立即执行 SC，确认异常后 rd 的预置值与内存均未改变。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/fbd92d269996b1a944ac2e916219a998380c0099/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsZalrsc.py#L104-L122) | — | 等草稿完成 | — |
| `3083-02` | 异常与内存　[代码](https://github.com/riscv/riscv-arch-test/blob/fbd92d269996b1a944ac2e916219a998380c0099/testplans/priv/Exceptions_Zalrsc.yaml#L38-L42) | 核查反向序列。先清除旧保留集，再让未对齐 LR 陷入，返回后执行对齐 SC。检查 SC 返回非零且不写入，双字形式仅在 RV64 执行。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/fbd92d269996b1a944ac2e916219a998380c0099/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsZalrsc.py#L259-L289) | — | 等草稿完成 | — |

### PR 3082

**[移动委托与中断使能相关测试至 Exceptions_SmS](https://github.com/riscv/riscv-arch-test/pull/3082)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3082/files) · 汇总第 74 项 · `b79fcb53` · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3082-01` | 套件选择　[代码](https://github.com/riscv/riscv-arch-test/blob/b79fcb53dd7e6fe4fbd85e75ec1c826b47cbfed4/testplans/priv/Exceptions_SmS.yaml#L4-L19) | 分开核对仅 M、M+U 与带 S 配置对 Exceptions_SmS 的选择。确认新组在 M 启动，能设置 medeleg 并实际到达预期特权级。 | — | 等草稿完成 | — |
| `3082-02` | 委托和使能覆盖　[代码](https://github.com/riscv/riscv-arch-test/blob/b79fcb53dd7e6fe4fbd85e75ec1c826b47cbfed4/coverpoints/priv/Exceptions_coverage_init.svh#L16-L24) | 核对 S_SUPPORTED 下实例化和采样。将 cp_xstatus_ie 的 16 种、cp_medeleg_msu 的 9×3×14 种计划组合与可达项比对，检查旧组有无重复或遗漏。 | — | 等草稿完成 | — |

### PR 3081

**[AMO 内存结果与未对齐访问故障优先级](https://github.com/riscv/riscv-arch-test/pull/3081)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3081/files) · 汇总第 75 项 · `f2d85660` · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　Exceptions-12、Exceptions-13。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3081-01` | AMO 部分写入　[代码](https://github.com/riscv/riscv-arch-test/blob/f2d85660de7891680050dccc30c22d864578a9ca/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsZaamo.py#L23-L46) | 每个偏移预填 48 字节，整组 AMO 后才回读。分别注入末次越界写和被后续写覆盖的组内错误，检查后者能否逃过结果比较。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/f2d85660de7891680050dccc30c22d864578a9ca/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsZaamo.py#L125-L141) | — | 等草稿完成 | — |
| `3081-02` | 异常优先级　[代码](https://github.com/riscv/riscv-arch-test/blob/f2d85660de7891680050dccc30c22d864578a9ca/testplans/priv/Exceptions_Zaamo.yaml#L15-L22) | 检查未对齐且地址无效时各宽度 AMO 的异常优先级。核对覆盖交叉是否要求故障条件，验证不同配置允许的结果与实际写入。 | — | 等草稿完成 | — |

### PR 3080

**[Zicbo 未对齐覆盖仅交叉未对齐 rs1](https://github.com/riscv/riscv-arch-test/pull/3080)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3080/files) · 汇总第 76 项 · `15b9bc5e` · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　Exceptions-15、Exceptions-34。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3080-01` | 地址选择　[代码](https://github.com/riscv/riscv-arch-test/blob/15b9bc5ed8adcf5be1d6d8d7fa1072bcb730728a/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsZicboCommon.py#L329-L349) | 确认 CBO 和 prefetch 仍以 scratch+1 发起，新增文字只修正访问故障说明。对照无故障地址参数时的选测，区分故障套件和未对齐套件。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/15b9bc5ed8adcf5be1d6d8d7fa1072bcb730728a/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsZicboCommon.py#L224-L230) | — | 等草稿完成 | — |
| `3080-02` | 覆盖交叉　[代码](https://github.com/riscv/riscv-arch-test/blob/15b9bc5ed8adcf5be1d6d8d7fa1072bcb730728a/coverpoints/priv/Exceptions_coverage.svh#L1042-L1045) | 对照 S、Sm、U 三组。仅 rs1[0]=1 应命中未对齐交叉，复查 menvcfg、senvcfg 与相应扩展决定的指令范围。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/15b9bc5ed8adcf5be1d6d8d7fa1072bcb730728a/coverpoints/priv/Exceptions_coverage.svh#L1077-L1086) | — | 等草稿完成 | — |

### PR 3079

**[统一 S/U/Sm 未对齐异常优先级覆盖](https://github.com/riscv/riscv-arch-test/pull/3079)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3079/files) · 汇总第 77 项 · `a4101c02` · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　Exceptions-8。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3079-01` | 特权态一致性　[代码](https://github.com/riscv/riscv-arch-test/blob/a4101c02c71d23fc6afc927f491df208a06352fe/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsCommon.py#L670-L716) | 核对 S、U 与 Sm 的生成器对加载、存储和取指采用同一分类。分别检查 LOAD、STORE 的无效地址及 JALR 目标选取。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/a4101c02c71d23fc6afc927f491df208a06352fe/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsCommon.py#L734-L787) | — | 等草稿完成 | — |
| `3079-02` | 偏移与优先级　[代码](https://github.com/riscv/riscv-arch-test/blob/a4101c02c71d23fc6afc927f491df208a06352fe/coverpoints/priv/Exceptions_coverage.svh#L289-L326) | 复算加载和存储的 8 个低位偏移及取指低两位 00、10，验证异常优先级覆盖仍区分权限、访问类型和故障地址。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/a4101c02c71d23fc6afc927f491df208a06352fe/coverpoints/priv/Exceptions_coverage.svh#L699-L719) | — | 等草稿完成 | — |

### PR 3078

**[强化 FS=Off 时的浮点异常测试](https://github.com/riscv/riscv-arch-test/pull/3078)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3078/files) · 汇总第 78 项 · `5d999502` · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　Exceptions-2、Exceptions-3、Exceptions-4、Exceptions-29、Exceptions-30、Exceptions-31、Sm-20。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3078-01` | FS 关闭　[代码](https://github.com/riscv/riscv-arch-test/blob/5d99950294f4a4343fbacd8918572a0ba1df4b7f/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsF.py#L41-L91) | 按 D、Zfhmin、Zfh、Q、Zcd、Zcf、Zfa 和 XLEN 核对实际生成条件。FS=Off 时检查非法指令异常以及浮点寄存器、标志和内存保持不变。 | — | 等草稿完成 | — |
| `3078-02` | 局部汇编与采样　[代码](https://github.com/riscv/riscv-arch-test/blob/5d99950294f4a4343fbacd8918572a0ba1df4b7f/coverpoints/priv/Exceptions_coverage.svh#L40-L43) | 计划按 5 种合法 frm 相乘，手写覆盖把 5 个取值放在同一桶里。核对计划数、实际命中数以及局部架构选项是否恢复。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/5d99950294f4a4343fbacd8918572a0ba1df4b7f/testplans/priv/Exceptions_F.yaml#L19-L25) | — | 等草稿完成 | — |

### PR 3077

**[在两种 pc[1] 取值下检查压缩断点及非法指令](https://github.com/riscv/riscv-arch-test/pull/3077)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3077/files) · 汇总第 79 项 · `48a66471` · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　Exceptions-7。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3077-01` | 压缩断点　[代码](https://github.com/riscv/riscv-arch-test/blob/48a664712e0ed0ee7105a9bbc000921f2d1208fb/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsZc.py#L406-L413) | 在 pc[1]=0、1 两处执行 c.ebreak，核对 mepc 和适用的 mtval。检查填充的 c.nop 只改变位置，未掩盖半字误对齐。 | — | 等草稿完成 | — |
| `3077-02` | 压缩非法指令　[代码](https://github.com/riscv/riscv-arch-test/blob/48a664712e0ed0ee7105a9bbc000921f2d1208fb/coverpoints/priv/Exceptions_coverage.svh#L906-L926) | 核对 0x0000 后的非零 c.li 能在返回后执行，mtval 未携带后一半字。这里没有新增非零保留编码，对照 Ssstrict 与 #3078 另查 FS 条件。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/48a664712e0ed0ee7105a9bbc000921f2d1208fb/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsZc.py#L424-L435) | — | 等草稿完成 | — |

### PR 3076

**[检查加载故障和未对齐跳转后的 rd](https://github.com/riscv/riscv-arch-test/pull/3076)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3076/files) · 汇总第 80 项 · `67c3512f` · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　Exceptions-5、Exceptions-6、Exceptions-32。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3076-01` | 加载故障后的 rd　[代码](https://github.com/riscv/riscv-arch-test/blob/67c3512fe696d670016411bdf3b1b0ef2da65ec2/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsCommon.py#L329-L351) | 区分按偏移用哨兵回读与委托遍历中累加结果的两条路径。构造两次错误相互抵消的情况，检查汇总签名能否检测。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/67c3512fe696d670016411bdf3b1b0ef2da65ec2/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsCommon.py#L560-L573) | — | 等草稿完成 | — |
| `3076-02` | 跳转故障后的 rd　[代码](https://github.com/riscv/riscv-arch-test/blob/67c3512fe696d670016411bdf3b1b0ef2da65ec2/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsCommon.py#L187-L205) | 对 JALR 目标低位组合检查 x1 的预置值及两个填充寄存器。核对异常、正常落点和跳至上半字三者可从签名区分。 | — | 等草稿完成 | — |

### PR 3075

**[移除 Exceptions 中的保留 CSR 访问测试](https://github.com/riscv/riscv-arch-test/pull/3075)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3075/files) · 汇总第 81 项 · `3024546e` · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　Exceptions-1。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3075-01` | 移除误判　[代码](https://github.com/riscv/riscv-arch-test/blob/3024546e6fda4517f2491a2293588c9d0e985db9/generators/testgen/src/testgen/priv/extensions/exceptions/ExceptionsS.py#L124-L151) | 核对 S、Sm、U 已移除对保留 CSR 的无条件异常预期。检查明确要求非法指令异常的低权限访问仍在对应套件中。 | — | 等草稿完成 | — |
| `3075-02` | 覆盖归属　[代码](https://github.com/riscv/riscv-arch-test/blob/3024546e6fda4517f2491a2293588c9d0e985db9/coverpoints/priv/Exceptions_coverage.svh#L178-L193) | 从补丁的删除行追踪生成器、规范映射和覆盖，检查是否有残留引用。另核对 Ssstrict 约束下的保留访问仍有检查。 | — | 等草稿完成 | — |

### PR 3038

**[在实际记录取指故障的轨迹处采样 Sstvala](https://github.com/riscv/riscv-arch-test/pull/3038)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3038/files) · 汇总第 82 项 · `3090cb82` · [返回索引](#任务索引)

先对照 [#3037](#pr-3037)，只评本 PR 新增的改动。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3038-01` | 取指异常归属　[代码](https://github.com/riscv/riscv-arch-test/blob/3090cb82b480f3c63c21316cea503e80f621aea2/coverpoints/priv/Sstvala_coverage.svh#L77-L110) | 在 #3037 基础上检查 Sstvala。分别输入 Sail 同一条和 RTL 独立陷阱两种轨迹，只有实际写回 scause 的记录才可采样，核查 stval 的来源。 | — | 等草稿完成 | — |
| `3038-02` | 目标地址与去重　[代码](https://github.com/riscv/riscv-arch-test/blob/3090cb82b480f3c63c21316cea503e80f621aea2/framework/src/act/fcov/coverage/RISCV_instruction_base.svh#L602-L612) | 核对 JALR 同条时按 rs1+imm 清最低位，后一条陷阱时使用当前 PC。用无关异常和陈旧 CSR 值作反例，确认一个故障只命中一次。 | — | 等草稿完成 | — |

### PR 2944

**[Sdtrig 的 cm.push / cm.pop 组合访存](https://github.com/riscv/riscv-arch-test/pull/2944)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/2944/files) · 汇总第 83 项 · `7d4acaa8` · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `2944-01` | 组合访存　[代码](https://github.com/riscv/riscv-arch-test/blob/7d4acaa82589a98091d7be84e67080b3e6df7cac/generators/testgen/src/testgen/priv/extensions/Sdtrig.py#L1635-L1645) | 用 ra、s0 的 16 字节栈帧核对每笔传输地址和 size 匹配。断点跳过 cm.push 后，独立检查 cm.pop 的 sp、被恢复寄存器及旧数据。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/7d4acaa82589a98091d7be84e67080b3e6df7cac/generators/testgen/src/testgen/priv/extensions/Sdtrig.py#L1679-L1700) | — | 等草稿完成 | — |
| `2944-02` | 套件启用　[代码](https://github.com/riscv/riscv-arch-test/blob/7d4acaa82589a98091d7be84e67080b3e6df7cac/testplans/priv/Sdtrig_Sm.yaml#L169-L197) | 当前代码保留但未注册。待 Sail 支持 Zcmp 后，核对 S、Sm、U 的选择、参考签名以及两条访存的触发次数。 | — | 等草稿完成 | — |

### PR 2169

**[增加 Zvzip 测试](https://github.com/riscv/riscv-arch-test/pull/2169)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/2169/files) · 汇总第 84 项 · `fab726c0` · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `2169-01` | 寄存器重叠　[代码](https://github.com/riscv/riscv-arch-test/blob/fab726c0a381c6ed8dc25eee3cf2461b292e3b8a/generators/testgen/src/testgen/formatters/types/zip_type.py#L23-L50) | 对 vzip 检查双倍 EMUL 目的组低半与源的重叠，对 vunzip 检查双倍源组高半与目的的重叠。另查 vpair 的分组和输出顺序。 | — | 等草稿完成 | — |
| `2169-02` | 编码与覆盖　[代码](https://github.com/riscv/riscv-arch-test/blob/fab726c0a381c6ed8dc25eee3cf2461b292e3b8a/tests/env/encoding.h#L2177-L2186) | 核实所用草案版本，逐项对照 vpair、vunzip、vzip 的 MATCH、MASK 和解码。检查单源指令保留字段与生成器一致。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/fab726c0a381c6ed8dc25eee3cf2461b292e3b8a/tests/env/encoding.h#L2373-L2381) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/fab726c0a381c6ed8dc25eee3cf2461b292e3b8a/tests/env/encoding.h#L2457-L2464) | — | 等草稿完成 | — |

### PR 2156

**[影子栈相关四项扩展的测试生成器](https://github.com/riscv/riscv-arch-test/pull/2156)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/2156/files) · 汇总第 85 项 · `5837c1f0` · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `2156-01` | 间接访问　[代码](https://github.com/riscv/riscv-arch-test/blob/5837c1f067d796c862ffde8feb25309fbc2cf8b1/generators/testgen/src/testgen/priv/extensions/Smpmpind.py#L63-L105) | 对照间接选择项与直接 pmpcfg 的同一字节，检查 RV32、RV64 下的索引、位移和来回读写结果，分开核对未实现项。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/5837c1f067d796c862ffde8feb25309fbc2cf8b1/generators/testgen/src/testgen/priv/extensions/Smpmpind.py#L123-L146) | — | 等草稿完成 | — |
| `2156-02` | PMP 影子栈　[代码](https://github.com/riscv/riscv-arch-test/blob/5837c1f067d796c862ffde8feb25309fbc2cf8b1/generators/testgen/src/testgen/priv/extensions/Smcfiss.py#L109-L129) | 比较 Smcfiss、Smucfiss 中 M、U 对同一区域的普通及影子栈访问，检查只读条件、禁止访问和 PMP 重新配置后的行为。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/5837c1f067d796c862ffde8feb25309fbc2cf8b1/generators/testgen/src/testgen/priv/extensions/Smucfiss.py#L55-L80) | — | 等草稿完成 | — |
| `2156-03` | SPMP 影子栈　[代码](https://github.com/riscv/riscv-arch-test/blob/5837c1f067d796c862ffde8feb25309fbc2cf8b1/generators/testgen/src/testgen/priv/extensions/Sspmpss.py#L75-L103) | 检查 SPMP 启用、委托及逻辑区域选择，区分 S、U 影子栈访问与普通写入的异常类型，记录所依据的草案版本。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/5837c1f067d796c862ffde8feb25309fbc2cf8b1/generators/testgen/src/testgen/priv/extensions/Sspmpss.py#L176-L197) | — | 等草稿完成 | — |

### PR 3099

**[在 U 态测试 sfence.vma](https://github.com/riscv/riscv-arch-test/pull/3099)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3099/files) · 汇总第 104 项 · `ec5e1425` · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　U-2、U-5。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3099-01` | U 态栅栏　[代码](https://github.com/riscv/riscv-arch-test/blob/ec5e14257e4527cb40994dc65ca2bb6f5f4a8d06/generators/testgen/src/testgen/priv/extensions/U.py#L43-L54) | 启用 S 时检查 U 态 sfence.vma 触发非法指令且能命中 cp_uprivinst。无 S 时确认该指令被排除，已有 mret、sret 用例仍保留。 | — | 等草稿完成 | — |
| `3099-02` | 规范映射　[代码](https://github.com/riscv/riscv-arch-test/blob/ec5e14257e4527cb40994dc65ca2bb6f5f4a8d06/coverpoints/norm/U.yaml#L83-L92) | 核对 U 侧移除 sret_presence 后仍有 xret_in_lower_mode 到 mret、sret 的映射。对照 Sm、S 的原规则归属，避免重复统计。 | — | 等草稿完成 | — |

### PR 3098

**[检查非特权计数器与机器态计数器的镜像关系](https://github.com/riscv/riscv-arch-test/pull/3098)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3098/files) · 汇总第 105 项 · `3486146a` · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　Sm-17。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3098-01` | 计数器镜像　[代码](https://github.com/riscv/riscv-arch-test/blob/3486146a9a8fb835ca29343a835108442a83148d/generators/testgen/src/testgen/priv/extensions/ZicntrCommon.py#L255-L305) | mcycle 写后读 cycle 的差值需小于 100，minstret 与冻结的 HPM 计数器按写入值比较。检查运行时延和写后读序列能否影响判定。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/3486146a9a8fb835ca29343a835108442a83148d/generators/testgen/src/testgen/priv/extensions/Sm.py#L1880-L1886) | — | 等草稿完成 | — |
| `3098-02` | RV32 高半　[代码](https://github.com/riscv/riscv-arch-test/blob/3486146a9a8fb835ca29343a835108442a83148d/coverpoints/priv/Sm_coverage.svh#L1897-L1904) | 核对 RV32 各高半 CSR 的相邻写读、低半进位影响及 HPM 可用位，检查 RV64 不会选中高半镜像交叉。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/3486146a9a8fb835ca29343a835108442a83148d/coverpoints/priv/Sm_coverage.svh#L1990-L1996) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/3486146a9a8fb835ca29343a835108442a83148d/generators/testgen/src/testgen/priv/extensions/ZicntrCommon.py#L311-L335) | — | 等草稿完成 | — |

### PR 3097

**[强化 Sm/S/U/H 中的 VS 和 FS 状态测试](https://github.com/riscv/riscv-arch-test/pull/3097)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3097/files) · 汇总第 106 项 · `3f772f0d` · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　Sm-1、Sm-9、Sm-10、Sm-11、Sm-26。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3097-01` | VS 关闭与脏状态　[代码](https://github.com/riscv/riscv-arch-test/blob/3f772f0d2a93ba9cf7ca005abd41a750ca6243ff/generators/testgen/src/testgen/priv/extensions/VCommon.py#L181-L222) | 在 VS=Off 时检查不同向量指令和 CSR 均陷入，比较 v3、vl、vtype、vstart。另查 Dirty 用例确实改变向量状态，并隔离 FS 对 SD 的影响。 | — | 等草稿完成 | — |
| `3097-02` | 浮点与向量交叉　[代码](https://github.com/riscv/riscv-arch-test/blob/3f772f0d2a93ba9cf7ca005abd41a750ca6243ff/generators/testgen/src/testgen/priv/extensions/VFCommon.py#L160-L178) | 分别关闭 FS 和 VS，预置 v3 为 7 并清空 fflags。核对 vfadd.vv 陷入后目标元素和标志未变，复查不同特权级的状态恢复。 | — | 等草稿完成 | — |

### PR 3091

**[修复 Sm/S/U/H 的 FS 状态测试](https://github.com/riscv/riscv-arch-test/pull/3091)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3091/files) · 汇总第 107 项 · `dc5e342a` · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　Sm-7、Sm-18、Sm-19。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3091-01` | FS 脏状态　[代码](https://github.com/riscv/riscv-arch-test/blob/dc5e342ad8dda602fe90a88f940a00f3bc47e8cd/generators/testgen/src/testgen/priv/extensions/FCommon.py#L59-L64) | 确认 fsgnjn.s 确实修改 f0。复查进入测试前清除 VS，使 SD 仅受 FS 影响，结束时恢复 VS=Dirty，包含虚拟化路径中的 HS 状态。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/dc5e342ad8dda602fe90a88f940a00f3bc47e8cd/generators/testgen/src/testgen/priv/extensions/FCommon.py#L151-L158) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/dc5e342ad8dda602fe90a88f940a00f3bc47e8cd/generators/testgen/src/testgen/priv/extensions/FCommon.py#L299-L302) | — | 等草稿完成 | — |
| `3091-02` | 异常副作用　[代码](https://github.com/riscv/riscv-arch-test/blob/dc5e342ad8dda602fe90a88f940a00f3bc47e8cd/generators/testgen/src/testgen/priv/extensions/FCommon.py#L284-L302) | 核对 FS=Off 时 f0、fflags 和 scratch 的预置值与最终检查。另查 fsgnjn.s 指令采样，区分执行过指令和结果无副作用。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/dc5e342ad8dda602fe90a88f940a00f3bc47e8cd/coverpoints/general/RISCV_coverage_priv_f_coverpoints.svh#L40-L44) | — | 等草稿完成 | — |

## 暂不排期 · 上游已批准

### PR 3403

**[修正 README 中的占位链接](https://github.com/riscv/riscv-arch-test/pull/3403)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3403/files) · 汇总第 126 项 · `6de32f16` · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3403-01` | README 导航　[代码](https://github.com/riscv/riscv-arch-test/blob/6de32f16fa886c8a2b7b66ff791236a93eb43c5b/README.md#L8-L16) | 一处删除冗余句，另一处改指 Debug Flag。检查渲染后目录保留原导航、构建产物说明能跳至现有章节。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/6de32f16fa886c8a2b7b66ff791236a93eb43c5b/README.md#L367-L373) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/6de32f16fa886c8a2b7b66ff791236a93eb43c5b/README.md#L416) | — | 跟踪 | — |

### PR 3343

**[按操作数位宽比较 AMOCAS 结果](https://github.com/riscv/riscv-arch-test/pull/3343)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3343/files) · 汇总第 127 项 · `f2dbb691` · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。TODO 主对照　Zacas-4。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3343-01` | 比较位宽　[代码](https://github.com/riscv/riscv-arch-test/blob/f2dbb691bdcffcf8d41ba0d7575bcccac0ee873c/generators/coverage/src/covergroupgen/templates/cmp_rd_rs1_val_eq.sv#L1-L8) | AMOCAS.W 仅比较低 32 位。RV64 的 .D 比单寄存器，RV32 的 .D 和 RV64 的 .Q 比寄存器对。分别构造非参与位和高寄存器不同的输入。 | — | 跟踪 | — |
| `3343-02` | 采样时点　[代码](https://github.com/riscv/riscv-arch-test/blob/f2dbb691bdcffcf8d41ba0d7575bcccac0ee873c/coverpoints/unpriv/Zacas_coverage.svh#L27-L36) | 比较执行前和返回的 rd，单列陷入及 rd=x0。检查生成覆盖与模板一致。该改动对应 Zacas-4，不能据此关闭 Zacas-2 的字节和半字映射。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/f2dbb691bdcffcf8d41ba0d7575bcccac0ee873c/coverpoints/unpriv/Zacas_coverage.svh#L145-L154) | — | 跟踪 | — |

### PR 3341

**[增加自动生成的 gem5 配置](https://github.com/riscv/riscv-arch-test/pull/3341)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3341/files) · 汇总第 128 项 · `afb8fe48` · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3341-01` | gem5 配置生成　[代码](https://github.com/riscv/riscv-arch-test/blob/afb8fe489f8a9d82a2b07a9e1bc6aa148ba96d06/.github/scripts/gem5_act.py#L40-L64) | 比较 RV32、RV64 和指定 Profile 的 gem5_isa.json，核对 CPU 模型选择、默认 atomic、ISA 参数和配置所声明扩展。 | — | 跟踪 | — |
| `3341-02` | 测试运行　[代码](https://github.com/riscv/riscv-arch-test/blob/afb8fe489f8a9d82a2b07a9e1bc6aa148ba96d06/.github/scripts/gem5_act.py#L118-L127) | 检查内存布局、ELF 入口与半主机退出。仅 ADP_Stopped_ApplicationExit 且 code=0 才通过，其余退出原因即使 code=0 也应失败。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/afb8fe489f8a9d82a2b07a9e1bc6aa148ba96d06/.github/scripts/run-gem5.sh#L6-L26) | — | 跟踪 | — |

### PR 3329

**[在 guest 恒等映射完成后写入 H 测试页表项](https://github.com/riscv/riscv-arch-test/pull/3329)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3329/files) · 汇总第 129 项 · `12422c46` · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3329-01` | 页表写入顺序　[代码](https://github.com/riscv/riscv-arch-test/blob/12422c464312a3e2bbf6dfa83edfd469e78e0b1d/generators/testgen/src/testgen/priv/extensions/sv/generate.py#L180-L187) | 检查先完成 VS 和 G 阶段的恒等映射及访客别名，再写自定义 PTE。用共享根表项与独立根表项两种布局比对最终页表。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/12422c464312a3e2bbf6dfa83edfd469e78e0b1d/generators/testgen/src/testgen/priv/extensions/sv/generate.py#L218-L227) · [依据 2](https://github.com/riscv/riscv-arch-test/blob/12422c464312a3e2bbf6dfa83edfd469e78e0b1d/generators/testgen/src/testgen/priv/extensions/HCommon.py#L394-L400) | — | 跟踪 | — |
| `3329-02` | 受影响套件　[代码](https://github.com/riscv/riscv-arch-test/blob/12422c464312a3e2bbf6dfa83edfd469e78e0b1d/generators/testgen/src/testgen/priv/extensions/Shtvala.py#L137-L143) | 检查 Shtvala 等调用者把自定义叶项交给公共函数，核对 VS、VU 和 HLV 访问的故障地址仍取自测试映射。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/12422c464312a3e2bbf6dfa83edfd469e78e0b1d/generators/testgen/src/testgen/priv/extensions/Shtvala.py#L229-L235) | — | 跟踪 | — |

### PR 3325

**[接受 hgatp/vsatp 遍历中合法的 PPN 转换结果](https://github.com/riscv/riscv-arch-test/pull/3325)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3325/files) · 汇总第 130 项 · `b170b24b` · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3325-01` | hgatp 合法化　[代码](https://github.com/riscv/riscv-arch-test/blob/b170b24b66d49abdb30bc600d279d5625dee99cf/generators/testgen/src/testgen/priv/extensions/HCommon.py#L264-L294) | 对 hgatp 的 PPN 逐位写 1 与写 0，跨越 PHYS_ADDR_WIDTH−12 时检查是否只放宽允许变化的字段，保留对 MODE 与 VMID 的约束。 | — | 跟踪 | — |
| `3325-02` | vsatp 回读　[代码](https://github.com/riscv/riscv-arch-test/blob/b170b24b66d49abdb30bc600d279d5625dee99cf/generators/testgen/src/testgen/priv/extensions/HCommon.py#L280-L301) | 对 vsatp 复查 RV32 的 22 位和 RV64 的 44 位 PPN。写入合法 PPN 时保留可实现位检查，另测超宽值可转换的范围。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/b170b24b66d49abdb30bc600d279d5625dee99cf/generators/testgen/src/testgen/priv/extensions/HCommon.py#L310-L318) | — | 跟踪 | — |

### PR 3236

**[改进浮点、除法及位操作随机标量输入](https://github.com/riscv/riscv-arch-test/pull/3236)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3236/files) · 汇总第 131 项 · `2962f47c` · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3236-01` | 浮点输入　[代码](https://github.com/riscv/riscv-arch-test/blob/2962f47c679114ef2152eff2316a2324efd18557/generators/testgen/src/testgen/instructions/scalar_data.py#L88-L132) | 固定种子检查加减与 FMA 的指数差、窄化转换的中点及溢出，确认只改变原本随机的输入，显式指定的边界值不被改写。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/2962f47c679114ef2152eff2316a2324efd18557/generators/testgen/src/testgen/instructions/scalar_data.py#L274-L286) | — | 跟踪 | — |
| `3236-02` | 整数输入　[代码](https://github.com/riscv/riscv-arch-test/blob/2962f47c679114ef2152eff2316a2324efd18557/generators/testgen/src/testgen/instructions/scalar_data.py#L163-L209) | 对有符号与无符号除法检查商和余数分布。再对 xperm、orc.b、前导及尾随零计数核对关键位分布和寄存器重叠。 | — | 跟踪 | — |

### PR 3166

**[在 CI 运行 CV32E40S 并修正配置](https://github.com/riscv/riscv-arch-test/pull/3166)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/3166/files) · 汇总第 132 项 · `0cee51b3` · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `3166-01` | 硬件配置　[代码](https://github.com/riscv/riscv-arch-test/blob/0cee51b36585488fe6fa56b90d940ebc52db5443/config/cores/cve4/cv32e40s-rv32imc-pma-pmp/cv32e40s-rv32imc-pma-pmp.yaml#L24-L30) | 逐配置核对 U 模式、UXLEN、PMA 和 PMP 参数。比较 rv32imc、rv32imc-pma-pmp 与 rv32imcb-pma-pmp 对应的 Sail 设置和运行条件。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/0cee51b36585488fe6fa56b90d940ebc52db5443/config/cores/cve4/cv32e40s-rv32imc-pma-pmp/cv32e40s-rv32imc-pma-pmp.yaml#L79-L95) | — | 跟踪 | — |
| `3166-02` | CI 测试平台　[代码](https://github.com/riscv/riscv-arch-test/blob/0cee51b36585488fe6fa56b90d940ebc52db5443/.github/scripts/install-cve4.sh#L90-L129) | 确认新 wrapper 变更能触发测试平台重建。对照 ELF 和 HEX 时间戳，检查生成的镜像、最大周期参数及仿真失败能否传回上层。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/0cee51b36585488fe6fa56b90d940ebc52db5443/.github/scripts/run-cv32e40s.sh#L52-L69) | — | 跟踪 | — |

### PR 2971

**[向量标签共享随机数据，减少重复](https://github.com/riscv/riscv-arch-test/pull/2971)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/2971/files) · 汇总第 133 项 · `d5d15760` · [返回索引](#任务索引)

先对照 [#2970](#pr-2970)，只评本 PR 新增的改动。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `2971-01` | 共享随机数据　[代码](https://github.com/riscv/riscv-arch-test/blob/d5d1576011d7a080b706fd52f1d06870ebd2881b/tests/env/vector_random_data.h#L1-L7) | 以 #2970 为基准，仅核第二个提交。确认共享数据按 8 字节对齐，核对 vector_ls_random_base 前后可访问范围，检查各测试均引用同一生成文件。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/d5d1576011d7a080b706fd52f1d06870ebd2881b/tests/env/vector_random_data.h#L68-L72) | — | 跟踪 | — |
| `2971-02` | 标签与偏移　[代码](https://github.com/riscv/riscv-arch-test/blob/d5d1576011d7a080b706fd52f1d06870ebd2881b/generators/testgen/src/testgen/data/state.py#L274-L306) | 对长度套件的 8 至 64 位元素复算分配大小、对齐与可选偏移。检查共享池读写不越界，未意外覆盖其他源操作数，固定种子可重复生成。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/d5d1576011d7a080b706fd52f1d06870ebd2881b/generators/testgen/src/testgen/instructions/vector_params.py#L513-L521) | — | 跟踪 | — |

### PR 2970

**[减小非特权向量测试规模](https://github.com/riscv/riscv-arch-test/pull/2970)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/2970/files) · 汇总第 134 项 · `4301eefd` · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `2970-01` | 数据打包　[代码](https://github.com/riscv/riscv-arch-test/blob/4301eefdc157f46c5a246082858c99a288376743/generators/testgen/src/testgen/asm/sections.py#L93-L113) | 分别以 8、16、32、64 位元素比对打包前后的内存字节。窄元素按小端装入双字，末尾不足一组时检查仍按原宽度输出。 | — | 跟踪 | — |
| `2970-02` | 测试等价性　[代码](https://github.com/riscv/riscv-arch-test/blob/4301eefdc157f46c5a246082858c99a288376743/generators/testgen/src/testgen/asm/vector_helpers.py#L67-L91) | 核对单元素和多元素组的签名检查如何恢复 SEW、LMUL、VL。对照缩减前后的源数据、有效长度、结果和签名预留空间。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/4301eefdc157f46c5a246082858c99a288376743/generators/testgen/src/testgen/asm/vector_helpers.py#L137-L151) | — | 跟踪 | — |

### PR 2870

**[由 M 态统一上报一次失败](https://github.com/riscv/riscv-arch-test/pull/2870)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/2870/files) · 汇总第 135 项 · `fd5825bb` · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `2870-01` | 单次失败上报　[代码](https://github.com/riscv/riscv-arch-test/blob/fd5825bbb6a8b3558e7cf2224ac3f7fd99a9f252/tests/env/rvtest_failure_code.h#L418-L427) | 从不同特权级触发失败，核查先保存首个原因与位置，再转 M 态统一输出。复查已经在 M 态时不会多次转入或重复报告。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/fd5825bbb6a8b3558e7cf2224ac3f7fd99a9f252/tests/env/rvtest_failure_code.h#L1326-L1358) | — | 跟踪 | — |
| `2870-02` | 上报期间再次异常　[代码](https://github.com/riscv/riscv-arch-test/blob/fd5825bbb6a8b3558e7cf2224ac3f7fd99a9f252/tests/env/rvtest_trap_handler.h#L2296-L2321) | 在输出期间再触发陷阱。检查 failure_in_progress 使程序在改写原签名与保存的 CSR 前直接失败退出，避免再次进入报告流程。 | — | 跟踪 | — |

### PR 2619

**[浮点转换舍入、饱和与边界输入](https://github.com/riscv/riscv-arch-test/pull/2619)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/2619/files) · 汇总第 136 项 · `4b991ca2` · [返回索引](#任务索引)

[查看 TODO 与 Issue 核查证据](03-ACT4-TODO逐项核查.md#按-pr-找问题)。原表已有处置　D-1、D-4、F-2、F-3、F-4、F-9、Zfa-1、Zfa-2、Zfa-3、Zfa-4、Zfbfmin-1、Zfh-1、Zfh-2、Zfhmin-1、Zfhmin-2、Zfhmin-6。

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `2619-01` | 浮点转整数　[代码](https://github.com/riscv/riscv-arch-test/blob/4b991ca21fd7c361f47ad0a4392ca3eb6312dce2/generators/testgen/src/testgen/coverpoints/cp_cvt_edges.py#L18-L41) | 对有符号和无符号转换比较 ±0.5、饱和边界与精确值，检查结果、NV 和 NX。精确输入仅测一次，需舍入的输入才展开静态模式。 | — | 跟踪 | — |
| `2619-02` | 精度转换　[代码](https://github.com/riscv/riscv-arch-test/blob/4b991ca21fd7c361f47ad0a4392ca3eb6312dce2/generators/testgen/src/testgen/data/edges.py#L452-L477) | 对照 H、S、D、BF16 转换边界。核对需要舍入的值覆盖五种静态模式，动态模式由 cp_csr_frm 承担，并核 RV64 的 W 源符号扩展。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/4b991ca21fd7c361f47ad0a4392ca3eb6312dce2/generators/testgen/src/testgen/coverpoints/cp_cvt_edges.py#L18-L30) | — | 跟踪 | — |

### PR 2442

**[从 DUT 提取特征并生成 UDB 与 Sail 配置](https://github.com/riscv/riscv-arch-test/pull/2442)** · [文件差异](https://github.com/riscv/riscv-arch-test/pull/2442/files) · 汇总第 137 项 · `2d499b84` · [返回索引](#任务索引)

| 任务编号 | 评审部分与代码入口 | 核查内容与判断依据 | 负责人 | 状态 | 结论或证据 |
|---|---|---|---|---|---|
| `2442-01` | DUT 特性读取　[代码](https://github.com/riscv/riscv-arch-test/blob/2d499b84f0067280916d1af8eba98139d9c9800b/tests-dev/priv/UDBFeatureExtractor/probe.h#L4-L12) | 抽查有效探测和触发异常的探测，核对 mcause、mtval、mepc 及恢复地址。区分未实现、无法读取与未探测的参数。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/2d499b84f0067280916d1af8eba98139d9c9800b/tests-dev/priv/UDBFeatureExtractor/probe.h#L30-L61) | — | 跟踪 | — |
| `2442-02` | 配置生成　[代码](https://github.com/riscv/riscv-arch-test/blob/2d499b84f0067280916d1af8eba98139d9c9800b/tests-dev/priv/UDBFeatureExtractor/make_config.py#L265-L296) | 从同一份探测输出追踪 UDB YAML 和 sail.json。区分实测值、按配置或模式推断的值及需要人工补充的值，核对验证失败的报告。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/2d499b84f0067280916d1af8eba98139d9c9800b/tests-dev/priv/UDBFeatureExtractor/make_config.py#L368-L393) | — | 跟踪 | — |
| `2442-03` | 回归比对　[代码](https://github.com/riscv/riscv-arch-test/blob/2d499b84f0067280916d1af8eba98139d9c9800b/tests-dev/priv/UDBFeatureExtractor/test/make_config_regression.py#L70-L88) | 用已知配置核对回归报告中的跳过项、实测不一致、推定值差异和 Sail 参数差异，检查能否追到具体探测记录。　[依据 1](https://github.com/riscv/riscv-arch-test/blob/2d499b84f0067280916d1af8eba98139d9c9800b/tests-dev/priv/UDBFeatureExtractor/test/make_config_regression.py#L115-L134) | — | 跟踪 | — |

---

任务依据上游 PR 描述、文件差异与已有评审记录整理。代码链接指向调研时的提交，标出的汇编文件供抽查。#1528、#2931、#3236 使用 GitHub 文件列表中的相关源码进行拆分。尚未独立执行构建、仿真或回归，也未向上游提交评审。
