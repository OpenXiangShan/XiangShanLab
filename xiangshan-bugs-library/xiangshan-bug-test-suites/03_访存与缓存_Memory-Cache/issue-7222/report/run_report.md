# #7222 带程序复现 · reproduced

核心bug:LoadMisalignBuffer 和 StoreMisalignBuffer 在处理 misaligned split 访问时未保存 resp.uop.trigger（标量写回沿用陈旧 req.uop，向量写回硬编码 TriggerAction.None），使 action=0 Sdtrig breakpoint trigger 命中时 ROB 将 EX_BP+None 误判为 isPcBkpt，TrapEntry 选择 tvalFillPc 把 trapPC 写入 mtval/stval 而不是故障内存虚拟地址，同时 action=1 DebugMode trigger 被静默丢弃。

原始 issue 判定：`reproduced`（issue 提供两个 `--no-diff` 独立自检最小程序；本包在精确匹配的 v2 整机 RTL EMU 上运行，输出终端 PC、指令数和周期数与 issue 报告完全一致）。

RTL 提交 `7a1bbc60873e61307c0c8cbe7c7242392f9c07bb` · Config `DefaultConfig`/`DefaultConfig` · EMU `matched` · `artifacts/emulator/emu-7a1bbc60873e61307c0c8cbe7c7242392f9c07bb`
参考模型：selfcheck（`--no-diff`；issue 自身即以独立自检方式复现，未使用外部 Spike/NEMU 参考库）

候选程序 2 个 · 实际运行 2 次
- `repro_ld_cross16b_eq.bin` 反汇编：`case/programs/disasm/repro_ld_cross16b_eq.disasm`（触发指令 `ld t0,0(a5)` @ `0x80000070`，a5=0x8000100c，第二次 split 访问命中 0x80001010）
- `repro_vst_cross16b_eq.bin` 反汇编：`case/programs/disasm/repro_vst_cross16b_eq.disasm`（触发指令 `vsse64.v v24,(a5),x0` @ `0x80000084`，a5=0x8000100c，第二次 split 写命中 0x80001010）

## 运行结果

- `repro_ld_cross16b_eq.bin`（built，来自 issue 附件 `program-02.S`）× selfcheck（`--no-diff`）→ `good_trap`（退出码 0，49.087s；`selfcheck.matches_expected=true`）
  - 提交校验：`run/runs/repro_ld_cross16b_eq-selfcheck/emu.log` L29841 `Core  0's Commit SHA is: 7a1bbc6087, dirty: 0`
  - 结束：L29844 `Core 0: HIT GOOD TRAP at pc = 0x800000c0`（`bug_mtval_is_pc` 分支，a0=1 后执行 `.word 0x0000006b`）；L29845 `Core-0 instrCnt = 49, cycleCnt = 8,551, IPC = 0.005730`
  - 分支依据：trap handler 先检查 `mcause==3` 且 `mepc==test_insn(0x80000070)`，再比较 mtval：等于 `target_buf+0x10=0x80001010` 应走 `pass_trap`（a0=0，终端 PC 0x800000d0），等于 mepc 走 `bug_mtval_is_pc`（a0=1，终端 PC 0x800000c0）。实际终端 PC 为 0x800000c0，说明 mtval 等于 trapPC 0x80000070 而非 0x80001010。
  - 期望对照（修复后）：trap `mcause=3`、`mepc=0x80000070`、`mtval=0x80001010`，终端 `HIT GOOD TRAP at pc = 0x800000d0`。
- `repro_vst_cross16b_eq.bin`（built，来自 issue 附件 `program-03.S`）× selfcheck（`--no-diff`）→ `good_trap`（退出码 0，60.845s；`selfcheck.matches_expected=true`）
  - 提交校验：`run/runs/repro_vst_cross16b_eq-selfcheck/emu.log` L29841 `Core  0's Commit SHA is: 7a1bbc6087, dirty: 0`
  - 结束：L29844 `Core 0: HIT GOOD TRAP at pc = 0x800000d4`（`bug_mtval_is_pc` 分支，a0=1 后执行 `.word 0x0000006b`）；L29845 `Core-0 instrCnt = 54, cycleCnt = 8,554, IPC = 0.006313`
  - 分支依据：trap handler 检查 `mcause==3` 且 `mepc==test_insn(0x80000084)`；若 mtval 等于 0x80001010 应走 `pass_trap`（a0=0，终端 PC 0x800000e4）。实际终端 PC 为 0x800000d4（`bug_mtval_is_pc`，a0=1），说明 mtval 等于 trapPC 0x80000084 而非 0x80001010。
  - 期望对照（修复后）：trap `mcause=3`、`mepc=0x80000084`、`mtval=0x80001010`，终端 `HIT GOOD TRAP at pc = 0x800000e4`。

说明：两个程序以 `.word 0x0000006b` 自检退出，emu 统一打印 `HIT GOOD TRAP`，不根据 a0 区分对错；因此判定必须读取终端 PC（bug 分支 vs pass 分支），并已由波形 CSR 快照核对 trap 时的 `mcause=3`、`mepc=0x80000070`/`0x80000084` 与 `mtval` 等于 trapPC。波形证据见 `report/wave_analysis_report.md` 与 `run/wave/text/`。

## RTL 分析与最小复现

- 触发条件（合取式，针对标量程序；向量程序将 load trigger 替换为 store trigger 与 `vsse64.v`）：
  1. 运行在 `kunminghu-v2@7a1bbc60873e61307c0c8cbe7c7242392f9c07bb`，`DefaultConfig`，`NUM_CORES=1`。
  2. M-mode 打开全部 PMP，清 `medeleg`，`mtvec` 指向 trap handler，清 `mie`/`sie`，`tselect=0`。
  3. 写 `mcontrol6`：`tdata1=0x6000000000000059`（type=6, dmode=1, match=EQ, M/S/U=1, load=1, action=0）且 `tdata2=target_buf+0x10=0x80001010`；向量程序写 `tdata1=0x600000000000005a`（store=1）。
  4. 置 `mstatus.MIE/SIE` 后，以 `a5=target_buf+0x0c=0x8000100c` 执行跨 16B 访问：标量 `ld t0,0(a5)` @ `0x80000070` 或向量 `vsse64.v v24,(a5),x0` @ `0x80000084`，第二次 split 访问目标 `0x80001010` 命中 trigger。
- RTL 机制（`7a1bbc60873e61307c0c8cbe7c7242392f9c07bb`）：
  - `src/main/scala/xiangshan/mem/lsqueue/LoadMisalignBuffer.scala:192-193,214-232` 用 `TriggerAction.isDmode(io.splitLoadResp.bits.uop.trigger)` 计算 `hasException`，进入 `s_wb` 时没有把 `resp.uop.trigger` 保存到 `req.uop.trigger`；标量写回 `io.writeBack.bits.uop := req.uop`（:562）携带陈旧 trigger（`None`），向量写回 `io.vecWriteBack.bits.trigger := TriggerAction.None`（:595）直接硬编码。
  - `src/main/scala/xiangshan/mem/lsqueue/StoreMisalignBuffer.scala:219-220,264-273` 同样只检查不保存 `resp.uop.trigger`；标量写回 `io.writeBack.bits.uop := req.uop`（:599），向量写回 `wb.bits.trigger := TriggerAction.None`（:621）。标量 `sd` 因 `StoreUnit.scala:437` 在 `s1_out.uop.trigger` 赋值前入队、`uop.trigger` 恰好为 `0.U`（`BreakpointExp`），掩盖了 scalar `sd` 的 mtval 错误，但 `StoreMisalignBuffer` 仍以同一方式丢弃 trigger。
  - `src/main/scala/xiangshan/backend/rob/Rob.scala:660-666` 将 `isPcBkpt` 设为 `exceptionVec(EX_BP) && (isEnqExcp || trigger === TriggerAction.None)`；trigger 丢失为 `None` 后 `isPcBkpt=true`。经 `src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala:136` 传给 TrapEntry，`TrapEntryMEvent.scala:73-100` 中 `isBpExcp && in.isFetchBkpt` 使 `tvalFillPc=true`、`tvalFillMemVaddr=isMemBkpt=false`，`tval` 选择 `trapPC` 写入 mtval（HSEvent/VSEvent 对 stval/vstval 同构）。
  - 对 `action=1` DebugMode trigger：`DebugMode` 不置 `exceptionVec(breakPoint)`，而 `hasException` 仅令 buffer 跳过写回；由于 `trigger` 未保存，ROB 既看不到异常也看不到 `TriggerAction.DebugMode`，split 访问成为静默 NOP。
- 生成源码与重建：两个 `.s` 与 issue 附件 `case/attachments/issue-7222/source/program-02.S`、`program-03.S` 逐字节相同（SHA256 分别 `3d2272022a44d13dd4052e590d55b0af62571d4271419fecdff1147284c6fda6`、`7b8b730a3cfd15768550b885bed73ae4b9c6ce3f19f6ee20dd8de73e634b6306`），linker script `case/programs/src/link.ld` 与附件 `program-01.txt` 相同。编译命令为 `case/programs/src/build.sh <output-dir>`（`riscv64-unknown-elf-gcc -nostdlib -nostartfiles -static -fno-pic -march=rv64gcvh_zfh_zvfh_zba_zbb_zbc_zbs -mabi=lp64d -Wl,-T,link.ld -Wl,-e,_start`）。重建后两个 BIN 与包内 BIN 逐字节一致；重建 ELF 仅 STT_FILE 临时对象名不同（代码/数据/符号地址一致），disasm 仅 objdump 输入文件路径头不同。
- 原始 issue 仅提供汇编源码与 linker script，没有原始 ELF/BIN；包内 ELF 均按 `elf_kind=reconstructed` 记录在 `case/programs/programs.json`。

## AI 语义复核

- 结论：`matches_issue`（置信度 high）
- 是否为真实 RTL bug：`true`（依据：精确匹配 RTL commit/config/cores 的 EMU 上运行程序触发真实运行时架构状态错误；终端 PC 命中 `bug_mtval_is_pc` 分支，波形 CSR 快照显示 `mcause=3` 且 mtval 等于 trapPC；源码定位到 `uop.trigger` 未保存与 ROB/TrapEntry 错误选择链路）
- Issue 期望：split 访问命中 action=0 数据地址 trigger 时保留 `uop.trigger`，ROB `isPcBkpt=false`，mtval/stval/vstval 收到故障内存虚拟地址 0x80001010；action=1 DebugMode trigger 不被丢弃。
- 实际观察：两个程序均在 trap 后比较 mtval 与 0x80001010 失败并落入 `tval==mepc` 分支；标量运行 49 指令/8551 周期、终端 0x800000c0，向量运行 54 指令/8554 周期、终端 0x800000d4，均与 issue 报告逐项一致。
- 理由：运行结果与 issue 报告签名、RTL 源码机制、RISC-V 特权规范对 breakpoint 异常 mtval 的要求三者一致（规范分析见 `report/spec_analysis_report.md`）。这是运行时 CSR 值错误和 DebugMode 行为错误，并非参考模型配置/程序错误。
- 替代解释：`HIT GOOD TRAP` 字样是否表示成功？——否，程序用 `.word 0x0000006b` 自检退出不依赖 a0，且 trap handler 仅在 mtval 等于 trapPC 时跳到 `bug_mtval_is_pc`（a0=1），修复后应落在 `pass_trap`（终端 PC 0x800000d0/0x800000e4）。
  - 证据：`case/programs/disasm/repro_ld_cross16b_eq.disasm` L57-64，`case/programs/disasm/repro_vst_cross16b_eq.disasm` L62-69，运行日志 `run/runs/*/emu.log` L29844-29845，波形分析 `report/wave_analysis.json`。

## 结论

`reproduced`：两个 issue 最小复现程序在精确匹配 v2 EMU 上复现同一 mtval 写 trapPC 缺陷，RTL 源码机制与规范要求一致，`is_rtl_bug=true`，`deliver=true`。限制：DebugMode action=1 未在运行时测试；v3 对比分支未在本包运行；ELF 为 reconstructed（仅有 .S 附件）。

产物目录 `workplace/issue-7222`（交付副本 `deliver/issue-7222`） · [result.json](../run/result.json) · [规范分析](spec_analysis_report.md) · [波形分析](wave_analysis_report.md)
