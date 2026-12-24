# Commit Log
- Issue: #6377
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6377
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6377
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6377
- Changed files: 1
- Additions: 5
- Deletions: 3

## Files
- `src/main/scala/xiangshan/frontend/bpu/tage/TageTable.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/frontend/bpu/tage/TageTable.scala b/src/main/scala/xiangshan/frontend/bpu/tage/TageTable.scala
index 8f814766e6a..03e1369c442 100644
--- a/src/main/scala/xiangshan/frontend/bpu/tage/TageTable.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/tage/TageTable.scala
@@ -110,7 +110,8 @@ class TageTable(
         new UsefulCtrSramWriteReq,
         entries = WriteBufferSize,
         pipe = true,
-        flow = true
+        flow = true,
+        hasFlush = true
       )).suggestName(s"tage_useful_write_buffer_bank${bankIdx}_way${wayIdx}")
     }
 
@@ -153,9 +154,10 @@ class TageTable(
     bankBuffer.zipWithIndex.foreach { case (wayBuffer, wayIdx) =>
       val writeValid =
         writeReqValid && writeReq.bankMask(bankIdx) && writeReq.wayMask(wayIdx) && writeReq.writeUsefulEn(wayIdx)
-      wayBuffer.io.enq.valid          := writeValid
+      wayBuffer.io.enq.valid          := writeValid && !io.usefulResetStart && !usefulResetInFlightMask(bankIdx)
       wayBuffer.io.enq.bits.setIdx    := writeReq.setIdx
       wayBuffer.io.enq.bits.usefulCtr := writeReq.usefulCtrs(wayIdx)
+      wayBuffer.io.flush.get          := io.usefulResetStart
     }
   }
 
@@ -186,7 +188,7 @@ class TageTable(
     }
 
     bank.zip(bankBuffer).foreach { case (way, wayBuffer) =>
-      val usefulResetValid = usefulResetInFlightMask(bankIdx)
+      val usefulResetValid = io.usefulResetStart || usefulResetInFlightMask(bankIdx)
       val usefulWriteValid = wayBuffer.io.deq.valid && !way.io.r.req.valid && !usefulResetValid
       way.io.w.apply(
         usefulResetValid || usefulWriteValid,
```
