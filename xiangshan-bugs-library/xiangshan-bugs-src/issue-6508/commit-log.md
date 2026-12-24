# Commit Log
- Issue: #6508
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6508
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6508
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6508
- Changed files: 2
- Additions: 5
- Deletions: 4

## Files
- `src/main/scala/xiangshan/backend/vector/BypassNetwork.scala`
- `src/main/scala/xiangshan/backend/vector/VecIssueQueue.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/vector/BypassNetwork.scala b/src/main/scala/xiangshan/backend/vector/BypassNetwork.scala
index 87a06a1a24d..02b228da453 100644
--- a/src/main/scala/xiangshan/backend/vector/BypassNetwork.scala
+++ b/src/main/scala/xiangshan/backend/vector/BypassNetwork.scala
@@ -63,7 +63,8 @@ class BypassNetwork(implicit val param: ExuParam, val p: Parameters) extends Mod
       (vpRen(i) && delay(i) === BypassDelay.delay3) -> in.vpRdData(i),
     )
 
-    out.src(i) := Mux1H(gpSeq ++ fpSeq ++ vpSeq)
+    val isRegSrc = gpRen(i) || fpRen(i) || vpRen(i)
+    out.src(i) := Mux1H((!isRegSrc -> in.vpRdData(i)) +: (gpSeq ++ fpSeq ++ vpSeq))
   }
 }
 
diff --git a/src/main/scala/xiangshan/backend/vector/VecIssueQueue.scala b/src/main/scala/xiangshan/backend/vector/VecIssueQueue.scala
index 550f30a1d95..8d7561bf02c 100644
--- a/src/main/scala/xiangshan/backend/vector/VecIssueQueue.scala
+++ b/src/main/scala/xiangshan/backend/vector/VecIssueQueue.scala
@@ -1102,20 +1102,20 @@ object VecIssueQueue {
         s.vpRen := SrcType.isVp(enq.srcType(srcIdx))
         s.psrc := enq.psrc(srcIdx)
         s.srcState := enq.srcState(srcIdx)
-        s.bypassDelay := 0.U
+        s.bypassDelay := BypassDelay.delay3
         s.bypassSource.idx := 0.U
       }
       this.srcStatusV0.foreach { case s =>
         s.ren := enq.v0Ren
         s.psrc := enq.psrcV0
         s.srcState := enq.srcStateV0
-        s.bypassDelay := 0.U
+        s.bypassDelay := BypassDelay.delay3
       }
       this.srcStatusVl.foreach { case s =>
         s.ren := enq.vlRen
         s.psrc := enq.psrcVl
         s.srcState := enq.srcStateVl
-        s.bypassDelay := 0.U
+        s.bypassDelay := BypassDelay.delay3
       }
 
       this.blocked := false.B
```
