# Commit Log
- Issue: #6469
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6469
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6469
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6469
- Changed files: 2
- Additions: 0
- Deletions: 6

## Files
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/SelImmField.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/ImmIsUnsign5b.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/SelImmField.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/SelImmField.scala
index c2df553cfb1..c03cc22c2e3 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/SelImmField.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/SelImmField.scala
@@ -88,8 +88,5 @@ object SelImmField extends DecodeField[InstPattern, ValidIO[UInt]] {
   }
 
   val unsignedImmVecInst = getVariableNameSeq(
-    VMSLEU_VI,
-    VMSGTU_VI,
-    VSADDU_VI,
   )
 }
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/ImmIsUnsign5b.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/ImmIsUnsign5b.scala
index 1baeab2deb1..4795dfbd739 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/ImmIsUnsign5b.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/VecDecodeChannel/ImmIsUnsign5b.scala
@@ -24,9 +24,6 @@ object ImmIsUnsign5b extends BoolDecodeField[VecInstPattern] {
   }
 
   val uimmInst: Set[String] = getVariableNameSeq(
-    VMSGTU_VI,
-    VMSLEU_VI,
-    VSADDU_VI,
     VNCLIP_WI,
   ).toSet
 }
```
