# Commit Log
- Issue: #6613
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6613
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6613
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6613
- Changed files: 1
- Additions: 1
- Deletions: 1

## Files
- `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala b/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
index 2b6ba82ea3a..c003c25f31d 100644
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
+++ b/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
@@ -983,7 +983,7 @@ class NewCSR(implicit val p: Parameters) extends Module
 
   val vstartChange = vstart.w.wen && (
     vstart.w.wdata === 0.U && vstart.regOut.vstart.asUInt =/= 0.U ||
-    vstart.w.wdata =/= 0.U && vstart.regOut.vstart.asUInt === 0.U
+    vstart.w.wdata =/= 0.U
   )
 
   // flush pipe when write frm and data > 4 or write fcsr and data[7:5] > 4 or write frm/fcsr and frm is reserved
```
