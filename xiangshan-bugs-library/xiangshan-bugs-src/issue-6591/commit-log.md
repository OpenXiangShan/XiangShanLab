# Commit Log
- Issue: #6591
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6591
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6591
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6591
- Changed files: 5
- Additions: 13
- Deletions: 7

## Files
- `src/main/scala/xiangshan/backend/Backend.scala`
- `src/main/scala/xiangshan/backend/fu/CSR.scala`
- `src/main/scala/xiangshan/backend/fu/NewCSR/CSRBundles.scala`
- `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala`
- `src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/backend/Backend.scala b/src/main/scala/xiangshan/backend/Backend.scala
index 31c2d115f3c..301036cf48f 100644
--- a/src/main/scala/xiangshan/backend/Backend.scala
+++ b/src/main/scala/xiangshan/backend/Backend.scala
@@ -496,7 +496,9 @@ class BackendInlinedImp(override val wrapper: BackendInlined)(implicit p: Parame
   //Todo here need change design
   csrio.vpu.set_vtype.valid := commitVType.valid
   csrio.vpu.set_vtype.bits := ZeroExt(vtype, XLEN)
-  csrio.vpu.vl := vecRegion.out.diff.get.diffVl
+  csrio.vpu.diffVl.zip(vecRegion.out.diff).foreach { case (sink, source) =>
+    sink := source.diffVl
+  }
   csrio.vpu.dirty_vs := ctrlBlock.io.robio.csr.dirty_vs
   csrio.exception := ctrlBlock.io.robio.exception
   csrio.robDeqPtr := ctrlBlock.io.robio.robDeqPtr
diff --git a/src/main/scala/xiangshan/backend/fu/CSR.scala b/src/main/scala/xiangshan/backend/fu/CSR.scala
index d50f3695fe8..37ac12e4a62 100644
--- a/src/main/scala/xiangshan/backend/fu/CSR.scala
+++ b/src/main/scala/xiangshan/backend/fu/CSR.scala
@@ -49,7 +49,7 @@ class VpuCsrIO(implicit p: Parameters) extends XSBundle {
   val vstart = Input(Vstart())
   val vxrm = Input(UInt(2.W))
 
-  val vl = Output(Vl())
+  val diffVl = Option.when(backendParams.basicDebugEn)(Output(Vl()))
 
   val set_vstart = Output(Valid(UInt(XLEN.W)))
   val set_vtype = Output(Valid(UInt(XLEN.W)))
diff --git a/src/main/scala/xiangshan/backend/fu/NewCSR/CSRBundles.scala b/src/main/scala/xiangshan/backend/fu/NewCSR/CSRBundles.scala
index 3f873241514..a5d8b32846d 100644
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/CSRBundles.scala
+++ b/src/main/scala/xiangshan/backend/fu/NewCSR/CSRBundles.scala
@@ -188,7 +188,6 @@ object CSRBundles {
     val vxsat   = ValidIO(Vxsat())
     val vsDirty = Bool()
     val vtype   = ValidIO(new CSRVTypeBundle)
-    val vl      = Vl()
     val vstart  = ValidIO(Vstart())
   }
 
diff --git a/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala b/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
index 76f0ee24c59..9ef0fe6560c 100644
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
+++ b/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
@@ -156,6 +156,10 @@ class NewCSR(implicit val p: Parameters) extends Module
       val robDeqPtr = Input(new RobPtr)
     })
 
+    val fromRename = Input(new Bundle {
+      val diffVl = Option.when(backendParams.basicDebugEn)(Vl())
+    })
+
     val fromVecExcpMod = Input(new Bundle {
       val busy = Bool()
     })
@@ -650,7 +654,6 @@ class NewCSR(implicit val p: Parameters) extends Module
         m.robCommit.vsDirty := GatedValidRegNext(io.fromRob.commit.vsDirty)
         m.robCommit.vxsat   := RegNextWithEnable(io.fromRob.commit.vxsat)
         m.robCommit.vtype   := RegNextWithEnable(io.fromRob.commit.vtype)
-        m.robCommit.vl      := DelayN           (io.fromRob.commit.vl, 2) // not used yet
         m.robCommit.vstart  := RegNextWithEnable(io.fromRob.commit.vstart)
         m.writeFCSR         := writeFpLegal
         m.writeVCSR         := writeVecLegal
@@ -1732,7 +1735,7 @@ class NewCSR(implicit val p: Parameters) extends Module
     diffVecCSRState.vxsat := vcsr.vxsat.asUInt
     diffVecCSRState.vxrm := vcsr.vxrm.asUInt
     diffVecCSRState.vcsr := vcsr.rdata.asUInt
-    diffVecCSRState.vl := DelayN(io.fromRob.commit.vl, 2)
+    diffVecCSRState.vl := DelayN(io.fromRename.diffVl.get, 2)
     diffVecCSRState.vtype := vtype.rdata.asUInt
     diffVecCSRState.vlenb := vlenb.rdata.asUInt
 
diff --git a/src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala b/src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala
index 78cd0957b37..f6b5fc7f93c 100644
--- a/src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala
+++ b/src/main/scala/xiangshan/backend/fu/wrapper/CSR.scala
@@ -33,7 +33,6 @@ class CSR(cfg: FuConfig)(implicit p: Parameters) extends FuncUnit(cfg)
   val setVstart = csrIn.vpu.set_vstart
   val setVtype = csrIn.vpu.set_vtype
   val setVxsat = csrIn.vpu.set_vxsat
-  val vlFromPreg = csrIn.vpu.vl
 
   val flushPipe = Wire(Bool())
   val satpFlush = Wire(Bool())
@@ -150,7 +149,6 @@ class CSR(cfg: FuConfig)(implicit p: Parameters) extends FuncUnit(cfg)
   csrMod.io.fromRob.commit.vxsat.bits := setVxsat.bits
   csrMod.io.fromRob.commit.vsDirty := setVsDirty
   csrMod.io.fromRob.commit.vstart := setVstart
-  csrMod.io.fromRob.commit.vl := vlFromPreg
   // Todo: correct vtype
   csrMod.io.fromRob.commit.vtype.valid := setVtype.valid
   csrMod.io.fromRob.commit.vtype.bits.VILL := setVtype.bits(XLEN - 1)
@@ -164,6 +162,10 @@ class CSR(cfg: FuConfig)(implicit p: Parameters) extends FuncUnit(cfg)
 
   csrMod.io.fromRob.robDeqPtr := csrIn.robDeqPtr
 
+  csrMod.io.fromRename.diffVl.zip(csrIn.vpu.diffVl).foreach { case (sink, source) =>
+    sink := source
+  }
+
   csrMod.io.fromVecExcpMod.busy := io.csrin.get.fromVecExcpMod.busy
 
   csrMod.io.perf  := csrIn.perf
```
