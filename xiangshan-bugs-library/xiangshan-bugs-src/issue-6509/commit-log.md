# Commit Log
- Issue: #6509
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6509
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6509
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6509
- Changed files: 1
- Additions: 1
- Deletions: 1

## Files
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/FrmField.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/FrmField.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/FrmField.scala
index 841ca717bc7..d0ec37fc075 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/FrmField.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/FrmField.scala
@@ -14,7 +14,7 @@ object Frm extends NamedUInt(3) {
   val RDN = 2.U(width.W)
   val RUP = 3.U(width.W)
   val RMM = 4.U(width.W)
-  val ROD = 5.U(width.W)
+  val ROD = 6.U(width.W)
   val DYN = 7.U(width.W)
 }
```
