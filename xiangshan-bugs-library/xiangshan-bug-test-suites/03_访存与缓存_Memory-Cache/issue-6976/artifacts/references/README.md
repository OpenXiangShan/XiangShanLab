# Reference 信息：issue-6976

本文件记录 `issue-6976` 的参考模型与辅助运行库信息。`artifacts/references/` 下的 reference 二进制不进入 Git 仓库；本地使用时请按下列目标路径准备匹配文件。

## Issue

- 编号：`6976`
- 标题：StoreQueue: `needCancel` misses the flush-itself case while `vecExceptionFlag` is set
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6976>

## Reference

- 模型：`selfcheck`
- 说明：无外部参考模型；通过 repro 在 60,000 周期上限内的永久等待与 control 的 HIT GOOD TRAP 对照进行判定。

## 参考文件

- 无：本 issue 不包含需要排除的 reference 二进制文件。
