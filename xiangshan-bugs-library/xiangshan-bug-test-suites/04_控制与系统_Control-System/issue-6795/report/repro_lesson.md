# #6795 复现经验

- 关键机制：`MachineLevel.scala:578-593` 在 `menvcfg.DTE=0` 时仍可能保留隐藏的 `reg.SDT=1`；虽然 `sstatus.SDT := regOut.SDT && menvcfg.DTE` 让可见读值为 0，但 `writeSstatusSDT` 在 DTE=0 的 alias 写分支回退选择 `reg.SDT`，使 `writeSDT` 误置并清 `reg.SIE`。
- 观测要点：`csrsi sstatus,2` 的别名写数据在波形中为 `wAliasSstatus_wdata=0x200000002`（同时携带隐藏 SDT bit24 与请求 SIE bit1），且 `w_wen=0`、`wAliasSstatus_wen=1`；写后 `reg_SIE` 保持 0，这是一眼区分“隐藏状态参与清除”的关键证据。
- 程序构造：用独立 marker PC 区分 `spec_passed`、`bug_triggered`、`unexpected_trap`，并用 `--no-diff` 自检直接读取架构可见 CSR；原报告 NEMU 与 RTL 同错，difftest 不适合作为判据。
- 波形定位：先取完整波形，再按 CSR/ROB commit PC 窗口派生关键窗口；本次核心事件落在源波形 cycles `4250..4431`，窗口 VCD 时间戳是重新基准化的，核对应以 `run/wave/text/dte-sdt-sie_events.txt` 的绝对 cycle/time 为准。
- 配置推断：issue Environment 未给精确 CONFIG，需按同 commit 可执行性证据选择 `KunminghuV2Config`/1 core；该选择作为 inferred 记录在 `run/version.json` 与 `case/issue.json`，而非当作 issue 显式配置。
