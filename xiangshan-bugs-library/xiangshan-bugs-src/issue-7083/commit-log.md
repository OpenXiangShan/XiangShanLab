# Commit Log
- Issue: #7083
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/7083
- Issue state: closed
- Tested RTL commit: -
- Related PR: #7083
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/7083
- Changed files: 1
- Additions: 6
- Deletions: 3

## Files
- `src/main/scala/xiangshan/mem/mdp/StoreSet.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/mem/mdp/StoreSet.scala b/src/main/scala/xiangshan/mem/mdp/StoreSet.scala
index ca8dff34be0..b599d0dcb46 100644
--- a/src/main/scala/xiangshan/mem/mdp/StoreSet.scala
+++ b/src/main/scala/xiangshan/mem/mdp/StoreSet.scala
@@ -486,17 +486,20 @@ class LFST(implicit p: Parameters) extends XSModule {
         (!io.dispatch.req(i).bits.isstore || io.csrCtrl.storesetWaitStore)
       ) && !io.csrCtrl.lvpredDisable || io.csrCtrl.noSpecLoad
     val respSsid = io.dispatch.req(i).bits.ssid
-    io.dispatch.resp(i).bits.sqIdx := sqIdxVec(respSsid)(allocPtr(respSsid) - 1.U)
+    // With noSpecLoad, every load waits for the youngest older store: a load waits even when no slot is valid, and
+    // sqIdxVec then holds a store that has already issued (possibly SQ laps ago) or was never written. Without
+    // noSpecLoad, the newest valid slot or an older store of the same store set in this dispatch bundle is the target.
+    io.dispatch.resp(i).bits.sqIdx := io.dispatch.req(i).bits.sqIdx - 1.U
     // A younger store may issue before an older one. Select the newest slot that is still valid.
     (0 until LFSTWidth).reverse.foreach { j =>
       val candidate = (allocPtr(respSsid) - (j + 1).U)(log2Up(LFSTWidth) - 1, 0)
-      when(validVec(respSsid)(candidate)) {
+      when(validVec(respSsid)(candidate) && !io.csrCtrl.noSpecLoad) {
         io.dispatch.resp(i).bits.sqIdx := sqIdxVec(respSsid)(candidate)
       }
     }
     if(i > 0){
       (0 until i).map(j =>
-        when(hitInDispatchBundleVec(j)){
+        when(hitInDispatchBundleVec(j) && !io.csrCtrl.noSpecLoad){
           io.dispatch.resp(i).bits.sqIdx := io.dispatch.req(j).bits.sqIdx
         }
       )
```
