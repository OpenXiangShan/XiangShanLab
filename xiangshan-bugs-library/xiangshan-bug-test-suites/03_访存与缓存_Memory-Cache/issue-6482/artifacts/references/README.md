# Reference 信息：issue-6482

本文件记录 `issue-6482` 的参考模型与辅助运行库信息。`artifacts/references/` 下的 reference 二进制不进入 Git 仓库；本地使用时请按下列目标路径准备匹配文件。

## Issue

- 编号：`6482`
- 标题：Stale mtval after consecutive same-direction RVV memory access faults
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6482>

## Reference

- 模型：`nemu`
- 声明路径：`artifacts/references/ready-nemu.so`
- Commit：`b9801f058e14d28a860ef32d0d692fedce46ed67`
- Commit 来源：ready-to-run@5a63554d67d7a73b404938f80c1b8e92476f7638 commit message; blob hash matches package ready-nemu.so
- Commit 验证：`false`
- SHA256：`7b5a235c9fa3406a82569d844e2d8c82201c1523c308f45956b84d3813d127cd`
- SHA256 验证：`false`
- 大小：`567384`
- 分类：ready-to-run bundled NEMU interpreter for the exact RTL commit
- 说明：使用触发版本 5d39341327 对应 ready-to-run 子模块 5a63554d 提供的 riscv64-nemu-interpreter-so；包内 ready-nemu.so 与该提交 git blob 完全一致。

## 参考文件


### `artifacts/references/ready-nemu.so`

- 目标路径：`artifacts/references/ready-nemu.so`
- 模型：`nemu`
- SHA256：`7b5a235c9fa3406a82569d844e2d8c82201c1523c308f45956b84d3813d127cd`
- 大小：`567384 bytes (554.09 KiB)`
- 文件类型：ELF 64-bit LSB shared object, x86-64, version 1 (SYSV), dynamically linked, BuildID[sha1]=54444645e6d9b517153e00446378b079bf938813, not stripped
- 链接方式：`dynamic`
- 依赖库：`libc.so.6`、`libgcc_s.so.1`、`libm.so.6`、`libstdc++.so.6`
