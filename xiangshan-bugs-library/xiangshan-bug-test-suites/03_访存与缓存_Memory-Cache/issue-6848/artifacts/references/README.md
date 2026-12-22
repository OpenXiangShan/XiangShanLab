# Reference 信息：issue-6848

本文件记录 `issue-6848` 的参考模型与辅助运行库信息。`artifacts/references/` 下的 reference 二进制不进入 Git 仓库；本地使用时请按下列目标路径准备匹配文件。

## Issue

- 编号：`6848`
- 标题：PTW stage1Hit reuses stale fault state and lets an out-of-range GPA read an unrelated page
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6848>

## Reference

- 模型：`nemu`
- 声明路径：`artifacts/references/ready-nemu.so`
- Commit 来源：description.md 仅记录 ready-to-run/riscv64-nemu-interpreter-so；NEMU 源提交未单独记录。
- Commit 验证：`false`
- SHA256：`3e9d63c31d2cd68ec68d55fa9df56ec990ce9a9fd3a8e59709ecb92f21176c40`
- SHA256 验证：`true`
- 大小：`572816`
- 说明：description.md 指定现有 ready-to-run/riscv64-nemu-interpreter-so；NEMU 源提交未单独记录。

## 参考文件


### `artifacts/references/ready-nemu.so`

- 目标路径：`artifacts/references/ready-nemu.so`
- 模型：`nemu`
- SHA256：`3e9d63c31d2cd68ec68d55fa9df56ec990ce9a9fd3a8e59709ecb92f21176c40`
- 大小：`572816 bytes (559.39 KiB)`
- 文件类型：ELF 64-bit LSB shared object, x86-64, version 1 (SYSV), dynamically linked, BuildID[sha1]=e4b73b57950a2c7eb82ff2845ac37757de8d724b, not stripped
- 链接方式：`dynamic`
- 依赖库：`libc.so.6`、`libgcc_s.so.1`、`libm.so.6`、`libstdc++.so.6`
