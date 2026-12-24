# 复现经验 #7031

- 缺陷核心是 `PageTableCache.scala:829` 在 L0 hit 的 stage1 响应中使用实时 `l0cfs`，而非 `resp_res.l0.bitmapCheck.cfs` 锁存值；MBMC bitmap 检查（`mbmc.BME=1, CMODE=0`）下 `L2TLB.scala:881` 的 `cf_equal` 会把被拒绝的 sibling lane 5 标为有效，导致 L1 DTLB 命中并绕过 access fault。
- 三个程序分别覆盖 load 触发、store 触发和插入 fence 的对照；`repro_ld`/`repro_st` 需同时保留 `--no-diff` 与 `--diff` 两种运行，前者直接显示错误退出码，后者给出 REF/DUT 状态差异。
- 参考 NEMU 必须启用 `CONFIG_RV_MBMC=y`；本包 `ready-nemu.so` 由静态 EMU 在 difftest 退出时 `dlclose` 触发 `std::ios_base::Init::~Init()` 崩溃，已用相同对象以 `-Wl,-z,nodelete` 重链修复，provenance 记录于 `artifacts/references/provenance.json`。
- 波形一致性自动检查 C6 只比较 trap 入口快照；`repro_ld.bin-nemu` 的 difftest wrong `mstatus` 实际对应 mret 返回 S-mode 后的 cycle 6938，人工复核窗口波形 `run/wave/repro_ld.bin-nemu_window.vcd` 后修正为 `consistent`，详见 `report/wave_analysis.json`。
- 标准手册 v20260120 未定义 `mbmc`（0 页匹配）；本 issue 的规范判定为 `not_covered`，有效性来自 RTL 与 NEMU 共同实现的 access-fault 契约。
