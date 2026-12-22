# Reference 信息：issue-6259

本文件记录 `issue-6259` 的参考模型与辅助运行库信息。`artifacts/references/` 下的 reference 二进制不进入 Git 仓库；本地使用时请按下列目标路径准备匹配文件。

## Issue

- 编号：`6259`
- 标题：Variant of HLV.WU ignores SPVP=VU effective privilege for final PMP checks found on NEMU
- 链接：<https://github.com/OpenXiangShan/XiangShan/issues/6259>

## Reference

- 模型：`nemu`
- 声明路径：`artifacts/references/ready-nemu.so`
- Commit：`67da68a2590e3402d81729c7f9103fb1041fff80`
- Commit 来源：user_supplied_unverified
- Commit 验证：`false`
- SHA256：`4cf138520da175976d603b2b619dd216813fe2ac2b9a7dc73ddca11dbe090657`
- SHA256 验证：`true`
- 大小：`563312`
- 分类：nemu
- 来源：XiangShan 7be121c71f ready-to-run submodule @ e79a6313ecb05b3beb85954baf555bcfe427eae9:riscv64-nemu-interpreter-so
- 说明：issue 的 difftest reference 为 ready-to-run NEMU；PoC 自身带自检判据。issue 明确说明该 NEMU 也共享最终 PMP 检查忽略 hstatus.SPVP 的缺陷，因此 difftest 静默是预期，实际失败由程序自检输出和随后的 bad trap 暴露。
- 自检：`true`

## 参考文件


### `artifacts/references/ready-nemu.so`

- 目标路径：`artifacts/references/ready-nemu.so`
- 模型：`nemu`
- SHA256：`4cf138520da175976d603b2b619dd216813fe2ac2b9a7dc73ddca11dbe090657`
- 大小：`563312 bytes (550.11 KiB)`
- 文件类型：ELF 64-bit LSB shared object, x86-64, version 1 (SYSV), dynamically linked, BuildID[sha1]=7da383d4604d619e071b1da0b00bd924cff13010, not stripped
- 链接方式：`dynamic`
- 依赖库：`libc.so.6`、`libgcc_s.so.1`、`libm.so.6`、`libstdc++.so.6`
