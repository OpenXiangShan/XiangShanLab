# #7029 复现经验：NC load 迟到回写非幂等置位复用 VLQ 槽位

## 问题模式

- `9c53db086a` 的 `LoadQueueUncache.scala:364` 将无数据的 NC pass 入队，`LoadUnit.scala:1617` 对该 pass 仍置 `updateAddrValid`；`VirtualLoadQueue.scala:251-258` 在 `!need_rep && need_valid && !isvec` 时仅按 `loadWbIndex = uop.lqIdx.value` 置 `committed(loadWbIndex) := true.B`，未校验槽位是否仍属同一 load。
- NC load A 数据返回时，`LoadQueueUncache.scala:205-209` 把保存的 `uop`（含旧 `lqIdx`）送回数据 pass，再次触发同一写回。若期间 VLQ 槽位已复用给 72 条后的 B，A 的迟到回写提前把 B 标记 committed；`VirtualLoadQueue.scala:138,155` 使 `ldWbPtr/deqPtr` 越过 B，`LoadQueueRAR.scala:142,200-205` 因 `ldWbPtr` 提前越过而释放或漏收 B 所需检查的较年轻同址 load C，本应发生的 ld-ld 冲突回滚缺失（双核场景下可表现为读读一致性违背）。

## 最小复现设计

- 使用 issue 附件程序：`case/programs/bin/repro-fill71.bin` 与 `control-fill70.bin`。每轮 A 是 PBMT=NC load，后接 FILL 条独立 load；B 依赖 A 数据（`and t0,a1,zero; add t0,t0,s3; ld a2,0(t0)`），C 是较年轻同址 load，随后 8 条同 set evict load 标记 C 可释放，循环 100 次输出 UART `i 0000000000000064` 并以自定义 EXIT 指令退出。
- FILL=71 使 B 复用 A 的 `lqIdx.value`；FILL=70 对照不复用。单核签名是 `[PERF] loadQueueRAR: ld_ld_violation`：repro 为 0，control 为 171；周期分别为 26857/30526，PC `0x80000338`/`0x80000334`，与 issue 表格完全一致。
- 附件只提供 raw BIN 与共享 `.S`，包内 ELF/disasm 由验证过的 `.s` 重建（`reconstructed`）；重建 BIN 与附件原 BIN 逐字节一致。构建时小写 `.s` 需 `-x assembler-with-cpp`。

## 判定经验

- 先区分“架构可见写错”与“微架构计数器/顺序状态缺失”：两次运行 difftest `diffs=[]`、UART 输出均为 `i 0000000000000064`，但 RAR 冲突计数从 171 变为 0；差异只随 FILL=71/70 改变，排除构建与参考模型问题。
- 波形必须追踪到内部槽位和指针：`report/wave_analysis_report.md` 记录 repro cycle 6632 A 首趟 `ldin2 lqIdx=3` 置 `committed[3]`，cycle 6684 迟到回写再次 `ldin2 lqIdx=3`，cycle 6685 `committed[3]` 再置位，cycle 6687 `ldWbPtr/deqPtr` 3→5，早于 B cycle 6690 的 `ldin0 lqIdx=3`；control 中 B 为 `lqIdx=2`，迟到回写只重写已提交的 C 槽位 3，B 于 cycle 6690 写回、cycle 6693 由 2 推进到 4。
- 全周期 `LoadQueueRAR.ldLdViolationCount_probe` 与日志计数必须交叉核对：repro 全周期无有效脉冲（仅 cycle 0→1 初始瞬态 3→0），control 有 342 次跳变（171 个有效脉冲，首脉冲 cycle 6913..6914），与 `emu.log:5958` 的 0/171 一致。
- C5（无 trap CSR 更新）与 C7（无自检 RESULT 行）保持 `unknown`，不虚报；判定依赖已知目标 PC、反汇编对应、C6 深度机制与 RAR 计数对照，足以支撑 `consistent`/`high`。
- 本 issue 不依赖 RISC-V 规范分析，不创建空的规范记录。双核镜像四件套完整，但完整波形预计约 111 GB/次超出可用空间，未运行，不将双核架构现象写成实测证据。
- 分析完成后按策略清理 `run/wave_full/` 完整波形并保留元数据；交付只包含 `run/wave/` 关键窗口、报告与四件套程序。
