# Reference 信息：issue-6497

本文件记录 `issue-6497` 的参考模型与辅助运行库信息。`artifacts/references/` 下的 reference 二进制不进入 Git 仓库；本地使用时请按下列目标路径准备匹配文件。

## Issue

- 编号：`6497`
- 标题：mip.LCOFIP counter-overflow request is dropped when it coincides with a CSR write to mip/sip (mhpmevent.OF=1 but LCOFIP never set)
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6497>

## Reference

- 模型：`nemu`
- 声明路径：`artifacts/references/ready-nemu.so`
- Commit：`67da68a2590e3402d81729c7f9103fb1041fff80`
- Commit 来源：XiangShan 2e148b41d5 的 ready-to-run 子模块 e79a6313ecb0 提交信息记录 NEMU commit 67da68a2590e3402d81729c7f9103fb1041fff80；issue Environment 同样给出该 NEMU commit id；无法从独立 NEMU 仓库对象验证二进制内嵌 commit
- Commit 验证：`false`
- SHA256：`4cf138520da175976d603b2b619dd216813fe2ac2b9a7dc73ddca11dbe090657`
- SHA256 验证：`false`
- 大小：`563312`
- 分类：ready-to-run bundled NEMU interpreter for the exact RTL commit
- 说明：使用触发版本 2e148b41d5 对应 ready-to-run 子模块 e79a6313ecb0 提供的 riscv64-nemu-interpreter-so。

## 参考文件


### `artifacts/references/ready-nemu.so`

- 目标路径：`artifacts/references/ready-nemu.so`
- 模型：`nemu`
- SHA256：`4cf138520da175976d603b2b619dd216813fe2ac2b9a7dc73ddca11dbe090657`
- 大小：`563312 bytes (550.11 KiB)`
- 文件类型：ELF 64-bit LSB shared object, x86-64, version 1 (SYSV), dynamically linked, BuildID[sha1]=7da383d4604d619e071b1da0b00bd924cff13010, not stripped
- 链接方式：`dynamic`
- 依赖库：`libc.so.6`、`libgcc_s.so.1`、`libm.so.6`、`libstdc++.so.6`
