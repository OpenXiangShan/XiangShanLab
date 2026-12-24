# Commit Log
- Issue: #6562
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6562
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6562
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6562
- Changed files: 2
- Additions: 0
- Deletions: 111

## Files
- `src/main/scala/xiangshan/backend/vector/Decoder.scala`
- `src/main/scala/xiangshan/backend/vector/Exu.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/vector/Decoder.scala b/src/main/scala/xiangshan/backend/vector/Decoder.scala
deleted file mode 100644
index d119a91c47a..00000000000
--- a/src/main/scala/xiangshan/backend/vector/Decoder.scala
+++ /dev/null
@@ -1,33 +0,0 @@
-package xiangshan.backend.vector
-
-import chisel3._
-import chisel3.util.log2Up
-import xiangshan.FuOpType
-import xiangshan.backend.fu.FuType
-import xiangshan.frontend.ftq.FtqPtr
-import xiangshan._
-
-import org.chipsalliance.cde.config.{Parameters => P}
-
-package object Decoder {
-  class FuInfo extends Bundle {
-    val fuType          = FuType()
-    val fuOpType        = FuOpType()
-  }
-
-  class DecoderCtrlInfo extends Bundle {
-    val waitForward     = Bool() // no speculate execution
-    val blockBackward   = Bool()
-    val flushPipe       = Bool() // This inst will flush all the pipe when commit, like exception but can commit
-    val canRobCompress  = Bool()
-    val illegalInst     = Bool()
-    val virtualInst     = Bool()
-    val isXSTrap        = Bool()
-    val commitType      = CommitType()
-  }
-
-  class FtqInfo(implicit p: P) extends XSBundle {
-    val ftqPtr          = new FtqPtr
-    val ftqOffset       = UInt(FetchBlockInstOffsetWidth.W)
-  }
-}
diff --git a/src/main/scala/xiangshan/backend/vector/Exu.scala b/src/main/scala/xiangshan/backend/vector/Exu.scala
index 10bf7b1d646..fb3719e65c7 100644
--- a/src/main/scala/xiangshan/backend/vector/Exu.scala
+++ b/src/main/scala/xiangshan/backend/vector/Exu.scala
@@ -252,61 +252,6 @@ object Exu {
     val bypassCtrl = new InBypassCtrl(param)
     val debug = Option.when(backendParams.debugEn)(new DebugBundle())
 
-    def toOldExuInput: Bundles.ExuInput = {
-      val exuInput = Wire(new Bundles.ExuInput(param.getExeUnitParams()))
-      exuInput.fuType := this.ctrl.fuType
-      exuInput.fuOpType := this.ctrl.opcode
-      exuInput.src := this.data.src
-      exuInput.v0.foreach(_ := this.data.v0.get)
-      exuInput.vl.foreach(_ := this.data.vl.get)
-      exuInput.is0Lat.foreach(x => x := 0.U.asTypeOf(x))
-      exuInput.copySrc.foreach(x => x := 0.U.asTypeOf(x))
-      exuInput.selImm := 0.U
-      exuInput.imm := this.data.imm.getOrElse(0.U)
-      exuInput.nextPcOffset.foreach(x => x := 0.U.asTypeOf(x))
-      exuInput.robIdx := this.ctrl.robIdx
-      exuInput.iqIdx := 0.U
-      exuInput.isFirstIssue := false.B
-      exuInput.pdestCopy.foreach(x => x := 0.U.asTypeOf(x))
-      exuInput.rfWenCopy.foreach(x => x := 0.U.asTypeOf(x))
-      exuInput.fpWenCopy.foreach(x => x := 0.U.asTypeOf(x))
-      exuInput.vecWenCopy.foreach(x => x := 0.U.asTypeOf(x))
-      exuInput.v0WenCopy.foreach(x => x := 0.U.asTypeOf(x))
-      exuInput.vlWenCopy.foreach(x => x := 0.U.asTypeOf(x))
-      exuInput.loadDependencyCopy.foreach(x => x := 0.U.asTypeOf(x))
-      exuInput.pdest := this.ctrl.pdest
-      exuInput.pdestV0.foreach(_ := this.ctrl.pdestV0.get)
-      exuInput.pdestVl.foreach(_ := this.ctrl.pdestVl.get)
-      exuInput.rfWen.foreach(_ := this.ctrl.gpWen.get)
-      exuInput.fpWen.foreach(_ := this.ctrl.fpWen.get)
-      exuInput.vecWen.foreach(_ := this.ctrl.vpWen.get)
-      exuInput.v0Wen.foreach(_ := this.ctrl.v0Wen.get)
-      exuInput.vlWen.foreach(_ := this.ctrl.vlWen.get)
-      exuInput.oldVType.foreach(_ := this.ctrl.oldVType.get)
-      exuInput.vtype.foreach(_ := this.ctrl.vtype.get)
-      exuInput.flushPipe.foreach(_ := this.ctrl.flushPipe.get)
-      exuInput.rasAction.foreach(x => x := 0.U.asTypeOf(x))
-      exuInput.pc.foreach(x => x := 0.U.asTypeOf(x))
-      exuInput.isRVC.foreach(x => x := 0.U.asTypeOf(x))
-      exuInput.ftqIdx.foreach(x => x := 0.U.asTypeOf(x))
-      exuInput.ftqOffset.foreach(x => x := 0.U.asTypeOf(x))
-      exuInput.predictInfo.foreach(x => x := 0.U.asTypeOf(x))
-      exuInput.loadWaitBit.foreach(x => x := 0.U.asTypeOf(x))
-      exuInput.waitForRobIdx.foreach(x => x := 0.U.asTypeOf(x))
-      exuInput.storeSetHit.foreach(x => x := 0.U.asTypeOf(x))
-      exuInput.loadWaitStrict.foreach(x => x := 0.U.asTypeOf(x))
-      exuInput.ssid.foreach(x => x := 0.U.asTypeOf(x))
-      exuInput.lqIdx.foreach(x => x := 0.U.asTypeOf(x))
-      exuInput.sqIdx.foreach(x => x := this.ctrl.sqIdx.get)
-      exuInput.dataSources.foreach(x => x := 0.U.asTypeOf(x))
-      exuInput.exuSources.foreach(x => x := 0.U.asTypeOf(x))
-      exuInput.loadDependency.foreach(x => x := 0.U.asTypeOf(x))
-      exuInput.perfDebugInfo.foreach(x => x := this.ctrl.debug.get.perfDebugInfo)
-      exuInput.debug_seqNum.foreach(x => x := this.ctrl.debug.get.seqNum)
-
-      exuInput
-    }
-
     def <#=:(sink: Func.InCtrl): Unit = {
       sink.opcode                      := this.ctrl.opcode
       sink.latency                     := this.ctrl.latency
@@ -488,13 +433,6 @@ object Exu {
     }
   }
 
-  class BypassCtrl(val param: ExuParam, val pregParams: PregParams)(implicit p: Parameters) extends XSBundle {
-    private val sourceWidth = log2Up(pregParams.getNumWrite(backendParams))
-
-    val source = UInt(sourceWidth.W)
-    val delay = BypassDelay()
-  }
-
   class ToRf(val wbCfg: WbConfig, val pregParams: PregParams) extends Bundle {
     private val dataWidth = pregParams.dataCfg.dataWidth
     private val addrWidth = pregParams.addrWidth
@@ -540,22 +478,6 @@ object Exu {
       toRob
     }
 
-    def fromOldExuOutput(source: xiangshan.backend.Bundles.ExuOutput): Unit = {
-      this.robIdx := source.robIdx
-      this.flushPipe   .foreach(_ := source.flushPipe   .get)
-      this.replay      .foreach(_ := source.replay      .get)
-      this.redirect    .foreach(_ := source.redirect    .get)
-      this.fflags      .foreach(_ := source.fflags      .get)
-      this.vxsat       .foreach(_ := source.vxsat       .get)
-      this.exceptionVec := source.exceptionVec
-      this.trigger     .foreach(_ := source.trigger     .get)
-      this.debug.foreach { case x =>
-        x.debug         := source.debug
-        x.perfDebugInfo := source.perfDebugInfo.get
-        x.seqNum        := source.debug_seqNum.get
-      }
-    }
-
     def fromOldExuOutput(source: xiangshan.backend.Bundles.NewExuOutput): Unit = {
       this.robIdx                 := source.toRob.bits.robIdx
       this.flushPipe   .foreach(_ := source.toRob.bits.flushPipe   .get)
```
