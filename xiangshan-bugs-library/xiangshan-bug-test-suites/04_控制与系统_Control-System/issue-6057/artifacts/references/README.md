# Reference 信息：issue-6057

本文件记录 `issue-6057` 的参考模型与辅助运行库信息。`artifacts/references/` 下的 reference 二进制不进入 Git 仓库；本地使用时请按下列目标路径准备匹配文件。

## Issue

- 编号：`6057`
- 标题：Illegal-instruction `mtval` uses a younger instruction encoding instead of the faulting instruction
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6057>

## Reference

- 模型：`spike`
- 声明路径：`artifacts/references/ready-spike.so`
- Commit 验证：`false`
- SHA256：`45329fdec4c8ae8cfd3f931cdd2636745d0575c6179cc4cc0f90576c340442eb`
- SHA256 验证：`true`
- 大小：`9960808`
- 来源说明：issue 报告的 Spike commit 40a76fd18e7bea5b8a29b4f12b195f14ec7c4958 在本地仓库及 ready-to-run 历史中均无对象；本次按精确 RTL commit b381818d 的 ready-to-run 子模块 ba2253e6 提取 riscv64-spike-so，与保留的 ready-spike.so 逐字节一致，其构建来源提交 4869618 明确记录 Spike commit 611a62b7cee89447ae722b1fb5e55bf9b9ff4297。未声称使用 40a76fd1。
- 报告 Commit：`40a76fd18e7bea5b8a29b4f12b195f14ec7c4958`
- 报告 Commit 是否使用：`false`
- Ready-to-run Commit：`ba2253e6f3433747d101d74669d46eda86adf836`
- Ready-to-run Bump Commit：`4869618365b3be663a2849e808de0d5f4954a854`

## 参考文件


### `artifacts/references/host-shim/libstdc++.so.6`

- 目标路径：`artifacts/references/host-shim/libstdc++.so.6`
- 模型：`host-shim`
- SHA256：`de57417c8e20b73e1ae1ad25ac52ecee0f1c39ce5557f4169263a70a0c07fcc6`
- 大小：`2592224 bytes (2.47 MiB)`
- 文件类型：ELF 64-bit LSB shared object, x86-64, version 1 (GNU/Linux), dynamically linked, BuildID[sha1]=57a9dd43a3235c9d3e79061b1d6305ac556a754e, stripped
- 链接方式：`dynamic`
- 依赖库：`libc.so.6`、`libgcc_s.so.1`、`libm.so.6`

### `artifacts/references/ready-spike.so`

- 目标路径：`artifacts/references/ready-spike.so`
- 模型：`spike`
- SHA256：`45329fdec4c8ae8cfd3f931cdd2636745d0575c6179cc4cc0f90576c340442eb`
- 大小：`9960808 bytes (9.50 MiB)`
- 文件类型：ELF 64-bit LSB shared object, x86-64, version 1 (GNU/Linux), dynamically linked, BuildID[sha1]=1910ce9fc2da252ad16464ad5bbfbec1031bb285, not stripped
- 链接方式：`dynamic`
- 依赖库：`libc.so.6`、`libgcc_s.so.1`、`libm.so.6`、`libstdc++.so.6`
