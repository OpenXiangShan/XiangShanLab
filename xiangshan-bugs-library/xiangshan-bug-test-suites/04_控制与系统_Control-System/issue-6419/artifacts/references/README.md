# Reference 信息：issue-6419

本文件记录 `issue-6419` 的参考模型与辅助运行库信息。`artifacts/references/` 下的 reference 二进制不进入 Git 仓库；本地使用时请按下列目标路径准备匹配文件。

## Issue

- 编号：`6419`
- 标题：[Bug] dcsr.stopcount=1 does not stop minstret/mcycle in Debug Mode; only the instret/cycle read values are frozen
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6419>

## Reference

- 模型：`unknown`
- 分类：selfcheck
- 说明：issue 由代码审计与 ChiselTest 发现；本次在匹配 RTL 提交的 EMU 上通过 JTAG 进入 Debug Mode 并运行纯汇编自检程序，以 RESULT 行与随后的 HIT BAD TRAP 判定，未使用 difftest reference。
- 自检：`true`

## 参考文件

- 无：本 issue 不包含需要排除的 reference 二进制文件。
