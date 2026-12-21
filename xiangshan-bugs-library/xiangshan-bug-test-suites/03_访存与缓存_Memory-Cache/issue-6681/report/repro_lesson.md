# #6681 复用经验：地址限定 hfence.gvma 与 G-stage non-leaf 缓存

## 复现要点
- 触发条件：onlyStage2、Sv39x4、VMID 匹配的地址限定 `hfence.gvma rs1,rs2`（`rs1!=x0`、`rs2!=x0`）。程序先原地更新叶 PTE 验证 leaf 路径，再重定向 root non-leaf 并再次 fence，观察 `ld` 是否仍读到旧叶页 `0x2222222222222222`（期望 `0x3333333333333333`）。
- 参考模型：必须使用 `--diff=<nemu>`；`--no-diff` 只会到达 `HIT GOOD TRAP`，不能判定 `s2` 正确性。
- 判定签名：`s2 different at pc = 0x0080000112, right = 0x3333333333333333, wrong = 0x2222222222222222` 与 `Core 0: ABORT at pc = 0x80000112`；同时看 `instrCnt=147`。

## 波形取证技巧
- 不要用 `io_commits_info_0_commit_v` 单独判退休：它是 ROB head 提交项的持续信号。应以同周期 `io_commits_commitValid_0=1`、`io_commits_info_0_commit_w=1` 与 `difftest_commit_valid=1` 判定真正退休。
- 沿 ROB writeback 与 `intRegFilePart*` 写端口交叉验证目标指令的物理目的寄存器与数据：本例 cycle 9145 的 `io_writeback_22_*`（`pdest=107, data=0x2222222222222222`）与 `intRegFilePart0..3.io_writePorts_7_*` 一致，cycle 9146 通过 `difftest_commit_*` 正式提交到 `x18/s2`。
- 日志中的 ABORT PC 可能是后续检查分支（如 `bne`），不是目标加载 PC；应以 `issue.json` 的 `failing_pc`/反汇编确认目标 PC，并将 mismatch PC 作为检查点区分。

## RTL 定位线索
- `src/main/scala/xiangshan/backend/fu/Fence.scala:71-72` 将 `imm(4,0)===0.U` / `imm(9,5)===0.U` 赋给 `sfence.bits.rs1`/`rs2`，因此为高表示对应寄存器为 `x0`；`PageTableCache.scala:1215-1256` 中 `rs1!=x0` 的地址限定分支只清 `l0v`/`spv`，未清 `l1v`/`l2v`。
- 日志 L17-L30 的 L1 TLB refill probe（`DUT ppn` vs `REF ppn`、`s2xlate=2 (onlyStage2)`）可直接佐证 refill 走了旧的 G-stage non-leaf。
