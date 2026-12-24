# 香山 Bug 分析与 ACT4 覆盖调查实践示例

## 香山 Issue #5943｜向量存储异常时，处理器应该报告哪个地址？

[香山技术 Issue #5943](https://github.com/OpenXiangShan/XiangShan/issues/5943) 记录了一处异常地址差异。执行同一条向量存储指令后，参考模型报告 `mtval=0x19`，香山报告 `mtval=0x31`。这两个值分别对应哪个元素？现有 ACT4 测试能否检出同一错误？

| 示例 | 对应材料 | 当前结论 |
| --- | --- | --- |
| [Bug 复现与 RTL 根因分析](./issue-5943/README.md) | [01 第 1～3 节](../templates/bug-analysis/01-Bug复现与RTL根因分析模板.md) | **已复现。** 在 `MinimalConfig` 下，`vl=25` 时地址错误，`vl=1` 时自检通过；窗口波形确认目标指令提交和异常现场 `mtval=0x31`。RTL 根因由源码和修复补丁推断，存储队列内部信号仍待补采波形，修复版本仍待验证。 |
| [测试条件与 ACT4 覆盖调查](./issue-5943/ACT4.md) | [02 第 4、5 节](../templates/bug-analysis/02-测试条件与ACT4覆盖调查模板.md) | **证据不足。** 已检查部分生成汇编和地址比较逻辑；两个自检 ELF 均为单元素用例，在缺陷版本上通过，还需核对其他候选用例。 |
| [分析交付与 PR 提交](./issue-5943/delivery.md) | [03 第 6 节](../templates/bug-analysis/03-分析交付与PR提交模板.md) | **交付草稿。** 汇总复现、根因和覆盖调查的当前结论与待验证项；尚无关联任务单、交付 PR 或评审记录。 |

## 复现程序

本例用手写自检程序复现香山 Bug，改变向量长度做对照。判断 ACT4 能否检出同一错误，需要查看 ACT4 现有用例的执行记录和自检结果。

在 `Bug-user-guide` 目录执行 `make -C examples/issue-5943` 构建复现程序。[汇编源码](./issue-5943/vsse16-mtval.S) · [链接脚本](./issue-5943/link.ld) · [Makefile](./issue-5943/Makefile) · [运行与对照](./issue-5943/README.md#只改变向量长度做对照)

[指南首页](../README.md) · [Bug 参与指南](../Bug参与指南/README.md) · [00「Bug 分析三份交付物写作指南」](../templates/bug-analysis/00-Bug分析三份交付物写作指南.md)
