# #7310 复现经验：vleff 非零元素 fault 留下的 stale GPA 跨 sfence.vma 污染 mtval2

## 现象签名

- difftest（`run/runs/vleff-stale-mtval2.bin-nemu/emu.log` L184）：`mtval2 different at pc = 0xffff941e8d3ffa31, right = 0x000000001000148e, wrong = 0x0000000030000c8e`，随后 `Core 0: ABORT`（L185-L186，instrCnt=74, cycleCnt=5,296）。
- `--no-diff`（`run/runs/vleff-stale-mtval2.bin-nodiff/emu.log` L1）：UART `C=0000000000000015 V=0000000040001238 G=0000000030000c8e L=0000000000000010`，`HIT BAD TRAP at pc = 0x800002d0`（L27923，instrCnt=801, cycleCnt=10,331）。
- 对照 `control-no-vleff.bin`（`vle8ff.v` 换 `nop`）：`G=000000001000148e L=0000000000000020`，`HIT GOOD TRAP at pc = 0x800002c4`（instrCnt=797, cycleCnt=10,219）。

## 定位要点

1. 关键换算：`0x30000c8e << 2 = 0xC0003238`，恰好等于旧 PTE（`VSL0[1] -> OLDG=0xC0003000`）加页内偏移 `0x238`；新 PTE（`NEWG=0x40005000`）下正确 faulting GPA 为 `0x40005238`，`>>2 = 0x1000148e`。看到 `mtval2` 对应旧映射即可直接怀疑 TLB 中保留了旧 GPA。
2. 触发组合：VS 模式 `vsatp`(Sv39) + `hgatp`(Sv39x4)；`vle8ff.v` 跨越可映射区与 G-stage fault 区（元素 0..15 合法、元素 16 起 fault），使非零元素 fault 走 `VMergeBuffer.scala:296-310` 的 `entry.fof && vstart =/= 0` 分支，只截断 `vl` 而不产生异常/redirect；随后 `sd` 改写 VS 级 PTE 并 `sfence.vma`，再 `ld` 同一 VA 触发 guest-page fault。
3. RTL 根因：`TLB.scala:69` 的 `flush_mmu` 不参与 `need_gpa`/`resp_gpa_refill`/`resp_gpa_gvpn` 状态清理（清理条件见 `TLB.scala:331-380`），`TLB.scala:410` 的 `Mux(p_hit, p_gvpn, resp_gpa_gvpn)` 在后续 `ld` 复用旧 `gvpn=0xC0003`。
4. 规范判据：Privileged v20260120 §15.5.2（第 176 页 / PDF 第 183 页）要求非隐式 VS-stage 访存的 guest-page fault 非零 `mtval2` 对应 `mtval` 中精确 VA 的 faulting GPA；§15.4.4（第 173 页 / PDF 第 180 页）要求 `mtval2` 为 0 或实际 faulting GPA>>2。`mtval2` 的 WARL 自由度不能解释写入旧映射地址。

## 可复用构造经验

- 用共享 `.S` 源分别生成缺陷程序与对照程序（`-DCONTROL_NO_VLEFF` 将 `vle8ff.v` 换成 `nop`），对照能证明缺陷依赖 fof 非零元素 fault 的残留状态。
- 自检程序同时打印 `mcause/mepc/mtval/mtval2/vl`，并区分 `x_new`（a0=0）、`x_old`（a0=1，匹配旧映射 `OLDX`）、`x_fail`（a0=2），使 `--no-diff` 也能独立判定。
- 原始附件只有 raw BIN 时，用原始 `.S` + `link.ld` + `build.sh` 重建 BIN 并逐字节比对，ELF/disasm 标 `reconstructed`。
- 构建命令差异（issue 为 `EMU_THREADS=8 EMU_TRACE=fst`，包内使用同 commit/config/cores 的 verified `EMU_THREADS=0` VCD 变体）不影响该缺陷的触发与结果一致性。
