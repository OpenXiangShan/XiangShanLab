# Reference 信息：issue-7016

本文件记录 `issue-7016` 的参考模型与辅助运行库信息。`artifacts/references/` 下的 reference 二进制不进入 Git 仓库；本地使用时请按下列目标路径准备匹配文件。

## Issue

- 编号：`7016`
- 标题：[kunminghu-v2] vle8ff.v incorrectly modifies vl when element 0 raises a page fault
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/7016>

## Reference

- 模型：`selfcheck`
- 说明：无包内 NEMU 参考库；本次 RTL 运行使用 --no-diff 与自检断言复核 C/T/V/H/S 输出，并通过 u_inv15（H=S=0x0f）与 ctl_u_ok（H=S=0x10）对照判定。原始附件中另有 NEMU difftest 日志（vl different at pc=0x2b60132e6430, right=0x10, wrong=0xf）可作参考。

## 参考文件

- 无：本 issue 不包含需要排除的 reference 二进制文件。
