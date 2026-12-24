# Commit Log
- Issue: #6306
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6306
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6306
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6306
- Changed files: 2
- Additions: 2
- Deletions: 2

## Files
- `src/main/scala/system/SoC.scala`
- `src/main/scala/top/YamlParser.scala`

## Diff
```diff
diff --git a/src/main/scala/system/SoC.scala b/src/main/scala/system/SoC.scala
index 3c636b9ca95..5953382bf33 100644
--- a/src/main/scala/system/SoC.scala
+++ b/src/main/scala/system/SoC.scala
@@ -131,7 +131,7 @@ case class SoCParameters
     groupsNum = 1,
     geilen = 7
   ),
-  EnableCHIAsyncBridge: Option[AsyncQueueParams] = Some(AsyncQueueParams(depth = 4, sync = 3, safe = true)),
+  EnableCHIAsyncBridge: Option[AsyncQueueParams] = Some(AsyncQueueParams(depth = 8, sync = 3, safe = true)),
   EnableClintAsyncBridge: Option[AsyncQueueParams] = Some(AsyncQueueParams(depth = 8, sync = 3, safe = true)),
   SeperateBusAsyncBridge: Option[AsyncQueueParams] = Some(AsyncQueueParams(depth = 1, sync = 3, safe = true)),
   // when UsePrivateClint is true, private clint is used, Timer will be instanced and mtip is generated inside XSTileWrap
diff --git a/src/main/scala/top/YamlParser.scala b/src/main/scala/top/YamlParser.scala
index 9ab1f5ac657..9c2c5703b07 100644
--- a/src/main/scala/top/YamlParser.scala
+++ b/src/main/scala/top/YamlParser.scala
@@ -101,7 +101,7 @@ object YamlParser {
     yamlConfig.EnableCHIAsyncBridge.foreach { enable =>
       newConfig = newConfig.alter((site, here, up) => {
         case SoCParamsKey => up(SoCParamsKey).copy(
-          EnableCHIAsyncBridge = Option.when(enable)(AsyncQueueParams(depth = 4, sync = 3, safe = true))
+          EnableCHIAsyncBridge = Option.when(enable)(AsyncQueueParams(depth = 8, sync = 3, safe = true))
         )
         case L2ParamKey => up(L2ParamKey).copy(
           txSourceReady = enable
```
