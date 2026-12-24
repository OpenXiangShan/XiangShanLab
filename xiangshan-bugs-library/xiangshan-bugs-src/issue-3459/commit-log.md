# Commit Log
- Issue: #3459
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/3459
- Issue state: closed
- Tested RTL commit: -
- Related PR: #3459
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/3459
- Changed files: 3
- Additions: 54
- Deletions: 25

## Files
- `src/main/scala/system/SoC.scala`
- `src/main/scala/top/XSNoCTop.scala`
- `src/main/scala/xiangshan/XSTileWrap.scala`

## Diff
```diff
diff --git a/src/main/scala/system/SoC.scala b/src/main/scala/system/SoC.scala
index 0e78dc7fe4b..9db0fc02d54 100644
--- a/src/main/scala/system/SoC.scala
+++ b/src/main/scala/system/SoC.scala
@@ -59,10 +59,8 @@ case class SoCParameters
   NumIRSrc: Int = 256,
   UseXSNoCTop: Boolean = false,
   IMSICUseTL: Boolean = false,
-  CHIAsyncBridge: AsyncQueueParams = AsyncQueueParams(
-    depth = 4,
-    sync = 3
-  )
+  EnableCHIAsyncBridge: Option[AsyncQueueParams] = Some(AsyncQueueParams(depth = 4, sync = 3)),
+  EnableClintAsyncBridge: Option[AsyncQueueParams] = Some(AsyncQueueParams(1))
 ){
   // L3 configurations
   val L3InnerBusWidth = 256
@@ -96,6 +94,10 @@ trait HasSoCParameter {
   val SetIpNumValidSize = soc.NumHart * soc.NumIRFiles
 
   val NumIRSrc = soc.NumIRSrc
+
+  val EnableCHIAsyncBridge = if (enableCHI && soc.EnableCHIAsyncBridge.isDefined)
+    soc.EnableCHIAsyncBridge else None
+  val EnableClintAsyncBridge = soc.EnableClintAsyncBridge
 }
 
 class ILABundle extends Bundle {}
diff --git a/src/main/scala/top/XSNoCTop.scala b/src/main/scala/top/XSNoCTop.scala
index df94ff05aae..fb7930fc10d 100644
--- a/src/main/scala/top/XSNoCTop.scala
+++ b/src/main/scala/top/XSNoCTop.scala
@@ -52,6 +52,8 @@ class XSNoCTop()(implicit p: Parameters) extends BaseXSSoc with HasSoCParameter
     }
   }
 
+  require(enableCHI)
+
   // xstile
   val core_with_l2 = LazyModule(new XSTileWrap()(p.alter((site, here, up) => {
     case XSCoreParamsKey => tiles.head
@@ -134,16 +136,28 @@ class XSNoCTop()(implicit p: Parameters) extends BaseXSSoc with HasSoCParameter
     io.riscv_halt := core_with_l2.module.io.cpu_halt
     core_with_l2.module.io.reset_vector := io.riscv_rst_vec
 
-    val clintTimeAsyncQueueSource = withClockAndReset(soc_clock, soc_reset_sync) { Module(new AsyncQueueSource(UInt(64.W), AsyncQueueParams(1))) }
-    clintTimeAsyncQueueSource.io.enq.valid := io.clintTime.valid
-    clintTimeAsyncQueueSource.io.enq.bits := io.clintTime.bits
-    core_with_l2.module.io.clintTimeAsync <> clintTimeAsyncQueueSource.io.async
+    EnableClintAsyncBridge match {
+      case Some(param) =>
+        val source = withClockAndReset(soc_clock, soc_reset_sync) {
+          Module(new AsyncQueueSource(UInt(64.W), param))
+        }
+        source.io.enq.valid := io.clintTime.valid
+        source.io.enq.bits := io.clintTime.bits
+        core_with_l2.module.io.clintTime.get <> source.io.async
+      case None =>
+        core_with_l2.module.io.clintTime.get <> io.clintTime
+    }
 
-    val chiAsyncBridgeSink = withClockAndReset(noc_clock, noc_reset_sync) {
-      Module(new CHIAsyncBridgeSink(soc.CHIAsyncBridge))
+    EnableCHIAsyncBridge match {
+      case Some(param) =>
+        val sink = withClockAndReset(noc_clock, noc_reset_sync) {
+          Module(new CHIAsyncBridgeSink(param))
+        }
+        sink.io.async <> core_with_l2.module.io.chi.get
+        io.chi <> sink.io.deq
+      case None =>
+        io.chi <> core_with_l2.module.io.chi.get
     }
-    chiAsyncBridgeSink.io.async <> core_with_l2.module.io.chi.get
-    io.chi <> chiAsyncBridgeSink.io.deq
 
     core_with_l2.module.io.msiInfo.valid := wrapper.u_imsic_bus_top.module.o_msi_info_vld
     core_with_l2.module.io.msiInfo.bits.info := wrapper.u_imsic_bus_top.module.o_msi_info
diff --git a/src/main/scala/xiangshan/XSTileWrap.scala b/src/main/scala/xiangshan/XSTileWrap.scala
index dc7fa738bec..72a5667824e 100644
--- a/src/main/scala/xiangshan/XSTileWrap.scala
+++ b/src/main/scala/xiangshan/XSTileWrap.scala
@@ -46,8 +46,6 @@ class XSTileWrap()(implicit p: Parameters) extends LazyModule
   tile.debug_int_node := IntBuffer(2) := debugIntNode
   tile.plic_int_node :*= IntBuffer(2) :*= plicIntNode
   class XSTileWrapImp(wrapper: LazyModule) extends LazyModuleImp(wrapper) {
-    val chiAsyncBridgeParams = soc.CHIAsyncBridge
-
     val io = IO(new Bundle {
       val hartId = Input(UInt(hartIdLen.W))
       val msiInfo = Input(ValidIO(new MsiInfoBundle))
@@ -57,9 +55,15 @@ class XSTileWrap()(implicit p: Parameters) extends LazyModule
         val robHeadPaddr = Valid(UInt(PAddrBits.W))
         val l3MissMatch = Input(Bool())
       }
-      val chi = if (enableCHI) Some(new AsyncPortIO(chiAsyncBridgeParams)) else None
+      val chi = EnableCHIAsyncBridge match {
+        case Some(param) => Some(new AsyncPortIO(param))
+        case None => Some(new PortIO)
+      }
       val nodeID = if (enableCHI) Some(Input(UInt(NodeIDWidth.W))) else None
-      val clintTimeAsync = Flipped(new AsyncBundle(UInt(64.W), AsyncQueueParams(1)))
+      val clintTime = EnableClintAsyncBridge match {
+        case Some(param) => Some(Flipped(new AsyncBundle(UInt(64.W), param)))
+        case None => Some(Input(ValidIO(UInt(64.W))))
+      }
     })
 
     val imsicAsync = Module(new IMSICAsync())
@@ -73,17 +77,26 @@ class XSTileWrap()(implicit p: Parameters) extends LazyModule
     tile.module.io.nodeID.foreach(_ := io.nodeID.get)
 
     // CLINT Async Queue Sink
-    val clintTimeAsyncQueueSink = Module(new AsyncQueueSink(UInt(64.W), AsyncQueueParams(1)))
-    clintTimeAsyncQueueSink.io.async <> io.clintTimeAsync
-    clintTimeAsyncQueueSink.io.deq.ready := true.B
-    tile.module.io.clintTime.valid := clintTimeAsyncQueueSink.io.deq.valid
-    tile.module.io.clintTime.bits := clintTimeAsyncQueueSink.io.deq.bits
+    EnableClintAsyncBridge match {
+      case Some(param) =>
+        val sink = Module(new AsyncQueueSink(UInt(64.W), param))
+        sink.io.async <> io.clintTime.get
+        sink.io.deq.ready := true.B
+        tile.module.io.clintTime.valid := sink.io.deq.valid
+        tile.module.io.clintTime.bits := sink.io.deq.bits
+      case None =>
+        tile.module.io.clintTime := io.clintTime.get
+    }
 
     // CHI Async Queue Source
-    if (enableCHI) {
-      val chiAsyncBridgeSource = Module(new CHIAsyncBridgeSource(chiAsyncBridgeParams))
-      chiAsyncBridgeSource.io.enq <> tile.module.io.chi.get
-      io.chi.get <> chiAsyncBridgeSource.io.async
+    EnableCHIAsyncBridge match {
+      case Some(param) =>
+        val source = Module(new CHIAsyncBridgeSource(param))
+        source.io.enq <> tile.module.io.chi.get
+        io.chi.get <> source.io.async
+      case None =>
+        require(enableCHI)
+        io.chi.get <> tile.module.io.chi.get
     }
 
     dontTouch(io.hartId)
```
