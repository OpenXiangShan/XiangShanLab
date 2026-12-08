# XiangShan Bug Test Suites

Test suites for reproducing and validating the bugs recorded in
[`xiangshan-bugs-src`](../xiangshan-bugs-src).

## 分类框架

用例按“流水线阶段 + 模块”归类，每个用例只放入一个分类。跨模块缺陷按
“最早出错点 / 修复主模块”归类；向量访存归向量单元，ICache 归前端，
MMU/TLB/PTW/PMA 归访存与缓存，CSR/异常/中断/调试/触发归控制与系统。

| 目录 | 覆盖范围 | 当前用例 |
|---|---|---:|
| `01_前端_Frontend` | 取指、IFU、ICache、RVC 展开 | 6 |
| `02_后端执行_Backend-Execution` | ROB、后端控制、执行单元 | 2 |
| `03_访存与缓存_Memory-Cache` | LSU、StoreQueue、MMU/TLB/PTW、PMA | 6 |
| `04_控制与系统_Control-System` | CSR、异常、中断、调试、触发 | 8 |
| `05_向量单元_Vector-Unit` | 向量执行、向量访存、向量异常/解码 | 11 |
| `06_其他模块_Other` | 暂不属于以上分类的用例 | 1 |

共 **34** 个用例：33 个来自 `PR_BUG` 筛选，另加 `issue7132`。全部按
issue7132 口径用 difftest 独立判定：

- 缺陷版 emu 带 `--diff=<NEMU .so>` 运行，在缺陷的架构可见后果处出现
  `different at pc = ...` 并 `ABORT`（`right` 为 REF/NEMU，`wrong` 为 DUT）；
- 对照版 emu 与缺陷版用同一 REF 运行，不分叉并 `HIT GOOD TRAP`；
- `issue7132-icache-mainpipe-ecc-stall` 只有缺陷版：毒化后的 ICache 行被执行
  （`mcause` 分叉为 2），分叉本身就是证据；
- 33 个 PR 用例统一用 `…-so-xs2024`（md5 `72140ab8…`）；`issue7132` 用其原始
  REF（md5 `52ecddd6…`），因为 xs2024 在该程序启动阶段即分叉（flash 预设
  不同，pc `0xfffe…`）。同一用例的缺陷版与对照版必须用同一 REF；
- `--no-diff` 下的 `BUG`/`FAIL`/`PASS` 判定串保留为辅助证据；
  `HIT GOOD TRAP` 只表示程序正常结束，单凭它不构成复现。

2026-12-08 用上述命令全量复跑 **34/34 通过**：33 个 PR 用例的缺陷版均出现
`different at pc = ...` + `ABORT`、对照版均无分叉并 `HIT GOOD TRAP`；
`issue7132` 单边 `ABORT`。套件内归档日志为各用例 `log/*.difftest.log`。

复现工作区另有 53 个未收录用例：NEMU 参考模型与本机老 RTL 存在 `mstatus.SDT`、
PMP/PMA、`medeleg` WARL、两阶段翻译报告、trigger 等模型差异，difftest 的
首个分叉与修复无关；它们**暂未收录**，逐例原因见
[`DIFTTEST.md`](DIFTTEST.md) §4。

每个用例目录保持自包含：

```text
<case>/
├── 复现说明.md          # 只写复现步骤，含完整 emu 绝对路径
├── bug说明.md           # 现象、根因、修复、合取触发条件、复现结果
├── testcase/            # .S/.elf/.bin/.disasm.txt + common.inc/link.ld
├── log/                 # baseline / fixed 日志 + *.difftest.log
└── wave/                # 波形说明或复现脚本
```

复现判定与边界详见 [`DIFTTEST.md`](DIFTTEST.md)；33 个 PR 用例的
`复现说明.md` 有 difftest 判定一节（多为 `§3b`，`pr4094` 为 `§2b`），
`issue7132` 的 `§2` 就是判定口径。日志为
`log/<prog>.baseline.difftest.log` / `log/<prog>.fixed.difftest.log`
（`issue7132` 只有 baseline 一份）。

新增用例时，放入对应分类目录，不要放在本目录根部。空分类中的 `.gitkeep`
仅用于保留目录结构。

## 复现与波形工具

`tool/` 存放复现测试程序与查询波形的脚本：

- 编译/运行：`build_one.sh`、`run_one.sh`、`emu_has_fix.sh`
- JTAG 调试：`run_jtag_test.sh`、`jtag_dmi_client.py`、`jtag_dmi_client_dcsr.py`、`jtag_sba_client.py`
- 波形查询：`vcdtab.py`、`vcd_find.py`、`vcd_trace.py`、`vcd_index.py`、`vcdlib.py`、`wave_probe.py`、`wave_uart.py`

用法见 [`tool/README.md`](tool/README.md)。
