# #4094 Wzz 12 26

> 复现步骤见 [复现说明.md](复现说明.md)。

- PR：https://github.com/OpenXiangShan/XiangShan/pull/4094
- 缺陷版本：`6aee9d0b6230cff5df58e055e53e983caa31f477`（pr#4094 base merge-base）
- 修复版本：`1ad3eaa4c6b9789455d7fca8754d614ca9701717`（pr#4094 head_sha）
- 缺陷版 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-6aee9d0b6230cff5df58e055e53e983caa31f477`
- 修复版 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-1ad3eaa4c6b9789455d7fca8754d614ca9701717`
- 类别：其他模块（Other）
- 结论：**BUG** — all 3 baseline runs matched 'ISSUE4094_BUG_CAUSE6'; all 3 fixed runs matched 'ISSUE4094_FIX_CAUSE7'

## 程序与判定

| 文件 | 角色 | 缺陷版期望 | 实测 |
|---|---|---|---|
| `pr4094_repro` | 复现程序 | `ISSUE4094_BUG_CAUSE6` | BUG |
