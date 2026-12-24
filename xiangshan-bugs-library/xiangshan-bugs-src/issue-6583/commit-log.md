# Commit Log
- Issue: #6583
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6583
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6583
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6583
- Changed files: 2
- Additions: 2
- Deletions: 1

## Files
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/NumWbField.scala`
- `src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/NumWbField.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/NumWbField.scala
index db6676dc792..c1d451777df 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/NumWbField.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeFields/SimpleDecodeChannel/NumWbField.scala
@@ -29,6 +29,7 @@ object NumWbField extends DecodeField[InstPattern, UInt] {
           }
           // JAL, JALR, AUIPC if rd not zero (RD==0 is in PseudoDecodeChannel, not here)
           case inst if numWbIs2IfRdNotZeroInsts.contains(inst.name) => 2
+          case _: CboInstPattern => 2
           case _ => 1
         }
       case fp: FpInstPattern =>
diff --git a/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala b/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala
index 5155133cc06..f386d8c6b7c 100644
--- a/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala
+++ b/src/main/scala/xiangshan/mem/lsqueue/NewStoreQueue.scala
@@ -1211,7 +1211,7 @@ abstract class PhysicalStoreQueueBase(implicit p: Parameters) extends LSQModule
       }
       else {
         uncacheStall(i) := !isCacheable(dataEntry.memoryType) || uncacheStall(i - 1)
-        cboStall(i)     := ctrlEntry.isCbo || cboStall(i - 1)
+        cboStall(i)     := ctrlEntry.isCbo || ctrlEntries(i - 1).isCbo || cboStall(i - 1)
       }
     }
     // generate to sbuffer valid
```
