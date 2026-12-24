# #6795 带程序复现 · reproduced

核心bug:menvcfg.DTE=0 后 RTL 隐藏的原始 mstatus.reg_SDT 仍保持 1，后续 csrsi sstatus,2 的别名写入被 writeSstatusSDT 回退选中的原始 reg.SDT 误置 writeSDT，强制清除同一次写入请求的 sstatus.SIE，导致可见 SDT=0 时显式请求的 SIE 无法置 1。

原始 difftest 判定：`reproduced`（constructed selfcheck reached bug_triggered marker 0x80000200 with visible SDT=0 and SIE=0）

RTL 提交 `1fd6f257469ba99a00004595c92a3e5d482e9619` · Config 要求 `KunminghuV2Config`（issue 未给出精确值，按同 commit 运行证据推断）/ observed `KunminghuV2Config` · EMU `matched` · `artifacts/emulator/emu-1fd6f257469ba99a00004595c92a3e5d482e9619-KunminghuV2Config`（SHA256 `8a1e9e10d79aa45270c852d5d6f9777ac1b9f83169599edd07fda40d634b19e0`，1 core，trace-enabled）
参考模型：selfcheck（`--no-diff`；issue 原报告使用 NEMU `112f2fd1e68d1c8978f964f6a2846104dcd928e8`，但 NEMU 同样保留 mstatus.SDT 并在 DTE=0 时清 SIE，difftest 可能漏检）

候选程序 1 个 · 实际运行 1 次
- `case/programs/bin/dte-sdt-sie.bin`（同 stem 四件套：`case/programs/elf/dte-sdt-sie.elf`、`case/programs/disasm/dte-sdt-sie.disasm`、`case/programs/src/dte-sdt-sie.s`）反汇编：`case/programs/disasm/dte-sdt-sie.disasm`

## 触发条件合取式

(KunminghuV2Config（1 core）)
∧ (执行 csrw menvcfg,t0 置 menvcfg.DTE=1)
∧ (执行 csrw sstatus,t0 置 sstatus.SDT=1（t0=1<<24）)
∧ (执行 csrw menvcfg,t0 关闭 menvcfg.DTE=0)
∧ (可见 sstatus.SDT 读为 0)
∧ (隐藏 mstatus.reg_SDT 保持为 1)
∧ (执行 csrsi sstatus,2 显式请求 sstatus.SIE=1)
∧ (writeSstatusSDT 在 DTE=0 时回退选择 mstatus.reg.SDT)
∧ (writeSDT 因隐藏 reg.SDT=1 被误置为 1)
∧ (writeSDT=1 触发 reg.SIE := false.B)

完整规则：
(KunminghuV2Config（1 core）) ∧ (执行 csrw menvcfg,t0 置 menvcfg.DTE=1) ∧ (执行 csrw sstatus,t0 置 sstatus.SDT=1（t0=1<<24）) ∧ (执行 csrw menvcfg,t0 关闭 menvcfg.DTE=0) ∧ (可见 sstatus.SDT 读为 0) ∧ (隐藏 mstatus.reg_SDT 保持为 1) ∧ (执行 csrsi sstatus,2 显式请求 sstatus.SIE=1) ∧ (writeSstatusSDT 在 DTE=0 时回退选择 mstatus.reg.SDT) ∧ (writeSDT 因隐藏 reg.SDT=1 被误置为 1) ∧ (writeSDT=1 触发 reg.SIE := false.B) ⇒ sstatus.SDT=0 时 csrsi sstatus,2 必须使 sstatus.SIE=1，读回 (sstatus & ((1<<24)|2)) == 2（到达 spec_passed@0x80000100）

## 运行结果

- `dte-sdt-sie.bin`（bin，constructed from issue #6795 attachments/source/program-01.S trigger excerpt and issue expected/observed self-check）× selfcheck → `good_trap`（退出码 0）
  - `run/runs/dte-sdt-sie-selfcheck/emu.log`：`Core 0: HIT GOOD TRAP at pc = 0x80000200`
  - instrCnt=55，cycleCnt=4,376；目标 PC `0x80000200` 是 `bug_triggered` 独立 marker（`.insn 4, 0x006b`），不是 `spec_passed@0x80000100` 或 `unexpected_trap@0x80000300`
  - 无 difftest 寄存器比对（`--no-diff`）；程序直接读取架构可见 CSR 并分支判定：执行 `csrsi sstatus,2` 后 `(sstatus & ((1<<24)|2)) == 0`，而非规范期望的 `2`

执行命令（包内相对路径）：

```bash
artifacts/emulator/emu-1fd6f257469ba99a00004595c92a3e5d482e9619-KunminghuV2Config \
  -i case/programs/bin/dte-sdt-sie.bin --no-diff --ram-size=256MB \
  -I 100000 -C 60000 --dump-wave-full \
  --wave-path=run/wave_full/dte-sdt-sie-selfcheck.vcd
```

## AI 语义复核

- 结论：`matches_issue`（置信度 high）
- 是否为真实 RTL bug：`true`（依据：匹配 RTL commit/config/core 的 RTL EMU 实际运行程序触发真实运行时缺陷，导致架构可见 CSR 行为违背规范；非构建/配置/预期行为问题）
- Issue 期望：先置 `menvcfg.DTE=1`、`henvcfg.DTE=1`，写入 `sstatus.SDT=1`、`vsstatus.SDT=1`，再关闭 `menvcfg.DTE=0`；此时可见 SDT 应为 0，随后 `csrsi sstatus,2` 应能将 `sstatus.SIE` 置 1，程序应到达 `spec_passed@0x80000100`。
- 实际观察：关闭 DTE 后可见 `sstatus.SDT=0`、`vsstatus.SDT=0`、`henvcfg.DTE=0`，但波形显示隐藏 `mstatus.reg_SDT=1`、`vsstatus.reg_SDT=1`；`csrsi sstatus,2` 时 `wAliasSstatus_wen=1`、`wAliasSstatus_wdata=0x200000002`、`w_wen=0`，写后 `reg_SIE` 与可见 `sstatus.SIE` 仍为 0，最终到达 `bug_triggered@0x80000200`。
- 理由：运行结果复现 issue 标题所述“sstatus.SIE cannot be set after menvcfg.DTE is disabled”，波形直接观测到 issue 描述的隐藏 raw `reg_SDT=1`、可见 `SDT=0` 以及 alias 写数据 `0x200000002`；RTL `MachineLevel.scala:578-593` 的 `writeSstatusSDT` 在 DTE=0 时回退到 `reg.SDT`，使 `writeSDT` 误置并执行 `reg.SIE := false.B`，与最新正式版 RISC-V Privileged Architecture v20260120 §3.1、§12.1.1.5、§2.4 冲突（详见 `report/spec_analysis_report.md`），故判定为程序可复现的真实运行时 RTL 规范违背。
- 替代解释：构造程序错误或未真正触发序列——否；反汇编与波形证明按 issue 触发序列执行并提交 `csrsi sstatus,2`，且路径无 trap、未走 `0x80000300`。
- 替代解释：构造程序发生 trap 或其他路径导致未置 SIE——否；trap handler 将所有 trap 导向 `unexpected_trap@0x80000300`，本次终止于 `bug_triggered@0x80000200`，波形控制流显示 `0x800000bc beq` 未跳转、`0x800000c0 beqz` 跳转到 bug 标记。
- 替代解释：NEMU 参考模型是否支持不同结论——原报告 NEMU 同样保留 SDT 并清 SIE，因此无法用 difftest 区分；本包使用 `--no-diff` 自检程序直接检查架构可见 CSR readback，未使用 NEMU/Spike 作为判据。

## 结论

`reproduced`：`reproduced=true`、`program_reproduced=true`、`is_rtl_bug=true`、`deliver=true`。程序在匹配的 RTL EMU 上实际运行到独立 bug 标记 `0x80000200`，波形一致性判定 `consistent`（high），规范判定 `violation`（high）。原 issue ELF 未提供、CONFIG 为推断、未运行修复版属于已知限制，不影响运行时 RTL 缺陷判定。

产物目录 `workplace/issue-6795` · [result.json](../run/result.json) · [version.json](../run/version.json) · [wave analysis](../report/wave_analysis_report.md) · [spec analysis](../report/spec_analysis_report.md)

## RTL 分析与最小复现

- RTL 源码：XiangShan commit `1fd6f257469ba99a00004595c92a3e5d482e9619`，`src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala:578-593`：

```scala
writeMstatusSDT := w.wdataFields.SDT.asBool
writeSstatusSDT := Mux(this.menvcfg.DTE.asBool, wAliasSstatus.wdataFields.SDT.asBool, reg.SDT.asBool)
writeSDT        := Mux(w.wen, writeMstatusSDT, wAliasSstatus.wen && writeSstatusSDT)
when (!this.menvcfg.DTE.asBool && wAliasSstatus.wen) { reg.SDT := reg.SDT }
when (writeSDT) { reg.SIE := false.B }
sstatus.SDT := regOut.SDT && menvcfg.DTE
```

- 触发条件（合取）：① 先置 `menvcfg.DTE=1` 并通过 sstatus alias 将隐藏 `reg.SDT` 置 1；② 关闭 `menvcfg.DTE=0`，使可见 `sstatus.SDT` 被 `&& menvcfg.DTE` 屏蔽为 0，但 `reg.SDT` 保留 1；③ 在 DTE=0 时执行 sstatus alias 写（如 `csrsi sstatus,2`），`writeSstatusSDT` 回退选到 `reg.SDT=1`，触发 `writeSDT=1` 并执行 `reg.SIE := false.B`，覆盖同一次写入的 SIE=1。
- 候选修复（issue 附件 `case/attachments/issue-6795/source/program-03.txt`，本次未在修复版 RTL 上执行）：`writeSstatusSDT := this.menvcfg.DTE.asBool && wAliasSstatus.wdataFields.SDT.asBool`。
- 生成源码：`case/programs/src/dte-sdt-sie.s`（链接脚本 `case/programs/src/link.ld`，编译脚本 `case/programs/src/build.sh`）。
- 编译命令（工具链由 `RISCV64_UNKNOWN_ELF_TOOLCHAIN` 指向 riscv64-unknown-elf bin 目录）：
  `RISCV64_UNKNOWN_ELF_TOOLCHAIN=<riscv-toolchain>/bin case/programs/src/build.sh <output-dir>`
  使用 `rv64im_zicsr_zifencei` / `lp64`；在干净输出目录重建后 BIN 与 ELF 均与包内副本逐字节一致（`cmp -s` 为 true）。原始 issue ELF 未提供，包内 ELF 明确标记为 reconstructed；重建 BIN SHA256 `53facfce9325353613b8fe47423a7dfbe0656da6fbbd5ffa4b200f662668970c`，ELF SHA256 `cf6aaa8640b9952e1835fc552cc3c9148a646de2666474967d732edd5d820826`，反汇编 SHA256 `09cf01020343171f27621de6c68e47e451c0287e3355c5cafcc92f908cffa447`，源码 SHA256 `2f498a21d8320fceca24c4b48e8765d1d83160424bf0b8a6fde3b27547161603`。
- 程序路径：`case/programs/src/dte-sdt-sie.s` 先冷启动设置 mstatus/mie/pmp/mtvec，再依次执行 `0x80000030 csrw menvcfg,t0`（DTE=1）、`0x80000034 csrw henvcfg,t0`（DTE=1）、`0x8000003c csrw sstatus,t0`（SDT=1）、`0x80000040 csrw vsstatus,t0`（SDT=1）、`0x80000048 csrw menvcfg,t0`（DTE=0），检查可见 SDT/henvcfg.DTE 为 0 后执行 `0x80000080 csrw menvcfg,t0` 与 `0x80000084 csrsi sstatus,2`，读取 `0x80000088 csrr s3,sstatus`；`t5=(sstatus & ((1<<24)|2))` 为 2 去 `spec_passed@0x80000100`，为 0 去 `bug_triggered@0x80000200`，其他或 trap 去 `unexpected_trap@0x80000300`。
- 验证结果：本次运行到达 `bug_triggered@0x80000200`（HIT GOOD TRAP，rc=0，instrCnt=55，cycleCnt=4,376），波形已在 `run/wave/` 保存关键窗口并见 `report/wave_analysis_report.md`。
