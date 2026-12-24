# Commit Log
- Issue: #6565
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6565
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6565
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6565
- Changed files: 5
- Additions: 25
- Deletions: 6

## Files
- `src/main/scala/xiangshan/backend/Bundles.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannels.scala`
- `src/main/scala/xiangshan/backend/vector/Decoder/DecodeStage.scala`
- `src/main/scala/xiangshan/backend/vector/Exu.scala`
- `src/main/scala/xiangshan/backend/vector/VecIssueQueue.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/Bundles.scala b/src/main/scala/xiangshan/backend/Bundles.scala
index c048f0ad960..1370911b5ed 100644
--- a/src/main/scala/xiangshan/backend/Bundles.scala
+++ b/src/main/scala/xiangshan/backend/Bundles.scala
@@ -161,6 +161,7 @@ object Bundles {
     val ldest = UInt(LogicRegsWidth.W)
     val fuType = FuType()
     val fuOpType = Opcode()
+    val src12Rev = Bool()
     val rfWen = Bool()
     val fpWen = Bool()
     val vecWen = Bool()
@@ -246,6 +247,7 @@ object Bundles {
     val ldest = UInt(LogicRegsWidth.W)
     val fuType = FuType()
     val fuOpType = Opcode()
+    val src12Rev = Bool()
     val rfWen = Bool()
     val fpWen = Bool()
     val vecWen = Bool()
@@ -381,6 +383,7 @@ object Bundles {
     val srcType = Vec(numSrc, SrcType())
     val fuType = FuType()
     val fuOpType = Opcode()
+    val src12Rev = Bool()
     val rfWen = Bool()
     val fpWen = Bool()
     val vecWen = Bool()
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannels.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannels.scala
index 137d985b49f..c4b3a1759df 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannels.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeChannels.scala
@@ -397,14 +397,14 @@ object DecodeChannelOutput {
     uop.opcode := vuop.opcode
     uop.isVset := vuop.isVset
 
-    uop.src1Ren := Mux(vuop.src12Rev, vuop.renameInfo.src2Ren, vuop.renameInfo.src1Ren)
-    uop.src1Type := Mux(vuop.src12Rev, vuop.renameInfo.src2Type, vuop.renameInfo.src1Type)
-    uop.src2Ren := Mux(vuop.src12Rev, vuop.renameInfo.src1Ren,vuop.renameInfo.src2Ren)
-    uop.src2Type := Mux(vuop.src12Rev, vuop.renameInfo.src1Type,vuop.renameInfo.src2Type)
+    uop.src1Ren := vuop.renameInfo.src1Ren
+    uop.src1Type := vuop.renameInfo.src1Type
+    uop.src2Ren := vuop.renameInfo.src2Ren
+    uop.src2Type := vuop.renameInfo.src2Type
     uop.src3Ren := vuop.renameInfo.readVdAsSrc || vuop.vdDepElim =/= VdDepElim.Always
     uop.src3Type.value := DecodeSrcType.VP
-    uop.lsrc1 := Mux(vuop.src12Rev, vuop.src.src2, vuop.src.src1)
-    uop.lsrc2 := Mux(vuop.src12Rev, vuop.src.src1, vuop.src.src2)
+    uop.lsrc1 := vuop.src.src1
+    uop.lsrc2 := vuop.src.src2
     uop.lsrc3 := vuop.src.dest
     uop.vlRen := vuop.renameInfo.vlRen
     uop.v0Ren := vuop.v0Ren
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeStage.scala b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeStage.scala
index 3617c45908b..962f9706274 100644
--- a/src/main/scala/xiangshan/backend/vector/Decoder/DecodeStage.scala
+++ b/src/main/scala/xiangshan/backend/vector/Decoder/DecodeStage.scala
@@ -164,6 +164,7 @@ class DecodeStageImp(
         bits.canRobCompress := uopInfo.canRobCompress
         bits.selImm := Mux(uopInfo.selImm.valid, DecodeSelImm.toSelImm(uopInfo.selImm.bits), DecodeSelImm.NO)
         bits.imm := uopInfo.imm
+        bits.src12Rev := uopInfo.src12Rev
         bits.frm := uopInfo.frm
         bits.vm := uopInfo.vm
         bits.vtype := mopInfo.vtype
diff --git a/src/main/scala/xiangshan/backend/vector/Exu.scala b/src/main/scala/xiangshan/backend/vector/Exu.scala
index 10bf7b1d646..885ea77f6b2 100644
--- a/src/main/scala/xiangshan/backend/vector/Exu.scala
+++ b/src/main/scala/xiangshan/backend/vector/Exu.scala
@@ -51,6 +51,12 @@ class Exu(val param: ExuParam)(implicit val p: Parameters) extends Module with H
   inEx.bits :<#= in.uop.bits
   inEx.bits.fuSel := VecInit(param.fuConfigs.map(_.fuSel2(in.uop.bits)))
   inEx.bits.data.src := bypass.out.src
+  if (param.numRegSrc >= 2) {
+    when (inEx.bits.ctrl.src12Rev) {
+      inEx.bits.data.src(0) := bypass.out.src(1)
+      inEx.bits.data.src(1) := bypass.out.src(0)
+    }
+  }
 
   ex zip (inEx +: ex) foreach {
     case (sink: ValidIO[Exu.ExStage], source: ValidIO[Exu.ExStage]) =>
@@ -426,6 +432,7 @@ object Exu {
 
     val frm       = Option.when(param.readFrm)(Frm())
     val vm        = Option.when(param.needVM)(Bool())
+    val src12Rev  = Bool()
     val vtype     = Option.when(param.readVType)(VType())
     val oldVType  = Option.when(param.readOldVType)(VType())
 
@@ -456,6 +463,7 @@ object Exu {
 
       this.frm.foreach(_ := deq.frm.get)
       this.vm.foreach(_ := deq.vm.get)
+      this.src12Rev := deq.src12Rev
       this.vtype.foreach(_ := deq.vtype.get)
       this.oldVType.foreach(_ := deq.oldVType.get)
 
diff --git a/src/main/scala/xiangshan/backend/vector/VecIssueQueue.scala b/src/main/scala/xiangshan/backend/vector/VecIssueQueue.scala
index 6294588c8d6..a4111ce897c 100644
--- a/src/main/scala/xiangshan/backend/vector/VecIssueQueue.scala
+++ b/src/main/scala/xiangshan/backend/vector/VecIssueQueue.scala
@@ -864,6 +864,7 @@ object VecIssueQueue {
     val opcode    = FuOpType()
 
     val vm        = Bool()
+    val src12Rev  = Bool()
     val vtype     = VType()
     val oldVType  = VType()
 
@@ -908,6 +909,7 @@ object VecIssueQueue {
       this.opcode := source.fuOpType
 
       this.vm := source.vm
+      this.src12Rev := source.src12Rev
       this.vtype := source.vtype
       this.oldVType := source.oldVType
 
@@ -951,6 +953,7 @@ object VecIssueQueue {
       this.opcode := source.fuOpType
 
       this.vm := source.vm.getOrElse(false.B)
+      this.src12Rev := false.B
       this.vtype := source.vtype.getOrElse(0.U.asTypeOf(this.vtype))
       this.oldVType := source.oldVType.getOrElse(0.U.asTypeOf(this.vtype))
 
@@ -1031,6 +1034,7 @@ object VecIssueQueue {
     val flushPipe    = Option.when(exuParam.needFlushPipe)(Bool())
 
     val vm           = Option.when(exuParam.needVM)(Bool())
+    val src12Rev     = Bool()
     val frm          = Option.when(exuParam.readFrm)(Frm())
     val vtype        = Option.when(exuParam.readVType)(VType())
     val oldVType     = Option.when(exuParam.readOldVType)(VType())
@@ -1041,6 +1045,7 @@ object VecIssueQueue {
       this.fuType := entry.payload.fuType
       this.opcode := entry.payload.opcode
       this.vm.foreach(_ := entry.payload.vm.get)
+      this.src12Rev := entry.payload.src12Rev
       this.robIdx := entry.status.robIdx
       this.uopIdx := entry.status.uopIdx
 
@@ -1166,6 +1171,7 @@ object VecIssueQueue {
     val fuType    = FuType()
     val opcode    = FuOpType()
     val vm        = Option.when(param.needVM)(Bool())
+    val src12Rev  = Bool()
     val vtype     = Option.when(param.readVType)(VType())
     val oldVType  = Option.when(param.readOldVType)(VType())
     val immType   = Option.when(param.needImm)(SelImm())
@@ -1194,6 +1200,7 @@ object VecIssueQueue {
       this.fuType := enq.fuType
       this.opcode := enq.opcode
       this.vm.foreach(_ := enq.vm)
+      this.src12Rev := enq.src12Rev
       this.vtype.foreach(_ := enq.vtype)
       this.oldVType.foreach(_ := enq.oldVType)
       this.immType.foreach(_ := enq.selImm)
```
