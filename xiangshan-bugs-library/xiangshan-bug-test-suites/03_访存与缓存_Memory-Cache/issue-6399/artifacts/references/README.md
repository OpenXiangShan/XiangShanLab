# Reference 信息：issue-6399

本文件记录 `issue-6399` 的参考模型与辅助运行库信息。`artifacts/references/` 下的 reference 二进制不进入 Git 仓库；本地使用时请按下列目标路径准备匹配文件。

## Issue

- 编号：`6399`
- 标题：`mtval` mismatch on scalar store access fault after a vector store access fault
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6399>

## Reference

- 模型：`nemu`
- 声明路径：`artifacts/references/ready-nemu.so`
- Commit：`79b303160c8b64f940ce8a709edc1f456d713f2e`
- Commit 来源：XiangShan e12436c7c 的 ready-to-run 子模块 99e62ba96112 提交信息记录 NEMU commit 79b303160c8b64f940ce8a709edc1f456d713f2e；ready-to-run git object 已核对，但 NEMU 二进制内嵌 commit 无法从独立 NEMU 仓库对象验证
- Commit 验证：`false`
- SHA256：`8bcd3ebd3d21bb26f386b4734ff0be28898873f2b35d901c9c6f4718279f46cb`
- SHA256 验证：`false`
- 大小：`567480`
- 分类：ready-to-run bundled NEMU interpreter for the exact RTL commit
- 说明：使用触发版本 e12436c7c 对应 ready-to-run 子模块 99e62ba 提供的 riscv64-nemu-interpreter-so，而非其他 issue 中的旧参考库。

## 参考文件


### `artifacts/references/ready-nemu.so`

- 目标路径：`artifacts/references/ready-nemu.so`
- 模型：`nemu`
- SHA256：`8bcd3ebd3d21bb26f386b4734ff0be28898873f2b35d901c9c6f4718279f46cb`
- 大小：`567480 bytes (554.18 KiB)`
- 文件类型：ELF 64-bit LSB shared object, x86-64, version 1 (SYSV), dynamically linked, BuildID[sha1]=67fd676a4bba8c818a98dcefa7fbc6c721feda52, not stripped
- 链接方式：`dynamic`
- 依赖库：`libc.so.6`、`libgcc_s.so.1`、`libm.so.6`、`libstdc++.so.6`
