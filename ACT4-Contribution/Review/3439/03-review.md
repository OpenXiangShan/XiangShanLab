# ACT4 上游评审意见｜#3439 开发指南中的 NEEDS_SIGNATURE

## 一、评审概况

**评审对象与范围**　[香山任务 #226](https://github.com/OpenXiangShan/XiangShanLab/issues/226) · [上游 PR #3439](https://github.com/riscv/riscv-arch-test/pull/3439/files) · 评审人 @Derek0119

评审提交为 `adf7de7fb5ba07e4c1893d954f91793af75332ab`。本单覆盖整个 PR，核对 [DeveloperGuide.md](https://github.com/riscv/riscv-arch-test/blob/adf7de7fb5ba07e4c1893d954f91793af75332ab/docs/DeveloperGuide.md#L129-L205) 新增的字段说明与 ACT4 实际构建行为是否一致。

**总体结论**　未发现需要修改的文档错误。省略字段和显式设置 `true` 时，目标用例的产物种类一致。设置 `false` 后，四个签名阶段的文件均未出现，最终 ELF 仍然生成。

| 评审方向 | 检查范围、结论与依据 |
|---|---|
| ISA 规范一致性 | 此字段控制测试构建。PR 仅改开发指南，未改变指令语义。 |
| Test Plan（测试计划） | 未修改测试计划。用缺省、开启和关闭三组输入核对文档所述分支。 |
| Coverpoint（覆盖点） | PR 未改变覆盖点，未评估 Zba 指令覆盖率。 |
| Test Generator（测试生成器） | 使用 `-o tests` 保留手工编辑的测试头，未验证重新生成测试的行为。 |
| Assembly Test（汇编用例） | 在同一份 [Zba-sh3add.uw-00.S](https://github.com/riscv/riscv-arch-test/blob/adf7de7fb5ba07e4c1893d954f91793af75332ab/tests/rv64i/Zba/Zba-sh3add.uw-00.S) 上只调整测试头。关闭签名仅用于验证构建路径，不能据此推断该用例仍能独立检错。 |
| 香山 DUT 验证 | 未在香山上执行最终 ELF，未采集 RTL 波形。此次文档核对关注主机端构建产物。 |
| PR 回归验证 | 本 PR 仅改文档。在指定提交上对照三种字段设置，未对父提交另做构建或执行全量回归。 |

### 源码依据

[字段定义](https://github.com/riscv/riscv-arch-test/blob/adf7de7fb5ba07e4c1893d954f91793af75332ab/framework/src/act/parse_test_constraints.py#L45-L55) 将 `NEEDS_SIGNATURE` 映射为布尔字段，默认值为 `True`。[签名任务分支](https://github.com/riscv/riscv-arch-test/blob/adf7de7fb5ba07e4c1893d954f91793af75332ab/framework/src/act/build_plan.py#L203-L285) 先构建签名 ELF，运行 Sail 生成签名，再由 ACT4 将其处理为 `.results`。

[最终编译任务](https://github.com/riscv/riscv-arch-test/blob/adf7de7fb5ba07e4c1893d954f91793af75332ab/framework/src/act/build_plan.py#L288-L317) 在开启时通过 `SIGNATURE_FILE` 引用预期结果，关闭时改用 `RVTEST_NOSIG` 并移除该文件依赖。宏选择依据源码确认，本轮手工记录没有完整的编译命令行。

### 手工验证与证据

使用 RISC-V GCC 15.2.0、GNU objdump 2.45、Sail 0.17.1 和 [spike-rv64-max 配置](https://github.com/riscv/riscv-arch-test/blob/adf7de7fb5ba07e4c1893d954f91793af75332ab/config/spike/spike-rv64-max/test_config.yaml)。每轮先在目标源文件配置头中手工设置表中条件，再执行对应命令。三个输出目录相互独立。

```bash
# 第一轮：省略字段
make -o tests elfs CONFIG_FILES=config/spike/spike-rv64-max/test_config.yaml EXTENSIONS=Zba WORKDIR=work/default

# 第二轮：保存配置行 # NEEDS_SIGNATURE: true 后执行
make -o tests elfs CONFIG_FILES=config/spike/spike-rv64-max/test_config.yaml EXTENSIONS=Zba WORKDIR=work/true

# 第三轮：将同一行改为 # NEEDS_SIGNATURE: false 后执行
make -o tests elfs CONFIG_FILES=config/spike/spike-rv64-max/test_config.yaml EXTENSIONS=Zba WORKDIR=work/false
```

分别在三个目录执行 `find`，按文件名 `Zba-sh3add.uw-00.*` 筛选。下表省略公共文件名前缀。签名文件位于各组的 `spike-rv64-max/build/rv64i/Zba/`，最终 ELF 位于 `spike-rv64-max/elfs/rv64i/Zba/`。

| 测试头设置 | 签名阶段的文件 | 最终程序 | 总数 |
|---|---|---|---:|
| 省略 | `.sig.elf`、`.sig.log`、`.sig`、`.results` | `.elf` | 5 |
| `true` | `.sig.elf`、`.sig.log`、`.sig`、`.results` | `.elf` | 5 |
| `false` | 无 | `.elf` | 1 |

该对照仅确认目标用例的产物种类，未比较文件内容。其他 Zba 用例仍可能调用 Sail。

## 二、上游评审意见

I found no discrepancy between the proposed documentation and the build behavior at `adf7de7fb5ba07e4c1893d954f91793af75332ab`. The metadata parser defaults `NEEDS_SIGNATURE` to `True`. The build plan selects `RVTEST_NOSIG` and removes the dependency on the processed signature when the field is false.

I built `Zba-sh3add.uw-00.S` under `spike-rv64-max` in three separate work directories. Omitting the field and setting it to `true` both produced the signature ELF, log, signature, processed results, and final ELF. With `false`, I found only the final ELF for this test. I checked the artifact lists without comparing their contents or running the final ELF on a DUT.
