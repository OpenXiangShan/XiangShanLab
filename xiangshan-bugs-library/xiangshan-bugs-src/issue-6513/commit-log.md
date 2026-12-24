# Commit Log
- Issue: #6513
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6513
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6513
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6513
- Changed files: 1
- Additions: 3
- Deletions: 2

## Files
- `src/main/scala/xiangshan/mem/vector/VSegmentUnit.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/mem/vector/VSegmentUnit.scala b/src/main/scala/xiangshan/mem/vector/VSegmentUnit.scala
index 3e1ddf6bc94..feea7eca7fb 100644
--- a/src/main/scala/xiangshan/mem/vector/VSegmentUnit.scala
+++ b/src/main/scala/xiangshan/mem/vector/VSegmentUnit.scala
@@ -477,8 +477,9 @@ class VSegmentUnit (implicit p: Parameters) extends VLSUModule
   segmentTrigger.io.fromLoadStore.mask                  := 0.U
 
   val triggerAction = segmentTrigger.io.toLoadStore.triggerAction
-  val triggerDebugMode = RegEnable(TriggerAction.isDmode(triggerAction), false.B, state === s_tlb_req)
-  val triggerBreakpoint = RegEnable(TriggerAction.isExp(triggerAction), false.B, state === s_tlb_req)
+  // s_wait_tlb_resp gives the updated latchVaddr a cycle to reach the trigger registers.
+  val triggerDebugMode = RegNext(TriggerAction.isDmode(triggerAction), false.B)
+  val triggerBreakpoint = RegNext(TriggerAction.isExp(triggerAction), false.B)
 
   // tlb resp
   when(io.dtlb.resp.fire && state === s_wait_tlb_resp){
```
