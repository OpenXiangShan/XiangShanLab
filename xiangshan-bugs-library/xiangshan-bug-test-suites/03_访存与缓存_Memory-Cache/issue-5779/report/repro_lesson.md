# #5779 复现经验

## 问题特征

- 输入是代码审计型 issue，只有 RTL 片段 `source/program-01..04.scala`，没有可运行附件或命令；复现必须从 `case/description.md` 和 `case/comments.md` 提取精确的架构条件：Sv39x4、`hgatp.VMID=1`、`HFENCE.GVMA` 的 `rs2` 保留位 bit14 置位（`0x4001`），且要求观察 G-stage TLB/页表缓存失效遗漏。
- RTL 缺陷点不是 fence 指令本身未被识别，而是 `Fence.scala` 把 64-bit `rs2` 直接转发进 16-bit `SfenceBundle.id`，未按 `VmidLength=14` 清零 `rs2[15:14]`；随后 `TLBStorage.scala` 与 `PageTableCache.scala` 用该 16-bit 值比较/哈希 14-bit VMID，导致匹配项未清除。理解这条链路后，程序只需制造“同一 VMID 的旧 G-stage 翻译在被 fence 后仍可命中”的最小场景。

## 构造与验证要点

- 把控制组和问题组放进同一程序：先用 `rs2=1` 的干净 `HFENCE.GVMA` 验证页表更新与 TLB 失效路径正常（phase 1 读到 `page_new=0x2222...`），再用 `rs2=0x4001` 触发保留位参与匹配（phase 2 仍读到旧值而非 `page_third=0x3333...`）。这样 difftest 差异能排除页表配置、MPV/MPRV 或程序退出逻辑错误。
- 使用 G-stage-only（`vsatp=0`、`hgatp=Sv39x4`、M 模式 load 且 `MPV=1`/`MPRV=1`）可避免 VS-stage 翻译干扰，直接命中所审查的 G-stage TLB 路径。
- GCC 13.3.0 汇编 `hfence.gvma` 需要 `-march=rv64gcvh`；构建脚本相对路径执行并输出 BIN/ELF/disasm；独立目录重建后 BIN/ELF 与包内逐字节一致，objdump 文件头路径差异已在 `case/programs/rebuild.log` 说明。
- 精确匹配的 trace-enabled EMU 必须来自受控索引：commit `54944b0202f43034465e3609872cbd7f971eba96`、`DefaultConfig`、1 core、`trace=1`、`difftest=1`。issue 未给出配置时，推断 commit 与配置需在 `run/version.json` 中写明依据。
- 运行时以 difftest 的 `s2 different at pc = 0x00800000c6`（right `0x3333...`，wrong `0x2222...`）为权威判据；`emu.log` 中 `l1tlb resp test` 的 REF/DUT PPN 差异和 ABORT 行一并保留原文，不根据现象改写。
- 波形一致性核对时，除自动窗口外，用 `wavekit` 读取目标 PC 提交槽、ROB 写回端口及 `intRegFilePart0..3` 写口/读回值，确认日志中的错误值确实被架构寄存器 `s2(x18)` 接收；完整波形仅用于分析，完成后清理并保留元数据，交付包只带派生窗口。
- 规范分析使用官方最新正式版手册核验章节与页码（v20260120：Volume II §15.3.2、§15.2.10），issue 中的旧章节号与新版对应关系需在报告中显式记录。
