# 01 复现与 RTL 根因分析

> 说明：本文件以香山 Issue #5943 为例，给出 Bug 分析任务 01 材料的参考写法。实际交付时请替换成自己任务的版本、日志和证据；文中示例任务单号 `#320`、交付 PR 号 `#326` 均为假设编号。

## 1. 任务与缺陷信息

| 项目       | 内容                                                                                         |
| ---------- | -------------------------------------------------------------------------------------------- |
| 香山 Issue | [#5943](https://github.com/OpenXiangShan/XiangShan/issues/5943)                              |
| 缺陷提交   | [`f3cc750109`](https://github.com/OpenXiangShan/XiangShan/commit/f3cc750109cc2a0ff6c12a920221f1a5a324bc75) |
| 引入提交   | [`2bec9bdd`](https://github.com/OpenXiangShan/XiangShan/commit/2bec9bddf90fa1ddd2690f344ef3f34e4346bb9e)（PR #5292） |
| 修复 PR    | [#6108](https://github.com/OpenXiangShan/XiangShan/pull/6108)（修复提交 [`9045e063`](https://github.com/OpenXiangShan/XiangShan/commit/9045e0633128bd6486859a6bbe97f96633a5da4f)） |
| 配置       | `MinimalConfig`：`StoreQueueSize=20`、`VSMergeBufferSize=8`                                  |
| 复现程序   | Issue 附件 `seeds_894_.elf`                                                                  |
| 运行条件   | M 模式（异常入口 `mstatus.MPP=11`）、`satp=0`、`mstatus.VS=11`、`VLEN=128`、PMP 全地址放行 |

## 2. 缺陷现象

在缺陷版本 `f3cc750109` 的 `MinimalConfig` 上执行向量存储指令 `vsse16.v`：

- `vl=1` 时，只有一个元素触发访问错误，`mtval` 为首元素地址 `0x19`；
- `vl=25` 时，元素 0 到元素 24 都访问不可写物理地址，首元素仍然触发访问错误，但 `mtval` 变成了末元素地址 `0x31`。

按 RISC-V 规范，访问错误应报告首个触发异常的元素地址，即 `mtval=0x19`，而不是 `0x31`。

## 3. 复现步骤

### 3.1 构建缺陷版本 emu

```bash
export XS_DIR="$HOME/XiangShan"
export NOOP_HOME="$XS_DIR"
git clone https://github.com/OpenXiangShan/XiangShan.git "$XS_DIR"
cd "$XS_DIR"
git checkout f3cc750109cc2a0ff6c12a920221f1a5a324bc75
make init
make emu CONFIG=MinimalConfig NUM_CORES=1 EMU_TRACE=1
export EMU="$XS_DIR/build/emu"
```

确认日志中的 `Commit SHA` 为 `f3cc750109` 且 `dirty: 0`，确保运行的是缺陷提交、没有本地改动。

### 3.2 用 Issue 原始程序复现（difftest）

从 Issue 附件下载并提取 `seeds_894_.elf`：

```bash
cd "$WS"
curl -fL https://github.com/user-attachments/files/27588521/testcase.zip -o testcase.zip
unzip -p testcase.zip seeds_894_.elf > seeds_894_.elf
sha256sum seeds_894_.elf
```

本次文件大小为 40,840 字节，SHA-256 为：

```text
b97093606ec12e03d63d92a7916594e53f7dd0a28f82207898a84a1900cb8ad7
```

运行差分测试：

```bash
cd "$XS_DIR"
"$EMU" -b 0 -e 0 -i "$WS/seeds_894_.elf" \
  --diff ready-to-run/riscv64-nemu-interpreter-so > "$WS/diff.log" 2>&1
echo "exit=$?"
grep -iE 'Commit SHA|exception pc .*800023dc|mtval different|ABORT at pc|instrCnt' "$WS/diff.log"
```

关键日志：

```text
Core  0's Commit SHA is: f3cc750109, dirty: 0
[31] exception pc 00000000800023dc inst 0bd9da27 cause 0000000000000007 <--
mtval different at pc = 0x0080002328, right = 0x0000000000000019, wrong = 0x0000000000000031
Core 0: ABORT at pc = 0x80002328
Core-0 instrCnt = 2047, cycleCnt = 18342, IPC = 0.111602
```

日志说明：

- 最后一条异常记录位于 `0x800023dc`，指令编码 `0bd9da27` 对应 `vsse16.v v20,(s3),t4`；
- `cause=7` 表示存储访问错误；
- 参考模型期望 `mtval=0x19`（元素 0），香山实际给出 `mtval=0x31`（元素 24）；
- 差分测试在 `0x80002328` 处 ABORT，退出码为 1。

反汇编确认关键指令：

| 程序地址       | 指令                           | 说明                                                              |
| -------------- | ------------------------------ | ----------------------------------------------------------------- |
| `0x80002388` | `vsetivli s3,25,e8,m2,tu,mu` | 设置 `vl=25`，并把实际长度写进 `s3`（后面又用 `s3` 当基址） |
| `0x800023dc` | `vsse16.v v20,(s3),t4`       | 触发异常的向量存储指令                                            |

### 3.3 复现结果确认

Issue 原始 ELF 在缺陷版本 emu 上稳定复现：`vl=25` 时元素 0 到元素 24 共 25 个请求访问不可写物理地址，首元素已经触发存储访问错误，但实际 `mtval` 为末元素地址 `0x31`；参考模型和规范期望首元素地址 `0x19`。

程序启动时执行 `pmpaddr0=-1`、`pmpcfg0=0x1f`（`A=NAPOT`、`R/W/X=1`、`L=0`，读回 `pmpaddr0=0x3fffffffffff`），PMP 对全地址空间放行；且当前为 M 模式，未锁定的 PMP 条目不会拦截 M 模式访问。因此该存储访问错误来自元素地址 `0x19..0x31` 不在平台可写存储区，不是 PMP 拦截。

`vl=1` 时只有元素 0 一个请求，异常地址只能是 `0x19`；ACT4 中现有的单元素 `vsse16.v` 用例及其结论见 02 材料。触发条件对比说明，该缺陷与多元素访问及存储队列回绕有关。

## 4. 波形核对

使用带 trace 的 emu 复跑原始程序并导出波形：

```bash
"$EMU" -i "$WS/seeds_894_.elf" \
  --diff "$XS_DIR/ready-to-run/riscv64-nemu-interpreter-so" \
  -C 200000 --dump-wave-full --wave-path="$WS/seeds_894_.elf.vcd" \
  > "$WS/wave.log" 2>&1
ls -lh "$WS/seeds_894_.elf.vcd"
```

在 `TOP.clock` 上升沿采样，观察到：

| 观察目标     | 信号（以本版本为例）                                                                                         | 观察结果                                      |
| ------------ | ------------------------------------------------------------------------------------------------------------ | --------------------------------------------- |
| 指令提交 PC  | `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_0_debug_pc[49:0]` 等 | 目标 PC `0x800023dc` 在 cycle 18185–18195、18249 出现 |
| 异常现场     | `TOP.SimTop.endpoint.csr.io_bits_mcause`、`io_bits_mepc`、`io_bits_mtval`                                  | `mcause=7`、`mepc=0x800023dc`、`mtval=0x31`   |
| 串口输出     | `TOP.SimTop.difftest_uart_out_ch[7:0]`、`TOP.SimTop.difftest_uart_out_valid`                              | 可用于核对程序输出                            |

波形中的异常现场与差分日志一致，确认 `mtval=0x31` 不是日志解析问题，而是处理器实际写入了末元素地址。

## 5. RTL 根因分析

### 5.1 相关代码

在 `f3cc750109` 源码中重点检查三处：

| 代码位置                                                                                                                         | 作用                                                                                                                     |
| -------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------ |
| [`VSplit.scala` L488-L496](https://github.com/OpenXiangShan/XiangShan/blob/f3cc750109cc2a0ff6c12a920221f1a5a324bc75/src/main/scala/xiangshan/mem/vector/VSplit.scala#L488-L496) | 向量存储拆分时，为每个拆分出的 uop 分配存储队列索引 `sqIdx = issueUop.sqIdx + splitIdx`                                   |
| [`VMergeBuffer.scala` L272-L300](https://github.com/OpenXiangShan/XiangShan/blob/f3cc750109cc2a0ff6c12a920221f1a5a324bc75/src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala#L272-L300) | 同一条目内已有异常时，更新需满足 `entryElemIdx >= selElemIdx` 等条件，按元素编号保留最早异常                               |
| [`StoreQueue.scala` L108-L136](https://github.com/OpenXiangShan/XiangShan/blob/f3cc750109cc2a0ff6c12a920221f1a5a324bc75/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala#L108-L136) | `StoreExceptionBuffer.selectOldest` 在两个有效候选之间用 `isAfter` 比较 `sqIdx`，被选中请求的 `fullva` 成为异常地址       |

### 5.2 错误产生过程

1. `MinimalConfig` 下存储队列深度为 **20 项**。
2. 本例 `vl=25`，`vsse16.v` 需要访问元素 0 到元素 24，共 25 个存储请求。
3. `VSplit` 把这些请求拆分后写入 20 项的环形存储队列，`sqIdx` 必然发生回绕。
4. 元素 0 和元素 24 都触发访问错误，`StoreExceptionBuffer` 中同时存在两个候选。
5. `selectOldest` 直接比较环形 `sqIdx` 的 `isAfter` 关系，跨过队列一圈后不能正确表示“谁更早”，把元素 24 误判为更早的异常。
6. 最终写入 CSR 的 `mtval` 取了元素 24 的地址 `0x31`，而不是元素 0 的地址 `0x19`。

Issue 最初怀疑是 `VMergeBuffer` 覆盖了首元素地址；结合源码和上游修复看，问题实际出在跨条目的 `StoreExceptionBuffer.selectOldest` 选择逻辑。

### 5.3 上游修复

- 缺陷由提交 [`2bec9bdd`](https://github.com/OpenXiangShan/XiangShan/commit/2bec9bddf90fa1ddd2690f344ef3f34e4346bb9e)（PR #5292）引入；
- 修复 PR [#6108](https://github.com/OpenXiangShan/XiangShan/pull/6108)（提交 [`9045e063`](https://github.com/OpenXiangShan/XiangShan/commit/9045e0633128bd6486859a6bbe97f96633a5da4f)）改为先比较 `robIdx`，同一条指令内再比较 `uopIdx`。`robIdx` 是 ROB 中的指令顺序，`uopIdx` 是指令拆分后的微操作顺序，都不受环形队列回绕影响。

## 6. 结论与待验证项

**结论**：已确认 `vsse16.v` 在多元素访问错误场景下错误报告 `mtval`；原始 ELF 在缺陷版本上稳定复现，触发条件与 `vl=25`、存储队列回绕有关。

**待验证项**：

- 带存储队列内部信号（`StoreExceptionBuffer` 候选、`sqIdx`、`selectOldest` 选择结果、`fullva`）的波形，用于直接观察两个异常候选的竞争过程。

**交付附件建议**：

| 文件/内容           | 说明                                                       |
| ------------------- | ---------------------------------------------------------- |
| `diff.log`          | 原始 ELF 的 difftest 日志（提交时放入提交目录）            |
| 波形文件            | 原始程序波形；如文件过大，可附关键窗口截图和信号说明       |
