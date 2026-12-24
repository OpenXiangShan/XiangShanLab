# #5721 带程序复现 · reproduced

核心bug:写 mcontrol6.chain 时只检查前一个 trigger 的 dmode 与链长，未检查下一个 trigger 的 dmode，使 M-mode 可写入 chain=1 并把 Debug Mode 配置的 trigger[1] 断点链在永不匹配的 trigger[0] 之后而失效。

原始 difftest 判定：`reproduced`（`selfcheck_good_trap`：`RESULT: ... BUG_REPRODUCED` 命中且随后 `HIT GOOD TRAP`）

RTL 提交 `87d03b2cc066980ce7133f4ccbe3030bdf0e6236` · Config `DefaultConfig`/`DefaultConfig` · EMU `matched` · `artifacts/emulator/emu-87d03b2cc066980ce7133f4ccbe3030bdf0e6236`
参考模型：selfcheck（`--no-diff` 程序内自检，未使用 difftest reference）

候选程序 1 个 · 实际运行 1 次
- `mcontrol6_chain_dmode.bin` 反汇编：`case/programs/disasm/mcontrol6_chain_dmode.disasm`

## 运行结果

- `mcontrol6_chain_dmode.bin`（raw，constructed:case/programs/src/mcontrol6_chain_dmode.s）× selfcheck → `good_trap`（退出码 0）
  - `run/runs/mcontrol6_chain_dmode.bin-selfcheck/emu.log` 第 5 行：`Core  0's Commit SHA is: 87d03b2cc0, dirty: 0`
  - 第 11 行：`RESULT: t1_tdata1=6800000000001044 t1_tdata2=0000000080000184 t0_tdata1=6000000000000844 t0_tdata2=00000000DEAD0000 chain=0000000000000001 continued=0000000000000001 BUG_REPRODUCED`
  - 第 34482 行：`Core 0: HIT GOOD TRAP at pc = 0x8000017c`
  - 第 34483 行：`Core-0 instrCnt = 13,908, cycleCnt = 35,898, IPC = 0.387431`
  - 运行由 `case/programs/src/jtag_driver.py` 通过 `--enable-jtag --remote-jtag-port 23334` 驱动，进入 Debug Mode、写 PROGBUF trampoline 并执行 `debug_routine`，随后写 resumereq 恢复 M-mode 执行。
  - 完整波形：`run/wave_full/mcontrol6_chain_dmode.bin-selfcheck.vcd`（6,490,096,832 bytes，SHA256 `dbabcc7b07cf56c65386ecce7c4ad36e329b68d83766890a7366219676993a5d`，`complete=true`）；分析后清理，交付关键窗口见 `run/wave/mcontrol6_chain_dmode_window.vcd`。

## AI 语义复核

- 结论：`matches_issue`（置信度 0.99）
- 是否为真实 RTL bug：`true`（依据：匹配 RTL commit 的 EMU 上程序实际运行触发，测试结果与 Issue 描述及 Debug Spec §5.7.12 的 `must` 要求直接对应；维护者评论 wissygh 于 2026-03-25 回复 "Thank you. I'll fix it."）
- Issue 期望：M-mode 写 trigger[0] tdata1=`0x6000000000000844`（type=Mcontrol6, dmode=0, chain=1, M=1, EXECUTE=1）且下一个 trigger[1].dmode=1 时，硬件必须将 chain 清零；读回应为 `0x6000000000000044`，trigger[1] 的 action=1 execute 断点仍应触发。
- 实际观察：读回 `t0_tdata1=0x6000000000000844`（chain 位 bit11 保持 1），`t1_tdata1=0x6800000000001044`（trigger[1] dmode=1/action=1/EXECUTE=1）、`t1_tdata2=0x0000000080000184`（`target_func`），执行 `target_func` 后 CPU 正常返回并继续执行（`continued=1`），最后执行 halt 自检指令报 `HIT GOOD TRAP`。
- 理由：程序分别验证了 trigger[1] 已正确配置为 dmode=1 的 execute 断点、trigger[0] 写入 chain=1 且硬件未清零、以及由此导致 `target_func` 处断点未触发；三项与 issue 的漏洞场景一一对应。
- 替代解释：若 trigger[1] 配置失败或写入未生效，也会出现 `continued=1`；但 RESULT 同时回读 `t1_tdata1=0x6800000000001044` 与 `t1_tdata2=0x80000184`，且程序在 Debug Mode 写出并确认了 trigger[1]，排除了配置失败。若硬件实现了正确的 forward dmode 检查，`t0_tdata1` 的 chain 应为 0，程序会打印 `OK` 而不是 `BUG_REPRODUCED`。
  - 证据：`run/runs/mcontrol6_chain_dmode.bin-selfcheck/emu.log:11`；`case/programs/src/mcontrol6_chain_dmode.s`；`report/spec_analysis_report.md`

## RTL 分析

- 缺陷位置（RTL 提交 `87d03b2cc066980ce7133f4ccbe3030bdf0e6236`）：
  - `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala:1211-1218`：遍历 trigger 时 `tdata1Pre` 取 `idx-1`（或自身）；`canWriteDmode` 仅在前一个 trigger 的 `CHAIN` 为 1 时检查其 `DMODE/TYPE`，否则为 `debugMode`；`m.chainable := debugMod.io.out.newTriggerChainIsLegal`。没有任何位置读取 `idx+1` trigger 的 `DMODE`。
  - `src/main/scala/xiangshan/backend/fu/NewCSR/Debug.scala:80-83`：`newTriggerChainVec = tselect1H.zip(chainVec).map{case(a,b)=>a|b}`，随后 `TriggerUtil.TriggerCheckChainLegal(newTriggerChainVec, TriggerChainMaxLength)`；该检查只限制链长（`TriggerChainMaxLength=2`），不检查下一个 trigger 的 `dmode`。
  - `src/main/scala/xiangshan/backend/fu/NewCSR/DebugLevel.scala:134-148,172-184`：`writeTdata1` 调 `writeData(dmode, chainable)`，其中 `res.CHAIN := this.CHAIN.asBool && chainable`；由于 `chainable` 仅来自链长检查而为 `true.B`，`chain=1` 被保留。
- 触发条件（合取式）：
  - `trigger[1].dmode=1`（只能在 Debug Mode 写入）且 `trigger[1].type=Mcontrol6`；
  - M-mode 向 `trigger[0].tdata1` 写入 `type=Mcontrol6, dmode=0, chain=1`（写值 `0x6000000000000844`）；
  - `trigger[0].tdata2` 与后续执行地址不匹配（本程序为 `0xDEAD0000`），使被链的 `trigger[1]` 无法单独触发。
- 最小复现程序：`case/programs/src/mcontrol6_chain_dmode.s`（含 `link.ld`、`build.sh`、`jtag_driver.py`）。程序先打印 `BOOT`/`READY` 并在 FTQ 块首的 `wait_done` 分支等待；JTAG driver 置 `dmcontrol.dmactive=1`、写 PROGBUF、`haltreq=1` 进入 Debug Mode（`dmstatus=0x000303a2`），执行 `debug_routine`（写 `tselect=1`、`tdata2=&target_func`、`tdata1=0x6800000000001044`，保存回读，置 `done_flag`、释放 `s11=1`，打印 `D`，再跳回 Debug ROM 入口 `0x38020800` 使 ROM FLAGS 轮询可服务 driver 的 `resumereq`）。driver 清 `haltreq` 后写 `resumereq=1` 恢复 M-mode；M-mode 读 trigger[1]、写 trigger[0] 并回读，检查 bit11 后调用 `target_func` 并打印 `RESULT`。
  - 注：RTL 87d03b2c 中 `NewCSR.scala:1196` 的 `entryDebugMode := hasDebugTrap && !debugMode` 与 `NewCSR.scala:1134` 的 `trapTargetUpdate` 不含 `TrapEntryDEvent.hasExceptionInDmode`，Debug Mode 内执行 `ebreak` 不会重定向到 DebugEntry `0x38020800`；因此程序从 `debug_routine` 直接跳回 `0x38020800`，确保 ROM FLAGS 轮询重新进入以服务 `resumereq`。
- 编译/链接命令（`case/programs/src/build.sh` 内）：
  `riscv64-unknown-elf-gcc -march=rv64imafdc_zicsr_zifencei -mabi=lp64d -nostdlib -nostartfiles -static -Wl,--build-id=none -Wl,--no-relax -Wl,-T,link.ld -o <out>/mcontrol6_chain_dmode.elf mcontrol6_chain_dmode.s`，随后 `objcopy -O binary` 生成 `.bin`，`objdump -d -M no-aliases` 生成 `.disasm`。
- 回编译验证：在隔离临时目录重跑 `case/programs/src/build.sh`，生成的 `mcontrol6_chain_dmode.bin` 与保留文件逐字节一致（SHA256 同为 `b8945ef7c1c43e5af6f104bfeb43c8b609f4c0c1f417144152b0c06cb9e6ecb7`）；ELF 指令/数据与 disasm 指令文本一致，ELF 符号表临时对象名会使 ELF 文件哈希随构建变化；保留 disasm 首行已规范化为 `mcontrol6_chain_dmode.elf: file format elf64-littleriscv`。

## 结论

`reproduced`。匹配 RTL commit/DefaultConfig/1-core 的 trace-enabled EMU 上，最小自检程序复现 issue-5721 描述的缺失 forward dmode 检查缺陷，且波形一致性判定为 `consistent`（见 `report/wave_analysis_report.md`）。RISC-V Debug Spec v1.0 §5.7.12 明确要求该场景下清零 chain，判定 `is_rtl_bug=true`，交付目录 `2026_issue_deliver/kmhv3/issue-5721`。

产物目录 `2026_issue_deliver/kmhv3/issue-5721` · [result.json](../run/result.json)
