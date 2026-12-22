# Reference 信息：issue-6670

本文件记录 `issue-6670` 的参考模型与辅助运行库信息。`artifacts/references/` 下的 reference 二进制不进入 Git 仓库；本地使用时请按下列目标路径准备匹配文件。

## Issue

- 编号：`6670`
- 标题：Leaf PTE with PPN bits above the physical address width: access fault reported where the permission check must raise a page fault
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6670>

## Reference

- 模型：`nemu`
- 声明路径：`artifacts/references/ready-nemu-4cf9983.so`
- Commit 验证：`false`
- SHA256：`9188e7dda30709962f0bfbc1dd87cea73d88a18c92c30892f93ed529c22def43`
- SHA256 验证：`false`
- 大小：`1497032`
- 说明：issue 使用 bundled ready-to-run NEMU interpreter（4cf9983）作为 difftest 参考，并报告 Spike 与 NEMU 行为一致（s3/s4/s5 分别为 15/13/12，s6 为 5）。本包已校验 .so 的 SHA256；其源码 commit 无法仅由二进制独立证明，故 commit_verified=false。本包仅直接运行 bundled NEMU，未单独运行 Spike。
- 预期特征：mcause page-fault vs access-fault mismatch at 0x800020ea / 0x40003000 (s3 15 vs 7; s4 13 vs 5; s5 12 vs 1)

## 参考文件


### `artifacts/references/ready-nemu-4cf9983.so`

- 目标路径：`artifacts/references/ready-nemu-4cf9983.so`
- 模型：`nemu`
- SHA256：`9188e7dda30709962f0bfbc1dd87cea73d88a18c92c30892f93ed529c22def43`
- 大小：`1497032 bytes (1.43 MiB)`
- 文件类型：ELF 64-bit LSB shared object, x86-64, version 1 (SYSV), dynamically linked, BuildID[sha1]=aa235b4ec5ce7ae2c5201c8040c9b659774f73e6, not stripped
- 链接方式：`dynamic`
- 依赖库：`libc.so.6`、`libgcc_s.so.1`、`libz.so.1`
