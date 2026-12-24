# Commit Log
- Issue: #6340
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6340
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6340
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6340
- Changed files: 54
- Additions: 629
- Deletions: 401

## Files
- `.github/workflows/emu-basics.yml`
- `scripts/xiangshan.py`
- `src/main/scala/xiangshan/Bundle.scala`
- `src/main/scala/xiangshan/Parameters.scala`
- `src/main/scala/xiangshan/backend/Bundles.scala`
- `src/main/scala/xiangshan/backend/CtrlBlock.scala`
- `src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/CSREvent.scala`
- `src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala`
- `src/main/scala/xiangshan/backend/fu/wrapper/BranchUnit.scala`
- `src/main/scala/xiangshan/backend/fu/wrapper/JumpUnit.scala`
- `src/main/scala/xiangshan/cache/mmu/TLB.scala`
- `src/main/scala/xiangshan/frontend/Bundles.scala`
- `src/main/scala/xiangshan/frontend/PrunedAddr.scala`
- `src/main/scala/xiangshan/frontend/TwoFetch.scala`
- `src/main/scala/xiangshan/frontend/bpu/Abstracts.scala`
- `src/main/scala/xiangshan/frontend/bpu/Bpu.scala`
- `src/main/scala/xiangshan/frontend/bpu/Bundles.scala`
- `src/main/scala/xiangshan/frontend/bpu/Helpers.scala`
- `src/main/scala/xiangshan/frontend/bpu/abtb/AheadBtb.scala`
- `src/main/scala/xiangshan/frontend/bpu/history/commonhr/Bundles.scala`
- `src/main/scala/xiangshan/frontend/bpu/history/commonhr/CommonHR.scala`
- `src/main/scala/xiangshan/frontend/bpu/history/phr/Bundles.scala`
- `src/main/scala/xiangshan/frontend/bpu/history/phr/Phr.scala`
- `src/main/scala/xiangshan/frontend/bpu/ittage/Bundles.scala`
- `src/main/scala/xiangshan/frontend/bpu/ittage/Ittage.scala`
- `src/main/scala/xiangshan/frontend/bpu/ittage/IttageTable.scala`
- `src/main/scala/xiangshan/frontend/bpu/mbtb/Bundles.scala`
- `src/main/scala/xiangshan/frontend/bpu/mbtb/MainBtbAlignBank.scala`
- `src/main/scala/xiangshan/frontend/bpu/ras/Bundles.scala`
- `src/main/scala/xiangshan/frontend/bpu/ras/MicroRas.scala`
- `src/main/scala/xiangshan/frontend/bpu/ras/Ras.scala`
- `src/main/scala/xiangshan/frontend/bpu/ras/RasStack.scala`
- `src/main/scala/xiangshan/frontend/bpu/sc/Bundles.scala`
- `src/main/scala/xiangshan/frontend/bpu/sc/Sc.scala`
- `src/main/scala/xiangshan/frontend/bpu/tage/Bundles.scala`
- `src/main/scala/xiangshan/frontend/bpu/tage/Tage.scala`
- `src/main/scala/xiangshan/frontend/bpu/ubtb/MicroBtb.scala`
- `src/main/scala/xiangshan/frontend/bpu/utage/MicroTage.scala`
- `src/main/scala/xiangshan/frontend/ftq/Bundles.scala`
- `src/main/scala/xiangshan/frontend/ftq/EntryQueue.scala`
- `src/main/scala/xiangshan/frontend/ftq/Ftq.scala`
- `src/main/scala/xiangshan/frontend/ftq/IfuRedirectReceiver.scala`
- `src/main/scala/xiangshan/frontend/ibuffer/Bundles.scala`
- `src/main/scala/xiangshan/frontend/icache/Bundles.scala`
- `src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala`
- `src/main/scala/xiangshan/frontend/icache/ICachePrefetchPipe.scala`
- `src/main/scala/xiangshan/frontend/ifu/Bundles.scala`
- `src/main/scala/xiangshan/frontend/ifu/FrontendTrigger.scala`
- `src/main/scala/xiangshan/frontend/ifu/Helpers.scala`
- `src/main/scala/xiangshan/frontend/ifu/Ifu.scala`
- `src/main/scala/xiangshan/frontend/ifu/PreDecode.scala`
- `src/main/scala/xiangshan/frontend/ifu/PredChecker.scala`
- `src/main/scala/xiangshan/frontend/simfrontend/SimFrontend.scala`
- `src/test/scala/xiangshan/frontend/FrontendTrigger.scala`

## Diff
```diff
diff --git a/.github/workflows/emu-basics.yml b/.github/workflows/emu-basics.yml
index 28b5ab3b2b8..f3198a4340d 100644
--- a/.github/workflows/emu-basics.yml
+++ b/.github/workflows/emu-basics.yml
@@ -106,7 +106,7 @@ jobs:
           # - name: rvv-bench
           - name: f16_test
           - name: zcb-test
-          - name: crosspage-fetch-test
+          - name: frontend-misc-test
       fail-fast: false
       max-parallel: 4
     steps:
diff --git a/scripts/xiangshan.py b/scripts/xiangshan.py
index 12d082a7767..40e1e15019c 100644
--- a/scripts/xiangshan.py
+++ b/scripts/xiangshan.py
@@ -542,19 +542,37 @@ def __get_ci_iopmptest(self, name=None):
         iopmp_test = map(lambda x: os.path.join(base_dir, x), workloads)
         return iopmp_test
 
-    def __get_ci_crosspage_fetch_test(self, name=None):
-        base_dir = "/nfs/home/share/ci-workloads/crosspage-fetch"
+    def __get_ci_frontend_misc_test(self, name=None):
+        base_dir = "/nfs/home/share/ci-workloads/frontend"
         workloads = [
-            "crosspage_pad2b_page1_exec_page2_exec-riscv64-xs.bin",       # normal
-            "crosspage_pad2b_page1_exec_page2_exec_io-riscv64-xs.bin",    # normal -> mmio
-            "crosspage_pad2b_page1_exec_page2_none-riscv64-xs.bin",       # normal -> page fault
-            "crosspage_pad2b_page1_exec_page2_io-riscv64-xs.bin",         # normal -> mmio page fault
-            "crosspage_pad2b_page1_exec_io_page2_exec-riscv64-xs.bin",    # mmio -> normal
-            "crosspage_pad2b_page1_exec_io_page2_exec_io-riscv64-xs.bin", # mmio
-            "crosspage_pad2b_page1_exec_io_page2_none-riscv64-xs.bin",    # mmio -> page fault
-            "crosspage_pad2b_page1_exec_io_page2_io-riscv64-xs.bin",      # mmio -> mmio page fault
-            "crosspage_pad2b_page1_none_page2_exec-riscv64-xs.bin",       # page fault
-            "crosspage_pad2b_page1_none_page2_exec_io-riscv64-xs.bin",    # page fault -> mmio
+            # test single instruction fetch across page boundary, with different combinations of page attributes/permissions
+            "crosspage-fetch/pad2b_page1_exec_page2_exec-riscv64-xs.bin",       # normal
+            "crosspage-fetch/pad2b_page1_exec_page2_exec_io-riscv64-xs.bin",    # normal -> mmio
+            "crosspage-fetch/pad2b_page1_exec_page2_none-riscv64-xs.bin",       # normal -> page fault
+            "crosspage-fetch/pad2b_page1_exec_page2_io-riscv64-xs.bin",         # normal -> mmio page fault
+            "crosspage-fetch/pad2b_page1_exec_io_page2_exec-riscv64-xs.bin",    # mmio -> normal
+            "crosspage-fetch/pad2b_page1_exec_io_page2_exec_io-riscv64-xs.bin", # mmio
+            "crosspage-fetch/pad2b_page1_exec_io_page2_none-riscv64-xs.bin",    # mmio -> page fault
+            "crosspage-fetch/pad2b_page1_exec_io_page2_io-riscv64-xs.bin",      # mmio -> mmio page fault
+            "crosspage-fetch/pad2b_page1_none_page2_exec-riscv64-xs.bin",       # page fault
+            "crosspage-fetch/pad2b_page1_none_page2_exec_io-riscv64-xs.bin",    # page fault -> mmio
+            # test fetching from non-canonical pc
+            "fetch-canonical-check-test/sv39-riscv64-xs.bin",          # fall-through to a non-canonical pc (bpu)
+            "fetch-canonical-check-test/sv39-half-rvi-riscv64-xs.bin", # fall-through to a non-canonical pc (bpu), with a rvi crossing page
+            "fetch-canonical-check-test/sv39-beqz-riscv64-xs.bin",     # branch to a non-canonical pc (branchUnit)
+            "fetch-canonical-check-test/sv39-jal-riscv64-xs.bin",      # jump to a non-canonical pc (ifu)
+            "fetch-canonical-check-test/sv39-jalr-riscv64-xs.bin",     # indirect jump to a non-canonical pc (jumpUnit)
+            "fetch-canonical-check-test/sv39-mret-riscv64-xs.bin",     # mret to a non-canonical pc (csr)
+            "fetch-canonical-check-test/sv39-sret-riscv64-xs.bin",     # sret to a non-canonical pc (csr)
+            # test fetching from non-canonical pc again, but in sv48x4 mode
+            "fetch-canonical-check-test/sv48x4-riscv64-xs.bin",
+            "fetch-canonical-check-test/sv48x4-half-rvi-riscv64-xs.bin",
+            "fetch-canonical-check-test/sv48x4-beqz-riscv64-xs.bin",
+            "fetch-canonical-check-test/sv48x4-jal-riscv64-xs.bin",
+            "fetch-canonical-check-test/sv48x4-jalr-riscv64-xs.bin",
+            "fetch-canonical-check-test/sv48x4-mret-riscv64-xs.bin",
+            "fetch-canonical-check-test/sv48x4-sret-riscv64-xs.bin",
+            # we also have sv39x4, sv48, sv57, but 39 and 48x4 should cover all situation, so these are not included in the ci test.
         ]
         return map(lambda x: os.path.join(base_dir, x), workloads)
 
@@ -645,7 +663,7 @@ def run_ci(self, test):
             "f16_test": self.__get_ci_F16test,
             "zcb-test": self.__get_ci_zcbtest,
             "iopmp-test": self.__get_ci_iopmptest,
-            "crosspage-fetch-test": self.__get_ci_crosspage_fetch_test,
+            "frontend-misc-test": self.__get_ci_frontend_misc_test,
         }
         for target in all_tests.get(test, self.__get_ci_workloads)(test):
             print(target)
@@ -678,7 +696,7 @@ def run_ci_vcs(self, test):
             "f16_test": self.__get_ci_F16test,
             "zcb-test": self.__get_ci_zcbtest,
             "iopmp-test": self.__get_ci_iopmptest,
-            "crosspage-fetch-test": self.__get_ci_crosspage_fetch_test,
+            "frontend-misc-test": self.__get_ci_frontend_misc_test,
         }
         for target in all_tests.get(test, self.__get_ci_workloads)(test):
             print(target)
diff --git a/src/main/scala/xiangshan/Bundle.scala b/src/main/scala/xiangshan/Bundle.scala
index 78138ab3a53..8f20de9bd26 100644
--- a/src/main/scala/xiangshan/Bundle.scala
+++ b/src/main/scala/xiangshan/Bundle.scala
@@ -29,7 +29,7 @@ import org.chipsalliance.cde.config.Parameters
 
 import xiangshan.frontend.IfuToBackendIO
 import xiangshan.frontend.PreDecodeInfo
-import xiangshan.frontend.PrunedAddr
+import xiangshan.frontend.Pc
 import xiangshan.frontend.bpu.BpuCtrl
 import xiangshan.frontend.bpu.BranchAttribute
 import xiangshan.frontend.ftq.FtqPtr
@@ -293,8 +293,8 @@ object Redirect extends HasCircularQueuePtrHelper {
 class Resolve(implicit p: Parameters) extends XSBundle {
   val ftqIdx: FtqPtr = new FtqPtr
   val ftqOffset: UInt = UInt(FetchBlockInstOffsetWidth.W)
-  val pc: PrunedAddr = PrunedAddr(VAddrBits)
-  val target: PrunedAddr = PrunedAddr(VAddrBits)
+  val pc: Pc = Pc()
+  val target: Pc = Pc()
   val taken: Bool = Bool()
   val mispredict: Bool = Bool()
   val attribute: BranchAttribute = new BranchAttribute
diff --git a/src/main/scala/xiangshan/Parameters.scala b/src/main/scala/xiangshan/Parameters.scala
index 2d26c5dea75..dc105879f35 100644
--- a/src/main/scala/xiangshan/Parameters.scala
+++ b/src/main/scala/xiangshan/Parameters.scala
@@ -629,13 +629,8 @@ trait HasXSParameter {
     }
   } // VAddrBits is Virtual Memory addr bits
 
-  def VAddrMaxBits = {
-    if(EnableSv48) {
-      coreParams.VAddrBitsSv48 max coreParams.GPAddrBitsSv48x4
-    } else {
-      coreParams.VAddrBitsSv39 max coreParams.GPAddrBitsSv39x4
-    }
-  }
+  def GuardedVAddrBits = VAddrBits + 1 // 1 extra guard bit for overflow/canonical check
+
   def SdidLength = coreParams.SdidLength
   def AsidLength = coreParams.AsidLength
   def VmidLength = coreParams.VmidLength
diff --git a/src/main/scala/xiangshan/backend/Bundles.scala b/src/main/scala/xiangshan/backend/Bundles.scala
index 1df7b8568c6..6877d7140cc 100644
--- a/src/main/scala/xiangshan/backend/Bundles.scala
+++ b/src/main/scala/xiangshan/backend/Bundles.scala
@@ -1704,7 +1704,7 @@ class ExuOutputVLoad(val params: ExeUnitParams)(implicit val p: Parameters) exte
   }
 
   class ExceptionInfo(implicit p: Parameters) extends XSBundle {
-    val pc = UInt(VAddrData().dataWidth.W)
+    val pc = UInt((VAddrData().dataWidth + 1).W)
     val instr = UInt(32.W)
     val commitType = CommitType()
     val exceptionVec = ExceptSparseVec() // TODO: optimize valid indices
diff --git a/src/main/scala/xiangshan/backend/CtrlBlock.scala b/src/main/scala/xiangshan/backend/CtrlBlock.scala
index bea3aa5cd75..56d9368c2d9 100644
--- a/src/main/scala/xiangshan/backend/CtrlBlock.scala
+++ b/src/main/scala/xiangshan/backend/CtrlBlock.scala
@@ -33,7 +33,7 @@ import xiangshan.backend.fu.wrapper.CSRToDecode
 import xiangshan.backend.rename.{Rename, RenameTableWrapper, SnapshotGenerator}
 import xiangshan.backend.rob.{Rob, RobCSRIO, RobCoreTopDownIO, RobDebugRollingIO, RobLsqIO, RobPtr}
 import xiangshan.frontend.ftq.{FtqPtr, FtqRead, HasFtqParameters}
-import xiangshan.frontend.PrunedAddr
+import xiangshan.frontend.GuardedPc
 import xiangshan.mem.{LqPtr, LsqEnqCtrl, LsqEnqIO, SqPtr, ToLsqEnqCtrl}
 import xiangshan.backend.issue.{FpScheduler, IntScheduler, VecScheduler}
 import xiangshan.backend.trace._
@@ -100,7 +100,7 @@ class CtrlBlockImp(
   val redirectGen = Module(new RedirectGenerator)
   val lsqEnqCtrl = Module(new LsqEnqCtrl)
   private def hasRen: Boolean = true
-  private val pcMem = Module(new SyncDataModuleTemplate(PrunedAddr(VAddrBits), FtqSize, numPcMemRead, 1, "BackendPC", hasRen = hasRen))
+  private val pcMem = Module(new SyncDataModuleTemplate(GuardedPc(), FtqSize, numPcMemRead, 1, "BackendPC", hasRen = hasRen))
   private val rob = wrapper.rob.module
   private val memCtrl = Module(new MemCtrl(params))
 
@@ -113,9 +113,10 @@ class CtrlBlockImp(
 
   pcMem.io.ren.get(pcMemRdIndexes("robFlush").head) := s0_robFlushRedirect.valid
   pcMem.io.raddr(pcMemRdIndexes("robFlush").head) := s0_robFlushRedirect.bits.ftqIdx.value
-  val robFlushPCOffset = Reg(UInt(VAddrBits.W))
+  val robFlushPCOffset = Reg(UInt(GuardedVAddrBits.W))
   when(s0_robFlushRedirect.valid) {
-    robFlushPCOffset := s0_robFlushRedirect.bits.getPcOffset()
+    // exception-related datapath needs guard bit, apply signExt to offset
+    robFlushPCOffset := SignExt(s0_robFlushRedirect.bits.getPcOffset(), GuardedVAddrBits)
   }
   private val s1_robFlushPc = pcMem.io.rdata(pcMemRdIndexes("robFlush").head).toUInt + robFlushPCOffset
   private val s3_redirectGen = redirectGen.io.stage2Redirect
@@ -218,22 +219,23 @@ class CtrlBlockImp(
   for ((pcMemIdx, i) <- pcMemRdIndexes("memPredLoad").zipWithIndex) {
     val ren   = mdpTrainValid
     val raddr = io.fromMem.mdpTrain.bits.ftqIdx.value
-    val offset = RegEnable(io.fromMem.mdpTrain.bits.getPcOffset, mdpTrainValid)
+    val offset = RegEnable(io.fromMem.mdpTrain.bits.getPcOffset(), mdpTrainValid)
     pcMem.io.ren.get(pcMemIdx) := ren
     pcMem.io.raddr(pcMemIdx) := raddr
-    memCtrl.io.memPredUpdate.ldpc := XORFold((pcMem.io.rdata(pcMemIdx).toUInt + offset)(VAddrBits - 1, 1), MemPredPCWidth)
+    // pcMem.rdata includes a guard bit used only by exception-related path, do .unGuard explicitly
+    memCtrl.io.memPredUpdate.ldpc := XORFold((pcMem.io.rdata(pcMemIdx).unGuard.toUInt + offset)(VAddrBits - 1, 1), MemPredPCWidth)
 
     // update wait table, will be remove in the future
-    memCtrl.io.memPredUpdate.waddr := XORFold((pcMem.io.rdata(pcMemIdx).toUInt + offset)(VAddrBits - 1, 1), MemPredPCWidth)
+    memCtrl.io.memPredUpdate.waddr := XORFold((pcMem.io.rdata(pcMemIdx).unGuard.toUInt + offset)(VAddrBits - 1, 1), MemPredPCWidth)
     memCtrl.io.memPredUpdate.wdata := true.B
   }
   for ((pcMemIdx, i) <- pcMemRdIndexes("memPredStore").zipWithIndex) {
     val ren   = mdpTrainValid
     val raddr = io.fromMem.mdpTrain.bits.stFtqIdx.value
-    val offset = RegEnable(io.fromMem.mdpTrain.bits.getStPcOffset, mdpTrainValid)
+    val offset = RegEnable(io.fromMem.mdpTrain.bits.getStPcOffset(), mdpTrainValid)
     pcMem.io.ren.get(pcMemIdx) := ren
     pcMem.io.raddr(pcMemIdx) := raddr
-    memCtrl.io.memPredUpdate.stpc := XORFold((pcMem.io.rdata(pcMemIdx).toUInt + offset)(VAddrBits - 1, 1), MemPredPCWidth)
+    memCtrl.io.memPredUpdate.stpc := XORFold((pcMem.io.rdata(pcMemIdx).unGuard.toUInt + offset)(VAddrBits - 1, 1), MemPredPCWidth)
   }
   memCtrl.io.memPredUpdate.valid := RegNext(mdpTrainValid) // pc is ready, 1 cycle later
 
@@ -258,7 +260,8 @@ class CtrlBlockImp(
     val roffset = io.toDataPath.pcToDataPathIO.fromDataPathFtqOffset(i)
     pcMem.io.ren.get(pcMemIdx) := ren
     pcMem.io.raddr(pcMemIdx) := raddr
-    io.toDataPath.pcToDataPathIO.toDataPathPC(i) := pcMem.io.rdata(pcMemIdx).toUInt
+    // pcMem.rdata includes a guard bit used only by exception-related path, do .unGuard explicitly
+    io.toDataPath.pcToDataPathIO.toDataPathPC(i) := pcMem.io.rdata(pcMemIdx).unGuard.toUInt
   }
 
   for ((pcMemIdx, i) <- pcMemRdIndexes("bjuTarget").zipWithIndex) {
@@ -267,7 +270,7 @@ class CtrlBlockImp(
     val raddr = io.toDataPath.pcToDataPathIO.fromDataPathFtqPtr(i).value + 1.U
     pcMem.io.ren.get(pcMemIdx) := ren
     pcMem.io.raddr(pcMemIdx) := raddr
-    io.toDataPath.pcToDataPathIO.toDataPathTargetPC(i) := pcMem.io.rdata(pcMemIdx).toUInt
+    io.toDataPath.pcToDataPathIO.toDataPathTargetPC(i) := pcMem.io.rdata(pcMemIdx).unGuard.toUInt
   }
 
   val baseIdx = params.BrhCnt
@@ -278,14 +281,14 @@ class CtrlBlockImp(
     val roffset = io.toDataPath.pcToDataPathIO.fromDataPathFtqOffset(baseIdx+i)
     pcMem.io.ren.get(pcMemIdx) := ren
     pcMem.io.raddr(pcMemIdx) := raddr
-    io.toDataPath.pcToDataPathIO.toDataPathPC(baseIdx+i) := pcMem.io.rdata(pcMemIdx).toUInt
+    io.toDataPath.pcToDataPathIO.toDataPathPC(baseIdx+i) := pcMem.io.rdata(pcMemIdx).unGuard.toUInt
   }
 
   for ((pcMemIdx, i) <- pcMemRdIndexes("hybrid").zipWithIndex) {
     // load read pcMem (s0) -> get rdata (s1) -> reg next in Memblock (s2) -> reg next in Memblock (s3) -> consumed by pf (s3)
     pcMem.io.ren.get(pcMemIdx) := io.memHyPcRead(i).valid
     pcMem.io.raddr(pcMemIdx) := io.memHyPcRead(i).ptr.value
-    io.memHyPcRead(i).data := pcMem.io.rdata(pcMemIdx).toUInt + (RegEnable(io.memHyPcRead(i).offset, io.memHyPcRead(i).valid) << instOffsetBits)
+    io.memHyPcRead(i).data := pcMem.io.rdata(pcMemIdx).unGuard.toUInt + (RegEnable(io.memHyPcRead(i).offset, io.memHyPcRead(i).valid) << instOffsetBits)
   }
 
   if (EnableStorePrefetchSMS) {
@@ -293,7 +296,7 @@ class CtrlBlockImp(
       pcMem.io.ren.get(pcMemIdx) := io.memStPcRead(i).valid
       pcMem.io.raddr(pcMemIdx) := io.memStPcRead(i).ptr.value
       // memStPcRead.data is not right bucasue memStPcRead don't have isRVC
-      io.memStPcRead(i).data := pcMem.io.rdata(pcMemIdx).toUInt + (RegEnable(io.memStPcRead(i).offset, io.memStPcRead(i).valid) << instOffsetBits)
+      io.memStPcRead(i).data := pcMem.io.rdata(pcMemIdx).unGuard.toUInt + (RegEnable(io.memStPcRead(i).offset, io.memStPcRead(i).valid) << instOffsetBits)
     }
   } else {
     io.memStPcRead.foreach(_.data := 0.U)
@@ -312,7 +315,7 @@ class CtrlBlockImp(
     val traceValid = trace.toPcMem.blocks(i).valid
     pcMem.io.ren.get(pcMemIdx) := traceValid
     pcMem.io.raddr(pcMemIdx) := trace.toPcMem.blocks(i).bits.ftqIdx.get.value
-    tracePcStart(i) := pcMem.io.rdata(pcMemIdx).toUInt
+    tracePcStart(i) := pcMem.io.rdata(pcMemIdx).unGuard.toUInt
   }
 
   // Trap/Xret only occur in block(0).
@@ -341,9 +344,11 @@ class CtrlBlockImp(
   redirectGen.io.oldestExuRedirect.valid := oldestExuRedirect.valid
   redirectGen.io.oldestExuRedirect.bits := oldestExuRedirect.bits
   redirectGen.io.loadReplay <> loadReplay
-  val loadRedirectTargetOffset = Reg(UInt(VAddrBits.W))
+  val loadRedirectTargetOffset = Reg(UInt(GuardedVAddrBits.W))
   when(memViolation.valid) {
-    val thisPcOffset = memViolation.bits.getPcOffset()
+    // similar to robFlushPCOffset
+    val thisPcOffset = SignExt(memViolation.bits.getPcOffset(), GuardedVAddrBits)
+    // nextPcOffset is a positive value, does not need signExt
     val nextPcOffset = memViolation.bits.getNextPcOffset()
     loadRedirectTargetOffset := Mux(memViolation.bits.flushItself(), thisPcOffset, nextPcOffset)
   }
diff --git a/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/CSREvent.scala b/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/CSREvent.scala
index eb729bc5b55..3da0999ed7c 100644
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/CSREvent.scala
+++ b/src/main/scala/xiangshan/backend/fu/NewCSR/CSREvents/CSREvent.scala
@@ -99,10 +99,10 @@ trait CSREventBase {
 
     val bareAddr   = ZeroExt(addr(PAddrWidth - 1, 0), XLEN)
     // When enable virtual memory, the higher bit should fill with the msb of address of Sv39/Sv48/Sv57
-    val sv39Addr   = SignExt(addr.take(39), XLEN)
-    val sv39x4Addr = ZeroExt(addr.take(39 + 2), XLEN)
-    val sv48Addr   = SignExt(addr.take(48), XLEN)
-    val sv48x4Addr = ZeroExt(addr.take(48 + 2), XLEN)
+    val sv39Addr   = SignExt(addr.take(40), XLEN)
+    val sv39x4Addr = ZeroExt(addr.take(40 + 2), XLEN)
+    val sv48Addr   = SignExt(addr.take(49), XLEN)
+    val sv48x4Addr = ZeroExt(addr.take(49 + 2), XLEN)
 
     val trapAddr = Mux1H(Seq(
       isBare   -> bareAddr,
@@ -118,7 +118,7 @@ trait CSREventBase {
 
 class TrapEntryEventInput(implicit val p: Parameters) extends Bundle with HasXSParameter {
   val causeNO = Input(new CauseBundle)
-  val trapPc = Input(UInt(VaddrMaxWidth.W))
+  val trapPc = Input(UInt((VaddrMaxWidth+1).W))
   val trapPcGPA = Input(UInt(PAddrBitsMax.W))
   val trapInst = Input(ValidIO(UInt(InstWidth.W)))
   val fetchMalTval = Input(UInt(XLEN.W))
diff --git a/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala b/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
index e2baca1adb8..c4048cfaf18 100644
--- a/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
+++ b/src/main/scala/xiangshan/backend/fu/NewCSR/NewCSR.scala
@@ -138,7 +138,7 @@ class NewCSR(implicit val p: Parameters) extends Module
     })
     val fromRob = Input(new Bundle {
       val trap = ValidIO(new Bundle {
-        val pc = UInt(VaddrMaxWidth.W)
+        val pc = UInt((VaddrMaxWidth+1).W)
         val pcGPA = UInt(PAddrBitsMax.W)
         val instr = UInt(InstWidth.W)
         val trapVec = UInt(64.W)
diff --git a/src/main/scala/xiangshan/backend/fu/wrapper/BranchUnit.scala b/src/main/scala/xiangshan/backend/fu/wrapper/BranchUnit.scala
index 386409e4395..7c2e1b2a7cf 100644
--- a/src/main/scala/xiangshan/backend/fu/wrapper/BranchUnit.scala
+++ b/src/main/scala/xiangshan/backend/fu/wrapper/BranchUnit.scala
@@ -9,12 +9,12 @@ import xiangshan.backend.decode.ImmUnion
 import xiangshan.backend.fu.{BranchModule, FuConfig, FuncUnit}
 import xiangshan.backend.datapath.DataConfig.VAddrData
 import xiangshan.{RedirectLevel, SelImm, XSModule}
-import xiangshan.frontend.PrunedAddrInit
+import xiangshan.frontend.PcInit
 import xiangshan.frontend.bpu.BranchAttribute
 
 class AddrAddModule(implicit p: Parameters) extends XSModule {
   val io = IO(new Bundle {
-    val pcExtend = Input(UInt((VAddrBits + 1).W))
+    val pcExtend = Input(UInt((VAddrBits + 2).W))
     val taken = Input(Bool())
     val isRVC = Input(Bool())
     val imm = Input(UInt(32.W)) // branch inst only support 12 bits immediate num
@@ -24,7 +24,7 @@ class AddrAddModule(implicit p: Parameters) extends XSModule {
   val immMinWidth = FuConfig.BrhCfg.immType.map(x => x.len).max
   print(s"[Branch]: immMinWidth = $immMinWidth\n")
   io.target := SignExt(Mux(io.taken,
-    io.pcExtend + SignExt(io.imm(immMinWidth + 2, 0), VAddrBits + 1),
+    io.pcExtend + SignExt(io.imm(immMinWidth + 2, 0), VAddrBits + 2),
     io.pcExtend + io.nextPcOffset
   ), XLEN)
 }
@@ -38,8 +38,8 @@ class BranchUnit(cfg: FuConfig)(implicit p: Parameters) extends FuncUnit(cfg) {
   dataModule.io.fixedTaken := io.in.bits.ctrl.predictInfo.get.fixedTaken
 
   val pcExtend = Mux(io.instrAddrTransType.get.shouldBeSext,
-    SignExt(io.in.bits.data.pc.get, VAddrBits + 1),
-    ZeroExt(io.in.bits.data.pc.get, VAddrBits + 1)
+    SignExt(io.in.bits.data.pc.get, VAddrBits + 2),
+    ZeroExt(io.in.bits.data.pc.get, VAddrBits + 2)
   )
   addModule.io.pcExtend := pcExtend
   addModule.io.imm := io.in.bits.data.imm // imm
@@ -57,7 +57,7 @@ class BranchUnit(cfg: FuConfig)(implicit p: Parameters) extends FuncUnit(cfg) {
   io.out.bits.res.data := 0.U
   io.out.bits.res.redirect.get match {
     case redirect =>
-      redirect.valid := io.out.valid && (isMisPred || redirect.bits.hasBackendFault)
+      redirect.valid := io.out.valid && isMisPred
       redirect.bits := 0.U.asTypeOf(io.out.bits.res.redirect.get.bits)
       redirect.bits.level := RedirectLevel.flushAfter
       redirect.bits.robIdx := io.in.bits.ctrl.robIdx
@@ -68,16 +68,16 @@ class BranchUnit(cfg: FuConfig)(implicit p: Parameters) extends FuncUnit(cfg) {
       redirect.bits.taken := dataModule.io.taken
       redirect.bits.target := addModule.io.target
       redirect.bits.pc := io.in.bits.data.pc.get
-      redirect.bits.backendIAF := io.instrAddrTransType.get.checkAccessFault(addModule.io.target)
-      redirect.bits.backendIPF := io.instrAddrTransType.get.checkPageFault(addModule.io.target)
-      redirect.bits.backendIGPF := io.instrAddrTransType.get.checkGuestPageFault(addModule.io.target)
+      redirect.bits.backendIAF := false.B
+      redirect.bits.backendIPF := false.B
+      redirect.bits.backendIGPF := false.B
       redirect.bits.attribute := io.toFrontendBJUResolve.get.bits.attribute
   }
   io.toFrontendBJUResolve.get.valid := io.out.valid
   io.toFrontendBJUResolve.get.bits.ftqIdx := io.in.bits.ctrl.ftqIdx.get
   io.toFrontendBJUResolve.get.bits.ftqOffset := io.in.bits.ctrl.ftqOffset.get
-  io.toFrontendBJUResolve.get.bits.pc := PrunedAddrInit(pcExtend)
-  io.toFrontendBJUResolve.get.bits.target := PrunedAddrInit(addModule.io.target)
+  io.toFrontendBJUResolve.get.bits.pc := PcInit(pcExtend(VAddrBits - 1, 0))
+  io.toFrontendBJUResolve.get.bits.target := PcInit(addModule.io.target(VAddrBits - 1, 0))
   io.toFrontendBJUResolve.get.bits.taken := dataModule.io.taken
   io.toFrontendBJUResolve.get.bits.mispredict := isMisPred
   io.toFrontendBJUResolve.get.bits.attribute.branchType := BranchAttribute.BranchType.Conditional
diff --git a/src/main/scala/xiangshan/backend/fu/wrapper/JumpUnit.scala b/src/main/scala/xiangshan/backend/fu/wrapper/JumpUnit.scala
index f4d5771ddc6..6015427997d 100644
--- a/src/main/scala/xiangshan/backend/fu/wrapper/JumpUnit.scala
+++ b/src/main/scala/xiangshan/backend/fu/wrapper/JumpUnit.scala
@@ -8,7 +8,7 @@ import xiangshan.RedirectLevel
 import xiangshan.backend.fu.{FuConfig, FuncUnit, JumpDataModule, PipedFuncUnit}
 import xiangshan.JumpOpType
 import xiangshan.backend.datapath.DataConfig.VAddrData
-import xiangshan.frontend.PrunedAddrInit
+import xiangshan.frontend.PcInit
 import xiangshan.frontend.bpu.BranchAttribute
 
 class JumpUnit(cfg: FuConfig)(implicit p: Parameters) extends PipedFuncUnit(cfg) {
@@ -68,8 +68,8 @@ class JumpUnit(cfg: FuConfig)(implicit p: Parameters) extends PipedFuncUnit(cfg)
   io.toFrontendBJUResolve.get.valid := io.out.valid && !JumpOpType.jumpOpisAuipc(func)
   io.toFrontendBJUResolve.get.bits.ftqIdx := io.in.bits.ctrl.ftqIdx.get
   io.toFrontendBJUResolve.get.bits.ftqOffset := io.in.bits.ctrl.ftqOffset.get
-  io.toFrontendBJUResolve.get.bits.pc := PrunedAddrInit(pc)
-  io.toFrontendBJUResolve.get.bits.target := PrunedAddrInit(jumpDataModule.io.target)
+  io.toFrontendBJUResolve.get.bits.pc := PcInit(pc(VAddrBits - 1, 0))
+  io.toFrontendBJUResolve.get.bits.target := PcInit(jumpDataModule.io.target(VAddrBits - 1, 0))
   io.toFrontendBJUResolve.get.bits.taken := true.B
   io.toFrontendBJUResolve.get.bits.mispredict := needTrain
   io.toFrontendBJUResolve.get.bits.attribute.branchType := MuxCase(
diff --git a/src/main/scala/xiangshan/cache/mmu/TLB.scala b/src/main/scala/xiangshan/cache/mmu/TLB.scala
index c5ffe57b3b9..a98641a14a6 100644
--- a/src/main/scala/xiangshan/cache/mmu/TLB.scala
+++ b/src/main/scala/xiangshan/cache/mmu/TLB.scala
@@ -209,7 +209,16 @@ class TLB(Width: Int, nRespDups: Int = 1, Block: Seq[Boolean], q: TLBParameters)
 
     val pf48 = SignExt(EffectiveVa(i)(47, 0), XLEN) =/= EffectiveVa(i)
     val pf39 = SignExt(EffectiveVa(i)(38, 0), XLEN) =/= EffectiveVa(i)
-    val gpf48 = EffectiveVa(i)(XLEN - 1, 48 + 2) =/= 0.U
+    val gpf48 = Mux(
+      // ITLB uses fullva SignExt-ed from 50bit pc,
+      // it can wrongly SignExt a canonical Sv48x4 address into a non-canonical one,
+      // so here we check if EffectiveVa(49) is 0:
+      //   if it is, then an pc overflow happened, a gpf should be raised.
+      //   otherwise, EffectiveVa(63..50) is SignExt-ed from EffectiveVa(49) and we should ignore it.
+      TlbCmd.isExec(req_in(i).bits.cmd),
+      EffectiveVa(i)(XLEN - 1, 48 + 2) =/= 0.U && EffectiveVa(i)(48 + 2 - 1) === 0.U,
+      EffectiveVa(i)(XLEN - 1, 48 + 2) =/= 0.U,
+    )
     val gpf39 = EffectiveVa(i)(XLEN - 1, 39 + 2) =/= 0.U
     val af = EffectiveVa(i)(XLEN - 1, PAddrBits) =/= 0.U
     when (req(i).valid && req(i).bits.checkfullva) {
@@ -488,25 +497,30 @@ class TLB(Width: Int, nRespDups: Int = 1, Block: Seq[Boolean], q: TLBParameters)
 
     // when pf and gpf can't happens simultaneously
     val hasPf = (ldPf || ldUpdate || stPf || stUpdate || instrPf || instrUpdate) && s1_valid && !af && !isFakePte && !isNonLeaf
-    // Only lsu need check related to high address truncation
     when (RegNext(prepf || pregpf || preaf)) {
       resp(idx).bits.isForVSnonLeafPTE := false.B
       resp(idx).bits.excp(nDups).pf.ld := RegNext(prepf) && isLd
       resp(idx).bits.excp(nDups).pf.st := RegNext(prepf) && isSt
-      resp(idx).bits.excp(nDups).pf.instr := false.B
+      resp(idx).bits.excp(nDups).pf.instr := RegNext(prepf) && isInst
 
       resp(idx).bits.excp(nDups).gpf.ld := RegNext(pregpf) && isLd
       resp(idx).bits.excp(nDups).gpf.st := RegNext(pregpf) && isSt
-      resp(idx).bits.excp(nDups).gpf.instr := false.B
+      resp(idx).bits.excp(nDups).gpf.instr := RegNext(pregpf) && isInst
 
       resp(idx).bits.excp(nDups).af.ld := RegNext(preaf) && TlbCmd.isRead(cmd)
       resp(idx).bits.excp(nDups).af.st := RegNext(preaf) && TlbCmd.isWrite(cmd)
-      resp(idx).bits.excp(nDups).af.instr := false.B
+      resp(idx).bits.excp(nDups).af.instr := RegNext(preaf) && isInst
 
       resp(idx).bits.excp(nDups).vaNeedExt := false.B
       // overwrite miss & gpaddr when exception related to high address truncation happens
       resp(idx).bits.miss := false.B
-      resp(idx).bits.gpaddr(nDups) := req_out(idx).fullva
+      // Instruction fetch only provides a VAddrBits+1-bit va (from the PC), which the frontend
+      // can only sign-extend to XLEN since the current translation mode is unavailable there.
+      // However, sequential fetch may overflow the PC into the invalid bit[50]=1 region under Sv48x4,
+      // in such case, do sign-extension would wrongly set bits [63:51]=1.
+      // Zero-extend instead to report the correct unsigned gpaddr on guest page faults
+      // DTLB requests carry a full XLEN va, so keeping it as-is.
+      resp(idx).bits.gpaddr(nDups) := Mux(isInst, ZeroExt(req_out(idx).fullva(VAddrBits, 0), XLEN), req_out(idx).fullva)
     } .otherwise {
       // isForVSnonLeafPTE is used only when gpf happens and it caused by a G-stage translation which supports VS-stage translation
       // it will be sent to CSR in order to modify the m/htinst.
diff --git a/src/main/scala/xiangshan/frontend/Bundles.scala b/src/main/scala/xiangshan/frontend/Bundles.scala
index 1559e2b9b28..7f263e163da 100644
--- a/src/main/scala/xiangshan/frontend/Bundles.scala
+++ b/src/main/scala/xiangshan/frontend/Bundles.scala
@@ -72,10 +72,10 @@ class FtqToBpuIO(implicit p: Parameters) extends FrontendBundle {
 class FetchRequestBundle(implicit p: Parameters) extends FrontendBundle with ICacheCacheLineHelper {
 
   // fast path: Timing critical
-  val valid:         Bool       = Bool()
-  val startVAddr:    PrunedAddr = PrunedAddr(VAddrBits)
-  val nextLineVAddr: PrunedAddr = PrunedAddr(VAddrBits)
-  val target:        PrunedAddr = PrunedAddr(VAddrBits)
+  val valid:         Bool      = Bool()
+  val startVAddr:    GuardedPc = GuardedPc()
+  val nextLineVAddr: GuardedPc = GuardedPc()
+  val target:        GuardedPc = GuardedPc()
   // slow path
   val ftqIdx:         FtqPtr      = new FtqPtr
   val takenCfiOffset: Valid[UInt] = Valid(UInt(CfiPositionWidth.W))
@@ -89,17 +89,17 @@ class FetchRequestBundle(implicit p: Parameters) extends FrontendBundle with ICa
 }
 
 class FtqFetchRequest(implicit p: Parameters) extends FrontendBundle with HasICacheParameters {
-  val valid:               Bool            = Bool()
-  val vAddr:               Vec[PrunedAddr] = Vec(PortNumber, PrunedAddr(VAddrBits))
-  def startVAddr:          PrunedAddr      = vAddr(0)
-  def nextLineVAddr:       PrunedAddr      = vAddr(1)
-  val taken:               Bool            = Bool()
-  val endPosition:         UInt            = UInt(CfiPositionWidth.W)
-  val bankSel:             Vec[UInt]       = Vec(PortNumber, UInt(DataBanks.W))
-  val ftqIdx:              FtqPtr          = new FtqPtr
-  val vSetIdx:             Vec[UInt]       = Vec(PortNumber, UInt(idxBits.W))
-  val hasBackendException: Bool            = Bool()
-  val hasSatpFlush:        Bool            = Bool()
+  val valid:               Bool           = Bool()
+  val vAddr:               Vec[GuardedPc] = Vec(PortNumber, GuardedPc())
+  def startVAddr:          GuardedPc      = vAddr(0)
+  def nextLineVAddr:       GuardedPc      = vAddr(1)
+  val taken:               Bool           = Bool()
+  val endPosition:         UInt           = UInt(CfiPositionWidth.W)
+  val bankSel:             Vec[UInt]      = Vec(PortNumber, UInt(DataBanks.W))
+  val ftqIdx:              FtqPtr         = new FtqPtr
+  val vSetIdx:             Vec[UInt]      = Vec(PortNumber, UInt(idxBits.W))
+  val hasBackendException: Bool           = Bool()
+  val hasSatpFlush:        Bool           = Bool()
 }
 
 class FtqToICacheIO(implicit p: Parameters) extends FrontendBundle {
@@ -141,7 +141,7 @@ class FrontendRedirect(implicit p: Parameters) extends FrontendBundle {
   val ftqOffset: UInt            = UInt(FetchBlockInstOffsetWidth.W) // maybe use later
   val isRVC:     Bool            = Bool()                            // seems unused for now, keep it.
   val attribute: BranchAttribute = new BranchAttribute
-  val target:    UInt            = UInt(VAddrBits.W)
+  val target:    UInt            = UInt(GuardedVAddrBits.W)
 }
 
 class IfuToFtqIO(implicit p: Parameters) extends FrontendBundle {
@@ -320,7 +320,7 @@ class FetchToIBuffer(implicit p: Parameters) extends FrontendBundle {
   val triggered:        Vec[UInt] = Vec(IBufferEnqueueWidth, TriggerAction())
   val isLastInFtqEntry: Vec[Bool] = Vec(IBufferEnqueueWidth, Bool())
 
-  val pc:             Vec[PrunedAddr]       = Vec(IBufferEnqueueWidth, PrunedAddr(VAddrBits))
+  val pc:             Vec[Pc]               = Vec(IBufferEnqueueWidth, Pc())
   val prevIBufEnqPtr: IBufPtr               = new IBufPtr
   val prevInstrCount: UInt                  = UInt(log2Ceil(IBufferEnqueueWidth).W)
   val debug_seqNum:   Vec[InstSeqNum]       = Vec(IBufferEnqueueWidth, InstSeqNum())
@@ -466,5 +466,5 @@ class FrontendTopDownBundle(implicit p: Parameters) extends FrontendBundle {
 }
 
 class FrontendDebugTopDownInfo(implicit p: Parameters) extends FrontendBundle {
-  val robHeadVaddr: Valid[PrunedAddr] = Valid(PrunedAddr(VAddrBits))
+  val robHeadVaddr: Valid[Pc] = Valid(Pc())
 }
diff --git a/src/main/scala/xiangshan/frontend/PrunedAddr.scala b/src/main/scala/xiangshan/frontend/PrunedAddr.scala
index beaa281a729..6dac8e5917c 100644
--- a/src/main/scala/xiangshan/frontend/PrunedAddr.scala
+++ b/src/main/scala/xiangshan/frontend/PrunedAddr.scala
@@ -1,39 +1,81 @@
-/***************************************************************************************
-* Copyright (c) 2024 Beijing Institute of Open Source Chip (BOSC)
-* Copyright (c) 2020-2024 Institute of Computing Technology, Chinese Academy of Sciences
-* Copyright (c) 2020-2021 Peng Cheng Laboratory
-*
-* XiangShan is licensed under Mulan PSL v2.
-* You can use this software according to the terms and conditions of the Mulan PSL v2.
-* You may obtain a copy of Mulan PSL v2 at:
-*          http://license.coscl.org.cn/MulanPSL2
-*
-* THIS SOFTWARE IS PROVIDED ON AN "AS IS" BASIS, WITHOUT WARRANTIES OF ANY KIND,
-* EITHER EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO NON-INFRINGEMENT,
-* MERCHANTABILITY OR FIT FOR A PARTICULAR PURPOSE.
-*
-* See the Mulan PSL v2 for more details.
-***************************************************************************************/
+// Copyright (c) 2024-2026 Beijing Institute of Open Source Chip (BOSC)
+// Copyright (c) 2020-2026 Institute of Computing Technology, Chinese Academy of Sciences
+// Copyright (c) 2020-2021 Peng Cheng Laboratory
+//
+// XiangShan is licensed under Mulan PSL v2.
+// You can use this software according to the terms and conditions of the Mulan PSL v2.
+// You may obtain a copy of Mulan PSL v2 at:
+//          https://license.coscl.org.cn/MulanPSL2
+//
+// THIS SOFTWARE IS PROVIDED ON AN "AS IS" BASIS, WITHOUT WARRANTIES OF ANY KIND,
+// EITHER EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO NON-INFRINGEMENT,
+// MERCHANTABILITY OR FIT FOR A PARTICULAR PURPOSE.
+//
+// See the Mulan PSL v2 for more details.
 
 package xiangshan.frontend
 
 import chisel3._
 import chisel3.util._
 import org.chipsalliance.cde.config.Parameters
+import utility.SignExt
+import utility.ZeroExt
 import xiangshan.XSBundle
 
-class PrunedAddr(val length: Int)(implicit p: Parameters) extends XSBundle {
+class PrunedAddr(
+    val length:       Int,
+    val strictAssign: Boolean = true
+)(implicit p: Parameters) extends XSBundle {
   val addr: UInt = UInt((length - instOffsetBits).W)
 
   def toUInt: UInt = Cat(addr, 0.U(instOffsetBits.W))
 
+  def name: String =
+    try this.pathName
+    catch { case _: java.util.NoSuchElementException => "<unbound PrunedAddr>" }
+
+  def signExt(targetWidth: Int): PrunedAddr = {
+    require(targetWidth >= length)
+    if (targetWidth == length) {
+      println(s"PrunedAddr: unnecessary ${this.name}.signExt call")
+    }
+    PrunedAddrInit(SignExt(toUInt, targetWidth))
+  }
+
+  def zeroExt(targetWidth: Int): PrunedAddr = {
+    require(targetWidth >= length)
+    if (targetWidth == length) {
+      println(s"PrunedAddr: unnecessary ${this.name}.zeroExt call")
+    }
+    PrunedAddrInit(ZeroExt(toUInt, targetWidth))
+  }
+
+  def truncate(targetWidth: Int): PrunedAddr = {
+    require(targetWidth <= length)
+    if (targetWidth == length) {
+      println(s"PrunedAddr: unnecessary ${this.name}.truncate call")
+    }
+    PrunedAddrInit(toUInt(targetWidth - 1, 0))
+  }
+
   def apply(x: Int): Bool = toUInt(x)
 
   def apply(x: Int, y: Int): UInt = toUInt(x, y)
 
-  def :=(UIntAddr: UInt): Unit = {
-    assert(length == UIntAddr.getWidth)
-    addr := UIntAddr(length - 1, instOffsetBits)
+  def :=(that: UInt): Unit = {
+    assert(
+      !strictAssign || length == that.getWidth,
+      s"PrunedAddr: width mismatch when assigning ${this.name}: ${length} != ${that.getWidth}"
+    )
+    addr := that(length - 1, instOffsetBits)
+  }
+
+  def :=(that: PrunedAddr): Unit = {
+    assert(
+      !strictAssign || length == that.length,
+      s"PrunedAddr: width mismatch when assigning ${this.name}: ${length} != ${that.length}"
+    )
+    addr := that.addr
   }
 
   // This method should only be used when offset is an immediate value
@@ -72,3 +114,113 @@ object PrunedAddrInit {
     address
   }
 }
+
+/** Basically alias of PrunedAddr(VAddrBits)
+ *
+ * Note that Pc + UInt can be dangerous, it may overflow and violate Sv48x4.
+ * i.e. fallThroughPc = pc(0x3_ffff_ffff_fffe) + FetchBlockSize(0x20) =(overflow) 0x1e.
+ *
+ * In such case, TLB should raise a page fault at xepc=0x4_0000_0000_0000.
+ * But we cannot distinguish an overflow with only VAddrBits.
+ *
+ * Thus, Data path between this kind of producer(pc adder) and consumer(tlb and csr) should consider using GuardedPc().
+ * Example path:
+ *   - Bpu fallthrough -> Ftq -> ICache -> Itlb (used to do canonical check)
+ *   - ...                    -> Backend pcMem -> CSR (used to fill xepc/xtval)
+ *
+ * Other paths can still use Pc() to reduce area overhead, i.e. Bpu inner storage, backend targetMem.
+ *
+ * This also uses strictAssign mode to do width-checking at compile time, any assign like:
+ * {{{
+ *   val uint = UInt(XLEN.W)
+ *   val pc = Pc()
+ *   val guardedPc = GuardedPc()
+ *   pc := uint
+ *   pc := guardedPc
+ *   guardedPc := pc
+ * }}}
+ * will fail, should use:
+ * {{{
+ *   pc := uint(VAddrBits - 1, 0)
+ *   // or
+ *   pc := PrunedAddrInit(uint).truncate(VAddrBits)
+ *   pc := guardedPc.unGuard
+ *   val guardBit = Bool()
+ *   guardedPc := pc.guard(guardBit)
+ * }}}
+ *
+ * See also:
+ *   - https://github.com/OpenXiangShan/XiangShan/pull/6272
+ */
+class Pc(_l: Int)(implicit p: Parameters) extends PrunedAddr(_l, strictAssign = true) {
+  require(_l == VAddrBits)
+  // Hack: we cannot do this(VAddrBits):
+  //       methods are not accessible before parent class construction (thus in auxiliary constructor),
+  //       here we use an empty XSBundle object to access VAddrBits
+  def this()(implicit p: Parameters) = this(new XSBundle {}.VAddrBits)(p)
+
+  override def +(offset: UInt):       Pc = PcInit(toUInt + offset)
+  override def +(that:   PrunedAddr): Pc = PcInit(toUInt + that.toUInt)
+
+  /** Unsafe static .signGuard/.zeroGuard
+   * The actual guard bit should be determined by current translation mode:
+   *   - in Sv39/48, should be signExt-ed from bit[38/47]
+   *   - in bare/Sv39x4/48x4, should be zeroExt-ed
+   * these should be used with other assumption/protection, i.e.:
+   *   - Bpu reset_vector is a physical address, so it can be statically zeroExt-ed
+   *   - Ras return address can be checked by IFU pre-decoder / backend JumpUnit
+   */
+  def signGuard: GuardedPc = this.signExt(GuardedVAddrBits).asTypeOf(new GuardedPc)
+
+  /** Unsafe: see comments for .signGuard */
+  def zeroGuard: GuardedPc = this.zeroExt(GuardedVAddrBits).asTypeOf(new GuardedPc)
+
+  /** apply a known guard bit to Pc */
+  def guard(bit: Bool): GuardedPc = Cat(bit, this.addr).asTypeOf(new GuardedPc)
+
+  /** inherit a guard bit from GuardedPc */
+  def guard(ref: GuardedPc): GuardedPc = guard(ref.getGuard)
+}
+
+object Pc {
+  def apply()(implicit p: Parameters): Pc = new Pc
+}
+
+object PcInit {
+  def apply(fullPc: UInt)(implicit p: Parameters): Pc = {
+    val pc = Wire(new Pc)
+    pc := fullPc
+    pc
+  }
+}
+
+/** Added 1 extra guard/overflow bit to class Pc() for canonical check, see notes for class Pc
+ */
+class GuardedPc(_l: Int)(implicit p: Parameters) extends PrunedAddr(_l, strictAssign = true) {
+  require(_l == GuardedVAddrBits)
+  // Hack: we cannot do this(VAddrBits):
+  //       methods are not accessible before parent class construction (thus in auxiliary constructor),
+  //       here we use an empty XSBundle object to access VAddrBits
+  def this()(implicit p: Parameters) = this(new XSBundle {}.GuardedVAddrBits)(p)
+
+  override def +(offset: UInt):       GuardedPc = GuardedPcInit(toUInt + offset)
+  override def +(that:   PrunedAddr): GuardedPc = GuardedPcInit(toUInt + that.toUInt)
+
+  /** get guard bit */
+  def getGuard: Bool = addr(_l - instOffsetBits - 1) // highest bit
+
+  /** get Pc without guard bit, call this explicitly to do bit-width matching */
+  def unGuard: Pc = this.truncate(VAddrBits).asTypeOf(new Pc)
+}
+
+object GuardedPc {
+  def apply()(implicit p: Parameters): GuardedPc = new GuardedPc
+}
+
+object GuardedPcInit {
+  def apply(fullGuardedPc: UInt)(implicit p: Parameters): GuardedPc = {
+    val pc = Wire(new GuardedPc)
+    pc := fullGuardedPc
+    pc
+  }
+}
diff --git a/src/main/scala/xiangshan/frontend/TwoFetch.scala b/src/main/scala/xiangshan/frontend/TwoFetch.scala
index 623e4726bc1..9e07c91ae0f 100644
--- a/src/main/scala/xiangshan/frontend/TwoFetch.scala
+++ b/src/main/scala/xiangshan/frontend/TwoFetch.scala
@@ -32,7 +32,7 @@ class TwoPrefetchCase extends Bundle {
   def valid: Bool = !isConflict
 
   // select 2 vaddr to read ICacheMetaArray
-  def selectMetaVAddr(reqVec: Vec[PrefetchReqBundle]): Vec[PrunedAddr] =
+  def selectMetaVAddr(reqVec: Vec[PrefetchReqBundle]): Vec[GuardedPc] =
     MuxCase(
       // unable to do 2-prefetch, or isSameLine or isOverlap1, both use req1's start and nextLine
       VecInit(reqVec(0).startVAddr, reqVec(0).nextLineVAddr),
diff --git a/src/main/scala/xiangshan/frontend/bpu/Abstracts.scala b/src/main/scala/xiangshan/frontend/bpu/Abstracts.scala
index f18fe6fd797..5511c84ebc8 100644
--- a/src/main/scala/xiangshan/frontend/bpu/Abstracts.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/Abstracts.scala
@@ -20,7 +20,7 @@ import chisel3.util._
 import org.chipsalliance.cde.config.Parameters
 import xiangshan.XSBundle
 import xiangshan.XSModule
-import xiangshan.frontend.PrunedAddr
+import xiangshan.frontend.GuardedPc
 
 abstract class BpuBundle(implicit p: Parameters) extends XSBundle with HasBpuParameters
 
@@ -36,7 +36,7 @@ abstract class BasePredictorIO(implicit p: Parameters) extends BpuBundle {
   // predict stage control
   val stageCtrl: StageCtrl = Input(new StageCtrl)
   // predict request
-  val startPc: PrunedAddr = Input(PrunedAddr(VAddrBits))
+  val startPc: GuardedPc = Input(GuardedPc())
   // resolve train
   val trainReady: Bool  = Output(Bool())
   val train:      Train = Input(new Train)
diff --git a/src/main/scala/xiangshan/frontend/bpu/Bpu.scala b/src/main/scala/xiangshan/frontend/bpu/Bpu.scala
index 586ce26f66e..c3eaa140214 100644
--- a/src/main/scala/xiangshan/frontend/bpu/Bpu.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/Bpu.scala
@@ -29,8 +29,8 @@ import utils.DuplicateInit
 import xiangshan.frontend.BpuToFtqIO
 import xiangshan.frontend.FrontendTopDownBundle
 import xiangshan.frontend.FtqToBpuIO
+import xiangshan.frontend.GuardedPcInit
 import xiangshan.frontend.PrunedAddr
-import xiangshan.frontend.PrunedAddrInit
 import xiangshan.frontend.bpu.abtb.AheadBtb
 import xiangshan.frontend.bpu.history.commonhr.CommonHR
 import xiangshan.frontend.bpu.history.commonhr.CommonHRMeta
@@ -140,11 +140,11 @@ class Bpu(implicit p: Parameters) extends BpuModule with HalfAlignHelper {
 
   private val debug_bpId = RegInit(0.U(XLEN.W))
 
-  private val s0_startPc    = DuplicateInit(NumStartPcDuplicate, PrunedAddrInit(0.U(VAddrBits.W)))
+  private val s0_startPc    = DuplicateInit(NumStartPcDuplicate, GuardedPcInit(0.U(GuardedVAddrBits.W)))
   private val s0_startPcReg = RegEnable(s0_startPc, !s0_stall)
 
   when(RegNext(RegNext(reset.asBool)) && !reset.asBool) {
-    s0_startPcReg := io.resetVector
+    s0_startPcReg.foreach(_ := io.resetVector.zeroExt(GuardedVAddrBits))
   }
 
   private val s1_startPc = RegEnable(s0_startPc, s0_fire)
@@ -185,7 +185,7 @@ class Bpu(implicit p: Parameters) extends BpuModule with HalfAlignHelper {
 
   private val fastTrain = Wire(Valid(new FastTrain))
   fastTrain.valid                := s3_valid
-  fastTrain.bits.startPc         := s3_startPc.get
+  fastTrain.bits.startPc         := s3_startPc.get.unGuard
   fastTrain.bits.finalPrediction := s3_prediction
   fastTrain.bits.abtbMeta        := s3_abtbMeta
   fastTrain.bits.utageMeta       := s3_utageMeta
@@ -222,8 +222,8 @@ class Bpu(implicit p: Parameters) extends BpuModule with HalfAlignHelper {
   utage.io.s1PathHist       := phr.io.s1_foldedPhr
   utage.io.overridePathHist := phr.io.s3_foldedPhr
 
-  utage.io.s1StartPc       := s1_prediction.target
-  utage.io.overrideStartPc := s3_prediction.target
+  utage.io.s1StartPc       := s1_prediction.target.unGuard
+  utage.io.overrideStartPc := s3_prediction.target.unGuard
 
   // uras
   uras.io.specIn.startPc                := s1_startPc.get
@@ -529,9 +529,9 @@ class Bpu(implicit p: Parameters) extends BpuModule with HalfAlignHelper {
   phr.io.train.s3_override   := s3_override
   phr.io.train.s3_phrMeta    := s3_phrMeta
   phr.io.train.s3_prediction := s3_prediction
-  phr.io.train.s3_startPc    := s3_startPc.get
+  phr.io.train.s3_startPc    := s3_startPc.get.unGuard
   phr.io.s1Train.valid       := s1_fire
-  phr.io.s1Train.startPc     := s1_startPc.get
+  phr.io.s1Train.startPc     := s1_startPc.get.unGuard
   phr.io.s1Train.prediction  := s1_prediction
 
   phr.io.commit.valid := io.fromFtq.train.fire
@@ -553,25 +553,25 @@ class Bpu(implicit p: Parameters) extends BpuModule with HalfAlignHelper {
       (s1_cfiPc.addr(CompareAddrLowWidth - 1, 0) > s1_prediction.target.addr(CompareAddrLowWidth - 1, 0))
 
   commonHR.io.stageCtrl                 := stageCtrl
-  commonHR.io.s0_startPc.get            := s0_startPc.get
+  commonHR.io.s0_startPc.get            := s0_startPc.get.unGuard
   commonHR.io.s1_imliTaken              := s1_imliTaken
-  commonHR.io.s2StartPc                 := s2_startPc.get
+  commonHR.io.s2StartPc                 := s2_startPc.get.unGuard
   commonHR.io.s2CondHitMask             := VecInit(mbtb.io.result.map(e => e.valid && e.bits.attribute.isConditional))
   commonHR.io.s2CfiPositions            := VecInit(mbtb.io.result.map(_.bits.cfiPosition))
-  commonHR.io.s2CfiTargets              := VecInit(mbtb.io.result.map(_.bits.target))
-  commonHR.io.update.startPc            := s3_startPc.get
-  commonHR.io.update.target             := s3_prediction.target
+  commonHR.io.s2CfiTargets              := VecInit(mbtb.io.result.map(_.bits.target.unGuard))
+  commonHR.io.update.startPc            := s3_startPc.get.unGuard
+  commonHR.io.update.target             := s3_prediction.target.unGuard
   commonHR.io.update.taken              := s3_taken
   commonHR.io.update.s3Override         := s3_override
   commonHR.io.update.attributes         := VecInit(s3_mbtbResult.map(_.bits.attribute))
-  commonHR.io.update.targets            := VecInit(s3_mbtbResult.map(_.bits.target))
+  commonHR.io.update.targets            := VecInit(s3_mbtbResult.map(_.bits.target.unGuard))
   commonHR.io.update.firstTakenBranchOH := s3_firstTakenBranchOH
   commonHR.io.update.firstTakenBranch   := s3_firstTakenBranch
   commonHR.io.update.position           := VecInit(s3_mbtbResult.map(_.bits.cfiPosition))
   commonHR.io.update.condHitMask        := s3_condHitMask
   commonHR.io.redirect.valid            := redirect.valid
   commonHR.io.redirect.cfiPc            := redirect.bits.cfiPc
-  commonHR.io.redirect.target           := redirect.bits.target
+  commonHR.io.redirect.target           := redirect.bits.target.unGuard
   commonHR.io.redirect.taken            := redirect.bits.taken
   commonHR.io.redirect.attribute        := redirect.bits.attribute
   commonHR.io.redirect.meta             := redirect.bits.meta.commonHRMeta
@@ -589,7 +589,7 @@ class Bpu(implicit p: Parameters) extends BpuModule with HalfAlignHelper {
 
   /* *** check abtb output *** */
   when(io.toFtq.prediction.fire && abtb.io.prediction.map(_.valid).reduce(_ || _)) {
-    assert(abtb.io.debug_startPc === s1_startPc.head)
+    assert(abtb.io.debug_startPc === s1_startPc.head.unGuard)
   }
 
   /* *** Debug Meta *** */
@@ -619,7 +619,7 @@ class Bpu(implicit p: Parameters) extends BpuModule with HalfAlignHelper {
   private val s3_s1PredictionSource = RegEnable(s2_s1PredictionSource, s2_fire)
 
   private val s3_perfMeta = Wire(new BpuPerfMeta)
-  s3_perfMeta.startPc             := s3_startPc.head
+  s3_perfMeta.startPc             := s3_startPc.head.unGuard
   s3_perfMeta.bpId                := debug_bpId
   s3_perfMeta.s1Prediction        := s3_s1Prediction
   s3_perfMeta.s3Prediction        := s3_prediction
diff --git a/src/main/scala/xiangshan/frontend/bpu/Bundles.scala b/src/main/scala/xiangshan/frontend/bpu/Bundles.scala
index e12b8ac3f64..bef7258ad9d 100644
--- a/src/main/scala/xiangshan/frontend/bpu/Bundles.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/Bundles.scala
@@ -22,7 +22,8 @@ import utils.Duplicate
 import utils.EnumUInt
 import xiangshan.Resolve
 import xiangshan.backend.decode.isa.predecode.PreDecodeInst
-import xiangshan.frontend.PrunedAddr
+import xiangshan.frontend.GuardedPc
+import xiangshan.frontend.Pc
 import xiangshan.frontend.bpu.abtb.AheadBtbMeta
 import xiangshan.frontend.bpu.history.commonhr.CommonHRMeta
 import xiangshan.frontend.bpu.history.commonhr.CommonHRResolveMeta
@@ -196,14 +197,14 @@ class BpuCtrl extends Bundle {
 
 // Bpu -> Ftq
 class BpuPrediction(implicit p: Parameters) extends BpuBundle {
-  val startPc:     PrunedAddr = PrunedAddr(VAddrBits)
-  val target:      PrunedAddr = PrunedAddr(VAddrBits)
-  val taken:       Bool       = Bool()
-  val endPosition: UInt       = UInt(CfiPositionWidth.W)
+  val startPc:     GuardedPc = GuardedPc()
+  val target:      GuardedPc = GuardedPc()
+  val taken:       Bool      = Bool()
+  val endPosition: UInt      = UInt(CfiPositionWidth.W)
   // override valid
   val s3Override: Bool = Bool()
 
-  def fromStage(startPc: PrunedAddr, prediction: Prediction): Unit = {
+  def fromStage(startPc: GuardedPc, prediction: Prediction): Unit = {
     this.startPc     := startPc
     this.target      := prediction.target
     this.taken       := prediction.taken
@@ -214,15 +215,15 @@ class BpuPrediction(implicit p: Parameters) extends BpuBundle {
 // Backend & Ftq -> Bpu
 class BpuRedirect(implicit p: Parameters) extends BpuBundle {
   // BpuRedirect need the virtual address of the control flow instruction (cfiPc) instead of startPc in other bundles
-  val cfiPc:     PrunedAddr      = PrunedAddr(VAddrBits)
-  val target:    PrunedAddr      = PrunedAddr(VAddrBits)
+  val cfiPc:     Pc              = Pc()
+  val target:    GuardedPc       = GuardedPc()
   val taken:     Bool            = Bool()
   val attribute: BranchAttribute = new BranchAttribute
   val meta:      BpuRedirectMeta = new BpuRedirectMeta
 }
 
 class BranchInfo(implicit p: Parameters) extends BpuBundle with HalfAlignHelper {
-  val target:      PrunedAddr      = PrunedAddr(VAddrBits)
+  val target:      Pc              = Pc()
   val taken:       Bool            = Bool()
   val cfiPosition: UInt            = UInt(CfiPositionWidth.W)
   val attribute:   BranchAttribute = new BranchAttribute
@@ -249,15 +250,15 @@ class BranchInfo(implicit p: Parameters) extends BpuBundle with HalfAlignHelper
 
 // Backend & Ftq -> Bpu
 class BpuTrain(implicit p: Parameters) extends BpuBundle with HalfAlignHelper {
-  val startPcVec: Duplicate[Vec[PrunedAddr]] =
-    Duplicate(NumStartPcDuplicate, Vec(NumBtbAlignBanks, PrunedAddr(VAddrBits)))
+  val startPcVec: Duplicate[Vec[Pc]] =
+    Duplicate(NumStartPcDuplicate, Vec(NumBtbAlignBanks, Pc()))
   val branches: Vec[Valid[BranchInfo]] = Vec(ResolveEntryBranchNumber, Valid(new BranchInfo))
   val meta:     BpuResolveMeta         = new BpuResolveMeta
   val perfMeta: BpuPerfMeta            = new BpuPerfMeta
 
   val debug_source: UInt = ResolveSource()
 
-  def startPc: PrunedAddr = startPcVec.get.head // get one duplicate and use its head (startPc for first alignBank)
+  def startPc: Pc = startPcVec.get.head // get one duplicate and use its head (startPc for first alignBank)
 
   // we masked out all branches after the first mispredict branch in Bpu top (refer to Bpu.scala t0_firstMispredictMask)
   // so, we can assert that branches.map(b => b.valid && b.bits.mispredict) is at-most-one-hot
@@ -268,8 +269,8 @@ class BpuTrain(implicit p: Parameters) extends BpuBundle with HalfAlignHelper {
 
 // Bpu top -> predictors
 class Train(NumStartPcVecDup: Int = 1)(implicit p: Parameters) extends BpuTrain {
-  override val startPcVec: Duplicate[Vec[PrunedAddr]] =
-    Duplicate(NumStartPcVecDup, Vec(NumBtbAlignBanks, PrunedAddr(VAddrBits)))
+  override val startPcVec: Duplicate[Vec[Pc]] =
+    Duplicate(NumStartPcVecDup, Vec(NumBtbAlignBanks, Pc()))
 
   def fromBpuTrain(that: BpuTrain): Unit = {
     this.startPcVec := that.startPcVec // NOTE this ':=' is overloaded for fan-out balancing
@@ -283,7 +284,7 @@ class Train(NumStartPcVecDup: Int = 1)(implicit p: Parameters) extends BpuTrain
 
 // use s3 prediction to train s1 predictors
 class FastTrain(implicit p: Parameters) extends BpuBundle {
-  val startPc:         PrunedAddr    = PrunedAddr(VAddrBits)
+  val startPc:         Pc            = Pc()
   val finalPrediction: Prediction    = new Prediction
   val hasOverride:     Bool          = Bool()
   val abtbMeta:        AheadBtbMeta  = new AheadBtbMeta
@@ -323,7 +324,7 @@ class BpuResolveMeta(implicit p: Parameters) extends BpuBundle {
 class BpuPerfMeta(implicit p: Parameters) extends BpuBundle {
   val bpId:         UInt                = UInt(XLEN.W)
   val scUsed:       UInt                = UInt(NumBtbResultEntries.W)
-  val startPc:      PrunedAddr          = new PrunedAddr(VAddrBits)
+  val startPc:      Pc                  = new Pc
   val s1Prediction: Prediction          = new Prediction
   val s3Prediction: Prediction          = new Prediction
   val mbtbMeta:     MainBtbMeta         = new MainBtbMeta
@@ -384,7 +385,7 @@ class StageCtrl(implicit p: Parameters) extends BpuBundle {
 // sub predictors -> Bpu top
 class Prediction(implicit p: Parameters) extends BpuBundle {
   val cfiPosition: UInt            = UInt(CfiPositionWidth.W)
-  val target:      PrunedAddr      = PrunedAddr(VAddrBits)
+  val target:      GuardedPc       = GuardedPc()
   val attribute:   BranchAttribute = new BranchAttribute
   val taken:       Bool            = Bool()
 }
diff --git a/src/main/scala/xiangshan/frontend/bpu/Helpers.scala b/src/main/scala/xiangshan/frontend/bpu/Helpers.scala
index 84d1f744552..7bb4ceddbad 100644
--- a/src/main/scala/xiangshan/frontend/bpu/Helpers.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/Helpers.scala
@@ -19,31 +19,42 @@ import chisel3._
 import chisel3.util._
 import scala.math.min
 import utility.ParallelXOR
+import xiangshan.frontend.GuardedPc
+import xiangshan.frontend.GuardedPcInit
 import xiangshan.frontend.PrunedAddr
-import xiangshan.frontend.PrunedAddrInit
 
 trait HalfAlignHelper extends HasBpuParameters {
   def getAlignedPcUpper(pc: PrunedAddr): UInt =
     pc(pc.length - 1, FetchBlockAlignWidth)
 
-  def getAlignedPc(pc: PrunedAddr): PrunedAddr =
-    PrunedAddrInit(Cat(
+  def getAlignedPc[T <: PrunedAddr](pc: T): T = {
+    val alignedPc = Wire(chiselTypeOf(pc))
+    alignedPc := Cat(
       getAlignedPcUpper(pc),
       0.U(FetchBlockAlignWidth.W)
-    ))
+    )
+    alignedPc
+  }
 
-  def getNextAlignedPc(pc: PrunedAddr): PrunedAddr = {
+  def getNextAlignedPc[T <: PrunedAddr](pc: T): T = {
     val nextAlignedPcUpperBits = getAlignedPcUpper(pc) + 1.U
-    PrunedAddrInit(Cat(nextAlignedPcUpperBits, 0.U(FetchBlockAlignWidth.W)))
+    val nextAlignedPc          = Wire(chiselTypeOf(pc))
+    nextAlignedPc := Cat(nextAlignedPcUpperBits, 0.U(FetchBlockAlignWidth.W))
+    nextAlignedPc
   }
 
-  def getCfiPcFromPosition(startPc: PrunedAddr, position: UInt): PrunedAddr = {
+  def getCfiPcFromPosition[T <: PrunedAddr](startPc: T, position: UInt): T = {
     val cfiPcUpperBits = startPc(startPc.length - 1, FetchBlockAlignWidth) + position(CfiPositionWidth - 1)
-    PrunedAddrInit(Cat(cfiPcUpperBits, position(CfiPositionWidth - 2, 0), 0.U(instOffsetBits.W)))
+    val cfiPc          = Wire(chiselTypeOf(startPc))
+    cfiPc := Cat(cfiPcUpperBits, position(CfiPositionWidth - 2, 0), 0.U(instOffsetBits.W))
+    cfiPc
   }
 
-  def getCfiPcFromOffset(startPc: PrunedAddr, ftqOffset: UInt): PrunedAddr =
-    startPc + (ftqOffset << instOffsetBits.U).asUInt
+  def getCfiPcFromOffset[T <: PrunedAddr](startPc: T, ftqOffset: UInt): T = {
+    val cfiPc = Wire(chiselTypeOf(startPc))
+    cfiPc := startPc + (ftqOffset << instOffsetBits.U).asUInt
+    cfiPc
+  }
 
   def getRealCfiPcFromOffset(startPc: PrunedAddr, ftqOffset: UInt, isRVC: Bool): UInt = {
     val cfiPc = getCfiPcFromOffset(startPc, ftqOffset).toUInt
@@ -107,11 +118,14 @@ trait CrossPageHelper extends HasBpuParameters {
     // check full VPN
     getVpn(addr1) =/= getVpn(addr2)
 
-  def getPageAlignedAddr(addr: PrunedAddr): PrunedAddr =
-    PrunedAddrInit(Cat(
+  def getPageAlignedAddr[T <: PrunedAddr](addr: T): T = {
+    val pageAlignedAddr = Wire(chiselTypeOf(addr))
+    pageAlignedAddr := Cat(
       getVpn(addr),
       0.U(PageOffsetWidth.W)
-    ))
+    )
+    pageAlignedAddr
+  }
 }
 
 trait TargetFixHelper extends HasBpuParameters {
@@ -149,15 +163,15 @@ trait TargetFixHelper extends HasBpuParameters {
 
   // ubtb and abtb can select whether to use the targetCarry or not, so Option[TargetCarry]
   def getFullTarget(
-      startPc:     PrunedAddr,
+      startPc:     GuardedPc,
       target:      UInt,
       targetCarry: Option[TargetCarry],
       // pre-computed startPcUpper+-1 for timing, default is not needed
       startPcUpperPlusOne:  Option[UInt] = None,
       startPcUpperMinusOne: Option[UInt] = None
-  ): PrunedAddr = {
+  ): GuardedPc = {
     val startPcUpper = getTargetUpper(startPc)
-    PrunedAddrInit(Cat(
+    GuardedPcInit(Cat(
       if (targetCarry.isDefined) // `if (EnableTargetFix)` in ubtb and abtb
         fixTargetUpper(startPcUpper, targetCarry.get, startPcUpperPlusOne, startPcUpperMinusOne)
       else
diff --git a/src/main/scala/xiangshan/frontend/bpu/abtb/AheadBtb.scala b/src/main/scala/xiangshan/frontend/bpu/abtb/AheadBtb.scala
index 00c62d19a79..53802b2d889 100644
--- a/src/main/scala/xiangshan/frontend/bpu/abtb/AheadBtb.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/abtb/AheadBtb.scala
@@ -19,7 +19,7 @@ import chisel3._
 import chisel3.util._
 import org.chipsalliance.cde.config.Parameters
 import utility.XSPerfAccumulate
-import xiangshan.frontend.PrunedAddr
+import xiangshan.frontend.Pc
 import xiangshan.frontend.bpu.BasePredictor
 import xiangshan.frontend.bpu.BasePredictorIO
 import xiangshan.frontend.bpu.HasFastTrainIO
@@ -39,7 +39,7 @@ class AheadBtb(implicit p: Parameters) extends BasePredictor with Helpers {
     val abtbResultPos: Vec[UInt]                  = Output(Vec(NumAheadBtbPredictionEntries, UInt(CfiPositionWidth.W)))
     val abtbPos:       Vec[UInt]                  = Output(Vec(NumAheadBtbPredictionEntries, UInt(CfiPositionWidth.W)))
     val meta:          AheadBtbMeta               = Output(new AheadBtbMeta)
-    val debug_startPc: PrunedAddr                 = Output(PrunedAddr(VAddrBits))
+    val debug_startPc: Pc                         = Output(Pc())
     val normalPathHist: PhrAllFoldedHistories = Input(new PhrAllFoldedHistories(AllFoldedHistoryInfo))
   }
   val io: AheadBtbIO = IO(new AheadBtbIO)
@@ -235,7 +235,7 @@ class AheadBtb(implicit p: Parameters) extends BasePredictor with Helpers {
   }
 
   // used for check abtb output
-  io.debug_startPc := s2_startPc
+  io.debug_startPc := s2_startPc.unGuard
 
   replacers.zipWithIndex.foreach { case (r, i) =>
     r.io.readValid   := s2_valid && s2_hit && s2_bankMask(i)
diff --git a/src/main/scala/xiangshan/frontend/bpu/history/commonhr/Bundles.scala b/src/main/scala/xiangshan/frontend/bpu/history/commonhr/Bundles.scala
index 2037726a9c1..a69694429c6 100644
--- a/src/main/scala/xiangshan/frontend/bpu/history/commonhr/Bundles.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/history/commonhr/Bundles.scala
@@ -20,7 +20,7 @@ import chisel3.util._
 import org.chipsalliance.cde.config.Parameters
 import utility.CircularQueuePtr
 import xiangshan.XSCoreParamsKey
-import xiangshan.frontend.PrunedAddr
+import xiangshan.frontend.Pc
 import xiangshan.frontend.bpu.BranchAttribute
 import xiangshan.frontend.bpu.Prediction
 
@@ -29,7 +29,7 @@ class CommonHREntry(implicit p: Parameters) extends CommonHRBundle {
   val ghr:   UInt = UInt(GhrHistoryLength.W)
   val bw:    UInt = UInt(BWHistoryLength.W)
 
-  val predStartPc: Option[PrunedAddr] = Some(PrunedAddr(VAddrBits)) // for debug
+  val predStartPc: Option[Pc] = Some(Pc()) // for debug
 }
 class CommonHRUpdate(implicit p: Parameters) extends CommonHRBundle {
   val taken:              Bool                 = Bool()
@@ -37,11 +37,11 @@ class CommonHRUpdate(implicit p: Parameters) extends CommonHRBundle {
   val condHitMask:        Vec[Bool]            = Vec(NumBtbResultEntries, Bool())
   val position:           Vec[UInt]            = Vec(NumBtbResultEntries, UInt(CfiPositionWidth.W))
   val attributes:         Vec[BranchAttribute] = Vec(NumBtbResultEntries, new BranchAttribute)
-  val targets:            Vec[PrunedAddr]      = Vec(NumBtbResultEntries, PrunedAddr(VAddrBits))
+  val targets:            Vec[Pc]              = Vec(NumBtbResultEntries, Pc())
   val firstTakenBranchOH: Vec[Bool]            = Vec(NumBtbResultEntries, Bool())
   val firstTakenBranch:   Valid[Prediction]    = Valid(new Prediction)
-  val startPc:            PrunedAddr           = PrunedAddr(VAddrBits)
-  val target:             PrunedAddr           = PrunedAddr(VAddrBits)
+  val startPc:            Pc                   = Pc()
+  val target:             Pc                   = Pc()
 }
 
 class CommonHRResolveMeta(implicit p: Parameters) extends CommonHRBundle {
@@ -62,10 +62,10 @@ class CommonHRMeta(implicit p: Parameters) extends CommonHRBundle {
 
 class CommonHRRedirect(implicit p: Parameters) extends CommonHRBundle {
   val valid:     Bool            = Bool()
-  val cfiPc:     PrunedAddr      = PrunedAddr(VAddrBits)
+  val cfiPc:     Pc              = Pc()
   val taken:     Bool            = Bool()
   val attribute: BranchAttribute = new BranchAttribute
-  val target:    PrunedAddr      = PrunedAddr(VAddrBits)
+  val target:    Pc              = Pc()
   val meta:      CommonHRMeta    = new CommonHRMeta
 }
 
diff --git a/src/main/scala/xiangshan/frontend/bpu/history/commonhr/CommonHR.scala b/src/main/scala/xiangshan/frontend/bpu/history/commonhr/CommonHR.scala
index 6aae2e23552..416cd5d7c4e 100644
--- a/src/main/scala/xiangshan/frontend/bpu/history/commonhr/CommonHR.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/history/commonhr/CommonHR.scala
@@ -21,17 +21,17 @@ import freechips.rocketchip.util.SeqToAugmentedSeq
 import org.chipsalliance.cde.config.Parameters
 import utility.HasCircularQueuePtrHelper
 import utility.XSError
-import xiangshan.frontend.PrunedAddr
+import xiangshan.frontend.Pc
 import xiangshan.frontend.bpu.StageCtrl
 
 class CommonHR(implicit p: Parameters) extends CommonHRModule with Helpers with HasCircularQueuePtrHelper {
   class CommonHRIO extends CommonHRBundle {
     val stageCtrl:      StageCtrl           = Input(new StageCtrl)
     val s1_imliTaken:   Bool                = Input(Bool())
-    val s2StartPc:      PrunedAddr          = Input(PrunedAddr(VAddrBits))
+    val s2StartPc:      Pc                  = Input(Pc())
     val s2CondHitMask:  Vec[Bool]           = Input(Vec(NumBtbResultEntries, Bool()))
     val s2CfiPositions: Vec[UInt]           = Input(Vec(NumBtbResultEntries, UInt(CfiPositionWidth.W)))
-    val s2CfiTargets:   Vec[PrunedAddr]     = Input(Vec(NumBtbResultEntries, PrunedAddr(VAddrBits)))
+    val s2CfiTargets:   Vec[Pc]             = Input(Vec(NumBtbResultEntries, Pc()))
     val update:         CommonHRUpdate      = Input(new CommonHRUpdate)
     val redirect:       CommonHRRedirect    = Input(new CommonHRRedirect)
     val s0_imli:        UInt                = Output(UInt(ImliHistoryLength.W))
@@ -39,7 +39,7 @@ class CommonHR(implicit p: Parameters) extends CommonHRModule with Helpers with
     val s3DedupHitMask: Vec[Bool]           = Output(Vec(NumBtbResultEntries, Bool()))
     val s3ResolveMeta:  CommonHRResolveMeta = Output(new CommonHRResolveMeta)
 
-    val s0_startPc: Option[PrunedAddr] = Some(Input(PrunedAddr(VAddrBits))) // for debug
+    val s0_startPc: Option[Pc] = Some(Input(Pc())) // for debug
   }
   val io = IO(new CommonHRIO)
 
@@ -180,7 +180,7 @@ class CommonHR(implicit p: Parameters) extends CommonHRModule with Helpers with
    */
 
   private val r1_redirect     = RegEnable(io.redirect, 0.U.asTypeOf(new CommonHRRedirect), io.redirect.valid)
-  private val r1_s0StartPc    = RegEnable(io.s0_startPc.get, 0.U.asTypeOf(PrunedAddr(VAddrBits)), io.redirect.valid)
+  private val r1_s0StartPc    = RegEnable(io.s0_startPc.get, 0.U.asTypeOf(Pc()), io.redirect.valid)
   private val r1_metaGhr      = r1_redirect.meta.ghr
   private val r1_metaBW       = r1_redirect.meta.bw
   private val r1_oldPositions = r1_redirect.meta.position
diff --git a/src/main/scala/xiangshan/frontend/bpu/history/phr/Bundles.scala b/src/main/scala/xiangshan/frontend/bpu/history/phr/Bundles.scala
index 89e434fd714..f14bb097ff7 100644
--- a/src/main/scala/xiangshan/frontend/bpu/history/phr/Bundles.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/history/phr/Bundles.scala
@@ -21,7 +21,7 @@ import org.chipsalliance.cde.config.Parameters
 import utility.CircularQueuePtr
 import utility.XSDebug
 import xiangshan.XSCoreParamsKey
-import xiangshan.frontend.PrunedAddr
+import xiangshan.frontend.Pc
 import xiangshan.frontend.bpu.BpuRedirect
 import xiangshan.frontend.bpu.FoldedHistoryInfo
 import xiangshan.frontend.bpu.Prediction
@@ -44,16 +44,16 @@ object PhrPtr {
 
 class S1Train(implicit p: Parameters) extends PhrBundle {
   val valid:      Bool       = Bool()
-  val startPc:    PrunedAddr = PrunedAddr(VAddrBits)
+  val startPc:    Pc         = Pc()
   val prediction: Prediction = new Prediction
 }
 
 class PhrUpdateData(implicit p: Parameters) extends PhrBundle with HasPhrParameters {
-  val valid:   Bool       = Bool()
-  val taken:   Bool       = Bool()
-  val cfiPc:   PrunedAddr = PrunedAddr(VAddrBits)
-  val target:  PrunedAddr = PrunedAddr(VAddrBits)
-  val phrMeta: PhrMeta    = new PhrMeta()
+  val valid:   Bool    = Bool()
+  val taken:   Bool    = Bool()
+  val cfiPc:   Pc      = Pc()
+  val target:  Pc      = Pc()
+  val phrMeta: PhrMeta = new PhrMeta()
 }
 
 class PhrUpdateResult(implicit p: Parameters) extends PhrBundle with HasPhrParameters {
@@ -71,7 +71,7 @@ class PhrUpdate(implicit p: Parameters) extends PhrBundle {
   val s3_override:   Bool       = Bool()
   val s3_phrMeta:    PhrMeta    = new PhrMeta()
   val s3_prediction: Prediction = new Prediction()
-  val s3_startPc:    PrunedAddr = PrunedAddr(VAddrBits)
+  val s3_startPc:    Pc         = Pc()
 }
 
 class PhrMeta(implicit p: Parameters) extends PhrBundle {
diff --git a/src/main/scala/xiangshan/frontend/bpu/history/phr/Phr.scala b/src/main/scala/xiangshan/frontend/bpu/history/phr/Phr.scala
index ada037f3aa1..5e74185c5f3 100644
--- a/src/main/scala/xiangshan/frontend/bpu/history/phr/Phr.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/history/phr/Phr.scala
@@ -22,7 +22,6 @@ import utility.XSError
 import utility.XSPerfAccumulate
 import utility.XSWarn
 import xiangshan.frontend.PrunedAddr
-import xiangshan.frontend.PrunedAddrInit
 import xiangshan.frontend.bpu.Train
 
 // PHR: Predicted History Register
@@ -131,20 +130,20 @@ class Phr(implicit p: Parameters) extends PhrModule with HasPhrParameters with H
   redirectData.valid   := io.train.redirect.valid
   redirectData.taken   := io.train.redirect.bits.taken
   redirectData.cfiPc   := io.train.redirect.bits.cfiPc
-  redirectData.target  := io.train.redirect.bits.target
+  redirectData.target  := io.train.redirect.bits.target.unGuard
   redirectData.phrMeta := io.train.redirect.bits.meta.phr
 
   s3_override             := io.train.s3_override
   s3_overrideData.valid   := s3_override
   s3_overrideData.taken   := io.train.s3_prediction.taken
   s3_overrideData.cfiPc   := getCfiPcFromPosition(io.train.s3_startPc, io.train.s3_prediction.cfiPosition)
-  s3_overrideData.target  := io.train.s3_prediction.target
+  s3_overrideData.target  := io.train.s3_prediction.target.unGuard
   s3_overrideData.phrMeta := io.train.s3_phrMeta
 
   s1UpdateData.valid              := s1_valid
   s1UpdateData.taken              := io.s1Train.prediction.taken
   s1UpdateData.cfiPc              := getCfiPcFromPosition(io.s1Train.startPc, io.s1Train.prediction.cfiPosition)
-  s1UpdateData.target             := io.s1Train.prediction.target
+  s1UpdateData.target             := io.s1Train.prediction.target.unGuard
   s1UpdateData.phrMeta.phrPtr     := s1_phrPtr
   s1UpdateData.phrMeta.phrLowBits := s1_phrLowBits
 
diff --git a/src/main/scala/xiangshan/frontend/bpu/ittage/Bundles.scala b/src/main/scala/xiangshan/frontend/bpu/ittage/Bundles.scala
index f0d9ae215a3..9c8762149bc 100644
--- a/src/main/scala/xiangshan/frontend/bpu/ittage/Bundles.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/ittage/Bundles.scala
@@ -19,6 +19,8 @@ import chisel3._
 import chisel3.util._
 import org.chipsalliance.cde.config.Parameters
 import xiangshan.XSCoreParamsKey
+import xiangshan.frontend.GuardedPc
+import xiangshan.frontend.Pc
 import xiangshan.frontend.PrunedAddr
 import xiangshan.frontend.bpu.SaturateCounter
 import xiangshan.frontend.bpu.SaturateCounterFactory
@@ -55,8 +57,8 @@ class IttageOffset(implicit p: Parameters) extends IttageBundle {
 }
 
 class IttagePrediction(implicit p: Parameters) extends IttageBundle {
-  val hit:    Bool       = Bool()
-  val target: PrunedAddr = PrunedAddr(VAddrBits)
+  val hit:    Bool      = Bool()
+  val target: GuardedPc = GuardedPc()
 }
 
 class IttageMeta(implicit p: Parameters) extends IttageBundle {
@@ -69,8 +71,8 @@ class IttageMeta(implicit p: Parameters) extends IttageBundle {
   val providerCnt:       SaturateCounter = ConfidenceCounter()
   val altProviderCnt:    SaturateCounter = ConfidenceCounter()
   val allocate:          Valid[UInt]     = Valid(UInt(log2Ceil(NumTables).W))
-  val providerTarget:    PrunedAddr      = PrunedAddr(VAddrBits)
-  val altProviderTarget: PrunedAddr      = PrunedAddr(VAddrBits)
+  val providerTarget:    Pc              = Pc()
+  val altProviderTarget: Pc              = Pc()
 
   val debug_predCycle: Option[UInt] = if (!env.FPGAPlatform) Some(UInt(XLEN.W)) else None
 
diff --git a/src/main/scala/xiangshan/frontend/bpu/ittage/Ittage.scala b/src/main/scala/xiangshan/frontend/bpu/ittage/Ittage.scala
index e1d92379376..d13cb074e06 100644
--- a/src/main/scala/xiangshan/frontend/bpu/ittage/Ittage.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/ittage/Ittage.scala
@@ -32,8 +32,8 @@ import utility.SelectTwoInterRes
 import utility.XSDebug
 import utility.XSPerfAccumulate
 import xiangshan.XSModule
-import xiangshan.frontend.PrunedAddr
-import xiangshan.frontend.PrunedAddrInit
+import xiangshan.frontend.GuardedPc
+import xiangshan.frontend.GuardedPcInit
 import xiangshan.frontend.bpu.BasePredictor
 import xiangshan.frontend.bpu.BasePredictorIO
 import xiangshan.frontend.bpu.SaturateCounter
@@ -88,9 +88,9 @@ class Ittage(implicit p: Parameters) extends BasePredictor with HasIttageParamet
 
   private val s2_resps = VecInit(tables.map(t => t.io.resp))
 
-  private val s2_ittageTarget      = Wire(PrunedAddr(VAddrBits))
-  private val s2_providerTarget    = Wire(PrunedAddr(VAddrBits))
-  private val s2_altProviderTarget = Wire(PrunedAddr(VAddrBits))
+  private val s2_ittageTarget      = Wire(GuardedPc())
+  private val s2_providerTarget    = Wire(GuardedPc())
+  private val s2_altProviderTarget = Wire(GuardedPc())
   private val s2_provided          = Wire(Bool())
   private val s2_provider          = Wire(UInt(log2Ceil(NumTables).W))
   private val s2_altProvided       = Wire(Bool())
@@ -189,7 +189,7 @@ class Ittage(implicit p: Parameters) extends BasePredictor with HasIttageParamet
   // Predict
   tables.foreach { t =>
     t.io.req.valid           := s1_fire && s1_isIndirect // TODO: s1_isIndirect for low power
-    t.io.req.bits.startPc    := s1_startPc
+    t.io.req.bits.startPc    := s1_startPc.unGuard
     t.io.req.bits.foldedHist := io.s1_foldedPhr
   }
 
@@ -199,7 +199,7 @@ class Ittage(implicit p: Parameters) extends BasePredictor with HasIttageParamet
     val usefulCnt:    SaturateCounter = UsefulCounter()
     val targetOffset: IttageOffset    = new IttageOffset
     val tableIdx:     UInt            = UInt(log2Ceil(NumTables).W)
-    val maskTarget:   Vec[UInt]       = Vec(NumTables, UInt(VAddrBits.W))
+    val maskTarget:   Vec[UInt]       = Vec(NumTables, UInt(GuardedVAddrBits.W))
   }
 
   private val inputRes = VecInit(s2_resps.zipWithIndex.map {
@@ -209,7 +209,7 @@ class Ittage(implicit p: Parameters) extends BasePredictor with HasIttageParamet
       tableInfo.cnt           := r.bits.cnt
       tableInfo.targetOffset  := r.bits.targetOffset
       tableInfo.tableIdx      := i.U(log2Ceil(NumTables).W)
-      tableInfo.maskTarget    := VecInit(Seq.fill(NumTables)(0.U(VAddrBits.W)))
+      tableInfo.maskTarget    := VecInit(Seq.fill(NumTables)(0.U(GuardedVAddrBits.W)))
       tableInfo.maskTarget(i) := "hffff_ffff_ffff_ffff".U
       SelectTwoInterRes(r.valid, tableInfo)
   })
@@ -229,25 +229,29 @@ class Ittage(implicit p: Parameters) extends BasePredictor with HasIttageParamet
   }
 
   // When the entry corresponding to the pointer is valid and does not use PCRegion, use rTable region.
-  private val regionTargets = Wire(Vec(NumTables, PrunedAddr(VAddrBits)))
+  private val regionTargets = Wire(Vec(NumTables, GuardedPc()))
   for (i <- 0 until NumTables) {
-    regionTargets(i) := PrunedAddrInit(Mux(
+    regionTargets(i) := GuardedPcInit(Mux(
       rTable.io.respHit(i) && !regionReadTargetOffset(i).usePcRegion,
-      Cat(rTable.io.respRegion(i), regionReadTargetOffset(i).offset.toUInt),
+      Cat(
+        s2_startPc(GuardedVAddrBits - 1),
+        rTable.io.respRegion(i),
+        regionReadTargetOffset(i).offset.toUInt
+      ),
       Cat(targetGetRegion(s2_startPc), regionReadTargetOffset(i).offset.toUInt)
     ))
   }
 
-  private val providerCatTarget = PrunedAddrInit(providerInfo.maskTarget.zipWithIndex.map {
+  private val providerCatTarget = GuardedPcInit(providerInfo.maskTarget.zipWithIndex.map {
     case (mask, i) => mask & regionTargets(i).toUInt
   }.reduce(_ | _))
 
-  private val altProviderCatTarget = PrunedAddrInit(altProviderInfo.maskTarget.zipWithIndex.map {
+  private val altProviderCatTarget = GuardedPcInit(altProviderInfo.maskTarget.zipWithIndex.map {
     case (mask, i) => mask & regionTargets(i).toUInt
   }.reduce(_ | _))
 
   s2_ittageTarget := MuxCase(
-    0.U.asTypeOf(PrunedAddr(VAddrBits)),
+    0.U.asTypeOf(GuardedPc()),
     Seq(
       (provided && !(providerNull && altProvided)) -> providerCatTarget,
       (providerNull && altProvided)                -> altProviderCatTarget
@@ -264,7 +268,7 @@ class Ittage(implicit p: Parameters) extends BasePredictor with HasIttageParamet
   io.prediction.hit    := s3_fire && s3_provided
   io.prediction.target := s3_ittageTarget
 //  when(io.prediction.hit) {
-//    assert(io.prediction.target =/= 0.U.asTypeOf(PrunedAddr(VAddrBits)))
+//    assert(io.prediction.target =/= 0.U.asTypeOf(GuardedPc()))
 //  }
 
   s2_provided          := provided
@@ -288,8 +292,8 @@ class Ittage(implicit p: Parameters) extends BasePredictor with HasIttageParamet
   ittageMeta.providerUsefulCnt := s3_providerUsefulCnt
   ittageMeta.providerCnt       := s3_providerCnt
   ittageMeta.altProviderCnt    := s3_altProviderCnt
-  ittageMeta.providerTarget    := s3_providerTarget
-  ittageMeta.altProviderTarget := s3_altProviderTarget
+  ittageMeta.providerTarget    := s3_providerTarget.unGuard
+  ittageMeta.altProviderTarget := s3_altProviderTarget.unGuard
   ittageMeta.debug_predCycle.foreach(_ := GTimer())
   // Create a mask fo tables which did not hit our query, and also contain useless entries
   // and also uses a longer history than the provider
diff --git a/src/main/scala/xiangshan/frontend/bpu/ittage/IttageTable.scala b/src/main/scala/xiangshan/frontend/bpu/ittage/IttageTable.scala
index 8daa3802e3b..6242e0d1de6 100644
--- a/src/main/scala/xiangshan/frontend/bpu/ittage/IttageTable.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/ittage/IttageTable.scala
@@ -24,7 +24,7 @@ import utility.XSDebug
 import utility.XSPerfAccumulate
 import utility.mbist.MbistPipeline
 import utility.sram.FoldedSRAMTemplate
-import xiangshan.frontend.PrunedAddr
+import xiangshan.frontend.Pc
 import xiangshan.frontend.bpu.FoldedHistoryInfo
 import xiangshan.frontend.bpu.IttageTableInfo
 import xiangshan.frontend.bpu.SaturateCounter
@@ -41,7 +41,7 @@ class IttageTable(
 
   class IttageTableIO extends IttageBundle {
     class Req extends Bundle {
-      val startPc:    PrunedAddr            = PrunedAddr(VAddrBits)
+      val startPc:    Pc                    = Pc()
       val foldedHist: PhrAllFoldedHistories = new PhrAllFoldedHistories(AllFoldedHistoryInfo)
     }
 
@@ -52,7 +52,7 @@ class IttageTable(
     }
 
     class Update extends Bundle {
-      val startPc:    PrunedAddr            = PrunedAddr(VAddrBits)
+      val startPc:    Pc                    = Pc()
       val foldedHist: PhrAllFoldedHistories = new PhrAllFoldedHistories(AllFoldedHistoryInfo)
       // update tag and ctr
       val valid:   Bool            = Bool()
@@ -115,7 +115,7 @@ class IttageTable(
   require(ittageEntrySz == (new IttageEntry(tagLen)).getWidth)
 
   // pc is start address of basic block, most 2 branch inst in block
-  def getUnhashedIdx(pc: PrunedAddr): UInt = (pc >> instOffsetBits).asUInt
+  def getUnhashedIdx(pc: Pc): UInt = (pc >> instOffsetBits).asUInt
 
   private val s0_valid       = io.req.valid
   private val s0_startPc     = io.req.bits.startPc
diff --git a/src/main/scala/xiangshan/frontend/bpu/mbtb/Bundles.scala b/src/main/scala/xiangshan/frontend/bpu/mbtb/Bundles.scala
index b039e90c58d..47f6da7c67a 100644
--- a/src/main/scala/xiangshan/frontend/bpu/mbtb/Bundles.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/mbtb/Bundles.scala
@@ -19,7 +19,7 @@ import chisel3._
 import chisel3.util._
 import org.chipsalliance.cde.config.Parameters
 import xiangshan.XSCoreParamsKey
-import xiangshan.frontend.PrunedAddr
+import xiangshan.frontend.Pc
 import xiangshan.frontend.bpu.BranchAttribute
 import xiangshan.frontend.bpu.BranchInfo
 import xiangshan.frontend.bpu.SaturateCounter
@@ -89,7 +89,7 @@ class MainBtbAlignBankTrace(implicit p: Parameters) extends MainBtbBundle {
 
 class MainBtbTrace(implicit p: Parameters) extends MainBtbBundle {
 
-  val startPc:     PrunedAddr      = PrunedAddr(VAddrBits)
+  val startPc:     Pc              = Pc()
   val cfiPosition: UInt            = UInt(CfiPositionWidth.W)
   val attribute:   BranchAttribute = new BranchAttribute
 
diff --git a/src/main/scala/xiangshan/frontend/bpu/mbtb/MainBtbAlignBank.scala b/src/main/scala/xiangshan/frontend/bpu/mbtb/MainBtbAlignBank.scala
index e95c7abf640..5774897bfd2 100644
--- a/src/main/scala/xiangshan/frontend/bpu/mbtb/MainBtbAlignBank.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/mbtb/MainBtbAlignBank.scala
@@ -21,7 +21,8 @@ import org.chipsalliance.cde.config.Parameters
 import utility.XSPerfAccumulate
 import utility.XSPerfHistogram
 import utility.XSPerfSeqAccumulate
-import xiangshan.frontend.PrunedAddr
+import xiangshan.frontend.GuardedPc
+import xiangshan.frontend.Pc
 import xiangshan.frontend.bpu.BranchInfo
 import xiangshan.frontend.bpu.Prediction
 import xiangshan.frontend.bpu.StageCtrl
@@ -34,9 +35,9 @@ class MainBtbAlignBank(
       class Req extends Bundle {
         // NOTE: this startPc is not from Bpu top, it's calculated in MainBtb top
         // i.e. (VecInit.tabulate(NumAlignBanks)(startPc + _ * alignSize))(alignIdx) rotated right by startAlignIdx
-        val startPc:       PrunedAddr = new PrunedAddr(VAddrBits)
-        val posHigherBits: UInt       = UInt(AlignBankIdxLen.W)
-        val crossPage:     Bool       = Bool()
+        val startPc:       GuardedPc = new GuardedPc
+        val posHigherBits: UInt      = UInt(AlignBankIdxLen.W)
+        val crossPage:     Bool      = Bool()
       }
 
       class Resp extends Bundle {
@@ -55,7 +56,7 @@ class MainBtbAlignBank(
       class Req extends Bundle {
         val needWrite: Bool = Bool()
         // similar to Read.Req.startPc, calculated in MainBtb top
-        val startPc:  PrunedAddr             = new PrunedAddr(VAddrBits)
+        val startPc:  Pc                     = new Pc
         val branches: Vec[Valid[BranchInfo]] = Vec(ResolveEntryBranchNumber, Valid(new BranchInfo))
         val meta:     Vec[MainBtbMetaEntry]  = Vec(NumWay, new MainBtbMetaEntry)
         // mispredictBranch is actually Mux1H(branches.map(b => b.valid && b.mispredict), b.bits),
@@ -78,7 +79,7 @@ class MainBtbAlignBank(
     val s3_takenMask: Vec[Bool] = Input(Vec(NumWay, Bool()))
 
     // fast path of train pc, used to read replacer in advance for better timing
-    val t0_startPc: PrunedAddr = Input(new PrunedAddr(VAddrBits))
+    val t0_startPc: Pc = Input(new Pc)
   }
 
   val io: MainBtbAlignBankIO = IO(new MainBtbAlignBankIO)
diff --git a/src/main/scala/xiangshan/frontend/bpu/ras/Bundles.scala b/src/main/scala/xiangshan/frontend/bpu/ras/Bundles.scala
index 500819dc662..6a86432a998 100644
--- a/src/main/scala/xiangshan/frontend/bpu/ras/Bundles.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/ras/Bundles.scala
@@ -21,16 +21,16 @@ import org.chipsalliance.cde.config.Parameters
 import utility.CircularQueuePtr
 import xiangshan.RedirectLevel
 import xiangshan.XSCoreParamsKey
-import xiangshan.frontend.PrunedAddr
+import xiangshan.frontend.GuardedPc
 import xiangshan.frontend.bpu.BranchAttribute
 
 class RasEntry(implicit p: Parameters) extends RasBundle {
-  val retAddr: PrunedAddr = PrunedAddr(VAddrBits)
-  val ctr:     UInt       = UInt(StackCounterWidth.W) // layer of nested call functions
+  val retAddr: GuardedPc = GuardedPc()
+  val ctr:     UInt      = UInt(StackCounterWidth.W) // layer of nested call functions
 }
 
 object RasEntry {
-  def apply(retAddr: PrunedAddr, ctr: UInt)(implicit p: Parameters): RasEntry = {
+  def apply(retAddr: GuardedPc, ctr: UInt)(implicit p: Parameters): RasEntry = {
     val e = Wire(new RasEntry)
     e.retAddr := retAddr
     e.ctr     := ctr
@@ -74,7 +74,7 @@ object RasInternalMeta {
 }
 
 class RasRedirectMeta(implicit p: Parameters) extends RasInternalMeta {
-  val topRetAddr: PrunedAddr = PrunedAddr(VAddrBits)
+  val topRetAddr: GuardedPc = GuardedPc()
 }
 
 class RasCommitMeta(implicit p: Parameters) extends RasBundle {
@@ -107,5 +107,5 @@ class RasBypass(implicit p: Parameters) extends RasBundle {
 class RasSpecInfo(implicit p: Parameters) extends RasBundle {
   val attribute:   BranchAttribute = new BranchAttribute
   val cfiPosition: UInt            = UInt(CfiPositionWidth.W)
-  val startPc:     UInt            = UInt(VAddrBits.W)
+  val startPc:     UInt            = UInt(GuardedVAddrBits.W)
 }
diff --git a/src/main/scala/xiangshan/frontend/bpu/ras/MicroRas.scala b/src/main/scala/xiangshan/frontend/bpu/ras/MicroRas.scala
index b681877a899..6645eccc4d6 100644
--- a/src/main/scala/xiangshan/frontend/bpu/ras/MicroRas.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/ras/MicroRas.scala
@@ -21,8 +21,7 @@ import org.chipsalliance.cde.config.Parameters
 import utility.HasCircularQueuePtrHelper
 import utility.XSError
 import utility.XSPerfAccumulate
-import xiangshan.frontend.PrunedAddr
-import xiangshan.frontend.PrunedAddrInit
+import xiangshan.frontend.GuardedPc
 import xiangshan.frontend.bpu.BasePredictor
 import xiangshan.frontend.bpu.BasePredictorIO
 import xiangshan.frontend.bpu.BranchAttribute
@@ -44,21 +43,21 @@ class MicroRas(implicit p: Parameters) extends BasePredictor with HasRasParamete
 
     /** Input bundle containing speculative CFI (Control Flow Instruction) info from S1 */
     class MicroRasSpecIn extends Bundle {
-      val startPc:     PrunedAddr      = PrunedAddr(VAddrBits)
+      val startPc:     GuardedPc       = GuardedPc()
       val cfiPosition: UInt            = UInt(CfiPositionWidth.W)
       val attribute:   BranchAttribute = new BranchAttribute
     }
 
     /** Output bundle providing predicted return target and validity */
     class MicroRasSpecOut extends Bundle {
-      val retTarget: PrunedAddr = PrunedAddr(VAddrBits) // Predicted return address
-      val isCanUse:  Bool       = Bool()                // Whether the prediction is valid
+      val retTarget: GuardedPc = GuardedPc() // Predicted return address
+      val isCanUse:  Bool      = Bool()      // Whether the prediction is valid
     }
     val specIn:      MicroRasSpecIn  = Input(new MicroRasSpecIn)
     val specOut:     MicroRasSpecOut = Output(new MicroRasSpecOut)
     val hasRedirect: Bool            = Input(Bool()) // Global redirect signal (e.g., misprediction)
     val overrideData: Valid[MicroRasSpecIn] = Input(Valid(new MicroRasSpecIn)) // S3-level override (flushes S1–S2)
-    val fullRetAddr:  PrunedAddr            = Input(PrunedAddr(VAddrBits))     // Current top of the main RAS
+    val fullRetAddr:  GuardedPc             = Input(GuardedPc())               // Current top of the main RAS
   }
   val io = IO(new MicroRasIO)
   io.sramResetDone := true.B
@@ -71,12 +70,12 @@ class MicroRas(implicit p: Parameters) extends BasePredictor with HasRasParamete
   private val s3_hasPop  = RegInit(false.B)
 
   // Store return addresses generated by speculative pushes in S2 and S3
-  private val s2_retAddr = RegInit(0.U.asTypeOf(PrunedAddr(VAddrBits)))
-  private val s3_retAddr = RegInit(0.U.asTypeOf(PrunedAddr(VAddrBits)))
+  private val s2_retAddr = RegInit(0.U.asTypeOf(GuardedPc()))
+  private val s3_retAddr = RegInit(0.U.asTypeOf(GuardedPc()))
 
   // Final output: whether a valid return target is available, and what its target is.
   private val isCanUse   = RegInit(false.B)
-  private val topRetAddr = RegInit(0.U.asTypeOf(PrunedAddr(VAddrBits)))
+  private val topRetAddr = RegInit(0.U.asTypeOf(GuardedPc()))
 
   // Decode speculative operation from S1 input
   private val specPush = io.specIn.attribute.isCall
@@ -149,7 +148,11 @@ class MicroRas(implicit p: Parameters) extends BasePredictor with HasRasParamete
     // - If S3 does nothing, the top remains io.fullRetAddr (main RAS).
     isCanUse := !s3_realPop // Without popping, stack top data can be fetched from s3 or Main RAS.
     topRetAddr :=
-      Mux(s3_realPop, 0.U.asTypeOf(PrunedAddr(VAddrBits)), Mux(s3_realPush, s3_realPushAddr, io.fullRetAddr))
+      Mux(
+        s3_realPop,
+        0.U.asTypeOf(GuardedPc()),
+        Mux(s3_realPush, s3_realPushAddr, io.fullRetAddr)
+      )
   }.elsewhen(io.stageCtrl.s1_fire && specPush) {
     // S1 sees a CALL → next cycle’s RAS top will be the return address of this CALL.
     isCanUse   := true.B
@@ -163,8 +166,12 @@ class MicroRas(implicit p: Parameters) extends BasePredictor with HasRasParamete
       // - If S3 pushes → new top is s3_retAddr.
       // - If S3 pops → stack depth decreases unpredictably → invalid.
       // - Otherwise → top reverts to main RAS (io.fullRetAddr).
-      isCanUse   := Mux(s3_hasPush, true.B, Mux(s3_hasPop, false.B, true.B))
-      topRetAddr := Mux(s3_hasPush, s3_retAddr, Mux(s3_hasPop, 0.U.asTypeOf(PrunedAddr(VAddrBits)), io.fullRetAddr))
+      isCanUse := Mux(s3_hasPush, true.B, Mux(s3_hasPop, false.B, true.B))
+      topRetAddr := Mux(
+        s3_hasPush,
+        s3_retAddr,
+        Mux(s3_hasPop, 0.U.asTypeOf(GuardedPc()), io.fullRetAddr)
+      )
     }.elsewhen(s2_hasPop) {
       // S2 also pops → stack underflow or unknown state → prediction invalid.
       isCanUse := false.B
@@ -188,7 +195,7 @@ class MicroRas(implicit p: Parameters) extends BasePredictor with HasRasParamete
       // S2 pop → main RAS will be popped.
       // Only safe if S3 pushes (which cancels the pop effect).
       isCanUse   := Mux(s3_hasPush, true.B, false.B)
-      topRetAddr := Mux(s3_hasPush, io.fullRetAddr, 0.U.asTypeOf(PrunedAddr(VAddrBits)))
+      topRetAddr := Mux(s3_hasPush, io.fullRetAddr, 0.U.asTypeOf(GuardedPc()))
     }.elsewhen(s3_hasPop) {
       // S2 neutral, but S3 pops → main RAS changes unpredictably.
       isCanUse := false.B
@@ -199,7 +206,7 @@ class MicroRas(implicit p: Parameters) extends BasePredictor with HasRasParamete
     }.otherwise {
       // No pending ops → top is main RAS, unless RAS is recovering from redirect.
       isCanUse   := Mux(redirectDelay1, false.B, true.B)
-      topRetAddr := Mux(redirectDelay1, 0.U.asTypeOf(PrunedAddr(VAddrBits)), io.fullRetAddr)
+      topRetAddr := Mux(redirectDelay1, 0.U.asTypeOf(GuardedPc()), io.fullRetAddr)
     }
   }
 
diff --git a/src/main/scala/xiangshan/frontend/bpu/ras/Ras.scala b/src/main/scala/xiangshan/frontend/bpu/ras/Ras.scala
index 80e2c54189e..27e11393216 100644
--- a/src/main/scala/xiangshan/frontend/bpu/ras/Ras.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/ras/Ras.scala
@@ -32,8 +32,8 @@ import utility.HasCircularQueuePtrHelper
 import utility.RegNextWithEnable
 import utility.XSDebug
 import utility.XSPerfAccumulate
-import xiangshan.frontend.PrunedAddr
-import xiangshan.frontend.PrunedAddrInit
+import xiangshan.frontend.GuardedPc
+import xiangshan.frontend.GuardedPcInit
 import xiangshan.frontend.bpu.BasePredictor
 import xiangshan.frontend.bpu.BasePredictorIO
 import xiangshan.frontend.bpu.BpuCommit
@@ -45,7 +45,7 @@ class Ras(implicit p: Parameters) extends BasePredictor with HasRasParameters wi
     val commit:   Valid[BpuCommit]   = Flipped(Valid(new BpuCommit))
     val redirect: Valid[BpuRedirect] = Flipped(Valid(new BpuRedirect))
 
-    val topRetAddr:   PrunedAddr      = Output(PrunedAddr(VAddrBits))
+    val topRetAddr:   GuardedPc       = Output(GuardedPc())
     val redirectMeta: RasRedirectMeta = Output(new RasRedirectMeta)
     val commitMeta:   RasCommitMeta   = Output(new RasCommitMeta)
   }
@@ -57,7 +57,7 @@ class Ras(implicit p: Parameters) extends BasePredictor with HasRasParameters wi
 
   io.trainReady := true.B
 
-  def alignMask: UInt = ((~0.U(VAddrBits.W)) << FetchBlockAlignWidth).asUInt
+  def alignMask: UInt = Cat(Fill(GuardedVAddrBits - FetchBlockAlignWidth, 1.U), 0.U(FetchBlockAlignWidth.W))
 
   private val stack = Module(new RasStack).io
   // Here is an assertion that the same piece of valid data lasts for only one cycle.
@@ -66,14 +66,12 @@ class Ras(implicit p: Parameters) extends BasePredictor with HasRasParameters wi
   private val specPush          = io.specIn.valid && io.specIn.bits.attribute.isCall
   private val specPop           = io.specIn.valid && io.specIn.bits.attribute.isReturn
 
-  private val specIn       = io.specIn.bits
-  private val specAlignPc  = specIn.startPc & alignMask
-  private val specPushAddr = specAlignPc + (specIn.cfiPosition << 1.U).asUInt + 2.U
+  private val specIn      = io.specIn.bits
+  private val specAlignPc = specIn.startPc & alignMask
   stack.spec.pushValid := specPush && !stackNearOverflow
   stack.spec.popValid  := specPop && !stackNearOverflow
-
-  stack.spec.pushAddr := PrunedAddrInit(specPushAddr)
-  stack.spec.fire     := io.specIn.valid
+  stack.spec.pushAddr  := GuardedPcInit(specAlignPc + (specIn.cfiPosition << 1.U).asUInt + 2.U)
+  stack.spec.fire      := io.specIn.valid
 
   private val redirectMeta = Wire(new RasRedirectMeta)
   redirectMeta.ssp        := stack.meta.ssp
@@ -102,7 +100,7 @@ class Ras(implicit p: Parameters) extends BasePredictor with HasRasParameters wi
   stack.redirect.isRet  := redirect.bits.attribute.isReturn
   stack.redirect.meta   := redirect.bits.meta.ras
   // Redirected branch PC points to end of instruction.
-  stack.redirect.callAddr := redirect.bits.cfiPc + 2.U
+  stack.redirect.callAddr := redirect.bits.cfiPc.signGuard + 2.U
 
   private val commitValid    = RegNext(io.commit.valid, init = false.B)
   private val commitInfo     = RegEnable(io.commit.bits, io.commit.valid)
diff --git a/src/main/scala/xiangshan/frontend/bpu/ras/RasStack.scala b/src/main/scala/xiangshan/frontend/bpu/ras/RasStack.scala
index 2e4576e10f9..ea6aeb69857 100644
--- a/src/main/scala/xiangshan/frontend/bpu/ras/RasStack.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/ras/RasStack.scala
@@ -21,27 +21,27 @@ import org.chipsalliance.cde.config.Parameters
 import utility.HasCircularQueuePtrHelper
 import utility.XSError
 import utility.XSPerfAccumulate
-import xiangshan.frontend.PrunedAddr
-import xiangshan.frontend.PrunedAddrInit
+import xiangshan.frontend.GuardedPc
+import xiangshan.frontend.GuardedPcInit
 
 class RasStack(implicit p: Parameters) extends RasModule
     with HasCircularQueuePtrHelper
     with Helpers {
   class RasStackIO extends Bundle {
     class RasSpecIO extends Bundle {
-      val fire:      Bool       = Input(Bool())
-      val pushValid: Bool       = Input(Bool())
-      val popValid:  Bool       = Input(Bool())
-      val pushAddr:  PrunedAddr = Input(PrunedAddr(VAddrBits))
-      val popAddr:   PrunedAddr = Output(PrunedAddr(VAddrBits))
+      val fire:      Bool      = Input(Bool())
+      val pushValid: Bool      = Input(Bool())
+      val popValid:  Bool      = Input(Bool())
+      val pushAddr:  GuardedPc = Input(GuardedPc())
+      val popAddr:   GuardedPc = Output(GuardedPc())
     }
 
     class RasCommitIO extends Bundle {
-      val valid:     Bool       = Input(Bool())
-      val pushValid: Bool       = Input(Bool())
-      val popValid:  Bool       = Input(Bool())
-      val pushAddr:  PrunedAddr = Input(PrunedAddr(VAddrBits))
-      val metaTosw:  RasPtr     = Input(new RasPtr)
+      val valid:     Bool      = Input(Bool())
+      val pushValid: Bool      = Input(Bool())
+      val popValid:  Bool      = Input(Bool())
+      val pushAddr:  GuardedPc = Input(GuardedPc())
+      val metaTosw:  RasPtr    = Input(new RasPtr)
       // for debug purpose only
       val metaSsp: UInt = Input(UInt(log2Up(CommitStackSize).W))
     }
@@ -49,7 +49,7 @@ class RasStack(implicit p: Parameters) extends RasModule
     class RasRedirectIO extends Bundle {
       val valid:    Bool            = Input(Bool())
       val isCall:   Bool            = Input(Bool())
-      val callAddr: PrunedAddr      = Input(PrunedAddr(VAddrBits))
+      val callAddr: GuardedPc       = Input(GuardedPc())
       val isRet:    Bool            = Input(Bool())
       val meta:     RasInternalMeta = Input(new RasInternalMeta)
     }
@@ -64,9 +64,11 @@ class RasStack(implicit p: Parameters) extends RasModule
   }
   val io: RasStackIO = IO(new RasStackIO)
 
-  private val commitStack = RegInit(VecInit(Seq.fill(CommitStackSize)(RasEntry(PrunedAddrInit(0.U(VAddrBits.W)), 0.U))))
-  private val specQueue   = RegInit(VecInit(Seq.fill(SpecQueueSize)(RasEntry(PrunedAddrInit(0.U(VAddrBits.W)), 0.U))))
-  private val specNos     = RegInit(VecInit(Seq.fill(SpecQueueSize)(RasPtr(false.B, 0.U))))
+  private val commitStack =
+    RegInit(VecInit(Seq.fill(CommitStackSize)(RasEntry(GuardedPcInit(0.U(GuardedVAddrBits.W)), 0.U))))
+  private val specQueue =
+    RegInit(VecInit(Seq.fill(SpecQueueSize)(RasEntry(GuardedPcInit(0.U(GuardedVAddrBits.W)), 0.U))))
+  private val specNos = RegInit(VecInit(Seq.fill(SpecQueueSize)(RasPtr(false.B, 0.U))))
 
   private val nsp = RegInit(0.U(log2Up(CommitStackSize).W))
   private val ssp = RegInit(0.U(log2Up(CommitStackSize).W))
@@ -130,7 +132,7 @@ class RasStack(implicit p: Parameters) extends RasModule
   }
 
   def specPush(
-      retAddr:  PrunedAddr,
+      retAddr:  GuardedPc,
       currSsp:  UInt,
       currSctr: UInt,
       currTosr: RasPtr,
diff --git a/src/main/scala/xiangshan/frontend/bpu/sc/Bundles.scala b/src/main/scala/xiangshan/frontend/bpu/sc/Bundles.scala
index 8fc77878a63..53afc0d18e0 100644
--- a/src/main/scala/xiangshan/frontend/bpu/sc/Bundles.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/sc/Bundles.scala
@@ -19,7 +19,7 @@ import chisel3._
 import chisel3.util._
 import org.chipsalliance.cde.config.Parameters
 import xiangshan.XSCoreParamsKey
-import xiangshan.frontend.PrunedAddr
+import xiangshan.frontend.Pc
 import xiangshan.frontend.bpu.SaturateCounter
 import xiangshan.frontend.bpu.SaturateCounterFactory
 import xiangshan.frontend.bpu.SaturateCounterInit
@@ -96,8 +96,8 @@ class ScMeta(implicit p: Parameters) extends ScBundle with HasScParameters {
 
 class ScConditionalBranchTrace(implicit p: Parameters) extends ScBundle with HasScParameters {
   private def ScEntryWidth = (new ScEntry).getWidth
-  val startPc: PrunedAddr = PrunedAddr(VAddrBits)
-  val cfiPc:   UInt       = UInt(VAddrBits.W)
+  val startPc: Pc   = Pc()
+  val cfiPc:   UInt = UInt(VAddrBits.W)
   // tage provider info
   val providerValid: Bool = Bool()
   val providerTaken: Bool = Bool()
diff --git a/src/main/scala/xiangshan/frontend/bpu/sc/Sc.scala b/src/main/scala/xiangshan/frontend/bpu/sc/Sc.scala
index fdbfebeb4be..14b318e7804 100644
--- a/src/main/scala/xiangshan/frontend/bpu/sc/Sc.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/sc/Sc.scala
@@ -108,7 +108,7 @@ class Sc(implicit p: Parameters) extends BasePredictor with HasScParameters with
   /*
    *  predict pipeline stage 0
    */
-  private val s0_startPc  = io.startPc
+  private val s0_startPc  = io.startPc.unGuard
   private val s0_bankMask = getBankMask(s0_startPc)
   private val s0_pathIdx = PathTableInfos.zip(pathTable).map { case (info, table) =>
     table.getPathTableIdx(
@@ -172,7 +172,7 @@ class Sc(implicit p: Parameters) extends BasePredictor with HasScParameters with
    *  predict pipeline stage 1
    *  calculate each ctr's percsum
    */
-  private val s1_startPc = RegEnable(io.startPc, s0_fire)
+  private val s1_startPc = RegEnable(s0_startPc, s0_fire)
   private val s1_pathResp = Mux(
     PathEnable.B,
     VecInit(pathTable.map(_.io.predictReadResp)),
diff --git a/src/main/scala/xiangshan/frontend/bpu/tage/Bundles.scala b/src/main/scala/xiangshan/frontend/bpu/tage/Bundles.scala
index 58fa49a0cfb..8fe684b6c82 100644
--- a/src/main/scala/xiangshan/frontend/bpu/tage/Bundles.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/tage/Bundles.scala
@@ -19,7 +19,7 @@ import chisel3._
 import chisel3.util._
 import org.chipsalliance.cde.config.Parameters
 import xiangshan.XSCoreParamsKey
-import xiangshan.frontend.PrunedAddr
+import xiangshan.frontend.Pc
 import xiangshan.frontend.bpu.Prediction
 import xiangshan.frontend.bpu.SaturateCounter
 import xiangshan.frontend.bpu.SaturateCounterFactory
@@ -183,8 +183,8 @@ class ConditionalBranchTrace(implicit p: Parameters) extends TageBundle {
   val mbtbHit: Bool = Bool()
   val useMeta: Bool = Bool()
 
-  val startPc: PrunedAddr = PrunedAddr(VAddrBits)
-  val cfiPc:   UInt       = UInt(VAddrBits.W)
+  val startPc: Pc   = Pc()
+  val cfiPc:   UInt = UInt(VAddrBits.W)
 
   val hasProvider:       Bool            = Bool()
   val useProvider:       Bool            = Bool()
diff --git a/src/main/scala/xiangshan/frontend/bpu/tage/Tage.scala b/src/main/scala/xiangshan/frontend/bpu/tage/Tage.scala
index e8eb0b4d466..c822307531e 100644
--- a/src/main/scala/xiangshan/frontend/bpu/tage/Tage.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/tage/Tage.scala
@@ -62,7 +62,7 @@ class Tage(implicit p: Parameters) extends BasePredictor with HasTageParameters
      -------------------------------------------------------------------------------------------------------------- */
 
   private val s0_fire    = io.stageCtrl.s0_fire && io.enable
-  private val s0_startPc = io.startPc
+  private val s0_startPc = io.startPc.unGuard
 
   private val s0_foldedHist = getFoldedHist(io.fromPhr.foldedPathHist)
   private val s0_setIdx = VecInit((tables zip s0_foldedHist).map { case (table, hist) =>
diff --git a/src/main/scala/xiangshan/frontend/bpu/ubtb/MicroBtb.scala b/src/main/scala/xiangshan/frontend/bpu/ubtb/MicroBtb.scala
index 40f2d1f8279..b3670e7a497 100644
--- a/src/main/scala/xiangshan/frontend/bpu/ubtb/MicroBtb.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/ubtb/MicroBtb.scala
@@ -19,7 +19,7 @@ import chisel3._
 import chisel3.util._
 import org.chipsalliance.cde.config.Parameters
 import utility.XSPerfAccumulate
-import xiangshan.frontend.PrunedAddr
+import xiangshan.frontend.Pc
 import xiangshan.frontend.bpu.BasePredictor
 import xiangshan.frontend.bpu.BasePredictorIO
 import xiangshan.frontend.bpu.BranchAttribute
@@ -108,10 +108,10 @@ class MicroBtb(implicit p: Parameters) extends BasePredictor with HasMicroBtbPar
    * - calculate hit flags
    */
   private val t0_fire        = Wire(Bool())
-  private val t0_startPc     = Wire(PrunedAddr(VAddrBits))
+  private val t0_startPc     = Wire(Pc())
   private val t0_actualTaken = Wire(Bool())
   private val t0_position    = Wire(UInt(CfiPositionWidth.W))
-  private val t0_fullTarget  = Wire(PrunedAddr(VAddrBits))
+  private val t0_fullTarget  = Wire(Pc())
   private val t0_attribute   = Wire(new BranchAttribute)
 
   if (UseFastTrain) {
@@ -119,7 +119,7 @@ class MicroBtb(implicit p: Parameters) extends BasePredictor with HasMicroBtbPar
     t0_startPc     := io.fastTrain.get.bits.startPc
     t0_actualTaken := io.fastTrain.get.bits.finalPrediction.taken
     t0_position    := io.fastTrain.get.bits.finalPrediction.cfiPosition
-    t0_fullTarget  := io.fastTrain.get.bits.finalPrediction.target
+    t0_fullTarget  := io.fastTrain.get.bits.finalPrediction.target.unGuard
     t0_attribute   := io.fastTrain.get.bits.finalPrediction.attribute
   } else {
     // FIXME: not sure if first mispredict is the best, maybe first taken?
diff --git a/src/main/scala/xiangshan/frontend/bpu/utage/MicroTage.scala b/src/main/scala/xiangshan/frontend/bpu/utage/MicroTage.scala
index 8e44d60932d..a4a83094a54 100644
--- a/src/main/scala/xiangshan/frontend/bpu/utage/MicroTage.scala
+++ b/src/main/scala/xiangshan/frontend/bpu/utage/MicroTage.scala
@@ -23,7 +23,7 @@ import utility.ChiselDB
 import utility.ParallelPriorityMux
 import utility.XSPerfAccumulate
 import utility.XSPerfSeqAccumulate
-import xiangshan.frontend.PrunedAddr
+import xiangshan.frontend.Pc
 import xiangshan.frontend.bpu.BasePredictor
 import xiangshan.frontend.bpu.BasePredictorIO
 import xiangshan.frontend.bpu.CompareMatrix
@@ -53,8 +53,8 @@ class MicroTage(implicit p: Parameters) extends BasePredictor with HasMicroTageP
     val s1PathHist:       PhrAllFoldedHistories = Input(new PhrAllFoldedHistories(AllFoldedHistoryInfo))
     val overridePathHist: PhrAllFoldedHistories = Input(new PhrAllFoldedHistories(AllFoldedHistoryInfo))
 
-    val s1StartPc:       PrunedAddr = Input(new PrunedAddr(VAddrBits))
-    val overrideStartPc: PrunedAddr = Input(new PrunedAddr(VAddrBits))
+    val s1StartPc:       Pc = Input(new Pc)
+    val overrideStartPc: Pc = Input(new Pc)
   }
   val io: MicroTageIO = IO(new MicroTageIO)
   io.trainReady := true.B
@@ -67,7 +67,7 @@ class MicroTage(implicit p: Parameters) extends BasePredictor with HasMicroTageP
   private val a2_fire                = io.stageCtrl.s1_fire
   private val overrideValid          = io.overrideValid
   private val redirectValid          = io.redirectValid
-  private val a0_indexPc             = io.startPc
+  private val a0_indexPc             = io.startPc.unGuard
   private val a0_indexFoldedPathHist = io.normalPathHist
 
   /* *** submodules *** */
diff --git a/src/main/scala/xiangshan/frontend/ftq/Bundles.scala b/src/main/scala/xiangshan/frontend/ftq/Bundles.scala
index e254ea1c76a..edd304e4f22 100644
--- a/src/main/scala/xiangshan/frontend/ftq/Bundles.scala
+++ b/src/main/scala/xiangshan/frontend/ftq/Bundles.scala
@@ -21,7 +21,8 @@ import org.chipsalliance.cde.config.Parameters
 import utility.HasCircularQueuePtrHelper
 import utils.EnumUInt
 import xiangshan.frontend.FtqFetchRequest
-import xiangshan.frontend.PrunedAddr
+import xiangshan.frontend.GuardedPc
+import xiangshan.frontend.Pc
 import xiangshan.frontend.TwoPrefetchCase
 import xiangshan.frontend.bpu.BpuMeta
 import xiangshan.frontend.bpu.BpuPerfMeta
@@ -32,9 +33,9 @@ import xiangshan.frontend.icache.ICacheDataHelper
 import xiangshan.frontend.icache.PrefetchReqBundle
 
 class FtqEntry(implicit p: Parameters) extends FtqBundle {
-  val startPc:     PrunedAddr = PrunedAddr(VAddrBits)
-  val taken:       Bool       = Bool()
-  val endPosition: UInt       = UInt(CfiPositionWidth.W)
+  val startPc:     GuardedPc = GuardedPc()
+  val taken:       Bool      = Bool()
+  val endPosition: UInt      = UInt(CfiPositionWidth.W)
 }
 
 class MetaEntry(implicit p: Parameters) extends FtqBundle {
@@ -48,9 +49,9 @@ object ResolveSource extends EnumUInt(2) {
 }
 
 class ResolveEntry(implicit p: Parameters) extends FtqBundle {
-  val ftqIdx:  FtqPtr     = new FtqPtr
-  val flushed: Bool       = Bool()
-  val startPc: PrunedAddr = PrunedAddr(VAddrBits)
+  val ftqIdx:  FtqPtr = new FtqPtr
+  val flushed: Bool   = Bool()
+  val startPc: Pc     = Pc()
   // TODO: Reconsider branch number
   val branches: Vec[Valid[BranchInfo]] = Vec(ResolveEntryBranchNumber, Valid(new BranchInfo))
   // used for bptrace & other debug proposes
@@ -88,9 +89,9 @@ class BpuFlushInfo(implicit p: Parameters) extends FtqBundle with HasCircularQue
 
 class FtqToCtrlIO(implicit p: Parameters) extends FtqBundle {
   // write to backend pc mem
-  val wen:     Bool       = Output(Bool())
-  val ftqIdx:  UInt       = Output(UInt(FtqPtr.width.W))
-  val startPc: PrunedAddr = Output(PrunedAddr(VAddrBits))
+  val wen:     Bool      = Output(Bool())
+  val ftqIdx:  UInt      = Output(UInt(FtqPtr.width.W))
+  val startPc: GuardedPc = Output(GuardedPc())
 }
 
 class PerfMeta(implicit p: Parameters) extends FtqBundle {
@@ -116,12 +117,12 @@ class FtqToMainPipeBundle(implicit p: Parameters) extends FtqBundle {
 }
 
 class FtqPrefetchReq(implicit p: Parameters) extends FtqBundle with ICacheCacheLineHelper {
-  val startVAddr:    PrunedAddr = PrunedAddr(VAddrBits)
-  val nextLineVAddr: PrunedAddr = PrunedAddr(VAddrBits)
-  val isCrossLine:   Bool       = Bool()
-  val vSetIdx:       Vec[UInt]  = Vec(PortNumber, UInt(idxBits.W))
+  val startVAddr:    GuardedPc = GuardedPc()
+  val nextLineVAddr: GuardedPc = GuardedPc()
+  val isCrossLine:   Bool      = Bool()
+  val vSetIdx:       Vec[UInt] = Vec(PortNumber, UInt(idxBits.W))
 
-  def vPageNumber: UInt = startVAddr(VAddrBits - 1, PageOffsetWidth)
+  def vPageNumber: UInt = startVAddr(GuardedVAddrBits - 1, PageOffsetWidth)
 
   def fromFtqEntry(entry: FtqEntry): FtqPrefetchReq = {
     startVAddr    := entry.startPc
@@ -133,16 +134,16 @@ class FtqPrefetchReq(implicit p: Parameters) extends FtqBundle with ICacheCacheL
 }
 
 class FtqFetchReq(implicit p: Parameters) extends FtqBundle with ICacheDataHelper {
-  val startVAddr:    PrunedAddr = PrunedAddr(VAddrBits)
-  val nextLineVAddr: PrunedAddr = PrunedAddr(VAddrBits)
-  val taken:         Bool       = Bool()
-  val endPosition:   UInt       = UInt(CfiPositionWidth.W)
-  val bankSel:       Vec[UInt]  = Vec(PortNumber, UInt(DataBanks.W))
-  val vSetIdx:       Vec[UInt]  = Vec(PortNumber, UInt(idxBits.W))
+  val startVAddr:    GuardedPc = GuardedPc()
+  val nextLineVAddr: GuardedPc = GuardedPc()
+  val taken:         Bool      = Bool()
+  val endPosition:   UInt      = UInt(CfiPositionWidth.W)
+  val bankSel:       Vec[UInt] = Vec(PortNumber, UInt(DataBanks.W))
+  val vSetIdx:       Vec[UInt] = Vec(PortNumber, UInt(idxBits.W))
 
   def size: UInt = (endPosition +& 1.U) - startVAddr(FetchBlockAlignWidth - 1, instOffsetBits)
 
-  def vPageNumber: UInt = startVAddr(VAddrBits - 1, PageOffsetWidth)
+  def vPageNumber: UInt = startVAddr(GuardedVAddrBits - 1, PageOffsetWidth)
 
   def fromFtqEntry(entry: FtqEntry): FtqFetchReq = {
     startVAddr    := entry.startPc
diff --git a/src/main/scala/xiangshan/frontend/ftq/EntryQueue.scala b/src/main/scala/xiangshan/frontend/ftq/EntryQueue.scala
index 1c91d16683d..b636b28c0ce 100644
--- a/src/main/scala/xiangshan/frontend/ftq/EntryQueue.scala
+++ b/src/main/scala/xiangshan/frontend/ftq/EntryQueue.scala
@@ -19,23 +19,23 @@ import chisel3._
 import chisel3.util._
 import org.chipsalliance.cde.config.Parameters
 import utility.SyncDataModuleTemplate
-import xiangshan.frontend.PrunedAddr
+import xiangshan.frontend.Pc
 
 class EntryQueue(implicit p: Parameters) extends FtqModule {
 
   class FtqEntryQueueIO extends FtqBundle {
     class ReadChannel extends FtqBundle {
-      val ptr:   FtqPtr     = Input(new FtqPtr())
-      val rdata: PrunedAddr = Output(new PrunedAddr(VAddrBits))
+      val ptr:   FtqPtr = Input(new FtqPtr())
+      val rdata: Pc     = Output(new Pc)
     }
 
     val pfPtr:     Vec[ReadChannel] = Vec(2, new ReadChannel)
     val ifuPtr:    Vec[ReadChannel] = Vec(3, new ReadChannel)
     val commitPtr: Vec[ReadChannel] = Vec(2, new ReadChannel)
 
-    val wen:   Bool       = Input(Bool())
-    val waddr: UInt       = Input(UInt(log2Ceil(FtqSize).W))
-    val wdata: PrunedAddr = Input(new PrunedAddr(VAddrBits))
+    val wen:   Bool = Input(Bool())
+    val waddr: UInt = Input(UInt(log2Ceil(FtqSize).W))
+    val wdata: Pc   = Input(new Pc)
   }
 
   val io: FtqEntryQueueIO = IO(new FtqEntryQueueIO)
@@ -48,7 +48,7 @@ class EntryQueue(implicit p: Parameters) extends FtqModule {
   private val readChannelNum = readChannels.size
 
   private val mem = Module(new SyncDataModuleTemplate(
-    gen = PrunedAddr(VAddrBits),
+    gen = Pc(),
     numEntries = FtqSize,
     numRead = readChannelNum,
     numWrite = 1
diff --git a/src/main/scala/xiangshan/frontend/ftq/Ftq.scala b/src/main/scala/xiangshan/frontend/ftq/Ftq.scala
index 6198c6a91eb..9db5f124a11 100644
--- a/src/main/scala/xiangshan/frontend/ftq/Ftq.scala
+++ b/src/main/scala/xiangshan/frontend/ftq/Ftq.scala
@@ -46,8 +46,7 @@ import xiangshan.frontend.FtqToBpuIO
 import xiangshan.frontend.FtqToICacheIO
 import xiangshan.frontend.FtqToIfuIO
 import xiangshan.frontend.IfuToFtqIO
-import xiangshan.frontend.PrunedAddr
-import xiangshan.frontend.PrunedAddrInit
+import xiangshan.frontend.PcInit
 import xiangshan.frontend.TwoPrefetchCase
 import xiangshan.frontend.bpu.BpuCommitMeta
 import xiangshan.frontend.bpu.BpuPredictionSource
@@ -354,7 +353,7 @@ class Ftq(implicit p: Parameters) extends FtqModule
   io.toIfu.redirect.bits := DontCare
 
   io.toBpu.redirect.valid          := redirect.valid
-  io.toBpu.redirect.bits.cfiPc     := getCfiPcFromOffset(PrunedAddrInit(redirect.bits.pc), redirect.bits.ftqOffset)
+  io.toBpu.redirect.bits.cfiPc     := getCfiPcFromOffset(PcInit(redirect.bits.pc), redirect.bits.ftqOffset)
   io.toBpu.redirect.bits.target    := redirect.bits.target
   io.toBpu.redirect.bits.taken     := redirect.bits.taken
   io.toBpu.redirect.bits.attribute := redirect.bits.attribute
@@ -511,7 +510,7 @@ class Ftq(implicit p: Parameters) extends FtqModule
 
   // XSPerfCounters
   private val redirectCfiOffset = getAlignedPosition(
-    PrunedAddrInit(redirect.bits.pc),
+    PcInit(redirect.bits.pc),
     redirect.bits.ftqOffset
   )._1
   private val redirectPerfMeta = perfQueue(backendRedirect.bits.ftqIdx.value).bpuPerf
diff --git a/src/main/scala/xiangshan/frontend/ftq/IfuRedirectReceiver.scala b/src/main/scala/xiangshan/frontend/ftq/IfuRedirectReceiver.scala
index 62ae6b4ebfe..3101d309091 100644
--- a/src/main/scala/xiangshan/frontend/ftq/IfuRedirectReceiver.scala
+++ b/src/main/scala/xiangshan/frontend/ftq/IfuRedirectReceiver.scala
@@ -21,6 +21,7 @@ import xiangshan.Redirect
 import xiangshan.RedirectLevel
 import xiangshan.Resolve
 import xiangshan.frontend.FrontendRedirect
+import xiangshan.frontend.GuardedPcInit
 
 trait IfuRedirectReceiver extends HasFtqParameters {
   def receiveIfuRedirect(
@@ -38,7 +39,8 @@ trait IfuRedirectReceiver extends HasFtqParameters {
     redirect.bits.isRVC     := wbRedirect.bits.isRVC
     redirect.bits.attribute := wbRedirect.bits.attribute
     redirect.bits.pc        := wbRedirect.bits.pc
-    redirect.bits.target    := Mux(wbRedirect.bits.attribute.isReturn, specTopAddr, wbRedirect.bits.target)
+    val selectedTarget = GuardedPcInit(Mux(wbRedirect.bits.attribute.isReturn, specTopAddr, wbRedirect.bits.target))
+    redirect.bits.target    := selectedTarget.toUInt
     redirect.bits.taken     := wbRedirect.bits.taken
     redirect.bits.isMisPred := true.B
 
@@ -46,7 +48,7 @@ trait IfuRedirectReceiver extends HasFtqParameters {
     resolve.bits.ftqIdx     := wbRedirect.bits.ftqIdx
     resolve.bits.ftqOffset  := wbRedirect.bits.ftqOffset
     resolve.bits.pc         := wbRedirect.bits.pc
-    resolve.bits.target     := Mux(wbRedirect.bits.attribute.isReturn, specTopAddr, wbRedirect.bits.target)
+    resolve.bits.target     := selectedTarget.unGuard
     resolve.bits.taken      := wbRedirect.bits.taken
     resolve.bits.mispredict := true.B
     resolve.bits.attribute  := wbRedirect.bits.attribute
diff --git a/src/main/scala/xiangshan/frontend/ibuffer/Bundles.scala b/src/main/scala/xiangshan/frontend/ibuffer/Bundles.scala
index fcaf99485f4..2c28406c26b 100644
--- a/src/main/scala/xiangshan/frontend/ibuffer/Bundles.scala
+++ b/src/main/scala/xiangshan/frontend/ibuffer/Bundles.scala
@@ -27,8 +27,8 @@ import xiangshan.TriggerAction
 import xiangshan.XSCoreParamsKey
 import xiangshan.frontend.ExceptionType
 import xiangshan.frontend.FetchToIBuffer
+import xiangshan.frontend.Pc
 import xiangshan.frontend.PreDecodeInfo
-import xiangshan.frontend.PrunedAddr
 import xiangshan.frontend.ftq.FtqPtr
 
 // FIXME: these ptrs have ambiguous names
@@ -47,16 +47,16 @@ class IBufBankPtr(implicit p: Parameters) extends CircularQueuePtr[IBufBankPtr](
     ) {}
 
 class IBufEntry(implicit p: Parameters) extends IBufferBundle {
-  val inst:             UInt       = UInt(32.W)
-  val pc:               PrunedAddr = PrunedAddr(VAddrBits)
-  val foldpc:           UInt       = UInt(MemPredPCWidth.W)
-  val isRvc:            Bool       = Bool()
-  val predTaken:        Bool       = Bool()
-  val fixedTaken:       Bool       = Bool()
-  val ftqPtr:           FtqPtr     = new FtqPtr
-  val instrEndOffset:   UInt       = UInt(FetchBlockInstOffsetWidth.W)
-  val triggered:        UInt       = TriggerAction()
-  val isLastInFtqEntry: Bool       = Bool()
+  val inst:             UInt   = UInt(32.W)
+  val pc:               Pc     = Pc()
+  val foldpc:           UInt   = UInt(MemPredPCWidth.W)
+  val isRvc:            Bool   = Bool()
+  val predTaken:        Bool   = Bool()
+  val fixedTaken:       Bool   = Bool()
+  val ftqPtr:           FtqPtr = new FtqPtr
+  val instrEndOffset:   UInt   = UInt(FetchBlockInstOffsetWidth.W)
+  val triggered:        UInt   = TriggerAction()
+  val isLastInFtqEntry: Bool   = Bool()
 
   val debug_seqNum: InstSeqNum = InstSeqNum()
 
@@ -118,7 +118,7 @@ class IBufExceptionEntry(implicit p: Parameters) extends IBufferBundle {
 // in the IBuffer, which will be differentiated from IBufEntry.
 class IBufOutEntry(implicit p: Parameters) extends IBufferBundle {
   val inst:               UInt          = UInt(32.W)
-  val pc:                 PrunedAddr    = PrunedAddr(VAddrBits)
+  val pc:                 Pc            = Pc()
   val foldpc:             UInt          = UInt(MemPredPCWidth.W)
   val isRvc:              Bool          = Bool()
   val predTaken:          Bool          = Bool()
diff --git a/src/main/scala/xiangshan/frontend/icache/Bundles.scala b/src/main/scala/xiangshan/frontend/icache/Bundles.scala
index 53bb6d4d3bb..77abed88132 100644
--- a/src/main/scala/xiangshan/frontend/icache/Bundles.scala
+++ b/src/main/scala/xiangshan/frontend/icache/Bundles.scala
@@ -28,6 +28,9 @@ import xiangshan.cache.mmu.Pbmt
 import xiangshan.frontend.ExceptionType
 import xiangshan.frontend.FetchRequestBundle
 import xiangshan.frontend.FtqFetchRequest
+import xiangshan.frontend.GuardedPc
+import xiangshan.frontend.Pc
+import xiangshan.frontend.PcInit
 import xiangshan.frontend.PrunedAddr
 import xiangshan.frontend.ftq.FtqPtr
 import xiangshan.frontend.ifu.IfuBundle
@@ -186,7 +189,7 @@ class ReplacerVictimBundle(implicit p: Parameters) extends ICacheBundle {
 /* ***** MainPipe ***** */
 // ICache(MainPipe) -> IFU
 class ICacheRespBundle(implicit p: Parameters) extends ICacheBundle {
-  val startVAddr:         PrunedAddr    = PrunedAddr(VAddrBits)
+  val startVAddr:         Pc            = Pc()
   val data:               UInt          = UInt(blockBits.W)
   val maybeRvcMap:        UInt          = UInt(MaxInstNumPerBlock.W)
   val pAddr:              PrunedAddr    = PrunedAddr(PAddrBits)
@@ -220,7 +223,7 @@ class ICacheMeta(implicit p: Parameters) extends ICacheBundle {
 
 class MainPipeToIfuReq(implicit p: Parameters) extends ICacheBundle {
   val valid:          Bool        = Bool()
-  val startVAddr:     PrunedAddr  = PrunedAddr(VAddrBits)
+  val startVAddr:     GuardedPc   = GuardedPc()
   val ftqIdx:         FtqPtr      = new FtqPtr
   val takenCfiOffset: Valid[UInt] = Valid(UInt(CfiPositionWidth.W))
   val range:          UInt        = UInt(FetchBlockInstNum.W)
@@ -250,8 +253,8 @@ class MainPipeToWayLookupBundle(implicit p: Parameters) extends ICacheBundle {
 
 /* ***** PrefetchPipe ***** */
 class PrefetchReqBundle(implicit p: Parameters) extends ICacheBundle {
-  val startVAddr:       PrunedAddr    = PrunedAddr(VAddrBits)
-  val nextLineVAddr:    PrunedAddr    = PrunedAddr(VAddrBits)
+  val startVAddr:       GuardedPc     = GuardedPc()
+  val nextLineVAddr:    GuardedPc     = GuardedPc()
   val vSetIdx:          Vec[UInt]     = Vec(PortNumber, UInt(idxBits.W))
   val isCrossLine:      Bool          = Bool()
   val ftqIdx:           FtqPtr        = new FtqPtr
@@ -259,7 +262,7 @@ class PrefetchReqBundle(implicit p: Parameters) extends ICacheBundle {
   val isSoftPrefetch:   Bool          = Bool()
 
   def fromSoftPrefetch(req: SoftIfetchPrefetchBundle): PrefetchReqBundle = {
-    startVAddr       := req.vaddr
+    startVAddr       := PcInit(req.vaddr).signGuard
     nextLineVAddr    := DontCare
     vSetIdx          := VecInit(get_idx(startVAddr), 0.U(idxBits.W))
     isCrossLine      := false.B
@@ -286,8 +289,8 @@ class WayLookupEntry(implicit p: Parameters) extends ICacheBundle {
   val isMmio:      Bool      = Bool()
   val itlbPbmt:    UInt      = UInt(Pbmt.width.W)
 
-  val debug_ftqIdx:     Option[FtqPtr]     = Option.when(!env.FPGAPlatform)(new FtqPtr)
-  val debug_startVAddr: Option[PrunedAddr] = Option.when(!env.FPGAPlatform)(PrunedAddr(VAddrBits))
+  val debug_ftqIdx:     Option[FtqPtr] = Option.when(!env.FPGAPlatform)(new FtqPtr)
+  val debug_startVAddr: Option[Pc]     = Option.when(!env.FPGAPlatform)(Pc())
 
   def getMetaInfo(i: Int): MetaInfo = {
     val info = Wire(new MetaInfo)
diff --git a/src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala b/src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala
index 52394eff3ce..2420fab1bd4 100644
--- a/src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala
+++ b/src/main/scala/xiangshan/frontend/icache/ICacheMainPipe.scala
@@ -29,7 +29,7 @@ import xiangshan.L1CacheErrorInfo
 import xiangshan.cache.mmu.Pbmt
 import xiangshan.cache.mmu.TlbCmd
 import xiangshan.frontend.ExceptionType
-import xiangshan.frontend.PrunedAddr
+import xiangshan.frontend.Pc
 import xiangshan.frontend.bpu.HalfAlignHelper
 import xiangshan.frontend.ftq.BpuFlushInfo
 import xiangshan.frontend.ftq.FtqToMainPipeBundle
@@ -167,7 +167,7 @@ class ICacheMainPipe(implicit p: Parameters) extends ICacheModule
           "ICache MainPipe: wayLookupEntry ftqIdx mismatch"
         )
         assert(
-          s0_wayLookupEntry(i).debug_startVAddr.get === s0_req(i).startVAddr,
+          s0_wayLookupEntry(i).debug_startVAddr.get === s0_req(i).startVAddr.unGuard,
           "ICache MainPipe: wayLookupEntry startVAddr mismatch"
         )
       }
@@ -438,10 +438,10 @@ class ICacheMainPipe(implicit p: Parameters) extends ICacheModule
 
   // make corrupt-related info as a bundle for easier selection
   private class CorruptedInfo extends Bundle {
-    val vAddr:   PrunedAddr = PrunedAddr(VAddrBits)
-    val wayMask: UInt       = UInt(wayBits.W)
-    val isMeta:  Bool       = Bool()
-    val isData:  Bool       = Bool()
+    val vAddr:   Pc   = Pc()
+    val wayMask: UInt = UInt(wayBits.W)
+    val isMeta:  Bool = Bool()
+    val isData:  Bool = Bool()
 
     def vSetIdx: UInt = get_idx(vAddr)
   }
@@ -482,7 +482,7 @@ class ICacheMainPipe(implicit p: Parameters) extends ICacheModule
 
       val info = Wire(Valid(new CorruptedInfo))
       info.valid        := metaCorrupt(portIdx) || dataCorrupt(portIdx)
-      info.bits.vAddr   := s2_vAddr(reqIdx)(portIdx)
+      info.bits.vAddr   := s2_vAddr(reqIdx)(portIdx).unGuard
       info.bits.wayMask := s2_wayMask(reqIdx)(portIdx)
       info.bits.isMeta  := metaCorrupt(portIdx)
       info.bits.isData  := dataCorrupt(portIdx)
diff --git a/src/main/scala/xiangshan/frontend/icache/ICachePrefetchPipe.scala b/src/main/scala/xiangshan/frontend/icache/ICachePrefetchPipe.scala
index d81969e4fba..2ac24621f6d 100644
--- a/src/main/scala/xiangshan/frontend/icache/ICachePrefetchPipe.scala
+++ b/src/main/scala/xiangshan/frontend/icache/ICachePrefetchPipe.scala
@@ -158,13 +158,18 @@ class ICachePrefetchPipe(implicit p: Parameters) extends ICacheModule
   // NOTE: in kunminghu-v3, Bpu/Ftq ensure that a single fetch request will not cross page,
   //       so we need only one Itlb port to get pAddr / itlbException,
   //       and we can simply use vAddr of first cacheline to send Itlb request.
+  private val itlbVAddr  = Mux(s1_needItlb, s1_readMetaVAddr(0), s0_readMetaVAddr(0))
+  private val itlbFullVa = itlbVAddr.signExt(XLEN).toUInt
+
   toItlb.valid             := s1_needItlb || s0_valid
   toItlb.bits              := DontCare
   toItlb.bits.size         := 3.U
-  toItlb.bits.vaddr        := Mux(s1_needItlb, s1_readMetaVAddr(0).toUInt, s0_readMetaVAddr(0).toUInt)
-  toItlb.bits.debug.pc     := Mux(s1_needItlb, s1_readMetaVAddr(0).toUInt, s0_readMetaVAddr(0).toUInt)
+  toItlb.bits.vaddr        := itlbVAddr.toUInt(VAddrBits - 1, 0)
+  toItlb.bits.debug.pc     := itlbFullVa
   toItlb.bits.cmd          := TlbCmd.exec
   toItlb.bits.no_translate := false.B
+  toItlb.bits.fullva       := itlbFullVa
+  toItlb.bits.checkfullva  := true.B
   fromItlb.ready           := true.B
   io.itlb.req_kill         := false.B
 
@@ -317,7 +322,7 @@ class ICachePrefetchPipe(implicit p: Parameters) extends ICacheModule
     port.bits.exceptionEntry.isForVSnonLeafPTE := s1_isForVSnonLeafPTE
 
     port.bits.entry.debug_ftqIdx.foreach(_ := s1_req(i).ftqIdx)
-    port.bits.entry.debug_startVAddr.foreach(_ := s1_req(i).startVAddr)
+    port.bits.entry.debug_startVAddr.foreach(_ := s1_req(i).startVAddr.unGuard)
 
     when(port.fire) {
       val waymasksVec = s1_reqMetaInfo(i).map(_.waymask.asTypeOf(Vec(nWays, Bool())))
diff --git a/src/main/scala/xiangshan/frontend/ifu/Bundles.scala b/src/main/scala/xiangshan/frontend/ifu/Bundles.scala
index b423f72c4c1..a51b6d54c4b 100644
--- a/src/main/scala/xiangshan/frontend/ifu/Bundles.scala
+++ b/src/main/scala/xiangshan/frontend/ifu/Bundles.scala
@@ -22,7 +22,8 @@ import utils.EnumUInt
 import xiangshan.cache.mmu.Pbmt
 import xiangshan.frontend.ExceptionType
 import xiangshan.frontend.FetchRequestBundle
-import xiangshan.frontend.PrunedAddr
+import xiangshan.frontend.GuardedPc
+import xiangshan.frontend.Pc
 import xiangshan.frontend.bpu.BranchAttribute
 import xiangshan.frontend.ftq.FtqPtr
 import xiangshan.frontend.ibuffer.IBufPtr
@@ -53,8 +54,8 @@ object PreDecodeFaultType extends EnumUInt(7) {
 /* ***** Ifu last half ***** */
 // record the situation in which fallThruAddr falls into the middle of an RVI inst
 class LastHalfEntry(implicit p: Parameters) extends IfuBundle {
-  val valid:    Bool       = Bool()
-  val middlePC: PrunedAddr = PrunedAddr(VAddrBits)
+  val valid:    Bool = Bool()
+  val middlePC: Pc   = Pc()
 }
 
 class InstrIndexEntry(implicit p: Parameters) extends IfuBundle {
@@ -65,14 +66,14 @@ class InstrIndexEntry(implicit p: Parameters) extends IfuBundle {
 class FetchBlock(implicit p: Parameters) extends IfuBundle {
   val valid:          Bool        = Bool()
   val ftqIdx:         FtqPtr      = new FtqPtr
-  val startVAddr:     PrunedAddr  = PrunedAddr(VAddrBits)
+  val startVAddr:     GuardedPc   = GuardedPc()
   val takenCfiOffset: Valid[UInt] = Valid(UInt(FetchBlockInstOffsetWidth.W))
   val range:          UInt        = UInt(FetchBlockInstNum.W)
   val size:           UInt        = UInt(log2Ceil(FetchBlockInstNum + 1).W)
 
-  val pcUpperBitsPlus1: UInt = UInt((VAddrBits - PcCutPoint).W)
+  val pcUpperBitsPlus1: UInt = UInt((GuardedVAddrBits - PcCutPoint).W)
 
-  def pcUpperBits: UInt = startVAddr(VAddrBits - 1, PcCutPoint)
+  def pcUpperBits: UInt = startVAddr(GuardedVAddrBits - 1, PcCutPoint)
 
   def fromICacheReq(req: MainPipeToIfuReq): FetchBlock = {
     valid            := req.valid
@@ -81,7 +82,7 @@ class FetchBlock(implicit p: Parameters) extends IfuBundle {
     takenCfiOffset   := req.takenCfiOffset
     range            := req.range
     size             := req.size
-    pcUpperBitsPlus1 := req.startVAddr(VAddrBits - 1, PcCutPoint) + 1.U
+    pcUpperBitsPlus1 := req.startVAddr(GuardedVAddrBits - 1, PcCutPoint) + 1.U
     this
   }
 }
@@ -144,14 +145,14 @@ class Instruction(implicit p: Parameters) extends IfuBundle with HasICacheParame
 }
 
 class PredCheckRedirect(implicit p: Parameters) extends IfuBundle {
-  val target:       PrunedAddr      = PrunedAddr(VAddrBits)
+  val target:       GuardedPc       = GuardedPc()
   val misIdx:       Valid[UInt]     = Valid(UInt(log2Ceil(IBufferEnqueueWidth).W))
   val taken:        Bool            = Bool()
   val invalidTaken: Bool            = Bool()
   val isRVC:        Bool            = Bool()
   val selectBlock:  Bool            = Bool()
   val attribute:    BranchAttribute = new BranchAttribute
-  val mispredPc:    PrunedAddr      = PrunedAddr(VAddrBits)
+  val mispredPc:    Pc              = Pc()
   val endOffset:    UInt            = UInt(FetchBlockInstOffsetWidth.W)
 }
 
@@ -181,9 +182,9 @@ class IfuRedirectInternal(implicit p: Parameters) extends IfuBundle {
   val instrCount:     UInt    = UInt(log2Ceil(FetchBlockInstNum + 1).W)
   val prevIBufEnqPtr: IBufPtr = new IBufPtr
   // A fallthrough does not always correspond to a half RVI instruction.
-  val isHalfInstr: Bool       = Bool()
-  val halfPc:      PrunedAddr = PrunedAddr(VAddrBits)
-  val halfData:    UInt       = UInt(16.W)
+  val isHalfInstr: Bool      = Bool()
+  val halfPc:      GuardedPc = GuardedPc()
+  val halfData:    UInt      = UInt(16.W)
 }
 
 class InstrCompactBundle(width: Int)(implicit p: Parameters) extends IfuBundle {
diff --git a/src/main/scala/xiangshan/frontend/ifu/FrontendTrigger.scala b/src/main/scala/xiangshan/frontend/ifu/FrontendTrigger.scala
index 1eaa33dc941..000ccb2536e 100644
--- a/src/main/scala/xiangshan/frontend/ifu/FrontendTrigger.scala
+++ b/src/main/scala/xiangshan/frontend/ifu/FrontendTrigger.scala
@@ -25,8 +25,8 @@ import xiangshan.MatchTriggerIO
 import xiangshan.TriggerAction
 import xiangshan.backend.fu.NewCSR.TriggerUtil
 import xiangshan.backend.fu.util.SdtrigExt
+import xiangshan.frontend.Pc
 import xiangshan.frontend.PreDecodeInfo
-import xiangshan.frontend.PrunedAddr
 
 // IFU trigger pre-marks instructions that may be executed.
 // Actual triggering is determined by the backend (pre-match stage).
@@ -36,7 +36,7 @@ class FrontendTrigger(implicit p: Parameters) extends IfuModule with SdtrigExt {
     val triggered:       Vec[UInt]                 = Output(Vec(IBufferEnqueueWidth, TriggerAction()))
 
     val pds: Vec[PreDecodeInfo] = Input(Vec(IBufferEnqueueWidth, new PreDecodeInfo))
-    val pc:  Vec[PrunedAddr]    = Input(Vec(IBufferEnqueueWidth, PrunedAddr(VAddrBits)))
+    val pc:  Vec[Pc]            = Input(Vec(IBufferEnqueueWidth, Pc()))
     val data: Vec[UInt] =
       if (HasCExtension) Input(Vec(IBufferEnqueueWidth + 1, UInt(16.W)))
       else Input(Vec(IBufferEnqueueWidth, UInt(32.W)))
diff --git a/src/main/scala/xiangshan/frontend/ifu/Helpers.scala b/src/main/scala/xiangshan/frontend/ifu/Helpers.scala
index e4434374b36..b7fb40fde28 100644
--- a/src/main/scala/xiangshan/frontend/ifu/Helpers.scala
+++ b/src/main/scala/xiangshan/frontend/ifu/Helpers.scala
@@ -18,6 +18,8 @@ package xiangshan.frontend.ifu
 import chisel3._
 import chisel3.util._
 import utility.SignExt
+import xiangshan.frontend.GuardedPc
+import xiangshan.frontend.GuardedPcInit
 import xiangshan.frontend.PrunedAddr
 import xiangshan.frontend.PrunedAddrInit
 import xiangshan.frontend.bpu.BranchAttribute
@@ -29,14 +31,14 @@ trait PreDecodeHelper extends HasIfuParameters {
     val rvcOffset = Cat(inst(12), inst(8), inst(10, 9), inst(6), inst(7), inst(2), inst(11), inst(5, 3), 0.U(1.W))
     val rviOffset = Cat(inst(31), inst(19, 12), inst(20), inst(30, 21), 0.U(1.W))
     val maxWidth  = rviOffset.getWidth
-    PrunedAddrInit(SignExt(Mux(isRvc, SignExt(rvcOffset, maxWidth), SignExt(rviOffset, maxWidth)), VAddrBits))
+    PrunedAddrInit(SignExt(Mux(isRvc, SignExt(rvcOffset, maxWidth), SignExt(rviOffset, maxWidth)), GuardedVAddrBits))
   }
 
   def getBrOffset(inst: UInt, isRvc: Bool): PrunedAddr = {
     val rvcOffset = Cat(inst(12), inst(6, 5), inst(2), inst(11, 10), inst(4, 3), 0.U(1.W))
     val rviOffset = Cat(inst(31), inst(7), inst(30, 25), inst(11, 8), 0.U(1.W))
     val maxWidth  = rviOffset.getWidth
-    PrunedAddrInit(SignExt(Mux(isRvc, SignExt(rvcOffset, maxWidth), SignExt(rviOffset, maxWidth)), VAddrBits))
+    PrunedAddrInit(SignExt(Mux(isRvc, SignExt(rvcOffset, maxWidth), SignExt(rviOffset, maxWidth)), GuardedVAddrBits))
   }
 }
 
@@ -72,8 +74,8 @@ trait IfuHelper extends HasIfuParameters with PreDecodeHelper {
     val blocks   = VecInit((0 until numBlocks).map(i => Mux(selectOH(i), Fill(blockSize, 1.U(1.W)), 0.U(blockSize.W))))
     Cat(blocks.reverse)
   }
-  def catPC(low: UInt, high: UInt, high1: UInt): PrunedAddr =
-    PrunedAddrInit(Mux(
+  def catPC(low: UInt, high: UInt, high1: UInt): GuardedPc =
+    GuardedPcInit(Mux(
       low(PcCutPoint),
       Cat(high1, low(PcCutPoint - 1, 0)),
       Cat(high, low(PcCutPoint - 1, 0))
@@ -86,11 +88,11 @@ trait IfuHelper extends HasIfuParameters with PreDecodeHelper {
       Cat(0.U(1.W), fetchBlock(0).startVAddr(PcCutPoint - 1, 0))
     ) + (instr.startOffset << 1)
 
-  def getInstrPc(instr: Instruction, fetchBlock: Vec[FetchBlock]): PrunedAddr = {
+  def getInstrPc(instr: Instruction, fetchBlock: Vec[FetchBlock]): GuardedPc = {
     val pcLower = getInstrPcLowerBits(instr, fetchBlock)
     Mux(
       instr.isCrossBlockInstr,
-      PrunedAddrInit(fetchBlock(1).startVAddr.toUInt - 2.U),
+      GuardedPcInit(fetchBlock(1).startVAddr.toUInt - 2.U),
       catPC(
         pcLower,
         Mux(instr.blockSel, fetchBlock(1).pcUpperBits, fetchBlock(0).pcUpperBits),
@@ -99,7 +101,7 @@ trait IfuHelper extends HasIfuParameters with PreDecodeHelper {
     )
   }
 
-  def catPC(lowVec: Vec[UInt], high: UInt, high1: UInt): Vec[PrunedAddr] =
+  def catPC(lowVec: Vec[UInt], high: UInt, high1: UInt): Vec[GuardedPc] =
     VecInit(lowVec.map(catPC(_, high, high1)))
 
   def cutICacheData(cacheline: UInt): Vec[UInt] = {
diff --git a/src/main/scala/xiangshan/frontend/ifu/Ifu.scala b/src/main/scala/xiangshan/frontend/ifu/Ifu.scala
index a7c48025541..4b444910f86 100644
--- a/src/main/scala/xiangshan/frontend/ifu/Ifu.scala
+++ b/src/main/scala/xiangshan/frontend/ifu/Ifu.scala
@@ -34,14 +34,13 @@ import xiangshan.frontend.ExceptionType
 import xiangshan.frontend.FetchToIBuffer
 import xiangshan.frontend.FrontendRedirect
 import xiangshan.frontend.FtqToIfuIO
+import xiangshan.frontend.GuardedPc
 import xiangshan.frontend.ICacheToIfuIO
 import xiangshan.frontend.IfuToBackendIO
 import xiangshan.frontend.IfuToFtqIO
 import xiangshan.frontend.IfuToInstrUncacheIO
 import xiangshan.frontend.InstrUncacheToIfuIO
 import xiangshan.frontend.PreDecodeInfo
-import xiangshan.frontend.PrunedAddr
-import xiangshan.frontend.PrunedAddrInit
 import xiangshan.frontend.bpu.BranchAttribute
 import xiangshan.frontend.ibuffer.IBufPtr
 import xiangshan.frontend.icache.PmpCheckBundle
@@ -211,7 +210,7 @@ class Ifu(implicit p: Parameters) extends IfuModule
   private val s1_prevIBufEnqPtr     = RegInit(0.U.asTypeOf(new IBufPtr))
   private val s1_prevEndIsHalfRvi   = RegEnable(s0_prevEndIsHalfRvi, s0_fire)
   private val s1_prevEndHalfRviData = RegInit(0.U(16.W))
-  private val s1_prevEndHalfRviPc   = RegInit(0.U.asTypeOf(PrunedAddr(VAddrBits)))
+  private val s1_prevEndHalfRviPc   = RegInit(0.U.asTypeOf(GuardedPc()))
 
   private val s1_instrData    = RegEnable(s0_icacheData.data, s0_fire)
   private val s1_icacheMetaIn = RegEnable(s0_icacheMeta, s0_fire)
@@ -302,7 +301,7 @@ class Ifu(implicit p: Parameters) extends IfuModule
   // backendRedirect has the highest priority
   when(backendRedirect) {
     s1_prevEndHalfRviData := 0.U
-    s1_prevEndHalfRviPc   := 0.U.asTypeOf(PrunedAddr(VAddrBits))
+    s1_prevEndHalfRviPc   := 0.U.asTypeOf(GuardedPc())
   }.elsewhen(wbRedirect.valid) {
     s1_prevEndHalfRviData := wbRedirect.halfData
     s1_prevEndHalfRviPc   := wbRedirect.halfPc
@@ -390,7 +389,7 @@ class Ifu(implicit p: Parameters) extends IfuModule
   dontTouch(s2_blockSel)
 
   private val s2_alignedPdInfoVec     = Wire(Vec(IBufferEnqueueWidth, new PreDecodeInfo))
-  private val s2_alignedJumpOffsetVec = Wire(Vec(IBufferEnqueueWidth, PrunedAddr(VAddrBits)))
+  private val s2_alignedJumpOffsetVec = Wire(Vec(IBufferEnqueueWidth, GuardedPc()))
   s2_alignedInstrVec.zipWithIndex.foreach { case (instr, i) =>
     val jalOffset = getJalOffset(instr.data, instr.isRvc)
     val brOffset  = getBrOffset(instr.data, instr.isRvc)
@@ -411,12 +410,12 @@ class Ifu(implicit p: Parameters) extends IfuModule
   /* ** unache state handle ** */
   private val uncacheBusy = RegInit(false.B)
   // For uncache cross-page instr, the real PC is in the prev fetch block.
-  private val uncachePc = RegInit(0.U.asTypeOf(PrunedAddr(VAddrBits)))
+  private val uncachePc = RegInit(0.U.asTypeOf(GuardedPc()))
   // Uncache cross-page may hit seq fetch or mispred, check required.
   private val uncacheResendCheck = RegInit(false.B)
   when(s2_flush) {
     uncacheBusy := false.B
-    uncachePc   := 0.U.asTypeOf(PrunedAddr(VAddrBits))
+    uncachePc   := 0.U.asTypeOf(GuardedPc())
   }.elsewhen(uncacheUnit.io.req.fire) {
     uncacheBusy := true.B
     uncachePc   := Mux(s2_prevEndIsHalfRvi, s2_prevEndHalfPc, s2_alignedInstrPcVec(s2_alignShiftNum))
@@ -474,19 +473,23 @@ class Ifu(implicit p: Parameters) extends IfuModule
   dontTouch(s2_fixedInstrValid)
 
   /* ** frontend Trigger  ** */
-  frontendTrigger.io.pds             := s2_alignedPdInfoVec
-  frontendTrigger.io.pc              := s2_alignedInstrPcVec
+  frontendTrigger.io.pds := s2_alignedPdInfoVec
+  frontendTrigger.io.pc := VecInit(
+    s2_alignedInstrPcVec.map(_.unGuard)
+  )
   frontendTrigger.io.data            := 0.U.asTypeOf(Vec(IBufferEnqueueWidth + 1, UInt(16.W)))
   frontendTrigger.io.frontendTrigger := io.frontendTrigger
   private val s2_alignTriggered = frontendTrigger.io.triggered
 
   /* ** send to IBuffer ** */
-  io.toIBuffer.valid               := s2_toIBufferValid
-  io.toIBuffer.bits.instrs         := s2_expandedInstrDataVec
-  io.toIBuffer.bits.valid          := s2_alignedInstrValid
-  io.toIBuffer.bits.enqEnable      := s2_fixedInstrValid
-  io.toIBuffer.bits.isRvc          := s2_expandedInstrVec.map(_.isRvc)
-  io.toIBuffer.bits.pc             := s2_alignedInstrPcVec // for debug
+  io.toIBuffer.valid          := s2_toIBufferValid
+  io.toIBuffer.bits.instrs    := s2_expandedInstrDataVec
+  io.toIBuffer.bits.valid     := s2_alignedInstrValid
+  io.toIBuffer.bits.enqEnable := s2_fixedInstrValid
+  io.toIBuffer.bits.isRvc     := s2_expandedInstrVec.map(_.isRvc)
+  io.toIBuffer.bits.pc := VecInit(
+    s2_alignedInstrPcVec.map(_.unGuard)
+  ) // for debug
   io.toIBuffer.bits.prevIBufEnqPtr := s2_prevIBufEnqPtr
   io.toIBuffer.bits.ftqPtr.zipWithIndex.foreach { case (ftqPtr, i) =>
     ftqPtr := Mux(s2_blockSel(i), s2_fetchBlock(1).ftqIdx, s2_fetchBlock(0).ftqIdx)
@@ -586,7 +589,7 @@ class Ifu(implicit p: Parameters) extends IfuModule
     s2_valid && io.toIBuffer.ready && s2_reqIsUncache && !backendRedirect && (s2_uncacheCanGo || uncacheNeedResend)
   uncacheFlushWb.bits.canTrain  := false.B
   uncacheFlushWb.bits.ftqIdx    := s2_fetchBlock(0).ftqIdx
-  uncacheFlushWb.bits.pc        := s2_fetchBlock(0).startVAddr.toUInt
+  uncacheFlushWb.bits.pc        := s2_fetchBlock(0).startVAddr.toUInt(VAddrBits - 1, 0)
   uncacheFlushWb.bits.taken     := false.B
   uncacheFlushWb.bits.ftqOffset := uncacheMisEndOffset.bits
   uncacheFlushWb.bits.isRVC     := uncacheIsRvc
@@ -604,7 +607,7 @@ class Ifu(implicit p: Parameters) extends IfuModule
       uncacheRvcExpander.io.out.bits
     )
 
-    io.toIBuffer.bits.pc(s2_alignShiftNum)                    := uncachePc
+    io.toIBuffer.bits.pc(s2_alignShiftNum)                    := uncachePc.unGuard
     io.toIBuffer.bits.isRvc(s2_alignShiftNum)                 := uncacheIsRvc
     io.toIBuffer.bits.instrEndOffset(s2_alignShiftNum).offset := Mux(uncacheIsRvc || s2_prevEndIsHalfRvi, 0.U, 1.U)
 
@@ -662,7 +665,7 @@ class Ifu(implicit p: Parameters) extends IfuModule
   private val checkFlushWb = {
     val b         = Wire(Valid(new FrontendRedirect))
     val ftqIdx    = VecInit(wbAlignFetchBlock.map(_.ftqIdx))
-    val startAddr = VecInit(wbAlignFetchBlock.map(_.startVAddr.toUInt))
+    val startAddr = VecInit(wbAlignFetchBlock.map(_.startVAddr.toUInt(VAddrBits - 1, 0)))
     val attribute = checkerRedirect.bits.attribute
     val canTrain  = attribute.isDirect || attribute.isReturn
     b.valid          := wbValid && checkerRedirect.valid
diff --git a/src/main/scala/xiangshan/frontend/ifu/PreDecode.scala b/src/main/scala/xiangshan/frontend/ifu/PreDecode.scala
index 57aa4f361f8..cb94935b61e 100644
--- a/src/main/scala/xiangshan/frontend/ifu/PreDecode.scala
+++ b/src/main/scala/xiangshan/frontend/ifu/PreDecode.scala
@@ -19,8 +19,8 @@ import chisel3._
 import chisel3.util._
 import org.chipsalliance.cde.config.Parameters
 import utility.XSDebug
+import xiangshan.frontend.Pc
 import xiangshan.frontend.PreDecodeInfo
-import xiangshan.frontend.PrunedAddr
 import xiangshan.frontend.bpu.BranchAttribute
 
 class PreDecode(implicit p: Parameters) extends IfuModule with PreDecodeHelper {
@@ -33,7 +33,7 @@ class PreDecode(implicit p: Parameters) extends IfuModule with PreDecodeHelper {
     class PreDecodeResp(implicit p: Parameters) extends IfuBundle {
       val pd:         Vec[PreDecodeInfo] = Vec(IBufferEnqueueWidth, new PreDecodeInfo)
       val instr:      Vec[UInt]          = Vec(IBufferEnqueueWidth, UInt(32.W))
-      val jumpOffset: Vec[PrunedAddr]    = Vec(IBufferEnqueueWidth, PrunedAddr(VAddrBits))
+      val jumpOffset: Vec[Pc]            = Vec(IBufferEnqueueWidth, Pc())
     }
 
     val req:  Valid[PreDecodeReq] = Flipped(ValidIO(new PreDecodeReq))
diff --git a/src/main/scala/xiangshan/frontend/ifu/PredChecker.scala b/src/main/scala/xiangshan/frontend/ifu/PredChecker.scala
index 0662bce29c9..45f27d04bb6 100644
--- a/src/main/scala/xiangshan/frontend/ifu/PredChecker.scala
+++ b/src/main/scala/xiangshan/frontend/ifu/PredChecker.scala
@@ -25,17 +25,17 @@ import utility.ParallelPriorityEncoder
 import utility.XSPerfAccumulate
 import utils.SeqUtils.prefixOr
 import xiangshan.ValidUndirectioned
+import xiangshan.frontend.GuardedPc
 import xiangshan.frontend.PreDecodeInfo
-import xiangshan.frontend.PrunedAddr
 import xiangshan.frontend.bpu.BranchAttribute
 
 class PredChecker(implicit p: Parameters) extends IfuModule {
   class PredCheckerIO extends IfuBundle {
     class PredCheckerReq(implicit p: Parameters) extends IfuBundle {
       val instrVec:      Vec[Instruction]   = Vec(IBufferEnqueueWidth, new Instruction)
-      val jumpOffsetVec: Vec[PrunedAddr]    = Vec(IBufferEnqueueWidth, PrunedAddr(VAddrBits))
+      val jumpOffsetVec: Vec[GuardedPc]     = Vec(IBufferEnqueueWidth, GuardedPc())
       val pdInfoVec:     Vec[PreDecodeInfo] = Vec(IBufferEnqueueWidth, new PreDecodeInfo)
-      val instrPcVec:    Vec[PrunedAddr]    = Vec(IBufferEnqueueWidth, PrunedAddr(VAddrBits))
+      val instrPcVec:    Vec[GuardedPc]     = Vec(IBufferEnqueueWidth, GuardedPc())
     }
 
     class PredCheckerResp(implicit p: Parameters) extends IfuBundle {
@@ -125,12 +125,12 @@ class PredChecker(implicit p: Parameters) extends IfuModule {
   mispredIdx.valid := ParallelOR(stage1Fault)
   mispredIdx.bits  := ParallelPriorityEncoder(stage1Fault)
 
-  private val seqTargets = VecInit((0 until IBufferEnqueueWidth).map(i =>
-    instrPcVec(i) + Mux(pdInfoVec(i).isRVC || invalidTaken(i), 2.U, 4.U)
-  ))
+  private val seqTargets = VecInit(pdInfoVec.zipWithIndex.map { case (pd, i) =>
+    instrPcVec(i) + Mux(pd.isRVC || invalidTaken(i), 2.U, 4.U)
+  })
 
   private val jumpTargets = VecInit(pdInfoVec.zipWithIndex.map { case (pd, i) =>
-    (instrPcVec(i) + jumpOffsetVec(i)).asTypeOf(PrunedAddr(VAddrBits))
+    instrPcVec(i) + jumpOffsetVec(i)
   })
 
   private val fixedIsJump =
@@ -175,7 +175,7 @@ class PredChecker(implicit p: Parameters) extends IfuModule {
   io.resp.stage2Out.checkerRedirect.bits.attribute    := Mux(invalidTakenNext, BranchAttribute.None, finalAttributeNext)
   io.resp.stage2Out.checkerRedirect.bits.selectBlock  := finalSelectBlockNext
   io.resp.stage2Out.checkerRedirect.bits.invalidTaken := invalidTakenNext
-  io.resp.stage2Out.checkerRedirect.bits.mispredPc    := finalPcNext
+  io.resp.stage2Out.checkerRedirect.bits.mispredPc    := finalPcNext.unGuard
   // FIXME: Not a reliable block-end marker; special cases may have only half a branch predicted.(invalidTaken)
   io.resp.stage2Out.checkerRedirect.bits.endOffset := endOffsetNext
 
diff --git a/src/main/scala/xiangshan/frontend/simfrontend/SimFrontend.scala b/src/main/scala/xiangshan/frontend/simfrontend/SimFrontend.scala
index 7a36d3ac182..c233822d1eb 100644
--- a/src/main/scala/xiangshan/frontend/simfrontend/SimFrontend.scala
+++ b/src/main/scala/xiangshan/frontend/simfrontend/SimFrontend.scala
@@ -267,7 +267,7 @@ class SimFrontendInlinedImp(outer: FrontendInlined) extends FrontendInlinedImpBa
 
   io.backend.fromFtq.wen     := fetchHelper.io.out_ftqPackData(6)
   io.backend.fromFtq.ftqIdx  := fetchHelper.io.out_ftqPackData(5, 0)
-  io.backend.fromFtq.startPc := PrunedAddrInit(fetchHelper.io.out_ftqPc)
+  io.backend.fromFtq.startPc := GuardedPcInit(fetchHelper.io.out_ftqPc(GuardedVAddrBits - 1, 0))
 
   XSPerfAccumulate("all_redirect", io.backend.toFtq.redirect.valid)
   XSPerfAccumulate("mispred_redirect", io.backend.toFtq.redirect.valid && io.backend.toFtq.redirect.bits.isMisPred)
diff --git a/src/test/scala/xiangshan/frontend/FrontendTrigger.scala b/src/test/scala/xiangshan/frontend/FrontendTrigger.scala
index 3f8c03e74e8..6978ff0eb54 100644
--- a/src/test/scala/xiangshan/frontend/FrontendTrigger.scala
+++ b/src/test/scala/xiangshan/frontend/FrontendTrigger.scala
@@ -7,7 +7,7 @@ import org.scalatest.matchers.must.Matchers
 import top.DefaultConfig
 import utility.{LogUtilsOptions, LogUtilsOptionsKey}
 import xiangshan.{DebugOptionsKey, XSCoreParameters, XSCoreParamsKey}
-import xiangshan.frontend.PrunedAddrInit
+import xiangshan.frontend.PcInit
 
 
 class FrontendTriggerTest extends AnyFlatSpec with Matchers with ChiselSim {
@@ -38,7 +38,7 @@ class FrontendTriggerTest extends AnyFlatSpec with Matchers with ChiselSim {
         m.io.frontendTrigger.tUpdate.bits.tdata.matchType.poke(3.U)
         m.io.frontendTrigger.tUpdate.bits.tdata.tdata2.poke("h1234_567f".U)
         m.io.pc.zipWithIndex.map { case (pc, i) =>
-          pc.poke(PrunedAddrInit((0x1234_5676 + 2 * i).U))
+          pc.poke(PcInit((0x1234_5676 + 2 * i).U(pc.length.W)))
         }
         for (_ <- 0 until 4) { m.clock.step() }
         m.io.triggered.zipWithIndex.map { case (action, i) =>
```
