# Reference 信息：issue-6602

本文件记录 `issue-6602` 的参考模型与辅助运行库信息。`artifacts/references/` 下的 reference 二进制不进入 Git 仓库；本地使用时请按下列目标路径准备匹配文件。

## Issue

- 编号：`6602`
- 标题：vl=0 unit-stride vector loads (vle8/16/32/64.v, masked and unmasked) wrongly set mstatus.VS to Dirty on kunminghu-v2 — residual load path of #6561
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6602>

## Reference

- 模型：`nemu`
- 声明路径：`artifacts/references/ready-nemu.so`
- Commit：`b9801f058e14d28a860ef32d0d692fedce46ed67`
- Commit 来源：user_supplied_unverified
- Commit 验证：`false`
- SHA256：`7b5a235c9fa3406a82569d844e2d8c82201c1523c308f45956b84d3813d127cd`
- SHA256 验证：`true`
- 大小：`567384`

## 参考文件


### `artifacts/references/ready-nemu.so`

- 目标路径：`artifacts/references/ready-nemu.so`
- 模型：`nemu`
- SHA256：`7b5a235c9fa3406a82569d844e2d8c82201c1523c308f45956b84d3813d127cd`
- 大小：`567384 bytes (554.09 KiB)`
- 文件类型：ELF 64-bit LSB shared object, x86-64, version 1 (SYSV), dynamically linked, BuildID[sha1]=54444645e6d9b517153e00446378b079bf938813, not stripped
- 链接方式：`dynamic`
- 依赖库：`libc.so.6`、`libgcc_s.so.1`、`libm.so.6`、`libstdc++.so.6`
