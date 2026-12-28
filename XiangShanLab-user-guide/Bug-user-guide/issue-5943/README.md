# 香山 Issue #5943 实战：从认领任务到提交 Bug 分析 PR

本教程以[香山技术 Issue][issue] #5943 为例，按照[《香山 Bug 参与指南》](../Bug参与指南/README.md)的 5 个步骤，完整走一遍 Bug 分析任务：认领任务、编译对应版本的 emu 并复现缺陷、分析 RTL 根因、调查 ACT4 测试覆盖，最后提交三份分析材料并申请验收。

本目录提供三份交付材料参考稿：

| 文件                                                              | 作用                                                  |
| ----------------------------------------------------------------- | ----------------------------------------------------- |
| [`01-复现与RTL根因分析.md`](./01-复现与RTL根因分析.md)           | 01 材料参考稿：复现过程、波形核对与 RTL 根因分析      |
| [`02-测试条件与ACT4覆盖调查.md`](./02-测试条件与ACT4覆盖调查.md) | 02 材料参考稿：触发条件、ACT4 覆盖调查与上游 Issue    |
| [`03-分析交付与PR提交.md`](./03-分析交付与PR提交.md)             | 03 材料参考稿：结论摘要、交付清单与评审记录           |

> 教程中的 `#320`（任务单号）和 `#326`（交付 PR 号）是假设的编号，用于演示评论格式。实际编号以你认领的任务和提交的 PR 为准。

[指南首页](../README.md) · [Bug 参与指南](../Bug参与指南/README.md) · [ACT4 社区参与指南](../../ACT4-user-guide/ACT4-社区参与指南/README.md) · [辅助工具速查](#tools)

---

## 第 0 步：准备环境（清单）

本教程需要 Linux（建议 Ubuntu 22.04/24.04）和以下工具。只需检查它们是否可用，具体安装步骤见链接文档。

| 工具                                                                            | 要求                                                                 | 用途                               | 检查命令                              |
| ------------------------------------------------------------------------------- | -------------------------------------------------------------------- | ---------------------------------- | ------------------------------------- |
| Git、Make、C/C++ 编译工具链                                                     | 系统自带或 `build-essential`                                       | 拉取代码、构建 emu                 | `git --version && make --version`   |
| JDK                                                                             | 17 或 21                                                             | 运行 mill 生成 RTL                 | `java -version`                     |
| [mill](https://mill-build.org/mill/cli/installation-ide.html#_bootstrap_scripts) | 能读取仓库的 `.mill-version`（#5943 对应 `0.12.3`）              | 编译 Chisel 生成 SystemVerilog     | `mill --version`                    |
| [Verilator](https://verilator.org/guide/latest/)                                 | 5.x（本教程实测 5.052）                                              | 把 SystemVerilog 编译成 C++ 模拟器 | `verilator --version`               |
| RISC-V GNU 工具链                                                               | 支持 `rv64gcv_zicsr`，命令为 `riscv64-unknown-elf-gcc`           | 反汇编 ELF；必要时编译最小复现程序 | `riscv64-unknown-elf-gcc --version` |
| ACT4 环境（仅第 3 步需要）                                                      | 见[《ACT4 环境搭建指南》](../../ACT4-user-guide/ACT4-环境搭建指南.md) | 生成并运行 ACT4 自检 ELF           | `testgen --help`、`act --help`    |

香山的构建细节可参考[香山用户指南](https://docs.xiangshan.cc/projects/user-guide/)和[该版本的 README][build]。

后面的命令使用两个环境变量：`XS_DIR` 是香山源码目录，`WS` 是本教程的工作目录。环境变量只在当前终端有效，**请尽量在同一个终端里按顺序执行本教程的命令**。先创建并记住它们：

```bash
export WS=~/xs5943
mkdir -p "$WS"
export XS_DIR="$WS/XiangShan"
```

---

## 第 1 步：创建与认领任务

对应[《Bug 参与指南》第 1 步](../Bug参与指南/README.md#认领-bug)。

1. **找任务或自建任务。** 在 [XiangShanLab Issues](https://github.com/OpenXiangShan/XiangShanLab/issues) 搜索 `bug-task` 标签和 `5943`，确认没有重复任务。自建任务时使用[创建 Bug 分析任务](https://github.com/OpenXiangShan/XiangShanLab/issues/new?template=bug_task.yml)表单，标题保留 `[TASK]` 前缀，例如 `[TASK] 香山 Issue #5943`，填写所属目录、香山 Issue 链接和交付清单。
2. **申请认领。** 在任务单下单独评论：

   ```text
   /assign
   ```

   发布人回复 `/confirm` 后，机器人会把你的账号加入 **Assignees** 并给出截止时间。自己发布、自己认领时，等机器人列出申请人后再自己发 `/confirm`。
3. **确认质押。** 认领生效后 **12 小时内**，在任务单下确认质押（分值换成任务单上的数字），例如：

   > 确认质押 10 积分，承诺在截止时间前交付。
   >

完成这一步后，任务标签变为 `bug-task/active`。接下来开始复现。

---

## 第 2 步：复现缺陷

对应[《Bug 参与指南》第 2 步](../Bug参与指南/README.md#第-2-步复现缺陷)。

### 2.1 从 Issue 中确定版本、配置和现象

打开 [XiangShan Issue][issue] #5943，先从正文和评论里提取复现需要的四个要素：

| 要素     | 从 Issue 中读到的内容                                                                                                                                        |
| -------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| 缺陷版本 | 分支 `kunminghu-v2` 的提交 [f3cc750109][rev]                                                                                                               |
| 配置     | 单核 `MinimalConfig`（`StoreQueueSize=20`、`VSMergeBufferSize=8`）。                                                                                   |
| 运行方式 | 用同版本附带的 NEMU 参考库做差分测试（difftest）                                                                                                             |
| 现象     | `vsse16.v v20,(s3),t4` 触发存储访问错误，`s3=0x19`、`t4=1`、`vl=25`。参考模型给出的 `mtval` 是首元素地址 `0x19`，香山给出的是末元素地址 `0x31` |

> **名词解释**：`mtval` 是机器模式异常值寄存器，存储访问错误时用来记录出错的虚拟地址。`vl` 是向量指令实际处理的元素个数。`vsse16.v` 是按步长写 16 位元素的向量存储指令，第 `i` 个元素的地址是 `基址 + i × 步长`。本例首元素地址 `0x19`，第 24 个（末元素）地址是 `0x19 + 24 × 1 = 0x31`。

### 2.2 编译缺陷版本的 emu

**emu** 是用 Verilator 把香山 RTL 编译成的软件模拟器。先拉取源码并切到缺陷提交：

```bash
git clone https://github.com/OpenXiangShan/XiangShan.git "$XS_DIR"
cd "$XS_DIR"
git checkout f3cc750109cc2a0ff6c12a920221f1a5a324bc75
make init
```

`make init` 会初始化子模块，包括 difftest 和 `ready-to-run/`（里面有同版本的 NEMU 参考库 `riscv64-nemu-interpreter-so`）。

然后设置 `NOOP_HOME` 并编译：

```bash
export NOOP_HOME="$XS_DIR"
make emu CONFIG=MinimalConfig NUM_CORES=1
export EMU="$XS_DIR/build/emu"
```

**注意 `NOOP_HOME` 必须设置**为香山仓库的绝对路径。不设置时，Makefile 会把 `difftest/` 子目录误当成香山根目录，去错误的位置找 `SimTop.sv`，编译会失败。

编译要点：

- 第一次编译需要运行 mill 生成 RTL，再用 Verilator 编译 C++，耗时较长（几十分钟量级，取决于机器）。
- 产物是 `build/emu`。
- 常用可选变量：

  | 变量                          | 作用                                                                       |
  | ----------------------------- | -------------------------------------------------------------------------- |
  | `CONFIG=MinimalConfig`      | 使用 MinimalConfig，与报告者一致；默认配置不复现本问题                     |
  | `NUM_CORES=1`               | 单核，与报告者一致                                                         |
  | `EMU_TRACE=1`（或 `vcd`） | 给 Verilator 加 `--trace`，支持导出 VCD 波形；`EMU_TRACE=fst` 导出 FST |
  | `EMU_THREADS=2`             | 多线程仿真，可加快运行                                                     |
  | `-j$(nproc)`                | 并行执行 make 目标，可加快构建                                             |

  例如带波形支持的构建：


  ```bash
  make emu CONFIG=MinimalConfig NUM_CORES=1 EMU_TRACE=1 -j$(nproc)
  ```

  如果需要波形，建议第一次构建就加上 `EMU_TRACE=1`。已经构建过不带 trace 的版本时，先执行 `make clean`，再带 `EMU_TRACE=1` 重新构建。

> 如果 mill 或 Java 报错（例如 JDK 版本不兼容），换用 JDK 17 重试。运行 emu 时日志里的 `Core 0's Commit SHA is: f3cc750109, dirty: 0` 可以用来确认模拟器确实来自缺陷提交。

### 2.3 用 Issue 原始程序复现（difftest）

从 Issue 正文的 `To Reproduce` 下载附件，只解压其中的 ELF：

```bash
cd "$WS"
curl -fL https://github.com/user-attachments/files/27588521/testcase.zip -o testcase.zip
unzip -l testcase.zip
unzip -p testcase.zip seeds_894_.elf > seeds_894_.elf
sha256sum seeds_894_.elf
```

本次提取的 `seeds_894_.elf` 为 40,840 字节，SHA-256 为 `b97093606ec12e03d63d92a7916594e53f7dd0a28f82207898a84a1900cb8ad7`。

回到香山目录运行差分测试。`--diff` 指向 `make init` 得到的同版本 NEMU 参考库：

```bash
cd "$XS_DIR"
"$EMU" -b 0 -e 0 -i "$WS/seeds_894_.elf" \
  --diff ready-to-run/riscv64-nemu-interpreter-so > "$WS/diff.log" 2>&1
echo "exit=$?"
grep -iE 'Commit SHA|exception pc .*800023dc|mtval different|ABORT at pc|instrCnt' "$WS/diff.log"
```

本次运行的输出与 Issue 报告一致：

```text
Core  0's Commit SHA is: f3cc750109, dirty: 0
[31] exception pc 00000000800023dc inst 0bd9da27 cause 0000000000000007 <--
mtval different at pc = 0x0080002328, right = 0x0000000000000019, wrong = 0x0000000000000031
Core 0: ABORT at pc = 0x80002328
Core-0 instrCnt = 2047, cycleCnt = 18342, IPC = 0.111602
```

逐条读日志：

- `Commit SHA is: f3cc750109, dirty: 0`：模拟器确实由缺陷提交构建，且没有本地改动。
- `[31] exception pc 00000000800023dc inst 0bd9da27 cause 0000000000000007`：最后一条异常记录发生在 `0x800023dc`，指令编码 `0bd9da27` 对应反汇编 `vsse16.v v20,(s3),t4`；`cause=7` 是存储访问错误。
- `mtval different ... right=0x19, wrong=0x31`：差分测试发现 `mtval` 不一致，参考模型期望 `0x19`（元素 0），香山实际给了 `0x31`（元素 24）。
- 随后 `ABORT at pc = 0x80002328`，emu 退出码为 `1`。`-b 0 -e 0` 表示从第 0 周期开始打印日志直到结束。

可以用 `riscv64-unknown-elf-objdump -d "$WS/seeds_894_.elf"` 查看反汇编，确认关键指令：

| 程序地址       | 指令                           | 说明                                                              |
| -------------- | ------------------------------ | ----------------------------------------------------------------- |
| `0x80002388` | `vsetivli s3,25,e8,m2,tu,mu` | 设置 `vl=25`，并把实际长度写进 `s3`（后面又用 `s3` 当基址） |
| `0x800023dc` | `vsse16.v v20,(s3),t4`       | 出错指令，与异常记录一致                                          |

### 2.4 如果 Issue 没有自带测试用例

Issue #5943 自带 `testcase.zip`，按 2.3 节即可复现。如果遇到的 Issue 只有文字描述、没有附件或现成 ELF，可以按下面的顺序解决，不必一开始就自己写新测试：

1. **先找 Issue 内外的现成测试。**
   - 检查 Issue 正文、评论、附件和关联 PR，看是否已有复现命令、ELF、日志或测试链接；
   - 在 ACT4 中搜索相关指令或扩展的测试，例如 `testplans/priv/Exceptions.csv` 里的 `vsse16.v` 条目；先用现有自检 ELF 在缺陷版本上运行，看能否触发同一现象；
   - 查看同一指令、模块或扩展的已有 Issue、PR 和测试计划，确认是否有更接近的场景。
2. **把现象整理成触发条件。**
   从 Issue 描述、日志或反汇编中提取“上下文配置、指令（操作码和操作数）、微架构、时间”四个维度的触发条件，以及规范期望结果。如果现有测试不触发，逐项核对差异。以 #5943 为例，现有 `Exceptions` 用例只设置 `vl=1`，而缺陷需要 `vl=25` 让 25 个请求写入 20 项存储队列并回绕，所以单靠现有用例无法触发。
3. **必要时再改造或构造最小用例。**
   如果找不到能触发的现成测试，再以最接近的测试或 Issue 中的程序片段为基础，只改缺失的条件（例如把 `vl` 从 1 改到 25，保持基址、步长和地址权限不变）。构造前先写清触发条件合取式，每次只改一个条件；不要修改仓库原有测试，把新用例、说明和日志放到自己的提交目录。
4. **用参考模型、日志或波形确认。**
   在缺陷版本 emu 上运行：能做差分测试时用 `--diff` 对比参考模型；只有裸机程序时用 `--no-diff`，通过程序打印/记录的 `mcause`、`mepc`、`mtval` 或波形查看结果；记录命令、日志和实际结果。如果仍不复现，回到第 1 步检查是否遗漏了配置、地址映射、特权模式等条件。

对 #5943 来说，Issue 自带的 `seeds_894_.elf` 已经在 2.3 节完成复现；第 3 步检查的 ACT4 `vl=1` 用例说明现有测试缺少多元素触发条件，见 02 材料的结论。

### 2.5 波形核对与 RTL 根因分析

#### 采集并查看波形

需要 emu 带 trace 支持（见 2.2 节的 `EMU_TRACE=1`）。在缺陷版本 emu 上复跑原始 ELF 并导出波形：

```bash
"$EMU" -i "$WS/seeds_894_.elf" \
  --diff "$XS_DIR/ready-to-run/riscv64-nemu-interpreter-so" \
  -C 200000 --dump-wave-full --wave-path="$WS/seeds_894_.elf.vcd" \
  > "$WS/wave.log" 2>&1
ls -lh "$WS/seeds_894_.elf.vcd"
```

完整 VCD 波形可能很大（几百 MB 到 GB 级）。可以用 GTKWave 等 VCD 查看器打开：

```bash
gtkwave "$WS/seeds_894_.elf.vcd" &
```

重点观察以下信号：

| 观察目标    | 信号全名（以本版本为例）                                                                                                       |
| ----------- | ------------------------------------------------------------------------------------------------------------------------------ |
| 时钟        | `TOP.clock`                                                                                                                  |
| 指令提交 PC | `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]`（`1`、`2` 等同理） |
| 异常现场    | `TOP.SimTop.endpoint.csr.io_bits_mcause`、`io_bits_mepc`、`io_bits_mtval`                                                |
| 串口输出    | `TOP.SimTop.difftest_uart_out_ch[7:0]`、`TOP.SimTop.difftest_uart_out_valid`                                               |

本次在 `TOP.clock` 上升沿采样，观察到：

- 目标 PC `0x800023dc` 在 ROB 提交端口出现（cycle 18185–18195、18249）；
- 异常入口更新 CSR 时 `mcause=7`、`mepc=0x800023dc`、`mtval=0x31`，与差分日志一致。

#### 从源码定位 RTL 根因

结合波形、源码和上游修复 PR，可以定位到存储异常的选择逻辑。先在 [f3cc750109 的源码][src]里看三处代码：

| 代码位置                              | 读到的逻辑                                                                                                                  | 要核对的值                                     |
| ------------------------------------- | --------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------- |
| [VSplit.scala L488-L496][split]       | 向量存储拆分时，为每个拆分出的 uop 分配存储队列索引 `sqIdx = issueUop.sqIdx + splitIdx`                                   | 每个候选的元素编号、地址、`sqIdx` 和回绕标记 |
| [VMergeBuffer.scala L272-L300][merge] | 同一条目内已有异常时，更新需满足 `entryElemIdx >= selElemIdx` 等条件，按元素编号保留最早异常                              | 首元素所在条目的地址是否在这里被覆盖           |
| [StoreQueue.scala L108-L136][old]     | `StoreExceptionBuffer.selectOldest` 在两个有效候选之间用 `isAfter` 比较 `sqIdx`，被选中请求的 `fullva` 成为异常地址 | 两个候选分别属于哪个元素，选择器保留了谁的地址 |

在 [MinimalConfig][config]下，存储队列深度是 **20 项**。`sqIdx` 是环形队列的指针：它只能表示“队列里的位置”，当两个指针跨过一圈时，直接用 `isAfter` 比较位置不能可靠地表示谁先谁后。

本例 `vl=25`，元素 0 到元素 24 共 25 个请求，拆分后写入 20 项的环形存储队列，必然发生回绕。当元素 0 的异常和元素 24 的异常同时有效时，`selectOldest` 的环形 `sqIdx` 比较把末元素误判为更早，最终 `mtval` 取了末元素地址 `0x31`，而不是首元素地址 `0x19`。Issue 正文最初怀疑是 `VMergeBuffer` 覆盖了地址，实际跨条目的选择错误来自 `StoreExceptionBuffer.selectOldest`。

上游记录也印证了这个结论：

- 问题由提交 [2bec9bdd][intro]（PR #5292）引入；
- [PR][pr] #6108（修复提交 [9045e063][new]）把选择条件改回先比较 `robIdx`、同一条指令内再比较 `uopIdx`。`robIdx` 是指令在重排序缓冲（ROB）中的编号，代表程序顺序；`uopIdx` 是同一条指令拆分后的微操作顺序。两者都不受环形队列回绕影响。

**这一节的产出（写进 01 材料）**：缺陷版本、配置、原始程序的复现结果、波形关键事件、RTL 根因及代码位置、尚未验证的部分（带存储队列内部信号的波形）。

---

## 第 3 步：现有 ACT4 测试能检出这个缺陷吗？

对应[《Bug 参与指南》第 3 步](../Bug参与指南/README.md#第-3-步现有-act4-测试能检出这个缺陷吗)。

要回答两个问题：

- **能否触发？** 在缺陷版本上运行 ACT4 的 `vsse16.v` 自检 ELF，是否出现了同样的 `mtval` 错误？
- **能否检出？** 即使出现了错误，自检程序会不会因此报告失败？

### 3.1 找到相关测试并准备环境

本次调查使用 [riscv-arch-test 提交 4e220367][act4rev]。先在独立目录克隆并切到该提交，再按[《ACT4 环境搭建指南》](../../ACT4-user-guide/ACT4-环境搭建指南.md)准备 `testgen`、`act` 等工具：

```bash
export ACT4_DIR="$WS/riscv-arch-test"
git clone https://github.com/riscv/riscv-arch-test.git "$ACT4_DIR"
cd "$ACT4_DIR"
git checkout 4e22036707f9218bd668a3b8a15c562259696e50
```

在 `testplans/priv/Exceptions.csv` 中可以找到 `vsse16.v` 的条目，分别属于 `Zve32x` 和 `Zve64x`。选择两个对应的用例：

- `ExceptionsZve32x_rv64-vsse16.v-00`
- `ExceptionsZve64x_rv64-vsse16.v-00`

### 3.2 生成并运行自检 ELF

下面的命令只生成这两个用例的子集（ACT4 使用 `xiangshan-kmhv2` 配置，构建时会调用 Sail 参考模型生成签名）：

```bash
testgen testplans -o tests --jobs 4 --extensions Exceptions
mkdir -p subset/priv/Exceptions
cp -R tests/env subset/
cp tests/priv/Exceptions/ExceptionsZve{32,64}x_rv64-vsse16.v-00.S subset/priv/Exceptions/
act config/cores/xiangshan/xiangshan-kmhv2/test_config.yaml -t subset -e Exceptions --debug -j 2
```

在缺陷版本的 emu 上运行生成的 ELF（这里不用差分测试，只运行自检程序本身）：

```bash
WORK=work/xiangshan-kmhv2
for name in ExceptionsZve{32,64}x_rv64-vsse16.v-00
do
    ELF="$WORK/elfs/priv/Exceptions/$name.elf"
    cat "$WORK/build/priv/Exceptions/$name.sig.trap_report"
    "$EMU" -i "$ELF" --no-diff -C 200000 > "$WORK/$name.log" 2>&1
    tail -n 15 "$WORK/$name.log"
done
```

### 3.3 调查结果与结论

检查生成的 ELF 后发现，两个用例中四处针对存储访问错误的 `vsse16.v` 都是**单元素**访问（`vl=1`）：

| 自检 ELF                                  | 存储 PC        | 存储前的向量设置  | 步长 |
| ----------------------------------------- | -------------- | ----------------- | ---- |
| `ExceptionsZve32x_rv64-vsse16.v-00.elf` | `0x80002d08` | `vl=1, e8, mf2` | 4    |
| 同上                                      | `0x80002d8c` | `vl=1, e16, m1` | 6    |
| 同上                                      | `0x80002e10` | `vl=1, e32, m1` | 2    |
| `ExceptionsZve64x_rv64-vsse16.v-00.elf` | `0x80001a30` | `vl=1, e64, m1` | −2  |

两个 ELF 在缺陷版本 `f3cc750` 的单核 `MinimalConfig` emu 上均以退出码 0 结束，日志开头打印 `RVCP-SUMMARY: TEST PASSED`。

继续检查生成器和 Sv/PMP 测试计划，确认当前 ACT4 没有多元素向量访问错误用例：

- [生成器源码][gen]中的 `cp_exceptionsv_address_fault` 固定以 `vl=1` 生成向量访问错误用例，因此 `Exceptions` 中相关向量 load/store 访问错误用例都只访问单个元素。
- `testplans/priv/Sv*.yaml`、`testplans/priv/PMP*.yaml` 以及 `tests/priv/Sv/`、`tests/priv/PMP/` 中目前只有标量访存指令（`lb/lh/lw/ld/sb/sh/sw/sd`、AMO、CBO 等），没有向量指令；`generators/testgen/src/testgen/priv/extensions/sv/` 和 `pmp/` 中也没有向量用例代码。
- `Ssnpm` / `Ssnpm_H` 的测试计划和生成器里虽然出现向量指令，但 `vl=2` 的向量探针用于指针掩码测试；故障地址检查使用标量 `lw`/`sw`，不是多元素向量 store 访问错误的 `mtval` 检查。

已向上游 `riscv-arch-test` 提交 [Issue #3497][upstream]（标题为 `[Feature]  Extend coverage for vector stores with multiple faulting elements`）。上游回复表示，多元素向量访问错误计划放到 Sv/PMP 测试中补充；截至本教程使用的 ACT4 提交 `4e220367`，Sv/PMP 中还没有实现这些向量用例。

> **上游回复：**
>
> [David Harris (@davidharrishmc)](https://github.com/davidharrishmc):
> The unprivileged vector tests make minimal assumptions about the memory map (just that there is one address that will fault), so it does not seem possible for a vector strided store to cause multiple faults. However, the Sv and PMP vector tests should be able to cause multiple faults. These test plans are still in development, and it's worth seeing if they might catch this issue.
>
> [Ryan Wolk (@fourth-bit)](https://github.com/fourth-bit):
>
> I'll cover that in the Sv and PMP vector tests

结论为**确认漏测**：

- **能否触发？** 已检查的四个存储访问错误片段都只有元素 0，不会出现元素 0 和元素 24 同时竞争异常的情况；生成器固定 `vl=1`，Sv/PMP 中也没有向量指令，因此当前 ACT4 没有能触发 #5943 的多元素用例。
- **能否检出？** 两个 `Exceptions` 用例都通过，但它们只访问单个元素，没有真正触发 `mtval` 错误，不能据此判断自检在错误地址出现时是否会失败。缺少的输入条件是多元素向量 store 访问错误；待上游在 Sv/PMP 中补测后，还需要检查新用例能否触发该错误以及自检是否检查 `mtval`/`vstart`。
- **上游进展：** 上游回复表示多元素访问错误会在 Sv/PMP 测试中补充，但目前尚未实现。等上游用例合入后，需要按本节步骤重新生成并运行 Sv/PMP 用例验证。

**这一节的产出（写进 02 材料）**：触发条件、ACT4 版本与配置、检查过的用例、运行结果、生成器与 Sv/PMP 调查、结论（已检出 / 证据不足 / 确认漏测）、上游 Issue 链接及回复，以及待上游补测后的验证条件。

---

## 第 4 步：提交 Bug 分析 PR

对应[《Bug 参与指南》第 4 步](../Bug参与指南/README.md#第-4-步提交-bug-分析-pr)。

### 4.1 整理 01、02、03 三份材料

对照任务单的「交付清单」，把前两步的证据整理成三份文档，放进机器人给出的提交目录 `xiangshan-course/docs/6-xiangshan-debug/xiangshan-issue-5943/`，并更新所属章节的 `VERSIONS.md`。文件名和目录结构以任务单及机器人提示为准。本目录已按 #5943 写好三份参考稿，贡献者可以直接对照结构和证据组织方式：[01-复现与RTL根因分析.md](./01-复现与RTL根因分析.md)、[02-测试条件与ACT4覆盖调查.md](./02-测试条件与ACT4覆盖调查.md)、[03-分析交付与PR提交.md](./03-分析交付与PR提交.md)。

| 材料                                  | 本例应包含的内容                                                                                                                                                                                                                                                                                                   |
| ------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| **01 复现与 RTL 根因分析**      | 缺陷版本 `f3cc750`、配置 `MinimalConfig`（`StoreQueueSize=20`、`VSMergeBufferSize=8`）；原始 ELF 的 SHA-256、difftest 日志；`vl=25` 复现结果与运行条件；波形关键事件；RTL 根因（`StoreQueue.scala` 的 `selectOldest`、`VSplit.scala`、`VMergeBuffer.scala`，PR #6108 修复）；待验证项            |
| **02 测试条件与 ACT4 覆盖调查** | 触发条件合取式；ACT4 提交 `4e220367`、配置 `xiangshan-kmhv2`；两个自检 ELF 及四处 `vl=1` 存储指令；两个 ELF 均 `TEST PASSED`；`cp_exceptionsv_address_fault` 固定 `vl=1`；Sv/PMP 测试计划与用例无向量指令；结论“确认漏测”；上游 Issue #3497 链接及回复（多元素访问错误计划在 Sv/PMP 补充，尚未实现） |
| **03 分析交付与 PR 提交**       | 复现、根因、覆盖调查的结论汇总；证据链接；待验证项；交付 PR 链接和评审进展                                                                                                                                                                                                                                         |

触发条件可以按“上下文配置、指令（操作码和操作数）、微架构、时间”四个维度写成合取式，方便复现和评审核对：

```text
mstatus.MPP=11（M 模式，异常入口值）
∧ satp=0（关闭地址翻译）
∧ mstatus.VS=11（向量扩展开启）
∧ VLEN=128
∧ pmpaddr0=0x3fffffffffff（写入 -1）、pmpcfg0=0x1f（NAPOT、R/W/X=1、L=0，全地址放行）
∧ 元素地址 0x19..0x31 不在可写存储区，平台上报存储访问错误
∧ vsse16.v v20,(s3),t4，机器码 0x0bd9da27
∧ s3=0x19，t4=1
∧ vl=25、vtype.SEW=8、vtype.LMUL=2、vstart=0、vm=1（无掩码）
∧ 存储队列深度为 20 项
∧ VSplit 将 vsse16.v 拆成多个存储 uop，按 sqIdx=issueUop.sqIdx+splitIdx 分配队列项
∧ 元素 0 和元素 24 的存储访问错误都进入 StoreExceptionBuffer
∧ StoreExceptionBuffer.selectOldest 用环形 sqIdx 的 isAfter 比较异常先后，跨 20 项回绕后误选元素 24
∧ 25 个元素的存储请求连续进入 20 项环形存储队列，写入 20 项后 sqIdx 发生回绕
∧ 在 selectOldest 选择异常时，元素 0 和元素 24 的异常候选同时有效
⇒ 规范期望：mcause=7，mepc=0x800023dc，vstart=0，mtval=0x19（首元素地址）；
   缺陷版本实际：mtval=0x31（末元素地址）
```

> 注：`mstatus.MPP` 是异常入口保存的先前特权级，`mret` 后会被置为最低特权级（本配置下为 0）；这里的 `mstatus.MPP=11` 指异常入口时的值，表示异常来自 M 模式。

**本次 PR 只允许在提交目录内新增或修改文件，并更新所属章节的 `VERSIONS.md`。**

### 4.2 提交 XiangShanLab 交付 PR

Fork [XiangShanLab](https://github.com/OpenXiangShan/XiangShanLab)，从最新 `master` 创建分支，提交一个**非草稿 PR** 到 `OpenXiangShan/XiangShanLab` 的 `master`。每个 PR 只关联一个任务，PR 正文单独一行写 `Refs #任务单号`，再简述复现方法、根因、ACT4 覆盖结论和待验证项。假设任务单是 `#320`，正文可以这样写：

```text
Refs #320

在香山缺陷版本 f3cc750 的单核 MinimalConfig（StoreQueueSize=20、VSMergeBufferSize=8）上运行 vsse16.v，保持基址 0x19 和步长 1 不变。vl=1 时 mtval 为首元素地址 0x19；改为 vl=25 后首元素仍触发访问错误，mtval 却记录了末元素地址 0x31。
根因指向 StoreExceptionBuffer.selectOldest 用环形 sqIdx 比较异常先后，跨 20 项队列回绕后选错最早异常；上游 PR #6108 已改为按 (robIdx, uopIdx) 比较。
抽查的两个 ACT4 自检 ELF 均通过，但相关片段只访问单个元素（vl=1）；生成器 cp_exceptionsv_address_fault 固定 vl=1，Sv/PMP 测试计划和用例中也只有标量访存指令，现有 ACT4 无法触发多元素向量存储访问错误，结论为确认漏测。已提交上游 Issue #3497，上游回复计划在 Sv/PMP 中补充多元素用例，目前尚未实现。
```

---

## 第 5 步：申请验收并跟进评审

对应[《Bug 参与指南》第 5 步](../Bug参与指南/README.md#第-5-步申请验收并跟进评审)。

1. 回到**原 Bug 任务单**，贴出交付 PR 链接，并对照交付清单说明完成情况。
2. 单独评论申请验收。假设交付 PR 是 `#326`：

   ```text
   /complete #326
   ```
3. 机器人会初检提交目录、文档和 PR 关联。未通过时按提示修正后重新发送 `/complete #交付PR号`。
4. PR 关联成功后，回复评审意见并在原分支补充材料，同时在 03 材料里记录评审进展。两位维护者批准当前版本后，任务进入 `bug-task/ready`。
5. 维护者合并 PR 后，机器人将任务标记为 `bug-task/completed` 并关闭任务单。

详细验收规则见[《如何参与 XiangShanLab 社区任务》](../../task-participation.md#bug-分析任务-task--bug-task)。

---

<a id="tools"></a>

## 辅助工具速查：XiangShanLab tools

仓库的 [`tools/`](../../../tools/README.md) 目录提供了一组面向香山 Bug 分析的 Codex/agent skill 和配套脚本、数据，认领任务时可以按阶段查询使用。它们主要是给 agent 读取的 `SKILL.md`（含 `references/`、`scripts/`），不是直接运行的命令行工具；工具输出只作辅助，交付结论仍以本教程中实际运行得到的日志、波形和源码证据为准。

| 使用场景                   | 工具入口                                                                                                                                                                                                                                                 | 在 #5943 里可以怎么用                                                                                                                                                           |
| -------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 查 Issue、PR 与修复历史    | [`tools/xiangshan-bugs-analyzer/`](../../../tools/xiangshan-bugs-analyzer/)（`fetch-xiangshan-bugs/SKILL.md`、`kunminghu-bugs/`、`xiangshan-bug-lib/`）                                                                                           | 查 #5943 的 issue/PR 记录，确认缺陷提交、引入提交 `2bec9bdd` 和修复 PR #6108；`xs-bug-replay.py` 可自动搭建环境复现 issue                                                   |
| 读 RTL 源码                | [`tools/xiangshan-code-analyzer/`](../../../tools/xiangshan-code-analyzer/skills/analyze-xiangshan-kunminghu/SKILL.md)                                                                                                                                  | 分析 `StoreQueue.scala` 的 `selectOldest`、`VSplit.scala`、`VMergeBuffer.scala` 的数据通路和队列行为，要求给出文件行号与信号名                                          |
| 定位 difftest 失败         | [`tools/xiangshan-debug/difftest-tracer/SKILL.md`](../../../tools/xiangshan-debug/difftest-tracer/SKILL.md)、[`bug-fixer/SKILL.md`](../../../tools/xiangshan-debug/bug-fixer/SKILL.md)                                                                 | 从 `diff.log`、`seeds_894_.elf` 和反汇编找出最早分歧点，区分 DUT/参考模型/测试问题；`bug-fixer` 可做复现→波形→最小补丁的双向验证                                        |
| 波形分析                   | [`tools/analyze-xiangshan-wavekit/SKILL.md`](../../../tools/analyze-xiangshan-wavekit/SKILL.md)、[`tools/wavekit-xslab/`](../../../tools/wavekit-xslab/)、[`tools/xiangshan-wave-analysis/SKILL.md`](../../../tools/xiangshan-wave-analysis/SKILL.md) | 用 wavekit 读取 VCD/FST，按 PC `0x800023dc` 追踪提交路径、查 ROB 提交 PC 与 CSR 的 `mcause`/`mepc`/`mtval`；`xiangshan-wave-analysis` 提供前端/后端/访存/异常分域参考 |
| 提取触发条件、构造复现场景 | [`tools/scenarios-extractor/skills/SKILL.md`](../../../tools/scenarios-extractor/skills/SKILL.md) + [`tools/verification-driver/skills/`](../../../tools/verification-driver/skills/)                                                                  | 把“向量存储拆分 + 环形存储队列回绕”整理成触发条件、期望观察、失败特征和 checker，帮助写最小程序和 02 材料的合取式                                                             |
| 查 ISA 与安全规范          | [`tools/specification-analyzer/riscv-security-hc-spec/SKILL.md`](../../../tools/specification-analyzer/riscv-security-hc-spec/SKILL.md)、[`tools/riscv-skill-pack/SKILL.md`](../../../tools/riscv-skill-pack/SKILL.md)                                 | 查向量精确异常、`mtval` 等规范依据和相关扩展状态，写 02 材料时引用                                                                                                            |

使用时注意：

- 部分 `SKILL.md` 里的默认源码/波形路径是其他人的目录，使用时显式传入你自己的 `$XS_DIR`、反汇编和波形路径。
- 本地 bug 数据可能不是最新的，可先按 `fetch-xiangshan-bugs` 重新抓取，或在 GitHub 上核对。
- 工具是可选辅助，不是 Bug 分析任务的交付要求；引用工具结论前先用本教程的命令复跑确认。

---

## 常见问题

| 现象                                                        | 原因与处理                                                                                                                           |
| ----------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------ |
| `make emu` 在 `difftest` 目录下找 `SimTop.sv` 失败    | 没设置 `NOOP_HOME`。执行 `export NOOP_HOME="$XS_DIR"` 后重试                                                                     |
| 日志里的 `Commit SHA` 不是 `f3cc750109` 或 `dirty: 1` | 当前源码不是缺陷提交或有本地改动。重新 `git checkout f3cc750109cc2a0ff6c12a920221f1a5a324bc75`，确认 `git status` 干净后重新编译 |
| 换成默认配置后不复现                                        | 正常现象。本问题只在 `MinimalConfig`（`StoreQueueSize=20`）下复现，见 Issue 评论                                                 |
| `--dump-wave-full` 没有生成波形                           | emu 构建时没有加 `EMU_TRACE=1`。执行 `make clean` 后带 `EMU_TRACE=1` 重新编译                                                  |
| ACT4 ELF 运行异常                                           | 运行自检 ELF 用 `--no-diff`；`--diff` 是给需要 NEMU 参考库对照的程序用的                                                         |

[issue]: https://github.com/OpenXiangShan/XiangShan/issues/5943
[rev]: https://github.com/OpenXiangShan/XiangShan/commit/f3cc750109cc2a0ff6c12a920221f1a5a324bc75
[src]: https://github.com/OpenXiangShan/XiangShan/tree/f3cc750109cc2a0ff6c12a920221f1a5a324bc75
[build]: https://github.com/OpenXiangShan/XiangShan/blob/f3cc750109cc2a0ff6c12a920221f1a5a324bc75/README.md
[config]: https://github.com/OpenXiangShan/XiangShan/blob/f3cc750109cc2a0ff6c12a920221f1a5a324bc75/src/main/scala/top/Configs.scala#L83
[split]: https://github.com/OpenXiangShan/XiangShan/blob/f3cc750109cc2a0ff6c12a920221f1a5a324bc75/src/main/scala/xiangshan/mem/vector/VSplit.scala#L488-L496
[merge]: https://github.com/OpenXiangShan/XiangShan/blob/f3cc750109cc2a0ff6c12a920221f1a5a324bc75/src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala#L272-L300
[old]: https://github.com/OpenXiangShan/XiangShan/blob/f3cc750109cc2a0ff6c12a920221f1a5a324bc75/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala#L108-L136
[intro]: https://github.com/OpenXiangShan/XiangShan/commit/2bec9bddf90fa1ddd2690f344ef3f34e4346bb9e
[pr]: https://github.com/OpenXiangShan/XiangShan/pull/6108
[new]: https://github.com/OpenXiangShan/XiangShan/blob/9045e0633128bd6486859a6bbe97f96633a5da4f/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala#L108-L131
[act4rev]: https://github.com/riscv/riscv-arch-test/commit/4e22036707f9218bd668a3b8a15c562259696e50
[gen]: https://github.com/riscv/riscv-arch-test/blob/4e22036707f9218bd668a3b8a15c562259696e50/generators/testgen/src/testgen/coverpoints/vector/exceptions.py#L289-L323
[upstream]: https://github.com/riscv/riscv-arch-test/issues/3497
