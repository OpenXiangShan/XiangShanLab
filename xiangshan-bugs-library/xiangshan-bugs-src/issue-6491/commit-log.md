# Commit Log
- Issue: #6491
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6491
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6491
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6491
- Changed files: 1
- Additions: 12
- Deletions: 11

## Files
- `src/main/scala/xiangshan/backend/vector/Decoder/Split/SplitTable.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/Split/SplitTable.scala b/src/main/scala/xiangshan/backend/vector/Decoder/Split/SplitTable.scala
index 69e9dff9cd2..62e2c5146c3 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/Split/SplitTable.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/Split/SplitTable.scala
@@ -16,10 +16,10 @@ import xiangshan.backend.decode.opcode.Opcode.VIPermOpcodes._
 import xiangshan.backend.decode.opcode.Opcode.VMoveOpcodes._
 import xiangshan.backend.decode.opcode.Opcode.VSha256msOpcodes._
 import xiangshan.backend.decode.opcode.Opcode.VSha256cOpcodes._
-import xiangshan.backend.decode.opcode.Opcode.FCvtOpcodes._
-import xiangshan.backend.decode.opcode.Opcode.FMacOpcodes._
-import xiangshan.backend.decode.opcode.Opcode.FDivOpcodes._
-import xiangshan.backend.decode.opcode.Opcode.FMiscOpcodes._
+import xiangshan.backend.decode.opcode.Opcode.VFCvtOpcodes._
+import xiangshan.backend.decode.opcode.Opcode.VFMacOpcodes._
+import xiangshan.backend.decode.opcode.Opcode.VFDivOpcodes._
+import xiangshan.backend.decode.opcode.Opcode.VFMiscOpcodes._
 import xiangshan.backend.decode.opcode.Opcode.VFRedOpcodes._
 import xiangshan.backend.decode.opcode.OpcodeTraits._
 import xiangshan.backend.vector.Decoder.Types.DecodeSelImm
@@ -920,9 +920,9 @@ object SplitTable {
 
       VFREDUSUM_VS -> redu(
         null, null,
-        vfredosum_fp16, vfadd_fp16.copy().S1v,
-        vfredosum_fp32, vfadd_fp32.copy().S1v,
-        vfredosum_fp64, vfadd_fp64.copy().S1v,
+        vfredusum_fp16, vfadd_fp16.copy().S1v,
+        vfredusum_fp32, vfadd_fp32.copy().S1v,
+        vfredusum_fp64, vfadd_fp64.copy().S1v,
       ),
       VFREDOSUM_VS -> dup(null, vfredosum_fp16, vfredosum_fp32, vfredosum_fp64)(_ + Src2Mask),
       VFREDMIN_VS -> redu(
@@ -978,8 +978,8 @@ object SplitTable {
       VFCVT_X_F_V       -> dup(null, vfcvt_si16_fp16, vfcvt_si32_fp32, vfcvt_si64_fp64)(_ + Src2Vp),
       VFCVT_F_XU_V      -> dup(null, vfcvt_fp16_ui16, vfcvt_fp32_ui32, vfcvt_fp64_ui64)(_ + Src2Vp),
       VFCVT_F_X_V       -> dup(null, vfcvt_fp16_si16, vfcvt_fp32_si32, vfcvt_fp64_si64)(_ + Src2Vp),
-      VFCVT_RTZ_XU_F_V  -> dup(null, vfcvt_fp16_ui16, vfcvt_fp32_ui32, vfcvt_fp64_ui64)(_ + Src2Vp),
-      VFCVT_RTZ_X_F_V   -> dup(null, vfcvt_fp16_si16, vfcvt_fp32_si32, vfcvt_fp64_si64)(_ + Src2Vp),
+      VFCVT_RTZ_XU_F_V  -> dup(null, vfcvt_ui16_fp16, vfcvt_ui32_fp32, vfcvt_ui64_fp64)(_ + Src2Vp),
+      VFCVT_RTZ_X_F_V   -> dup(null, vfcvt_si16_fp16, vfcvt_si32_fp32, vfcvt_si64_fp64)(_ + Src2Vp),
 
       VFWCVT_XU_F_V     -> dupF2W(null, vfcvt_ui32_fp16, vfcvt_ui64_fp32)(_ + Src2Vp),
       VFWCVT_X_F_V      -> dupF2W(null, vfcvt_si32_fp16, vfcvt_si64_fp32)(_ + Src2Vp),
@@ -1063,9 +1063,10 @@ object SplitTable {
       VFWMSAC_VF        -> dupF2W(null, vfwmsac_fp16, vfwmsac_fp32)(_.S1f),
       VFWNMSAC_VV       -> dupF2W(null, vfwnmsac_fp16, vfwnmsac_fp32)(_.S1v),
       VFWNMSAC_VF       -> dupF2W(null, vfwnmsac_fp16, vfwnmsac_fp32)(_.S1f),
+      // to do
       VFWREDUSUM_VS     -> (
-        fwredu(_.e16)(vfwadd_fp16, vfwadd_w_fp16, vfwredosum_fp16) ++
-        fwredu(_.e32)(vfwadd_fp32, vfwadd_w_fp32, vfwredosum_fp32)
+        fwredu(_.e16)(vfwadd_fp16, vfwadd_w_fp16, vfwredusum_fp16) ++
+        fwredu(_.e32)(vfwadd_fp32, vfwadd_w_fp32, vfwredusum_fp32)
       ),
       VFWREDOSUM_VS     -> (
         fwredosum(_.e16)(vfwredosum_fp16) ++
```
