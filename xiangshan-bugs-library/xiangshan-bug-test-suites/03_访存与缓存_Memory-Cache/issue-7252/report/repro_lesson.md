# #7252 复现经验

- 复现要点：mcontrol6 `match=EQ` 的 load 地址触发依赖 LoadUnit S1 看到的 `triggerVa`。在 f2145ad6dd 上，`LoadUnit.scala:361-369` 的 fast replay 路径不重新发 TLB 请求（`s0_tlb_valid=0`），而 `LoadUnit.scala:1160` 无条件取 `io.tlb.resp.bits.triggerVa`，`TLB.scala:263` 的 `triggerVa` 保存最近一次 TLB 请求地址。让无辜 load（VA != tdata2）在 S2 遇到 dcache bank conflict 进入 fast replay，同时在它之后排一条访问 tdata2 的年轻 load，即可复现旧 load 被误报 Breakpoint。
- 最小构造：先对目标地址做 store/load 预热到可缓存行，再执行 `victim_ld`（访问 0x80090000）与 `younger_ld`（访问 0x80091000）；程序自检通过 `mcause`/`mepc` 区分 `fail_victim_spurious`（0x800000f8）与 `pass_expected`（0x80000100）。
- 对照设计：只把 `a6` 从 0x80091000 改为 0x80092000 的控制程序必须 0 diff、0 trap，用于排除“所有 load 都误触发”的替代解释。
- 判读陷阱：程序用 `.4byte 0x0000006b`（rs1=x0）作为终止指令，emu 无论 `a0` 为何都报 HIT GOOD TRAP；不要只看该字符串，必须看终止 PC 和 difftest 差异。
- 波形证据：主程序 NEMU run 在 cycle 8573 可见 victim_ld 以 `s0_sel_src_fast_rep=1`、`s0_out_tlbNoQuery=1`、`s0_tlb_valid=0` 重入 S0，TLB `triggerVa` 仍为更年轻 load 的 0x80091000；cycle 8574 S1 `s1_trigger_breakpoint=1`，cycle 8585 CSR 快照为 mcause=3、mepc=0x800000a4、mtval=0x80090000。
- 规范依据：Sdtrig 位于独立的 RISC-V Debug Specification v1.0，不在 ISA Privileged 卷；mcontrol6 `match=0` 要求比较值等于 tdata2（手册第 83 页 / PDF 第 88 页），`action=0` 的 xepc 指向匹配指令（第 60 页 / PDF 第 65 页；timing before 第 74 页 / PDF 第 79 页），tval 为导致触发的访问地址（第 78 页 / PDF 第 83 页）。
- 环境注意：包内 EMU 为共享已验证 trace-enabled 构建（`EMU_THREADS=16`、`EMU_TRACE=1`），NEMU 参考库来自 ready-to-run 子模块 blob，`commit_verified=false` 但 `provenance_verified=true`；控制程序 cycleCnt 与 issue 差 2 周期属运行波动，不影响判定。
