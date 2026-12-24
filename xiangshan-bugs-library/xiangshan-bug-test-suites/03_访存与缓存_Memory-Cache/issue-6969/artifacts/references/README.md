# Reference 信息：issue-6969

本文件记录 `issue-6969` 的参考模型与辅助运行库信息。`artifacts/references/` 下的 reference 二进制不进入 Git 仓库；本地使用时请按下列目标路径准备匹配文件。

## Issue

- 编号：`6969`
- 标题：BitmapCache: flush-cycle refill sets bcv but not the data
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6969>

## Reference

- 模型：`selfcheck`
- 说明：无带 bitmap checking 的 NEMU 参考库；本次 RTL 运行使用 --no-diff，与程序自身退出 PC/自检及附件 README 中的 expected/actual 表核对。

## 参考文件

- 无：本 issue 不包含需要排除的 reference 二进制文件。
