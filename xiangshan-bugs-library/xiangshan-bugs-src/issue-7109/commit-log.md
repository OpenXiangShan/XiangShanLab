# Commit Log
- Issue: #7109
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/7109
- Issue state: closed
- Tested RTL commit: -
- Related PR: #7109
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/7109
- Changed files: 1
- Additions: 14
- Deletions: 2

## Files
- `src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala b/src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala
index ebf20edd0c9..008b3aea754 100644
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala
+++ b/src/main/scala/xiangshan/backend/fu/NewCSR/MachineLevel.scala
@@ -352,10 +352,21 @@ trait MachineLevel { self: NewCSR =>
 
 
   val minstret = Module(new CSRModule("Minstret", new CounterValueBundle("Machine retired-instruction counter value.")) with HasMachineCounterControlBundle with HasRobCommitBundle {
+    val written = RegInit(false.B)
+    val commitInstNum = robCommit.instNum.bits
+
+    when(robCommit.instNum.valid && commitInstNum.orR) {
+      written := false.B
+    }
     when(w.wen) {
       reg := w.wdata
+      written := true.B
     }.elsewhen(!this.mcountinhibit.IR && robCommit.instNum.valid) {
-      reg := reg.ALL.asUInt + robCommit.instNum.bits
+      when(written) {
+        reg := reg
+      }.otherwise {
+        reg := reg.ALL.asUInt + commitInstNum
+      }
     }.otherwise {
       reg := reg
     }
@@ -365,6 +376,7 @@ trait MachineLevel { self: NewCSR =>
     Module(new CSRModule(s"Mhpmcounter$num", new MhpmcounterBundle) with HasMachineCounterControlBundle with HasPerfCounterBundle {
       val countingInhibit = this.mcountinhibit.asUInt(num) | !countingEn
       val counterAdd = reg.ALL.asUInt +& perf.value
+      val hwIncrement = !w.wen && !countingInhibit && perf.value.orR
       when (w.wen) {
         reg := w.wdata
       }.elsewhen (perf.value =/= 0.U && !countingInhibit) {
@@ -374,7 +386,7 @@ trait MachineLevel { self: NewCSR =>
       }
       // Count overflow never results from writes to the mhpmcountern or mhpmeventn registers, only from
       // hardware increments of counter registers.
-      toMhpmeventOF := !countingInhibit & counterAdd.head(1)
+      toMhpmeventOF := hwIncrement & counterAdd.head(1)
     }).setAddr(CSRs.mhpmcounter3 - 3 + num)
   )
```
