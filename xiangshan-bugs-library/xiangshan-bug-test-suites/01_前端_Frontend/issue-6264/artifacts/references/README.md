# Reference 信息：issue-6264

本文件记录 `issue-6264` 的参考模型与辅助运行库信息。`artifacts/references/` 下的 reference 二进制不进入 Git 仓库；本地使用时请按下列目标路径准备匹配文件。

## Issue

- 编号：`6264`
- 标题：Sequential fetch fall-through across Sv39 canonical boundary does not raise instruction page fault
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6264>

## Reference

- 模型：`nemu`
- 声明路径：`artifacts/references/ready-nemu.so`
- Commit：`e79a6313ecb05b3beb85954baf555bcfe427eae9`
- Commit 来源：user_supplied_unverified
- Commit 验证：`false`
- SHA256：`4cf138520da175976d603b2b619dd216813fe2ac2b9a7dc73ddca11dbe090657`
- SHA256 验证：`true`
- 大小：`563312`

## 参考文件


### `artifacts/references/ready-nemu.so`

- 目标路径：`artifacts/references/ready-nemu.so`
- 模型：`nemu`
- SHA256：`4cf138520da175976d603b2b619dd216813fe2ac2b9a7dc73ddca11dbe090657`
- 大小：`563312 bytes (550.11 KiB)`
- 文件类型：ELF 64-bit LSB shared object, x86-64, version 1 (SYSV), dynamically linked, BuildID[sha1]=7da383d4604d619e071b1da0b00bd924cff13010, not stripped
- 链接方式：`dynamic`
- 依赖库：`libc.so.6`、`libgcc_s.so.1`、`libm.so.6`、`libstdc++.so.6`
