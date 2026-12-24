# issue-6420 复现经验

- 核心缺陷：`MemTrigger.DcacheLineBitsEq()` 对 CBO 以 `(vaddr >> DCacheLineOffset) === (tdata2 >> DCacheLineOffset)`（`DCacheLineOffset=6`，64B 块）替代 `mcontrol6.match` 比较，而 `tiggerVaddrHit` Mux 在 CBO 时丢弃 `triggerHitVec`，使 GE/LT 及链式范围 watchpoint 失效；标量 store 走 `TriggerCmp` 保持正常。
- 配置推断：issue 未写 CONFIG/NUM_CORES，但 CBO 需要 `HasCMO=true`；`DefaultConfig` 的 `HasCMO=false` 会在首条 CBO 指令触发非法指令，必须选用 `KunminghuV2Config`（`DefaultConfig ++ WithCHI`）。先在共享 verified 索引核对 commit/config/cores/trace 与 `build.log` 中的 `HasCMO: true`、`--num-cores 1`、`SHA=e12436c7cb dirty=0`、rc=0，运行时再核对内嵌 commit marker。
- 程序策略：输入无 BIN，构造 pure-asm M-mode 自检程序比依赖 JTAG 的 `dmode=1/action=1` 更易自动化；用 `mcontrol6 dmode=0/action=0/M=1/STORE=1` 配 `mstatus.MIE=1` 让断点异常以 `mcause=3` 到达并由 CSR-only trap handler 记录探针命中。关键是用同一批触发配置加入标量 store 对照，排除 trigger 编程或更新延迟问题。
- 期望值选择：Debug Spec v1.0 §5.5.3 允许三种 compare-value 选项，程序按 option 1（整块 [B,B+64)）生成期望掩码 `0xF56E`；同时注明 b00-b05、b12、b14 的违反在三种选项下都成立，EQ 同块（b07）仅在 option 1 下要求命中，避免把合规的 EQ 行为误判为缺陷。
- 验证要点：16 探针掩码 0x0964 vs 0xF56E 具有特征性（b04 假阳性 + GE/LT 漏触发 + 链式 CBO 漏而标量对照命中）；波形目标 PC 选 b04 `0x800005e0` 可直接看到 `mcause=3/mepc=0x800005e0` 与 UART RESULT 对应；完整波形约 2.66 GB，分析后清理并以派生窗口交付。
- 工程约束：issue 输入目录与共享 EMU 目录只读；构造程序用相对路径命令运行并保持四件套重建逐字节一致；`build.sh` 若依赖环境默认工具链路径，在包内报告与 JSON 中使用包相对路径记录，避免把开发者路径带入交付文档。
