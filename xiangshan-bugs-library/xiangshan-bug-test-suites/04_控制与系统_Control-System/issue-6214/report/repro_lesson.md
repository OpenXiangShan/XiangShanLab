# #6214 复现经验

- **缺陷模式**：页表/TLB 地址转换与指针掩码（PMM）在访存主路径已生效，但调试地址触发器（MemTrigger/TriggerCmp）仍在比较阶段的原始虚拟地址 `s1_vaddr`/`s1_in.vaddr` 上做匹配；PMLEN16 的标签位 49:48 落在 `VAddrBits=50` 内时，本应匹配 `tdata2` 的 load 漏触发。
- **最小复现要点**：M-mode 通过 `mseccfg.PMM=0b11` 启用 PMLEN16，`mstatus.MIE=1`/`mie=0` 与 allow-all PMP 保证 M-mode breakpoint 可投递；slot 0 写入 mcontrol6 `tdata1=0x6000000000000041`（type=6、M=1、load=1、match=EQ）并回读确认；等待 16 次循环稳定后执行带标签 load `a0=&cell|0x0003000000000000`。主程序以 `bug_triggered` 标记漏触发，PMM=0 未加标签对照组验证触发器链路本身正常。
- **判定方法**：对照组的同一触发器能命中并产生 `mcause=3, mepc=load_pc`；主程序 load 实际读值正确且无异常。波形深度追踪 `loadTrigger.tdataVec_io_fromLoadStore_vaddr`（原始带标签地址）与 `io_tlb_resp_bits_fullva`/`tdata2`（掩码后地址）的差异即可直接定位根因。
- **RTL 证据**：`LoadUnit.scala:1137` 与 `StoreUnit.scala:347` 传给触发器的地址未使用已计算的 `s1_out.fullva`/`s1_fullva`；上游修复 `130149fc5f9547e735e8f1b647790d9409ff7e88` 正好修改这两处。规范依据为 RISC-V Privileged v20260120 §18.2.6：调试地址触发器匹配时也应应用指针掩码。
- **产物约束**：完整波形在 `run/wave_full/` 分析完毕后清理并保留路径/字节数/SHA256/清理元数据；交付仅含 `run/wave/` 派生窗口与报告，四件套程序须经 `src/build.sh` 重建逐字节核对。
