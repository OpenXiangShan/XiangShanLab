# #7093 复现经验：MainPipe BtoT grow-permission 失败下 AMO 重复执行

- 适用现象：AMO 首次 miss 走 BtoT refill，回填进 s2 时若 set 内 BtoT way 超过 `nWays-2`，`s2_grow_perm_fail` 置位；MainPipe 对 AMO 发 `atomic_replay_resp` 的同时仍允许该 refill 进入 s3，AtomicsUnit 随后重试，导致同一 AMO 被执行两次。
- 关键 RTL 判断点：`MainPipe.scala:897` 使用 `s2_req.isAMO` 而不是已排除 miss 的 `s2_isAMO`；`s2_grow_perm_fail` 无 `s2_valid` 门控；`AtomicsUnit` 在 state4 忽略 hit 响应。修复（upstream `f2145ad6dd8cd2568711123c28ea5859ef1a60f6`）正是将 `s2_req.isAMO` 改为 `s2_isAMO`。
- 程序构造思路：对多个 cache set 的同一 line 偏移执行 `amoadd.d t0,1,(addr)` 并记录返回值/失败计数；让某个 set 处于 BtoT 状态触发 grow-perm 失败；repro 程序 28/64 组返回 1，control 程序 64/64 返回 0。
- 验证口径：`--no-diff` 自检程序用固定 trap PC（`0x800001b0`，`.word 0x0005006b`）区分 selfcheck 失败/通过，必须核对 trap 分支与返回寄存器而非只看 `HIT` 字样；完整波形重点看 AU state5→state4 replay 与同周期 s2_fire_to_s3、s3 二次写线、AU_OUT data。证据见 `report/wave_analysis_report.md`、`report/run_report.md`。
- 附件处理：原始只有 BIN 时，从与 BIN 逐字节一致的 `.s` 重建 ELF 并标 `elf_kind=reconstructed`；本包两程序重建 BIN 与原始附件完全一致。
