# Commit Log
- Issue: #6847
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6847
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6847
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6847
- Changed files: 1
- Additions: 1
- Deletions: 0

## Files
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/CommitTypeField.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/CommitTypeField.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/CommitTypeField.scala
index da721163f27..ffd019b3153 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/CommitTypeField.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/CommitTypeField.scala
@@ -17,6 +17,7 @@ object CommitTypeField extends DecodeField[InstPattern, UInt] {
       case intInst: IntInstPattern => intInst match {
         case _: IntRTypePattern => CommitType.NORMAL
         case iType: IntITypePattern => iType match {
+          case _: CboInstPattern => CommitType.STORE
           case IntLoadInstPattern() => CommitType.LOAD
           case HyperLoadInstPattern() => CommitType.LOAD
           case _ => CommitType.NORMAL
```
