# #6182 复现经验

- 缺少原始程序时，先按静态分析定位的时序窗口构造最小 selfcheck：`csrsi mstatus,8` 后立刻 `csrci mstatus,8`，并以足够多的 interrupt-safe 指令覆盖 `DelayN(5)` 与 CSR 串行化延迟；trap handler 读取 trap 入口 `mstatus`，用 `MPIE=0` 直接证明 trap 前 MIE 已为 0。
- XiangShan 在 EXT_SSTC 下 `menvcfg.STCE` 复位为 1，`MipModule` 会把 `mip.STIP` 变为平台只读；软件注入 STIP 前需 `csrw menvcfg,zero`，否则 `csrw mip,0x20` 被忽略、无法触发 pending。
- 波形验证使用精确匹配 commit/config/cores 的 trace-enabled EMU 采集完整 VCD，`wave_analyze.py` 的 C1-C7 全通过（`consistent`/`high`）后再清理完整波形；交付包只保留派生 `run/wave/` 与报告。
- 规范判定先经 `/xs-riscv-manual` 核验 v20260120 正式版：§3.1.6.1（手册第 32 页 / PDF 第 39 页）确立 xIE=0 全局禁用及 trap 入口 xPIE=old xIE，§15.6.2（手册第 181 页 / PDF 第 188 页）确认 M-mode trap 入口 CSR 写入。
