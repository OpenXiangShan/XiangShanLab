d

# #7137 [Bug][Trigger] Sdtrig mcontrol6 truncates PC/vaddr/tdata2 to VAddrBits (50b) and zero-extends 46b vs 60b in MemTrigger.highBitsEq

> 复现步骤见 [复现说明.md](复现说明.md)。

- issue：https://github.com/OpenXiangShan/XiangShan/issues/7137
- 缺陷版本：`3c75c53c90d86bcff671db46bfe981d3d2845c6f`（cli）
- 修复版本：`f26efc9f46bdeb35ba408c09026ebe805f5904b3`（cli）
- 缺陷版 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-3c75c53c90d86bcff671db46bfe981d3d2845c6f`
- 修复版 emu：`/nfs/home/yaoliping/xs_workspace/TASK/XiangShan-bug-pr-repro/build/emu-f26efc9f46bdeb35ba408c09026ebe805f5904b3`
- 类别：访存与缓存（Memory & Cache）
- 结论：**BUG** — all 3 baseline runs matched only 'ISSUE7137 BUGGY_NO_FIRE'; all 3 fixed runs matched only 'ISSUE7137 FIXED'

## 程序与判定

| 文件                | 角色     | 缺陷版期望                  | 实测 |
| ------------------- | -------- | --------------------------- | ---- |
| `issue7137_repro` | 复现程序 | `ISSUE7137 BUGGY_NO_FIRE` | BUG  |
