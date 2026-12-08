# 波形

本案例未随套件保存原始 VCD（体积过大），判定由 NEMU difftest 完成。
如需重新采集，在缺陷版 emu 命令后追加 `--dump-wave --wave-path=/tmp/<name>.vcd -b <起始周期> -e <结束周期>`（需 `--no-diff`，否则 difftest 分叉会中止运行）；程序总周期 8,696，跨行取指在 `ABORT` 前数拍。关键信号与示例命令见 `bug说明.md` 的“波形（可选）”一节。
