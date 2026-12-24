# Reference 信息：issue-6681

本文件记录 `issue-6681` 的参考模型与辅助运行库信息。`artifacts/references/` 下的 reference 二进制不进入 Git 仓库；本地使用时请按下列目标路径准备匹配文件。

## Issue

- 编号：`6681`
- 标题：Address-specific hfence.gvma leaves the G-stage non-leaf page-table cache valid
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6681>

## Reference

- 模型：`nemu`
- 声明路径：`artifacts/references/ready-nemu.so`
- Commit：`38f4687bbf26f24045458bfac68b1620ead5bf48`
- Commit 来源：user_supplied_unverified
- Commit 验证：`false`
- SHA256：`a7c3c3e3ac927085d951a7499bdade019642968b69ef5f8d02fce3363609cfc7`
- SHA256 验证：`false`
- 大小：`572728`
- 说明：issue 使用 `--diff=<nemu>`；published NEMU SHA256 848dc936... 本地不可得。本次使用 ready-nemu.so（SHA256 a7c3c3e3...，commit 38f4687b 未独立验证），其在该指令给出 right=0x3333333333333333，与 issue 一致。
- 预期值：s2 = 0x3333333333333333

## 参考文件


### `artifacts/references/ready-nemu.so`

- 目标路径：`artifacts/references/ready-nemu.so`
- 模型：`nemu`
- SHA256：`a7c3c3e3ac927085d951a7499bdade019642968b69ef5f8d02fce3363609cfc7`
- 大小：`572728 bytes (559.30 KiB)`
- 文件类型：ELF 64-bit LSB shared object, x86-64, version 1 (SYSV), dynamically linked, BuildID[sha1]=52b0b7a584c532ecd36d5c7246f46e3c53c33268, not stripped
- 链接方式：`dynamic`
- 依赖库：`libc.so.6`、`libgcc_s.so.1`、`libm.so.6`、`libstdc++.so.6`
