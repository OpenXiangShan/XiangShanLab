# Commit Log
- Issue: #6563
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6563
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6563
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6563
- Changed files: 4
- Additions: 2
- Deletions: 26

## Files
- `src/main/scala/xiangshan/backend/Backend.scala`
- `src/main/scala/xiangshan/backend/CtrlBlock.scala`
- `src/main/scala/xiangshan/backend/dispatch/Dispatch.scala`
- `src/main/scala/xiangshan/backend/rename/BusyTable.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/Backend.scala b/src/main/scala/xiangshan/backend/Backend.scala
index d40c5a64d10..34acfadc2e9 100644
--- a/src/main/scala/xiangshan/backend/Backend.scala
+++ b/src/main/scala/xiangshan/backend/Backend.scala
@@ -199,8 +199,7 @@ class BackendInlinedImp(override val wrapper: BackendInlined)(implicit p: Parame
   private val csrin = intRegion.io.csrin.get
   private val csrio = intRegion.io.csrio.get
 
-  private val vlFromIntIsZero = false.B // Todo: enable this when vs3 dependency elimination is ready
-  private val vlFromIntIsVlmax = false.B
+  private val vlFromIntIsVlmax = false.B // Todo: enable this when vs3 dependency elimination is ready
 
   private val backendCriticalError = Wire(Bool())
 
@@ -265,7 +264,6 @@ class BackendInlinedImp(override val wrapper: BackendInlined)(implicit p: Parame
     x._1.valid := x._2.wen
     x._1.bits := x._2.pdest
   })
-  ctrlBlock.io.toDispatch.vlWriteBackInfo.vlFromIntIsZero := vlFromIntIsZero
   ctrlBlock.io.toDispatch.vlWriteBackInfo.vlFromIntIsVlmax := vlFromIntIsVlmax
   ctrlBlock.io.csrCtrl <> intRegion.io.csrio.get.customCtrl
   ctrlBlock.io.robio.csr.intrBitSet := intRegion.io.csrio.get.interrupt
diff --git a/src/main/scala/xiangshan/backend/CtrlBlock.scala b/src/main/scala/xiangshan/backend/CtrlBlock.scala
index 60169f50b73..29e3f03dbec 100644
--- a/src/main/scala/xiangshan/backend/CtrlBlock.scala
+++ b/src/main/scala/xiangshan/backend/CtrlBlock.scala
@@ -983,7 +983,6 @@ class CtrlBlockIO()(implicit p: Parameters, params: BackendParams) extends XSBun
     val wbPregsV0 = Vec(backendParams.numPregWb(V0Data()), Flipped(ValidIO(UInt(PhyRegIdxWidth.W))))
     val wbPregsVl = Vec(backendParams.numPregWb(VlData()), Flipped(ValidIO(UInt(PhyRegIdxWidth.W))))
     val vlWriteBackInfo = new Bundle {
-      val vlFromIntIsZero  = Input(Bool())
       val vlFromIntIsVlmax = Input(Bool())
     }
     val debugIQValidNumVec = Option.when(backendParams.debugEn)(Vec(IQNum, Input(UInt(maxIQSize.U.getWidth.W))))
diff --git a/src/main/scala/xiangshan/backend/dispatch/Dispatch.scala b/src/main/scala/xiangshan/backend/dispatch/Dispatch.scala
index 8d1b61b6648..d18613f14c7 100644
--- a/src/main/scala/xiangshan/backend/dispatch/Dispatch.scala
+++ b/src/main/scala/xiangshan/backend/dispatch/Dispatch.scala
@@ -127,7 +127,6 @@ class Dispatch(implicit p: Parameters) extends XSModule with HasPerfEvents {
     val ldCancel = Vec(backendParams.LdExuCnt, Flipped(new LoadCancelIO))
     // to vlbusytable
     val vlWriteBackInfo = new Bundle {
-      val vlFromIntIsZero  = Input(Bool())
       val vlFromIntIsVlmax = Input(Bool())
     }
     // from LsqEnqCtrl
@@ -386,10 +385,9 @@ class Dispatch(implicit p: Parameters) extends XSModule with HasPerfEvents {
     val vma = fromRename(i).bits.vtype.vma
     val vm = fromRename(i).bits.vm
     val vlIsVlmax = vlBusyTable.io_vl_read.vlReadInfo(i).is_vlmax
-    val vlIsNonZero = vlBusyTable.io_vl_read.vlReadInfo(i).is_nonzero
     val ignoreTail = vlIsVlmax && (vm =/= 0.U || vma)
     val ignoreWhole = (vm =/= 0.U || vma) && vta
-    ignoreOldVdVec(i) := vlBusyTable.io.read(i).resp && vlIsNonZero && (ignoreTail || ignoreWhole) && !FuType.isStore(fromRename(i).bits.fuType)
+    ignoreOldVdVec(i) := vlBusyTable.io.read(i).resp && (ignoreTail || ignoreWhole) && !FuType.isStore(fromRename(i).bits.fuType)
     allSrcState(i)(j)(k) := Mux1H(Seq(
       SrcType.isVp(fromRename(i).bits.srcType(j)) -> (vpBusyTable.out.readResp(readidx) || ignoreOldVdVec(i)),
       SrcType.isImm(fromRename(i).bits.srcType(j)) -> SrcState.rdy,
diff --git a/src/main/scala/xiangshan/backend/rename/BusyTable.scala b/src/main/scala/xiangshan/backend/rename/BusyTable.scala
index d879cec3afc..4cd946bb091 100644
--- a/src/main/scala/xiangshan/backend/rename/BusyTable.scala
+++ b/src/main/scala/xiangshan/backend/rename/BusyTable.scala
@@ -34,7 +34,6 @@ class BusyTableReadIO(implicit p: Parameters) extends XSBundle {
 }
 
 class VlBusyTableReadIO(implicit p: Parameters) extends XSBundle {
-  val is_nonzero = Output(Bool())
   val is_vlmax = Output(Bool())
 }
 
@@ -188,7 +187,6 @@ class VlBusyTable(numReadPorts: Int, numWritePorts: Int, numPhyPregs: Int, pregW
 
   val io_vl_Wb = IO(new Bundle() {
     val vlWriteBackInfo = new Bundle {
-      val vlFromIntIsZero  = Input(Bool())
       val vlFromIntIsVlmax = Input(Bool())
     }
   })
@@ -198,32 +196,16 @@ class VlBusyTable(numReadPorts: Int, numWritePorts: Int, numPhyPregs: Int, pregW
 
   var intSchdVlWbPort = p(XSCoreParamsKey).intSchdVlWbPort
 
-  val nonzeroTableUpdate = Wire(Vec(numPhyPregs, Bool()))
   val vlmaxTableUpdate = Wire(Vec(numPhyPregs, Bool()))
 
   val intVlWb = Mux(io.wbPregs(intSchdVlWbPort).valid, UIntToOH(io.wbPregs(intSchdVlWbPort).bits), 0.U)
   // when other ports write back, we cannot know the vl value, so we should set the vl table to busy
   val otherPortsWb = io.wbPregs.zipWithIndex.filter(x => x._2 != intSchdVlWbPort).map(x => Mux(x._1.valid, UIntToOH(x._1.bits), 0.U)).foldLeft(0.U)(_ | _)
 
-  val nonzeroTable = VecInit((0 until numPhyPregs).zip(nonzeroTableUpdate).map{ case (idx, update) =>
-    RegEnable(update, 0.U(1.W), allocMask(idx) || ldCancelMask(idx) || intVlWb(idx) || otherPortsWb(idx))
-  }).asUInt
   val vlmaxTable = VecInit((0 until numPhyPregs).zip(vlmaxTableUpdate).map{ case (idx, update) =>
     RegEnable(update, 0.U(1.W), allocMask(idx) || ldCancelMask(idx) || intVlWb(idx) || otherPortsWb(idx))
   }).asUInt
 
-
-  nonzeroTableUpdate.zipWithIndex.foreach{ case (update, idx) =>
-    when(intVlWb(idx)) {
-      // int schd vl write back, check whether the vl is zero
-      update := io_vl_Wb.vlWriteBackInfo.vlFromIntIsZero
-    }.elsewhen(otherPortsWb(idx) || allocMask(idx) || ldCancelMask(idx)) {
-      update := true.B
-    }.otherwise {
-      update := nonzeroTable(idx)
-    }
-  }
-
   vlmaxTableUpdate.zipWithIndex.foreach{ case (update, idx) =>
     when(intVlWb(idx)) {
       // int schd vl write back, check whether the vl is vlmax
@@ -236,7 +218,6 @@ class VlBusyTable(numReadPorts: Int, numWritePorts: Int, numPhyPregs: Int, pregW
   }
 
   io_vl_read.vlReadInfo.zip(io.read).foreach{ case (vlRes, res) =>
-    vlRes.is_nonzero := !nonzeroTable(res.req)
     vlRes.is_vlmax := !vlmaxTable(res.req)
   }
 }
```
