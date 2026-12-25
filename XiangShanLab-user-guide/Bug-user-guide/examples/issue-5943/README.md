# 香山 Issue #5943｜Bug 复现与 RTL 根因分析

对应[《Bug 参与指南》第 1、2 节](../../Bug参与指南/README.md#1-复现-bug-并分析波形)和 [01「Bug 复现与 RTL 根因分析」](../../templates/bug-analysis/01-Bug复现与RTL根因分析模板.md)。本例保留了原程序的差分测试和手写自检程序的对照结果，并用窗口波形核对了异常现场。

**分析结论**　缺陷版本在 `MinimalConfig` 下报告了末元素的地址。波形确认目标指令在 ROB 提交，并在异常入口记录了 `mcause=7`、`mepc=0x800023dc`、`mtval=0x31`。源码和修复补丁指向存储异常选择逻辑；采集窗口不含存储队列内部信号，首次选错请求的周期仍待补采波形验证。

## 1. 任务背景与问题描述

[香山技术 Issue #5943][issue] 记录了同一条向量存储指令的两种异常地址。参考模型给出 `0x19`，香山给出 `0x31`。根据正文中的 `mtval different`、此前的 `exception pc` 和评论中的运行记录，可以还原以下条件。

| 线索 | 可以据此确认的事实 | 来源 |
| --- | --- | --- |
| 差分报错 | Difftest 在 `0x80002328` 报告 `mtval` 不同，参考值为 `0x19`，实际值为 `0x31` | [正文日志][issue] |
| 异常指令 | 最后一条异常记录的 PC 为 `0x800023dc`，指令编码为 `0x0bd9da27`。参考现场中 `mepc` 指向该指令，`mcause=7` 表示存储或 AMO 访问错误 | [正文日志][issue] |
| 输入 | `s3=0x19`，`t4=1`，实际 `vl=25`。向量配置指令的提交记录显示写入寄存器 `s3` 的值为 `0x19` | [正文与提交记录][issue] |
| 版本 | 报告者在 `kunminghu-v2` 的提交 `f3cc750109cc2a0ff6c12a920221f1a5a324bc75` 上复现 | [对应提交][rev] |
| 运行条件 | 单核 `MinimalConfig`，使用同版本附带的 NEMU 参考库。报告者更换为默认配置后未观察到同一现象 | [构建和运行命令][commands]、[配置对照][comparison] |

**复现判据**　在上述提交和配置下运行原程序，确认 `0x800023dc` 处的向量存储指令触发访问错误。若参考模型报告 `mtval=0x19`，香山报告 `mtval=0x31`，即可确认复现了同一问题。

## 2. Bug 复现

| 复现环境 | 实际使用的版本与来源 | 与已有记录的差异 |
| --- | --- | --- |
| 香山 RTL 与配置 | 提交 `f3cc750109`，单核 `MinimalConfig`（`StoreQueueSize=20`、`VSMergeBufferSize=8`） | 与报告者一致 |
| 模拟器与参考环境 | 由同一提交构建的 trace-enabled `MinimalConfig` EMU（SHA-256 `be249681a901c8bef7d1a691f2e3d75792b4a705daf1c7300e2d3aa9de46bfce`）；NEMU `e79a6313ecb0` | 使用同版本参考库 |
| 程序与工具链 | 原始附件 `seeds_894_.elf`（SHA-256 `b97093606ec12e03d63d92a7916594e53f7dd0a28f82207898a84a1900cb8ad7`）；GNU `riscv64-unknown-elf` 工具链 | 原程序未修改 |

### 检查原始附件，计算两个地址

在 `Bug-user-guide` 目录打开 Bash。下面的命令下载 Issue 正文中 `To Reproduce` 下的[公开附件][zip]，只提取其中的 ELF，并查看相关指令。使用浏览器下载时，把压缩包保存到 `$BUG_DIR/testcase.zip` 后从 `unzip` 继续。

```bash
BUG_DIR=$(mktemp -d "$PWD/issue-5943.XXXXXX")
curl -fL https://github.com/user-attachments/files/27588521/testcase.zip -o "$BUG_DIR/testcase.zip"
unzip -l "$BUG_DIR/testcase.zip"
PROGRAM="$BUG_DIR/seeds_894_.elf"
unzip -p "$BUG_DIR/testcase.zip" seeds_894_.elf > "$PROGRAM"
sha256sum "$PROGRAM"
riscv64-unknown-elf-objdump -d "$PROGRAM" > "$BUG_DIR/program.disasm"
grep -iE '^[[:space:]]*0*800023(28|88|dc):' "$BUG_DIR/program.disasm"
```

本次提取的 ELF 为 40,840 字节，SHA-256 为 `b97093606ec12e03d63d92a7916594e53f7dd0a28f82207898a84a1900cb8ad7`。

| 程序地址 | 指令 | 怎样使用这条证据 |
| --- | --- | --- |
| `0x80002328` | `amomin.w.aq s10,s8,(t6)` | 对应 Difftest 输出的报错位置。继续对照异常记录。 |
| `0x80002388` | `vsetivli s3,25,e8,m2,tu,mu` | 请求 25 个元素，把实际长度写入 `s3`，后面又用它作基址。 |
| `0x800023dc` | `vsse16.v v20,(s3),t4` | PC 和编码都与异常记录一致。该指令按字节步长写入 16 位元素。 |

从元素 0 开始，元素 `i` 的起始地址为 `s3 + i × t4`。本例第一个元素访问 `0x19..0x1a`，最后一个元素的起始地址为 `0x19 + 24 × 1 = 0x31`。维护者在[定位评论][cause]中提到了队列大小和异常选择器。评论中的元素编号与日志有出入，这里的编号按实际 `vl`、基址和步长计算。

该环境下首元素就会触发访问错误。在精确向量异常且平台为此错误报告故障地址的条件下，应记录首元素的出错地址 `0x19`。NEMU 给出了这个值。香山给出的值恰好落在末元素上，接下来要验证长度是否影响结果。[向量访存与精确异常][vector] · [机器态异常值寄存器][machine]

### 用原程序复跑差分测试

将 `XS_DIR` 指向该版本的香山源码目录，`EMU` 指向单核 `MinimalConfig` 模拟器。需要自行构建时，参照[该版本的说明][build]和[报告者的构建命令][commands]。也可以直接运行[手写自检程序](#只改变向量长度做对照)。

```bash
REF_SO="$XS_DIR/ready-to-run/riscv64-nemu-interpreter-so"
sha256sum "$EMU" "$REF_SO" "$PROGRAM"
"$EMU" -b 0 -e 0 -i "$PROGRAM" --diff "$REF_SO" > "$BUG_DIR/diff.log" 2>&1
printf 'exit=%s\n' "$?"
grep -iE 'exception pc .*800023dc|mtval different|ABORT at pc' "$BUG_DIR/diff.log"
```

本次复跑时 EMU 退出码为 1，异常指令位于 `0x800023dc`，`mtval` 的参考值为 `0x19`、实际值为 `0x31`。这些字段与原始报告一致。若只看到提前退出，先看日志中的第一条错误，核对程序是否到达目标指令。

**关键日志**　差分日志在 `pc=0x80002328` 报告 `mtval different`（`right=0x19`，`wrong=0x31`）；最后一条异常记录为 `[31] exception pc 0x800023dc inst 0bd9da27 cause 7`，随后 `ABORT at pc=0x80002328`，`instrCnt=2047`、`cycleCnt=18342`。

### 只改变向量长度做对照

直接改原程序里 `vsetivli` 的立即数会同时影响向量长度和基址。[手写自检程序](./vsse16-mtval.S)用 `t0` 接收实际长度，单独固定 `s3=0x19` 和 `t4=1`。它用标签 `faulting_store` 确认异常来自目标指令，再检查 `mtval`。串口和退出指令适配本例的香山 EMU。

在 `Bug-user-guide` 目录中，准备支持 RV64GCV 的 GNU 交叉工具链。将 `EMU` 指向上述缺陷版本的单核 `MinimalConfig` 模拟器。以下命令在同一个 Bash 终端执行。

```bash
EXAMPLE="$PWD/examples/issue-5943"
OUT="$PWD/build/issue-5943"
make -C "$EXAMPLE"
"$EMU" -i "$OUT/vsse16-mtval.elf" --no-diff -C 200000 > "$OUT/vl25.log" 2>&1
printf 'exit=%s\n' "$?"
grep -E 'BUG #5943|PASS:|FAIL:|CHECK:|HIT .*TRAP' "$OUT/vl25.log"
```

只把 `TEST_VL` 改成 1，在单独的目录中生成对照程序。

```bash
SHORT="$OUT/vl1"
make -C "$EXAMPLE" OUT="$SHORT" CPPFLAGS=-DTEST_VL=1
"$EMU" -i "$SHORT/vsse16-mtval.elf" --no-diff -C 200000 > "$SHORT/vl1.log" 2>&1
printf 'exit=%s\n' "$?"
grep -E 'BUG #5943|PASS:|FAIL:|CHECK:|HIT .*TRAP' "$SHORT/vl1.log"
```

| 输入 | 本次自检输出 | EMU 结果 | 能说明什么 |
| --- | --- | --- | --- |
| `vl=25` | `BUG #5943: mtval=0x31` | `HIT BAD TRAP`，退出码 1 | 手写自检程序也能观察到末元素地址 |
| `vl=1` | `PASS: mtval=0x19` | `HIT GOOD TRAP`，退出码 0 | 只有一个元素时，异常地址符合预期 |

若看到 `CHECK`，检查实际向量长度、异常原因和异常 PC。若看到 `FAIL`，说明读到了其他地址，需要另行记录。两组实验说明向量长度会影响本例结果。定位错误发生在哪一级，还需要检查异常地址的传递过程。

### 用窗口波形核对异常现场

在缺陷版本的 trace-enabled `MinimalConfig` EMU 上复跑同一 ELF 并采集波形。分析按 `TOP.clock` 上升沿采样，保留了窗口 cycles `16582..18396` 的派生 VCD（`seeds_894_.elf-nemu_window.vcd`）；完整波形在分析后已清理。

| 关键事件 | 日志周期与波形时间 | 信号全名与有效条件 | 预期值 | 实测值及未知位 |
| --- | --- | --- | --- | --- |
| 目标指令在 ROB 提交 | cycle 18185–18195、18249；窗口 `16582..18396` | `TOP.SimTop.cpu.l_soc.core_with_l2.core.backend.inner_ctrlBlock.rob.io_commits_info_2_debug_pc[49:0]`（18185–18187）、`io_commits_info_1_debug_pc[49:0]`（18188–18195）、`io_commits_info_0_debug_pc[49:0]`（18249），上升沿 | `0x800023dc` | `0x800023dc`，与反汇编 `0bd9da27` 对应 |
| 异常现场更新 CSR | cycle 18392–18393；`csr.io_valid` 在 18395–18396 有效 | `TOP.SimTop.endpoint.csr.io_bits_mcause`、`io_bits_mepc`、`io_bits_mtval`，上升沿 | `mcause=7`、`mepc=0x800023dc`、`mtval=0x19` | `mcause=7`、`mepc=0x800023dc`、`mtval=0x31` |

窗口内只采集 ROB 提交 PC、CSR 和 UART 等信号，未包含存储队列内部信号，因此无法从该窗口确定首次选错请求的周期，只能确认最终异常现场与差分日志一致。下一步需要补采包含 `StoreExceptionBuffer` 候选有效位、`sqIdx`、`uopIdx` 和 `fullva` 的波形。

## 3. RTL 根因分析

在公开源码中从存储异常的输出往回查，分别看一个条目内部怎样合并异常、多个请求之间怎样选出最早的异常。

| 代码位置 | 读到的判断 | 接下来要核对的值 |
| --- | --- | --- |
| [VSplit.scala][split] | 拆分存储时按 `issueUop.sqIdx + splitIdx` 分配存储队列索引 | 每个候选的元素编号、地址、`sqIdx` 及回绕标记 |
| [VMergeBuffer.scala][merge] | 同一条目已有异常时，更新还要满足 `entryElemIdx >= selElemIdx` 等条件 | 首元素所在条目的地址是否已在这里改变 |
| [StoreQueue.scala][old] | `StoreExceptionBuffer.selectOldest` 在两个有效候选之间用 `isAfter` 比较 `sqIdx`，选中请求的 `fullva` 成为异常地址 | 同时有效的候选属于哪条指令，选择器保留了哪个地址 |

[该配置][config]的存储队列有 20 项。结合[维护者的定位][cause]和旧代码，可以推断当候选跨度超过一圈时，环形队列索引可能把后面的元素排到前面。[修复 PR #6108][pr] 改为先比较 `robIdx`，同一条指令内再比较 `uopIdx`。[查看新选择条件][new]

**待验证的信号与修复效果**　已有窗口波形确认了最终异常现场，但没有包含存储队列内部信号。要确定首次选错请求的周期，需要补采同一程序的运行波形，按目标指令的 `robIdx` 对齐各请求，同时记录元素编号、`uopIdx`、`sqIdx`、有效位和地址。若合并条目仍保留首元素地址，而异常选择器改选末元素，就能把问题定位到跨请求选择。再在修复版本复跑两组输入，核对选中请求和最终 `mtval`。

### 现有 ACT4 测试能检出同一错误吗？

手写自检程序复现了香山的异常地址错误。要在 ACT4 中检出同一错误，现有用例需要让多个元素在不同地址触发访问错误，自检逻辑还要能区分首、末元素的地址。详见 [02「测试条件与 ACT4 覆盖调查」示例](./ACT4.md)。

[实践示例](../README.md) · [Bug 参与指南](../../Bug参与指南/README.md#2-分析-rtl-根因) · [01 交付模板](../../templates/bug-analysis/01-Bug复现与RTL根因分析模板.md) · [02 覆盖调查](./ACT4.md) · [03 交付](./delivery.md)

[issue]: https://github.com/OpenXiangShan/XiangShan/issues/5943
[zip]: https://github.com/user-attachments/files/27588521/testcase.zip
[rev]: https://github.com/OpenXiangShan/XiangShan/commit/f3cc750109cc2a0ff6c12a920221f1a5a324bc75
[commands]: https://github.com/OpenXiangShan/XiangShan/issues/5943#issuecomment-4420006201
[comparison]: https://github.com/OpenXiangShan/XiangShan/issues/5943#issuecomment-4437017998
[cause]: https://github.com/OpenXiangShan/XiangShan/issues/5943#issuecomment-4437990329
[vector]: https://docs.riscv.org/reference/isa/unpriv/v-st-ext.html
[machine]: https://docs.riscv.org/reference/isa/priv/machine.html
[build]: https://github.com/OpenXiangShan/XiangShan/blob/f3cc750109cc2a0ff6c12a920221f1a5a324bc75/README.md
[config]: https://github.com/OpenXiangShan/XiangShan/blob/f3cc750109cc2a0ff6c12a920221f1a5a324bc75/src/main/scala/top/Configs.scala#L83
[split]: https://github.com/OpenXiangShan/XiangShan/blob/f3cc750109cc2a0ff6c12a920221f1a5a324bc75/src/main/scala/xiangshan/mem/vector/VSplit.scala#L488-L496
[merge]: https://github.com/OpenXiangShan/XiangShan/blob/f3cc750109cc2a0ff6c12a920221f1a5a324bc75/src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala#L272-L300
[old]: https://github.com/OpenXiangShan/XiangShan/blob/f3cc750109cc2a0ff6c12a920221f1a5a324bc75/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala#L108-L136
[pr]: https://github.com/OpenXiangShan/XiangShan/pull/6108
[new]: https://github.com/OpenXiangShan/XiangShan/blob/9045e0633128bd6486859a6bbe97f96633a5da4f/src/main/scala/xiangshan/mem/lsqueue/StoreQueue.scala#L108-L131
