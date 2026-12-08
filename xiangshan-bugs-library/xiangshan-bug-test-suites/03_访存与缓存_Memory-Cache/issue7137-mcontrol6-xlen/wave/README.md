# 波形

本案例未随套件保存原始 VCD（体积过大），只保留解析后的摘要。
工作流记录的采集窗口为 `0:50000`。

## 波形交叉验证结果

- status: **CONFIRMED**
- reason: baseline 0 次命中，fixed 1 次；tdata2 bug=0x4000000000000 fixed=0x4000000000000
- dump window: `[0, 50000]`；关注窗口: `[8564, 8614]`
- bug: armed=True (at 8440), tdata2=0x4000000000000, matchType=3, hit cycles=[], vaddr@hit=-
- fixed: armed=True (at 8440), tdata2=0x4000000000000, matchType=3, hit cycles=[8589], vaddr@hit=0x80000260

完整解析结果见同目录 `wavecheck.json` / `wavecheck.txt`。

如需重新采集，在缺陷版 emu 命令后追加 `--dump-wave --wave-path /tmp/<name>.vcd -b <起始周期> -e <结束周期>`；关键周期、scope 与信号名以 `bug说明.md` 的“波形证据”一节为准。
