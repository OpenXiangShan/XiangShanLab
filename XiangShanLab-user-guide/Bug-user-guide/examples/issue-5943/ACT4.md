# 02 测试条件与 ACT4 覆盖调查｜香山 #5943

[任务示例](../README.md) · [01 复现与根因](./README.md#3-rtl-根因分析) · [参与指南第 3 节](../../Bug参与指南/README.md#3-调查-act4-测试覆盖) · [02 模板](../../templates/bug-analysis/02-测试条件与ACT4覆盖调查模板.md)

**覆盖结论为“证据不足”。** 两个自检 ELF 中，四处针对存储访问错误的 `vsse16.v` 都只请求一个元素。即使处理器总是选择最后一个元素，单元素用例也会得到正确地址。两个自检 ELF 在缺陷版本上均通过；要判断 ACT4 是否漏检，还需要观察错误地址出现时的自检结果。

## 4. 测试触发条件提取

[01 的对照实验](./README.md#只改变向量长度做对照)把基址固定在 `0x19`。当 `vl=25` 时，软件可以通过异常值寄存器区分元素 0 和元素 24。将这个现象写成架构测试时，判据取决于平台对精确异常和故障地址的规定。

| 测试要素 | 从 #5943 提取的条件 |
| --- | --- |
| 规范依据 | RISC-V ISA 手册 20240411 版的 [Vector Strided Instructions、Precise vector traps][vector] 和 [Machine Trap Value][machine]。元素 `i` 的起始地址是 `B + i × S`，步长 `S` 以字节计。 |
| 初始状态 | M 模式，向量状态开启，`vstart=0`，`e8,m2`，实际 `vl=25`。平台支持精确向量异常，并为此次存储访问错误报告故障地址。 |
| 关键操作 | 无掩码执行 `vsse16.v v20,(s3),t4`，基址 `B=0x19`，步长 `S=1`。每个元素写两个字节，首元素从第一个字节起就无写权限，后续元素也会触发访问错误。 |
| 允许的结果 | 首元素无法完成。异常入口应读到 `mcause=7`、`mepc` 指向目标存储、`vstart=0`、`mtval=0x19`。 |
| 错误判据 | 异常原因和 PC 一致，但读到元素 24 的地址 `0x31`。自检应在地址比较处报告失败。对照组 `vl=1` 应读到 `0x19`。 |

本例的基址为奇数，相邻元素的访问范围重叠。若平台先报告地址非对齐异常（`mcause=6`），或允许为这类异常返回 `mtval=0`，需要按该平台规则另定判据。存储队列深度用于解释香山为何触发错误，通用测试用软件可见的异常现场判定结果。

## 5. ACT4 现有测试覆盖调查

### 调查范围

本次使用 [riscv-arch-test 提交 `4e220367`][rev]，从 `priv/Exceptions` 中选取两个 RV64 用例。ACT4 使用 [`xiangshan-kmhv2` 配置][cfg]，构建时自动调用 Sail 生成参考签名。该配置对应香山 `e7bab53` 的 `KunminghuV2Config`，本例的缺陷版本为 `f3cc750` 的单核 `MinimalConfig`。下文将参考签名和缺陷版本的运行记录分别列出。[平台说明][platform]

| 检查对象 | 证据 | 对触发条件的影响 |
| --- | --- | --- |
| 测试计划 | [Exceptions.csv 第 714、715 行][plan] | `vsse16.v` 分属 Zve32x 和 Zve64x，合计覆盖四种 SEW。 |
| 覆盖模型 | [Zve32x 的 SEW=8 覆盖组][cg] | `cp_exceptionsv_address_fault` 交叉检查有效的 `vtype` 和故障基址。`std_trap_vec` 要求 `vl != 0`，单元素也满足。 |
| 测试生成器 | [向量访问错误参数][generator] | 对该覆盖点传入 `vl=1`。平台定义的[故障地址][address]通过[存储地址宏][store]传入，值为 `0x39800000`。 |

### 自检 ELF 和参考签名

下表的 PC 来自最终 `.elf.objdump`，异常结果来自对应的 `.sig.trap_report`。四条指令均位于 `cp_exceptionsv_address_fault_store_sew*` 标签。表中只列存储访问错误，紧随其后的加载访问错误另有 PC 和异常号。

| 自检 ELF | 存储 PC | 存储前的向量设置 | 步长 | Sail 签名中的 `scause / stval` |
| --- | --- | --- | --- | --- |
| `ExceptionsZve32x_rv64-vsse16.v-00.elf` | `0x80002d08` | `vl=1, e8, mf2` | 4 | `7 / 0x39800000` |
| 同上 | `0x80002d8c` | `vl=1, e16, m1` | 6 | `7 / 0x39800000` |
| 同上 | `0x80002e10` | `vl=1, e32, m1` | 2 | `7 / 0x39800000` |
| `ExceptionsZve64x_rv64-vsse16.v-00.elf` | `0x80001a30` | `vl=1, e64, m1` | −2 | `7 / 0x39800000` |

**检查位置。** 01 的手写程序在 M 模式读取 `mtval`。这两个 ACT4 用例的参考异常进入 S/HS 模式，处理程序读取 `stval`。Zve32x 自检 ELF 在 `0x80006e30` 读取实测值，在 `0x80006e34` 取出参考值，在 `0x80006e38` 执行 `beq`。Zve64x 对应的比较位置为 `0x80004e38`。[CSR 映射][csr] · [异常签名处理][handler]

**地址不同会怎样？** 以 Zve32x 为例。若第一次比较不相等，程序还会判断异常类型、客户机地址标志和地址翻译状态。对于非客户机、关闭翻译的存储访问错误，若两个地址都在镜像 `[0x80000000, 0x80033000)` 之外，检查仍可通过。例如，将 `0x19` 和 `0x31` 代入这段逻辑，`0x80006e84` 的分支会跳到 `skp_Stval`。这是从反汇编推导的结果，四条单元素用例的参考地址均为 `0x39800000`。[比较宏][macro] · [镜像外地址分支][outside]

### 缺陷版本运行记录

两个自检 ELF 都在缺陷版本 `f3cc750` 的单核 `MinimalConfig` EMU 上运行。两者均退出码 0，日志开头打印 `RVCP-SUMMARY: TEST PASSED`；执行的是单元素存储访问错误片段，没有出现多元素竞争，因此不能说明 #5943 的同一错误被触发或检出。

| 香山版本 | 配置与 ELF | 实际输入、执行路径与结果 | 自检结果、首个失败位置及日志 |
| --- | --- | --- | --- |
| 缺陷版本 `f3cc750` 单核 `MinimalConfig` | `xiangshan-kmhv2` 生成的 `ExceptionsZve32x_rv64-vsse16.v-00.elf` | 四处存储访问错误片段均 `vl=1`，每处只写一个元素；EMU 退出码 0 | `RVCP-SUMMARY: TEST PASSED`，未进入失败分支；日志第 12 行 |
| 同上 | `ExceptionsZve64x_rv64-vsse16.v-00.elf` | 单元素存储访问错误；EMU 退出码 0 | `RVCP-SUMMARY: TEST PASSED`，未进入失败分支；日志第 12 行 |

<details>
<summary>复查两个自检 ELF 的生成与运行命令</summary>

在上述 ACT4 提交的独立工作目录中，使用已按 [ACT4 环境搭建指南](../../../ACT4-user-guide/ACT4-环境搭建指南.md)准备并激活的环境。`EMU` 指向 [01 使用的模拟器](./README.md#2-bug-复现)。`subset` 为本次新建的用例目录。

```bash
testgen testplans -o tests --jobs 4 --extensions Exceptions
mkdir -p subset/priv/Exceptions
cp -R tests/env subset/
cp tests/priv/Exceptions/ExceptionsZve{32,64}x_rv64-vsse16.v-00.S subset/priv/Exceptions/
act config/cores/xiangshan/xiangshan-kmhv2/test_config.yaml -t subset -e Exceptions --debug -j 2
WORK=work/xiangshan-kmhv2
for name in ExceptionsZve{32,64}x_rv64-vsse16.v-00
do
    ELF="$WORK/elfs/priv/Exceptions/$name.elf"
    cat "$WORK/build/priv/Exceptions/$name.sig.trap_report"
    "$EMU" -i "$ELF" --no-diff -C 200000 > "$WORK/$name.log" 2>&1
    tail -n 15 "$WORK/$name.log"
done
```

</details>

### 覆盖结论

- **能否触发？** 已核对的四个存储访问错误片段只有元素 0，无法产生 #5943 中两个地址竞争的情形。两个自检 ELF 在缺陷版本上均通过，未观察到错误地址。
- **能否检出？** 已运行的两个用例只执行单元素存储访问，没有出现错误地址，不能据此判断自检在错误地址出现时是否会失败。还缺少多元素用例的运行结果，以及同一运行中“已出现错误地址”和“自检如何处理该地址”这两项证据。
- **还要查什么？** `Zve32x`、`Zve64x`、`SsstrictZve32x` 和 `SsstrictZve64x` 的计划也列出 `vsse16.v`。还需核实目标配置选中的其他用例和共享该异常路径的向量存储，重点查多元素访问错误及实际执行的比较分支。[其他测试计划][plans]

当前结论为**证据不足**，继续在本节补充调查记录。若有用例因同一错误失败，记录失败 PC 和日志。若确认漏测，向 ACT4 上游提交 Issue，记录维护者对缺口和补测方案的回复。[03 分析交付与 PR 提交草稿](./delivery.md)

[vector]: https://github.com/riscv/riscv-isa-manual/blob/20240411/src/v-st-ext.adoc
[machine]: https://github.com/riscv/riscv-isa-manual/blob/20240411/src/machine.adoc
[rev]: https://github.com/riscv/riscv-arch-test/commit/4e22036707f9218bd668a3b8a15c562259696e50
[plan]: https://github.com/riscv/riscv-arch-test/blob/4e22036707f9218bd668a3b8a15c562259696e50/testplans/priv/Exceptions.csv#L714-L715
[cg]: https://github.com/riscv/riscv-arch-test/blob/4e22036707f9218bd668a3b8a15c562259696e50/coverpoints/priv/Exceptions_coverage.svh#L82037-L82072
[generator]: https://github.com/riscv/riscv-arch-test/blob/4e22036707f9218bd668a3b8a15c562259696e50/generators/testgen/src/testgen/coverpoints/vector/exceptions.py#L291-L322
[csr]: https://github.com/riscv/riscv-arch-test/blob/4e22036707f9218bd668a3b8a15c562259696e50/tests/env/rvtest_trap_handler.h#L594-L613
[handler]: https://github.com/riscv/riscv-arch-test/blob/4e22036707f9218bd668a3b8a15c562259696e50/tests/env/rvtest_trap_handler.h#L2590-L2595
[macro]: https://github.com/riscv/riscv-arch-test/blob/4e22036707f9218bd668a3b8a15c562259696e50/tests/env/signature.h#L328-L340
[outside]: https://github.com/riscv/riscv-arch-test/blob/4e22036707f9218bd668a3b8a15c562259696e50/tests/env/signature.h#L270-L291
[platform]: https://github.com/riscv/riscv-arch-test/blob/4e22036707f9218bd668a3b8a15c562259696e50/config/cores/xiangshan/README.md
[cfg]: https://github.com/riscv/riscv-arch-test/blob/4e22036707f9218bd668a3b8a15c562259696e50/config/cores/xiangshan/xiangshan-kmhv2/test_config.yaml
[address]: https://github.com/riscv/riscv-arch-test/blob/4e22036707f9218bd668a3b8a15c562259696e50/config/cores/xiangshan/xiangshan-kmhv2/rvmodel_macros.h#L66-L69
[store]: https://github.com/riscv/riscv-arch-test/blob/4e22036707f9218bd668a3b8a15c562259696e50/tests/env/check_defines.h#L62-L63
[plans]: https://github.com/riscv/riscv-arch-test/tree/4e22036707f9218bd668a3b8a15c562259696e50/testplans
