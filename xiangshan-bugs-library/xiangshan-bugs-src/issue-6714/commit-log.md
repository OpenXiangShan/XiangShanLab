# Commit Log
- Issue: #6714
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6714
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6714
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6714
- Changed files: 1
- Additions: 2
- Deletions: 1

## Files
- `src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala b/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala
index a589368dfcd..b454cf0885c 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala
@@ -577,7 +577,8 @@ abstract class PhysicalStoreQueueBase(implicit p: Parameters) extends LSQModule
       val s2PhysicalQueueUpper = io.ctrlInfo.physicalQueueUpper
       val s2Valid              = RegNext(s1Valid)
       val s2MdpTargetRetired   = s2LoadWaitBit && s2WaitSqIdx.isBefore(s2DeqPtr)
-      val s2MdpHitOutOfRange   = s2LoadWaitBit && s2WaitSqIdx.isNotBefore(s2PhysicalQueueUpper)
+      val s2MdpHitOutOfRange   = s2LoadWaitBit && s2WaitSqIdx.isNotBefore(s2PhysicalQueueUpper) &&
+        !s2MdpTargetRetired
       val s2MdpHitInPhysical   = s2LoadWaitBit && s2WaitSqIdx.isNotBefore(s2DeqPtr) &&
         s2WaitSqIdx.isBefore(s2PhysicalQueueUpper)
       val s2PreciseMdpWait     = s2MdpHitInPhysical && !io.ctrlEntriesIn(s2WaitSqIdx.value).addrValid
```
