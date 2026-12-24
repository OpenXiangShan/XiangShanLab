# Commit Log
- Issue: #6917
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6917
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6917
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6917
- Changed files: 1
- Additions: 1
- Deletions: 0

## Files
- `src/main/scala/xiangshan/backend/fu/wrapper/JumpUnit.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/fu/wrapper/JumpUnit.scala b/src/main/scala/xiangshan/backend/fu/wrapper/JumpUnit.scala
index 5d73268e7ab..b0c46082470 100644
--- a/src/main/scala/xiangshan/backend/fu/wrapper/JumpUnit.scala
+++ b/src/main/scala/xiangshan/backend/fu/wrapper/JumpUnit.scala
@@ -47,6 +47,7 @@ class JumpUnit(cfg: FuConfig)(implicit p: Parameters) extends PipedFuncUnit(cfg)
   redirect.backendIPF := io.instrAddrTransType.get.checkPageFault(jumpTarget)
   redirect.backendIGPF := io.instrAddrTransType.get.checkGuestPageFault(jumpTarget)
   redirect.attribute := io.toFrontendBJUResolve.get.bits.attribute
+  redirect.isRVC := io.in.bits.ctrl.isRVC.get
   //  redirect.debug_runahead_checkpoint_id := uop.debugInfo.runahead_checkpoint_id // Todo: assign it
 
   io.in.ready := io.out.ready
```
