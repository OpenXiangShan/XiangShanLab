# Reference 信息：issue-6885

本文件记录 `issue-6885` 的参考模型与辅助运行库信息。`artifacts/references/` 下的 reference 二进制不进入 Git 仓库；本地使用时请按下列目标路径准备匹配文件。

## Issue

- 编号：`6885`
- 标题：[Bug] Kunminghu-v2: Incorrect mtval2/htval for implicit VS PTE fetch faults due to instruction-fetch offsets
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6885>

## Reference

- 模型：`nemu`
- 声明路径：`artifacts/references/ready-nemu.so`
- Commit：`112f2fd1e68d1c8978f964f6a2846104dcd928e8`
- Commit 验证：`false`
- SHA256：`599c7d16d58bb63b421635ea24db9ea20bfbe725368a39a541eaba3481083283`
- SHA256 验证：`false`
- 大小：`558008`
- Config：`riscv64-xs-ref_defconfig`

## 参考文件


### `artifacts/references/ready-nemu.so`

- 目标路径：`artifacts/references/ready-nemu.so`
- 模型：`nemu`
- SHA256：`599c7d16d58bb63b421635ea24db9ea20bfbe725368a39a541eaba3481083283`
- 大小：`558008 bytes (544.93 KiB)`
- 文件类型：ELF 64-bit LSB shared object, x86-64, version 1 (SYSV), dynamically linked, BuildID[sha1]=5ee4d075ef5075e6353b0cfe9b305eeb7abe901e, not stripped
- 链接方式：`dynamic`
- 依赖库：`libc.so.6`、`libgcc_s.so.1`、`libm.so.6`、`libstdc++.so.6`
