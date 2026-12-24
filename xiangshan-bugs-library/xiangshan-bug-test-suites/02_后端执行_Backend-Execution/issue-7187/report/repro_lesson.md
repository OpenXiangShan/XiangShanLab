# #7187 复现经验：vsetvl(rd!=x0) 的 DiffInstrCommit 漏写字段

## 问题模式

- `vsetvl rd, rs1, rs2` 在 `ab00d4358` 的 `DecodeUnitComp.scala:340-353` 被拆成两个 uop：uop0 写 vl（`fuType=vsetiwf`、`ldest=Vl_IDX`、`rfWen=false`、`vlWen=true`），uop1 写 rd（`fuType=vsetiwi`、`ldest=dest`、`rfWen=true`、`vlWen=false`）。
- ROB 只锁存 `firstUop` 的 `rfWen/ldest`（`RobBundles.scala:149,159-160`、`Rob.scala:195,202`），提交级再用这些字段构造 `DiffInstrCommit`（`Rob.scala:1558-1570`），于是 rd!=x0 的 vsetvl 提交记录显示 `wen 0 dst 00`，而架构 x9 实际由 uop1 正确写入。
- 因为 difftest 比对寄存器文件而不是提交记录，运行无 difftest 报错；缺陷要通过 `--dump-commit-trace` 与读回指令共同判定。官方修复 `609d04c716`（#7189）在 ROB 追踪并回填 vsetvl uop1 目的以修正 `difftest.rfwen/wpdest/wdest`。

## 最小复现设计

- 使用 issue 附件 `program-01.S`（与 `case/programs/src/vset_rd.s` 逐字节一致），不另行构造：先置 `mstatus.VS`，依次执行 4 个案例——`vsetvl x9,sp,a7`（有效 vtype）、`vsetvli x9,sp,e32,m1,ta,ma`（对照）、`vsetvl x9,x0,a7`（VLMAX）、`vsetvl x9,sp,s18`（vill）；每个 vset* 后用 `addi x20,x9,0` 读回 x9，最终 `ebreak`。
- 关键签名是提交记录与读回的配对：vsetvl 记录 `wen 0 dst 00` 但读回得到 `x20=4/4/0`；vsetvli 对照记录 `wen 1 dst 09 data 4`。附件 `program-02.txt` 的 8 行 trace 与 `run/runs/vset_rd-nemu/emu.log` 的关键行逐字节一致。
- 本地 GCC 16.1.0 会压缩读回 addi 为 `c.mv`，RTL trace 展开为 `00048a13`；4 个 `vset*` 地址与指令字保持与 issue 一致，`li` 常量展开导致指令总数与 issue 快照不同。

## 判定经验

- 先区分“架构写错”与“提交记录字段错”：difftest `diffs=[]` 且读回数据正确，排除架构/参考模型差异；再核对 vsetvli 对照，确认问题只在 rd!=x0 的 vsetvl 提交记录。
- 波形验证不能只看 PC：用 wavekit 直接采样 ROB DiffInstrCommit 与 `io_commits_info`，cycle 1492 观察到 `rfwen=0 wdest=0x00 wpdest=0x01`、ROB `isVset=1 rfWen=0 ldest=0 pdest=1 vd=9`；cycle 1505 读回 `rfwen=1 wdest=0x14`；cycle 1514 vsetvli 为 `rfwen=1 wdest=0x09 wpdest=0x1d` 且与紧邻读回共享 p29。C5/C7 因无 trap/UART 自检保持 `unknown`，不强行判 pass。
- 本 issue 无需 RISC-V 规范分析：架构状态正确，判定只依赖运行时 RTL 提交记录机制与官方修复，不应创建空的规范记录。
- 交付前按策略清理完整波形，保留 `run/wave/` 关键窗口、`run/wave/wave_manifest.json` 与清理元数据；完整波形不进入 deliver、`manifest.json` 或 `SHA256SUMS`。
