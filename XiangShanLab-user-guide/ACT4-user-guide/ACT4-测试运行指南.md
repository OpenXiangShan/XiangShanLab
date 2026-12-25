# ACT4 测试运行指南

加好覆盖点和测试生成器后，先运行 `make tests` 看看生成的汇编，再让 ACT4 编译、运行测试并统计覆盖率。本例用浮点乘加指令 `fmadd.s` 练习，最后把生成的自检程序放到香山上运行。

沿用[《ACT4 环境搭建指南》](./ACT4-环境搭建指南.md)的 Linux 终端。新开终端时，先[恢复仓库和工具路径](./ACT4-环境搭建指南.md#resume)。除最后启动香山仿真器外，所有命令都在 `riscv-arch-test` 根目录执行。

<a id="run"></a>

## 1. 准备练习

[练习补丁](./examples/fma-nv.patch)包含新增的覆盖点、生成器和测试计划。它检查一个容易漏掉的情况：计算无穷大乘零再加 qNaN 时，处理器还要将无效操作标志 `NV` 置为 1。

```bash
cd "$ACT4_ROOT"
git apply "$GUIDE/examples/fma-nv.patch"
make help
```

补丁只应用一次。`make help` 会列出框架提供的命令。下面按顺序试一遍。

<a id="generate"></a>

## 2. 生成测试和覆盖模型

```bash
make tests
```

第一次运行时，如果看到 `Creating virtual environment`、`Built testgen` 或 `Preparing packages`，说明框架正在准备 Python 依赖，等命令执行完即可。已经装好依赖的同学可能会直接看到生成结果。

`make tests` 会调用 `testgen` 生成汇编，调用 `covergroupgen` 生成覆盖模型。用新增覆盖点的名字查这两处输出。

```bash
grep -l cp_fma_inf_zero_qnan tests/rv64i/F/F-fmadd.s-*.S coverpoints/unpriv/F_coverage.svh
```

应能看到一个或多个 `.S` 文件和 `F_coverage.svh`。记下汇编文件名，最后在香山上会用到。本例为 `F-fmadd.s-09.S`，编号可能随版本变化。

## 3. 编译并运行测试

补丁涉及 F、D 和 Zfh 三个扩展。先各选一个 RV64 配置运行，框架会自动编译自检 ELF、调用模拟器并汇总结果。

```bash
make sail-rv64-max spike-rv64-max EXTENSIONS=F,D,Zfh
```

在两个目标的日志里找刚才的测试文件。

```bash
grep -F 'F-fmadd.s-' work/{sail,spike}-rv64-max/summary.log
```

核对文件名和 `TEST PASSED`。若看到 `TEST FAILED`，打开对应目标的 `work/<目标名>/logs/rv64i/F/` 查看详细日志。若显示 `No ELF files found`，说明还没有跑到测试。

可选：用 `make sail spike EXTENSIONS=F,D,Zfh` 运行全部配置，耗时更长，部分配置需要 Clang。

## 4. 生成并查看覆盖率报告

`make coverage` 默认使用 Questa。环境篇安装的是 Verilator，运行时用 `COVERAGE_SIMULATOR` 指定它。

```bash
make coverage EXTENSIONS=F,D,Zfh COVERAGE_SIMULATOR=verilator
```

默认会处理 Sail 的 RV32 和 RV64 最大配置。先看 RV64 的报告，打开 `work/sail-rv64-max/reports/F_report.txt`，搜索 `F_fmadd_s_cg.cp_fma_inf_zero_qnan`，也可以直接在终端查。

```bash
grep -F 'F_fmadd_s_cg.cp_fma_inf_zero_qnan :' work/sail-rv64-max/reports/F_report.txt
```

预期看到类似下面的一行。

```text
F_fmadd_s_cg.cp_fma_inf_zero_qnan : 100.0% (  16/  16)
```

**16/16** 表示新增的 16 种输入组合都执行过。若只有 15/16，查看这一行下方各个组合的命中次数，就能找到漏掉的输入。想看整个指令组的统计，打开同目录下的 `_overall_summary.txt`。

<details>
<summary>编译覆盖模型时，日志提示需要 C++20 怎么办？</summary>

确认主机的 `g++` 支持 C++20 后，用下面的命令重试。这个设置只对本次构建生效。

```bash
CXXFLAGS="-std=c++20" make coverage EXTENSIONS=F,D,Zfh COVERAGE_SIMULATOR=verilator
```

</details>

## 5. 查看认证测试计划（CTP）

覆盖率报告告诉你跑到了哪些输入。要查看新增场景在测试计划里如何描述，使用文档目录下的 Makefile 生成网页。

```bash
make -C docs/ctp build-html
```

首次构建需要联网下载规范数据。使用 Docker 时先启动服务，使用本地 Asciidoctor 工具链时可在命令末尾添加 `SKIP_DOCKER=true`。

用浏览器打开 `docs/ctp/build/ctp.html`，搜索 `fmadd.s`。对照补丁里的测试计划，检查新增覆盖点与指令的对应关系。需要 PDF 时运行 `make -C docs/ctp build-pdf`。

## 6. 运行代码检查

```bash
make lint
```

看到 Ruff 的 `All checks passed!` 和 Pyright 的 `0 errors`，说明 Python 代码通过了这两项检查。

<a id="xiangshan"></a>

## 7. 在香山上运行

先在 ACT4 仓库里按昆明湖 V2 的配置生成自检程序。这里只跑 `fmadd.s` 所在的 F 扩展。

```bash
make elfs CONFIG_FILES=config/cores/xiangshan/xiangshan-kmhv2/test_config.yaml EXTENSIONS=F
ls work/xiangshan-kmhv2/elfs/rv64i/F/F-fmadd.s-*.elf
```

选第 2 步记下的同名文件，把后缀从 `.S` 换成 `.elf`。下面以编号 `09` 为例。

```bash
ELF="$ACT4_ROOT/work/xiangshan-kmhv2/elfs/rv64i/F/F-fmadd.s-09.elf"
```

`NOOP_HOME` 指向香山源码根目录，`build/emu` 应按 `KunminghuV2Config` 构建。还没编译仿真器时，先看 [XiangShanLab 环境搭建教程](https://github.com/OpenXiangShan/XiangShanLab/blob/master/xiangshan-course/docs/1-xiangshan-development-environment/Chapter_1_Overview_of_the_Xiangshan_Development_Environment.md)。如果在另一台机器上仿真，只需复制选中的 ELF，并把 `ELF` 改成仿真机上的绝对路径。

```bash
cd "$NOOP_HOME"
./build/emu -i "$ELF" --no-diff -C 20000000
```

`--no-diff` 关闭在线差分比对，程序仍会自检。看到 `RVCP-SUMMARY: TEST PASSED` 和 `HIT GOOD TRAP`，且没有失败信息，才说明这份 ELF 在香山上通过。只看到达到 2000 万周期上限的提示，不能判为通过。
