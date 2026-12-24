# issue-5721 复现要点

- 缺陷是 mcontrol6 写 chain 时缺少对下一个 trigger.dmode 的 forward check：`NewCSR.scala` 的 `canWriteDmode` 只看 `idx-1`，`Debug.scala` 的 `newTriggerChainIsLegal` 只看链长，未检查 `idx+1` 的 dmode。
- 复现必须使用 Debug Mode 先把 `trigger[1]` 配成 `dmode=1, action=1, EXECUTE=1, tdata2=&target_func`；再在 M-mode 写 `trigger[0].tdata1=0x6000000000000844`（dmode=0, chain=1）且 `tdata2=0xDEAD0000`，读回 bit11 仍为 1，随后调用 `target_func` 不再进入 Debug Mode。
- 通过 JTAG remote bitbang 驱动 Debug Mode 时，M-mode 等待循环分支放在 FTQ fetch block 首条（`li s11,0; wait_done: beqz s11,wait_done`，非 RVC），可避免 debug interrupt 后 `IfuUncacheUnit` 在 `WaitLastCommit` 卡死。
- RTL 87d03b2c 中 Debug Mode 内执行 `ebreak` 不会把 PC 重定向到 DebugEntry `0x38020800`（`trapTargetUpdate` 未包含 `hasExceptionInDmode`），因此 `debug_routine` 完成后直接跳转 `0x38020800` 回到 Debug ROM FLAGS 轮询，才能服务 driver 的 `resumereq` 并恢复 M-mode。
- 程序自检在 `target_func` 返回后打印 `RESULT: ... chain=0000000000000001 continued=0000000000000001 BUG_REPRODUCED`，随后在 `0x8000017c` 的 halt 指令处得到 `HIT GOOD TRAP`。
