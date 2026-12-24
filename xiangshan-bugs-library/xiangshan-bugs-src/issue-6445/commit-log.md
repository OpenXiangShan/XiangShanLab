# Commit Log
- Issue: #6445
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6445
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6445
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6445
- Changed files: 2
- Additions: 19
- Deletions: 5

## Files
- `src/main/scala/xiangshan/backend/vector/LatDecoder.scala`
- `yunsuan`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/vector/LatDecoder.scala b/src/main/scala/xiangshan/backend/vector/LatDecoder.scala
index b56c3c7c1d8..da6719edcaa 100644
--- a/src/main/scala/xiangshan/backend/vector/LatDecoder.scala
+++ b/src/main/scala/xiangshan/backend/vector/LatDecoder.scala
@@ -31,8 +31,14 @@ class LatDecoder(opcodesSeq: Seq[Opcodes]) extends Module {
 }
 
 object LatDecoder {
+  val opcodes = Seq(
+    VIAluOpcodes,
+    VMoveOpcodes,
+    StuOpcodes,
+  )
+
   def apply(fuType: UInt, opcode: UInt): UInt = {
-    val mod = Module(new LatDecoder(Seq(VIAluOpcodes)))
+    val mod = Module(new LatDecoder(opcodes))
     mod.in.fuType := fuType
     mod.in.opcode := opcode
     mod.out.lat
@@ -40,7 +46,7 @@ object LatDecoder {
 
   def main(args: Array[String]): Unit = {
     Verilog.emitVerilog(
-      new LatDecoder(Seq(VIAluOpcodes)),
+      new LatDecoder(opcodes),
       Array(
         "--full-stacktrace",
         "--target-dir", "build/LatDecoder",
@@ -68,10 +74,18 @@ object LatDecoder {
   class LatField(opcodes: Opcodes) extends DecodeField[OpcodePattern, UInt] {
     override def name: String = "lat"
 
-    override def chiselType: UInt = UInt(opcodes.maxLat.W)
+    override def chiselType: UInt = Latency()
 
     override def genTable(op: OpcodePattern): BitPat = {
-      BitPat(op.opcode.getLat.U).pad0To(opcodes.maxLat)
+      val lat = op.opcode.getLat
+      if (lat != Latency.uncertainLitVal()) {
+        BitPat(lat.U).pad0To(this.width)
+      } else {
+        opcodes match {
+          case _: StuOpcodes => BitPat(0.U)
+          case _ => BitPat(op.opcode.getLat.U).pad0To(this.width)
+        }
+      }
     }
   }
 }
diff --git a/yunsuan b/yunsuan
index 485bf612e86..fd26afc0d93 160000
--- a/yunsuan
+++ b/yunsuan
@@ -1 +1 @@
-Subproject commit 485bf612e864357ee69e895a80b5018c75d8c8cb
+Subproject commit fd26afc0d93dfe32444dff2f420fe540b07a9744
```
