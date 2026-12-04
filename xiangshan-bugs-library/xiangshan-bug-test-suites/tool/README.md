# 复现与波形工具

`tool/` 存放复现测试程序、查询波形和调试用的脚本。除 emu 本身外，脚本只依赖
Python 3 与 RISC-V 交叉工具链，可直接运行。

## 编译与运行

| 脚本 | 用途 |
|---|---|
| `build_one.sh` | 编译单个用例，生成 `.elf`、`.bin`、`.disasm.txt` |
| `run_one.sh` | 用指定 emu 运行用例，按 `BUG`/`FAIL`/`PASS` 输出结论，可选抓波形 |
| `emu_has_fix.sh` | 在已有 emu 清单里找已包含某修复提交的版本，用作对照 |
| `run_jtag_test.sh` | 用 remote bitbang JTAG 运行依赖 Debug Module 的用例 |

### build_one.sh

```bash
tool/build_one.sh 05_向量单元_Vector-Unit/pr3399-vfalu-fflagsmask
```

脚本自动识别用例布局：本仓库用例使用 `testcase/` 下的源码、`common.inc`
（按需 `mmu.inc`）和 `link.ld`；旧布局使用 `_harness/`。不写 `<name>` 时取
目录下唯一的 `.S`。

### run_one.sh

必须显式给 emu：

```bash
EMU=/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-a8810fc614fe940b6739ae18ca882a40a8599c4b \
LABEL=baseline tool/run_one.sh \
  05_向量单元_Vector-Unit/pr3399-vfalu-fflagsmask pr3399_repro 20000
```

日志写入 `<case>/log/pr3399_repro.baseline.log`，与 `复现说明.md` 中的文件名
一致。第 4 个参数大于 0 时再抓波形，默认输出到
`/tmp/wave/<name>/<name>.<LABEL>.vcd`，可用 `WAVE_DIR` 改目录。

### run_jtag_test.sh

```bash
tool/run_jtag_test.sh /path/to/emu-<SHA> \
  04_控制与系统_Control-System/<case>/testcase/<case>_repro.bin \
  04_控制与系统_Control-System/<case>/log/<case>_repro.baseline.log 23334
```

镜像路径相对本仓库根目录。客户端默认使用同目录的 `jtag_dmi_client.py`，
可用 `JTAG_CLIENT`、`JTAG_CLIENT_ARGS` 覆盖。

## 波形查询

| 脚本 | 用途 |
|---|---|
| `vcdtab.py` | 按周期打印指定 scope 下若干信号的表格，最常用于看某几拍的信号值 |
| `vcd_find.py` | 按层级前缀 + 叶子名正则列出 VCD 中的信号名与 ID |
| `vcd_trace.py` | 打印指定信号的跳变列表（时间窗口可选） |
| `vcd_index.py` | 为 VCD 建立 `path<TAB>id<TAB>width` 索引 |
| `vcdlib.py` | 索引/查找/取值的公共库，供 `vcd_index.py`、`wave_probe.py` 使用 |
| `wave_probe.py` | 按完整路径正则批量查询信号跳变，可复用已建好的索引 |
| `wave_uart.py` | 从 VCD 的 `difftest_uart_out_*` 还原 UART 字符流 |

`vcdtab.py`：

```bash
python3 tool/vcdtab.py wave/run.vcd exus_1/Vfalu 9655 9662 \
  'fflagsRedMask$|firstNeedFFlags$|io_out_bits_res_fflags$|outIsResuction$'
```

`vcd_find.py`：

```bash
python3 tool/vcd_find.py wave/run.vcd TOP.SimTop.core.backend 'csr.*valid' 50
```

`vcd_trace.py`：

```bash
python3 tool/vcd_trace.py wave/run.vcd TOP.SimTop.core.backend.ctrlBlock csrMod_io_out_valid 9000 9600
```

索引 + `wave_probe.py`（大 VCD 反复查询时更快）：

```bash
python3 tool/vcd_index.py wave/run.vcd wave/index.tsv.gz

python3 tool/wave_probe.py wave/run.vcd --index wave/index.tsv.gz \
  --from 9000 --to 9600 'csrMod/.*/io_out_vstopi_IID$'
```

`wave_uart.py`：

```bash
python3 tool/wave_uart.py wave/run.vcd
```

## 说明

- Verilator 的 VCD 时间戳 `#N` 通常就是 emu 周期号；不同 build 的变量 ID 会重新
  分配，跨 emu 比较要按完整 scope 路径重新建索引，不能复用旧索引。
- 分层路径可在文档中写成 `exus_1/Vfalu` 这样的片段，脚本按“路径包含该片段”
  匹配；同一模块出现多次时（例如 `exus_1`/`exus_3`）要写全到唯一片段。
- `jtag_dmi_client_dcsr.py` 与 `jtag_sba_client.py` 依赖同目录的
  `jtag_dmi_client.py`，三者要放在一起。
