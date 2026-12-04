# XiangShan Bug Test Suites

Test suites for reproducing and validating the bugs recorded in
[`xiangshan-bugs-src`](../xiangshan-bugs-src).

## 分类框架

用例按“流水线阶段 + 模块”归类，每个用例只放入一个分类。跨模块缺陷按
“最早出错点 / 修复主模块”归类；向量访存归向量单元，ICache 归前端，
MMU/TLB/PTW/PMA 归访存与缓存，CSR/异常/中断/调试/触发归控制与系统。

| 目录 | 覆盖范围 | 当前用例 |
|---|---|---:|
| `01_前端_Frontend` | 取指、IFU、ICache、RVC 展开 | 0 |
| `02_后端执行_Backend-Execution` | ROB、后端控制、执行单元 | 0 |
| `03_访存与缓存_Memory-Cache` | LSU、StoreQueue、MMU/TLB/PTW、PMA | 0 |
| `04_控制与系统_Control-System` | CSR、异常、中断、调试、触发 | 0 |
| `05_向量单元_Vector-Unit` | 向量执行、向量访存、向量异常/解码 | 1 |
| `06_其他模块_Other` | 暂不属于以上分类的用例 | 0 |

当前用例：

```text
05_向量单元_Vector-Unit/
└── pr3399-vfalu-fflagsmask/
```

每个用例目录保持自包含，至少包含：

```text
<case>/
├── 复现说明.md
├── bug说明.md
├── testcase/
├── log/
└── wave/
```

新增用例时，放入对应分类目录，不要放在本目录根部。空分类中的 `.gitkeep`
仅用于保留目录结构。

## 复现与波形工具

`tool/` 存放复现测试程序与查询波形的脚本：

- 编译/运行：`build_one.sh`、`run_one.sh`、`emu_has_fix.sh`
- JTAG 调试：`run_jtag_test.sh`、`jtag_dmi_client.py`、`jtag_dmi_client_dcsr.py`、`jtag_sba_client.py`
- 波形查询：`vcdtab.py`、`vcd_find.py`、`vcd_trace.py`、`vcd_index.py`、`vcdlib.py`、`wave_probe.py`、`wave_uart.py`

用法见 [`tool/README.md`](tool/README.md)。
