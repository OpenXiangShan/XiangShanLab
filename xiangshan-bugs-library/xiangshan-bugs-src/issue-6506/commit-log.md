# Commit Log
- Issue: #6506
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6506
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6506
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6506
- Changed files: 1
- Additions: 1
- Deletions: 1

## Files
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/FFlagsWenField.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/FFlagsWenField.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/FFlagsWenField.scala
index c07a5d435ca..a4be451499e 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/FFlagsWenField.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/FFlagsWenField.scala
@@ -63,7 +63,7 @@ object FFlagsWenField extends BoolDecodeField[InstPattern] {
     VFMIN_VF, VFMAX_VF,
     VMFEQ_VV, VMFNE_VV, VMFLT_VV, VMFLE_VV,
     VMFEQ_VF, VMFNE_VF, VMFLT_VF, VMFLE_VF, VMFGT_VF, VMFGE_VF,
-    VFSQRT_V,
+    VFSQRT_V, VFREC7_V, VFRSQRT7_V,
     VFREDMAX_VS, VFREDMIN_VS, VFREDOSUM_VS, VFREDUSUM_VS,
     VFWREDOSUM_VS, VFWREDUSUM_VS,
     // vfcvt
```
