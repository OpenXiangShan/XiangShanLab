# ACT4 测试运行指南

在[《ACT4 环境搭建指南》](./ACT4-环境搭建指南.md)里，Hello ACT4 打印了问候语，说明编译器和 Sail 已经能配合工作。这次要让程序自己判断一条浮点指令算得对不对。

我们先给单精度浮点乘加指令 `fmadd.s` 加入 16 组输入，用 Sail 和 Spike 运行自检程序。接着读覆盖报告，核对异常标志，运行代码检查。最后用同一份汇编[生成香山专用的 ELF 并运行](#xiangshan)。

沿用上一篇的 Linux 终端。`ACT4_ROOT` 指向框架仓库，`GUIDE` 指向存放示例的 `ACT4-user-guide` 目录。如果重新打开了终端，先按照环境篇的说明[恢复仓库和工具路径](./ACT4-环境搭建指南.md#resume)。

<a id="run"></a>

## 1. 用 ACT4 生成并验证 FMA 测试

`fmadd.s` 计算 `a × b + c`。当两个乘数分别为无穷大和零时，即使加数已经是静默 NaN（qNaN），[RISC-V F 扩展](https://docs.riscv.org/reference/isa/unpriv/f-st-ext.html)仍要求处理器把无效操作标志 `fflags.NV` 置为 1。

例如，`+∞ × +0 + qNaN` 的结果应当是 qNaN。如果只检查结果寄存器，即使 NV 仍是 0，程序也会误报通过。

### 1.1 应用 FMA 测试补丁

[示例补丁](./examples/fma-nv.patch)里已经写好了这组测试。补丁在测试计划中加入覆盖点 `cp_fma_inf_zero_qnan`，并在 `F.yaml` 里把它关联到规则 `fma_nv_flag`。Python 生成器负责构造输入，SystemVerilog 模板负责统计哪些输入实际执行过。

先把补丁应用到 `riscv-arch-test` 仓库。

```bash
cd "$ACT4_ROOT"
PATCH="$GUIDE/examples/fma-nv.patch"
git apply --stat "$PATCH"
git apply --check "$PATCH" && git apply "$PATCH"
grep -n 'cp_fma_inf_zero_qnan' coverpoints/norm/F.yaml
```

`git apply --stat` 会列出 8 个文件。`git apply --check` 检查补丁能否应用，检查通过后，`&&` 右边的命令才会修改源码。最后一行应能在 `F.yaml` 中找到新覆盖点。**补丁只需应用一次。** 再次运行时，从[生成汇编和覆盖模型](#generate)开始。

<a id="generate"></a>

### 1.2 生成汇编和覆盖模型

以下命令从仓库根目录开始，在同一个终端里执行。示例涉及单精度、双精度和半精度，所以先为 `F,D,Zfh` 三个扩展生成测试，再挑一个 RV64 单精度文件调试。

```bash
cd "$ACT4_ROOT"
make tests EXTENSIONS=F,D,Zfh JOBS=2
grep -l 'cp_fma_inf_zero_qnan' tests/rv64i/F/F-fmadd.s-*.S
```

`make tests` 把汇编写到 `tests/`，把覆盖模型写到 `coverpoints/unpriv/`。最后一行按覆盖点名找到 `F-fmadd.s-09.S`。若序号不同，把下一段的 `SRC` 设为实际路径，后面的命令会沿用这个文件名。

```bash
SRC=tests/rv64i/F/F-fmadd.s-09.S
TEST=$(basename "$SRC" .S)
grep -cE '^F_fmadd_s_cg_cp_fma_inf_zero_qnan_.*:$' "$SRC"
grep -A6 -m1 'cp_fma_inf_zero_qnan : coverpoint' coverpoints/unpriv/F_coverage.svh
```

第一条 `grep` 应输出 **16**。无穷大和零可以交换位置，三个操作数各有两种符号，共有 2 × 2³ 组输入。第二条能找到同名覆盖点。这里数的是生成的用例，实际命中数要看第 1.5 节的报告。

| 测试参数 | 本例的取值 | 用途 |
| --- | --- | --- |
| `EXTENSIONS` | 生成时用 `F,D,Zfh`，单文件编译时用 `F` | 补丁涉及三种精度，这次只编译单精度测试 |
| `SRC` | `tests/rv64i/F/F-fmadd.s-09.S` | 指定刚才找到的 RV64 汇编文件 |
| 配置 | `sail-rv64-max` | 指定支持 F 扩展的 RV64 目标 |
| 覆盖点和预期结果 | `cp_fma_inf_zero_qnan`、`fflags.NV` | 前者统计输入组合，后者记录无效操作异常 |

### 1.3 编译自检程序

只写 `EXTENSIONS=F` 会选中整个 F 测试集。为了只跑刚才选中的文件，新建一个目录作为 `TESTDIR`，在里面链接公共头文件和选中的汇编。第一次做练习时用空的 `work/one` 和 `work/fma`，避免其他测试或旧的 ELF 混进来。

```bash
mkdir -p work/one/rv64i/F
ln -sfn "$PWD/tests/env" work/one/env
ln -sfn "$PWD/$SRC" "work/one/rv64i/F/$TEST.S"
ls -l work/one/rv64i/F
```

确认 `ls` 只列出一个 `.S` 文件，再编译。`CONFIG_FILES` 指定目标配置，`WORKDIR` 指定构建目录，`JOBS=2` 限制并行任务数。

```bash
SAIL_CFG=config/sail/sail-rv64-max/test_config.yaml
make elfs CONFIG_FILES="$SAIL_CFG" EXTENSIONS=F TESTDIR=work/one WORKDIR=work/fma JOBS=2
OUT=work/fma/sail-rv64-max
cat "$OUT/test_list.md"
ls "$OUT/build/rv64i/F/"
ls "$OUT/elfs/rv64i/F/"
```

`test_list.md` 里 F 这一行应为 **1**。这个数字指一个测试文件，里面还包含原有用例。打开两个输出目录，就能看出 ACT4 为什么要编译两次。

| 产物 | 用途 |
| --- | --- |
| `build/rv64i/F/*.sig.elf` | 第一次编译得到的程序，交给 Sail 运行 |
| `build/rv64i/F/*.sig` 和 `*.results` | Sail 输出的签名，以及框架据此整理的预期值 |
| `elfs/rv64i/F/F-fmadd.s-09.elf` | 第二次编译得到的自检程序，内含预期值 |

### 1.4 在 Sail 和 Spike 上运行

看到 `Build complete` 后，先用 Sail 跑一次自检程序。

```bash
make sail-rv64-max EXTENSIONS=F TESTDIR=work/one WORKDIR=work/fma JOBS=2
cat "$OUT/summary.log"
```

终端应显示 `RESULT: All 1 tests passed.`。再看 `summary.log`，核对通过的文件名。

```text
rv64i/F/F-fmadd.s-09.log  RVCP-SUMMARY: TEST PASSED - Test File "F-fmadd.s-09.S"
```

接着用 Spike 复核。这份目标配置仍由 Sail 计算预期值，Spike 负责执行最终的 ELF。选用的 Spike 版本要支持本次测试和目标配置启用的指令扩展。

```bash
make spike-rv64-max EXTENSIONS=F TESTDIR=work/one WORKDIR=work/fma JOBS=2
cat work/fma/spike-rv64-max/summary.log
```

Spike 日志里也应看到同一个文件名和 `TEST PASSED`。如果出现 `TEST FAILED`，在 `work/fma/<目标名>/logs/rv64i/F/F-fmadd.s-09.log` 中找第一个失败的检查点。

### 1.5 生成覆盖报告，核对异常标志

覆盖模型会给每种输入组合分配一个计数项（bin）。ACT4 让 Verilator 读取 Sail 的执行记录，统计每个 bin 命中了几次。这里看的是 **Sail 执行这份测试时的功能覆盖率**，香山上的执行结果在第 2 节单独核对。

```bash
CXXFLAGS="-std=c++20" VERILATOR_BUILD_JOBS=2 make coverage COVERAGE_SIMULATOR=verilator \
  CONFIG_FILES="$SAIL_CFG" EXTENSIONS=F TESTDIR=work/one WORKDIR=work/fma JOBS=2
ls "$OUT/reports"
grep 'F_fmadd_s_cg' "$OUT/reports/_overall_summary.txt"
grep -F -A16 -m1 'F_fmadd_s_cg.cp_fma_inf_zero_qnan :' "$OUT/reports/F_report.txt"
```

这次只跑 `F-fmadd.s-09.S`，`_overall_summary.txt` 里整个 `F_fmadd_s_cg` 指令组的覆盖率是 **58.5%**。再看 `F_report.txt`，新增覆盖点单独算，报告里应有下面一行和 16 个 bin。

```text
F_fmadd_s_cg.cp_fma_inf_zero_qnan : 100.0% (  16/  16)
```

`16/16` 表示这组输入全部命中。指令组里其他覆盖点仍可能缺项，所以总报告可能显示 `RVCP COVERAGE INCOMPLETE`。如果这里少于 16，打开 `$OUT/reports/F_uncovered.txt` 查缺了哪组输入。

覆盖点只记录了输入。要确认执行 `fmadd.s` 后 NV 有没有置位，可以在 Sail 的执行记录里查第一组用例。

```bash
TRACE="$OUT/coverage/rv64i/F/$TEST.trace"
grep -F -m1 -A5 'F_fmadd_s_cg_cp_fma_inf_zero_qnan_inf_zero_i0_z0_n0+0' "$TRACE"
```

这份汇编里，第一组输入是 `+∞ × +0 + qNaN`。在 `fmadd.s f27, f5, f8, f20, rne` 下面找到写回异常标志和结果寄存器的两行。

```text
CSR fflags (0x001) <- 0x0000000000000010
f27 <- 0xFFFFFFFF7FC00000
```

`fflags` 的第 4 位是 NV，`0x10` 表示只有 NV 置位。`f27` 的低 32 位为 `0x7fc00000`，即单精度 qNaN。即使 16 组输入全部命中，若某次运算只返回 qNaN、漏设了 NV，程序在检查 `fflags` 时仍会报错。

### 1.6 运行代码检查

```bash
make lint
```

Ruff 应输出 `All checks passed!`，Pyright 应报告 `0 errors`。这两项检查 Python 代码。要按仓库规则检查所有已跟踪的文件，再运行下面的命令。首次运行需要联网，部分格式检查会直接修改文件。补丁新建的未跟踪文件可以通过 `--files` 单独指定。

```bash
mise exec -- prek run --all-files --show-diff-on-failure
mise exec -- prek run --files generators/testgen/src/testgen/coverpoints/cp_fma_inf_zero_qnan.py \
  generators/coverage/src/covergroupgen/templates/cp_fma_inf_zero_qnan*.sv
```

修正生成器或模板后，从第 1.2 节重新生成，再编译、运行和查看新报告。如果文件名变了，请在空目录重新建立链接，并同步更新 `TESTDIR`、`WORKDIR` 和 `OUT`，避免把上次的 ELF 一起跑了。

<a id="xiangshan"></a>

## 2. 在香山上运行自检程序

香山仿真器 `emu` 用 `-i` 加载 ELF。香山通过串口打印结果，用仿真退出指令结束测试，因此要按香山配置重新编译第 1.2 节选中的汇编。

还没有 `emu`，可以先看 XiangShanLab [第一章第 1.5 节，准备环境并编译仿真器](https://github.com/OpenXiangShan/XiangShanLab/blob/master/xiangshan-course/docs/1-xiangshan-development-environment/Chapter_1_Overview_of_the_Xiangshan_Development_Environment.md)。仿真参数和运行流程见[第六章第 6.4 节](https://github.com/OpenXiangShan/XiangShanLab/blob/master/xiangshan-course/docs/1-xiangshan-development-environment/Chapter_6_The_Xiang_Shan_Simulation_Process.md)。

### 2.1 在 ACT4 仓库生成香山用的 ELF

前面生成的 Sail 和 Spike 程序各自使用对应平台的输出和退出方式。香山通过串口打印结果，通过仿真退出指令结束测试。**复用前面选好的汇编，按香山配置重新生成自检 ELF。**

这里以 `KunminghuV2Config` 为例。先确认 `emu` 的构建配置与[香山的 ACT4 配置](https://github.com/XiangShanLab/riscv-arch-test/tree/act4/config/cores/xiangshan)相符。沿用前面设置的 `TEST` 和 `work/one`，在装有 ACT4 的机器上执行下面的命令。

```bash
cd "$ACT4_ROOT"
ls -l "work/one/rv64i/F/$TEST.S"

XS=config/cores/xiangshan/xiangshan-kmhv2
make elfs CONFIG_FILES="$XS/test_config.yaml" EXTENSIONS=F \
  TESTDIR=work/one WORKDIR=work/xiangshan JOBS=2
  
ELF="$ACT4_ROOT/work/xiangshan/xiangshan-kmhv2/elfs/rv64i/F/$TEST.elf"
ls -l "$ELF"
```

本例最后一行应列出 `F-fmadd.s-09.elf`。交给香山的是 `elfs/` 下这个文件。`build/` 下的 `*.sig.elf` 供 Sail 计算预期值时使用。

### 2.2 让香山仿真器读到 ELF

只要运行 `emu` 的终端能用 `ls -l "$ELF"` 找到文件，就可以直接运行下一节的命令。换了终端或挂载路径不同，在新终端里把 `ELF` 设为该文件的实际路径。

### 2.3 用 emu 运行并检查结果

在运行仿真的机器上，`NOOP_HOME` 指向香山源码根目录。如果已经配置过这个变量，保留原值。下面假设香山源码位于 `$HOME/OpenXiangShan/xs-env/XiangShan`，请按实际位置调整。

```bash
export NOOP_HOME="$HOME/OpenXiangShan/xs-env/XiangShan"
```

先核对仿真器和 ELF 的路径。确认两个文件都存在后，在有写权限的目录运行仿真。

```bash
ls -l "$NOOP_HOME/build/emu" "$ELF"
cd "$NOOP_HOME"
./build/emu -i "$ELF" --no-diff -C 20000000
```

`--no-diff` 关闭在线差分比对，程序仍会自行检查结果。`-C 20000000` 将仿真上限设为 2000 万周期。仿真结束后，可以在终端中直接看到结果。

- `RVCP-SUMMARY: TEST PASSED` 表示测试程序自检通过。
- `HIT GOOD TRAP` 表示香山正常退出。

出现 `HIT BAD TRAP`，或只看到周期上限提示时，不能判为通过。
