# Commit Log
- Issue: #4008
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/4008
- Issue state: closed
- Tested RTL commit: -
- Related PR: #4008
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/4008
- Changed files: 1
- Additions: 2
- Deletions: 0

## Files
- `src/main/scala/top/Top.scala`

## Diff
```diff
diff --git a/src/main/scala/top/Top.scala b/src/main/scala/top/Top.scala
index 176b04e5290..32637ac49be 100644
--- a/src/main/scala/top/Top.scala
+++ b/src/main/scala/top/Top.scala
@@ -103,6 +103,7 @@ class XSTop()(implicit p: Parameters) extends BaseXSSoc() with HasSoCParameter
   val chi_llcBridge_opt = Option.when(enableCHI)(
     LazyModule(new OpenNCB()(p.alter((site, here, up) => {
       case NCBParametersKey => new NCBParameters(
+        outstandingDepth    = 64,
         axiMasterOrder      = EnumAXIMasterOrder.WriteAddress,
         readCompDMT         = false,
         writeCancelable     = false,
@@ -115,6 +116,7 @@ class XSTop()(implicit p: Parameters) extends BaseXSSoc() with HasSoCParameter
   val chi_mmioBridge_opt = Seq.fill(NumCores)(Option.when(enableCHI)(
     LazyModule(new OpenNCB()(p.alter((site, here, up) => {
       case NCBParametersKey => new NCBParameters(
+        outstandingDepth            = 32,
         axiMasterOrder              = EnumAXIMasterOrder.None,
         readCompDMT                 = false,
         writeCancelable             = false,
```
