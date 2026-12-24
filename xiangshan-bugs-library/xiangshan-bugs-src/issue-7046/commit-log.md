# Commit Log
- Issue: #7046
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/7046
- Issue state: closed
- Tested RTL commit: -
- Related PR: #7046
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/7046
- Changed files: 4
- Additions: 49
- Deletions: 9

## Files
- `src/main/scala/xiangshan/cache/mmu/MMUBundle.scala`
- `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala`
- `src/main/scala/xiangshan/cache/mmu/TLB.scala`
- `src/main/scala/xiangshan/cache/mmu/TLBStorage.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/cache/mmu/MMUBundle.scala b/src/main/scala/xiangshan/cache/mmu/MMUBundle.scala
index 6ebd317ae55..02192edaf17 100644
--- a/src/main/scala/xiangshan/cache/mmu/MMUBundle.scala
+++ b/src/main/scala/xiangshan/cache/mmu/MMUBundle.scala
@@ -450,6 +450,7 @@ object Pbmt {
 
 class TlbStorageIO(nSets: Int, nWays: Int, ports: Int, nDups: Int = 1)(implicit p: Parameters) extends MMUIOBaseBundle {
   val multiHit = Output(Bool())
+  val resetMultiHit = Input(Bool())
   val r = new Bundle {
     val req = Vec(ports, Flipped(DecoupledIO(new Bundle {
       val vpn = Output(UInt(vpnLen.W))
@@ -495,6 +496,7 @@ class TlbStorageIO(nSets: Int, nWays: Int, ports: Int, nDups: Int = 1)(implicit
 
 class TlbStorageWrapperIO(ports: Int, q: TLBParameters, nDups: Int = 1)(implicit p: Parameters) extends MMUIOBaseBundle {
   val multiHit = Output(Bool())
+  val resetMultiHit = Input(Bool())
   val r = new Bundle {
     val req = Vec(ports, Flipped(DecoupledIO(new Bundle {
       val vpn = Output(UInt(vpnLen.W))
diff --git a/src/main/scala/xiangshan/cache/mmu/PageTableCache.scala b/src/main/scala/xiangshan/cache/mmu/PageTableCache.scala
index 6cbbfb3d2f7..b893525570f 100644
--- a/src/main/scala/xiangshan/cache/mmu/PageTableCache.scala
+++ b/src/main/scala/xiangshan/cache/mmu/PageTableCache.scala
@@ -1016,6 +1016,20 @@ class PtwCache()(implicit p: Parameters) extends XSModule with HasPtwConst with
   }
   val l0Wvpn = refill.req_info_dup(0).vpn
   val l0Wasid = Mux(refill.req_info_dup(0).s2xlate =/= noS2xlate, io.csr_dup(0).vsatp.asid, io.csr_dup(0).satp.asid)
+  val l0WhashVpn = XORFold(l0Wvpn(vpnLen - 1, vpnLen - PtwL0TagLen), l2tlbParams.hashVpnWidth)
+  val l0WhashVmid = XORFold(io.csr_dup(0).hgatp.vmid, l2tlbParams.hashAsidWidth)
+  // Hash matches conservatively evict old sector copies without reading SRAM tags
+  // Ignore ASID so that mixed global and local sectors cannot leave an overlapping copy
+  val l0RefillClearMask = VecInit((0 until l2tlbParams.l0nSets).map { set =>
+    VecInit((0 until l2tlbParams.l0nWays).map { way =>
+      val sameSet = l0RefillIdx === set.U
+      val sameVpn = l0vpns(set)(way) === l0WhashVpn
+      val sameStage = l0h(set)(way) === refill_h(0)
+      val sameVmid = refill_h(0) === noS2xlate || l0vmids(set)(way) === l0WhashVmid
+      sameSet && sameVpn && sameStage && sameVmid
+    }).asUInt
+  }).asUInt
+  val l0ValidAfterRefill = (l0v & ~l0RefillClearMask) | l0RfvOH
   l0Wdata.gen(
     vpn = l0Wvpn,
     asid = l0Wasid,
@@ -1035,14 +1049,14 @@ class PtwCache()(implicit p: Parameters) extends XSModule with HasPtwConst with
       waymask = l0VictimWayOH
     )
     ptwl0replace.access(l0RefillIdx, l0VictimWay)
-    l0v := l0v | l0RfvOH
+    l0v := l0ValidAfterRefill
     l0g := l0g & ~l0RfvOH | Mux(Cat(memPtes.map(pte => pte.perm.g && pte.perm.v)).andR &&
       refill.req_info_dup(0).s2xlate =/= onlyStage2, l0RfvOH, 0.U)
     l0h(l0RefillIdx)(l0VictimWay) := refill_h(0)
     if (HasBitmapCheck) {updateL0BitmapReg(l0BitmapReg, Tran2D(~l0RfvOH))}
     l0asids(l0RefillIdx)(l0VictimWay) := XORFold(l0Wasid, l2tlbParams.hashAsidWidth)
-    l0vmids(l0RefillIdx)(l0VictimWay) := XORFold(io.csr_dup(0).hgatp.vmid, l2tlbParams.hashAsidWidth)
-    l0vpns(l0RefillIdx)(l0VictimWay) := XORFold(l0Wvpn(vpnLen - 1, vpnLen - PtwL0TagLen), l2tlbParams.hashVpnWidth)
+    l0vmids(l0RefillIdx)(l0VictimWay) := l0WhashVmid
+    l0vpns(l0RefillIdx)(l0VictimWay) := l0WhashVpn
 
     for (i <- 0 until l2tlbParams.l0nWays) {
       l0RefillPerf(i) := i.U === l0VictimWay
@@ -1050,7 +1064,8 @@ class PtwCache()(implicit p: Parameters) extends XSModule with HasPtwConst with
   }
   XSDebug(l0Refill, p"[l0 refill] refillIdx:0x${Hexadecimal(l0RefillIdx)} victimWay:${l0VictimWay} victimWayOH:${Binary(l0VictimWayOH)} rfvOH(in UInt):${Cat(l0RefillIdx, l0VictimWay)}\n")
   XSDebug(l0Refill, p"[l0 refill] refilldata:0x${l0Wdata}\n")
-  XSDebug(l0Refill, p"[l0 refill] l0v:${Binary(l0v)} -> ${Binary(l0v | l0RfvOH)}\n")
+  XSDebug(l0Refill, p"[l0 refill] l0v:${Binary(l0v)} -> ${Binary(l0ValidAfterRefill)} " +
+    p"clear:${Binary(l0RefillClearMask)}\n")
   XSDebug(l0Refill, p"[l0 refill] l0g:${Binary(l0g)} -> ${Binary(l0g & ~l0RfvOH | Mux(Cat(memPtes.map(_.perm.g)).andR, l0RfvOH, 0.U))}\n")
 
 
diff --git a/src/main/scala/xiangshan/cache/mmu/TLB.scala b/src/main/scala/xiangshan/cache/mmu/TLB.scala
index dc6abfc6d6f..4d84ead1515 100644
--- a/src/main/scala/xiangshan/cache/mmu/TLB.scala
+++ b/src/main/scala/xiangshan/cache/mmu/TLB.scala
@@ -264,6 +264,7 @@ class TLB(Width: Int, nRespDups: Int = 1, Block: Seq[Boolean], q: TLBParameters)
   refill_to_mem := DontCare
   val entries = Module(new TlbStorageWrapper(Width, q, nRespDups))
   entries.io.base_connect(sfence, csr, csr.satp)
+  entries.io.resetMultiHit := (if (q.fetchi) Cat(flush_pipe).orR else redirect.valid)
   if (q.outReplace) { io.replace <> entries.io.replace }
   val pfClear = if (q.fetchi) Cat(flush_pipe).orR else Mux(need_gpa, need_gpa_robidx.needFlush(redirect), redirect.valid && !need_gpa_wire)
   entries.io.pfClear := pfClear
diff --git a/src/main/scala/xiangshan/cache/mmu/TLBStorage.scala b/src/main/scala/xiangshan/cache/mmu/TLBStorage.scala
index 289c3ca3e29..86e865877ec 100644
--- a/src/main/scala/xiangshan/cache/mmu/TLBStorage.scala
+++ b/src/main/scala/xiangshan/cache/mmu/TLBStorage.scala
@@ -113,7 +113,7 @@ class TLBFA(
   val redirectPfClearVec = VecInit(entries.map(e => pfClearEnable && io.pfClear && hasPf(e)))
   val hwPrefetchPfVec = VecInit(entries.map(e => hasPf(e) && e.entryFromHwPrefetch))
 
-  for (i <- 0 until ports) {
+  val portMultiHits = (0 until ports).map { i =>
     val req = io.r.req(i)
     val resp = io.r.resp(i)
     val access = io.access(i)
@@ -151,13 +151,27 @@ class TLBFA(
       (a: (Bool, Bool), b: (Bool, Bool)) =>
         (a._1 || b._1, a._2 || b._2 || (a._1 && b._1))
     )
+    // After 16 consecutive failed multi-hit lookups, use the legacy merged result until redirect
+    // Before fallback, normal storage hits reset the count; idle and ordinary misses hold it
+    val multiHitCount = RegInit(0.U(5.W))
+    val allowMultiHit = multiHitCount(4)
+    when (io.resetMultiHit) {
+      multiHitCount := 0.U
+    }.elsewhen (resp.valid && !allowMultiHit) {
+      when (resp.bits.hit) {
+        multiHitCount := 0.U
+      }.elsewhen (multiHit && !rejectedHit) {
+        multiHitCount := multiHitCount + 1.U
+      }
+    }
     // Sector tlb may trigger multi-hit, see def "wbhit"
     XSPerfAccumulate(s"port${i}_multi_hit", resp.valid && multiHit)
-    multiHits(i).valid := resp.valid && multiHit
+    multiHits(i).valid := resp.valid && multiHit && !allowMultiHit
     multiHits(i).bits := multiHitVec
 
     resp.valid := RegNext(req.valid)
-    resp.bits.hit := anyHit && !multiHit && !rejectedHit
+    resp.bits.hit := anyHit && (!multiHit || allowMultiHit) && !rejectedHit
+    XSPerfAccumulate(s"port${i}_multi_hit_fallback", resp.valid && multiHit && allowMultiHit && !rejectedHit)
     val reqVpn   = RegNext(vpn)
     val pbmt     = entries.map(_.pbmt)
     val gpbmt    = entries.map(_.g_pbmt)
@@ -185,7 +199,7 @@ class TLBFA(
     }
 
     access.sets := get_set_idx(vpn_reg(vpn_reg.getWidth - 1, sectortlbwidth), nSets) // no use
-    access.touch_ways.valid := resp.valid && resp.bits.hit
+    access.touch_ways.valid := resp.valid && resp.bits.hit && !multiHit
     access.touch_ways.bits := OHToUInt(hitVecReg)
 
     resp.bits.hit.suggestName("hit")
@@ -194,6 +208,8 @@ class TLBFA(
     resp.bits.g_pbmt.suggestName("g_pbmt")
     resp.bits.perm.suggestName("perm")
     resp.bits.g_perm.suggestName("g_perm")
+
+    multiHit -> multiHitVec
   }
 
   when (io.w.valid) {
@@ -207,7 +223,12 @@ class TLBFA(
   val w_hit_vec = VecInit(entries.zip(v).zipWithIndex.map{case ((e, vi), i) =>
     e.wbhit(io.w.bits.data, Mux(io.w.bits.data.s2xlate =/= noS2xlate, io.csr.vsatp.asid, io.csr.satp.asid), io.csr.hgatp.vmid, s2xlate = io.w.bits.data.s2xlate) && vi && !clearMask(i)
   })
-  XSError(io.w.valid && (w_hit_vec.asUInt & ~multiHitMask).orR, s"${parentName} refill, duplicate with existing entries")
+  // Detected conflicts remain exempt when fallback stops invalidating them
+  val multiHitConflicts = VecInit(portMultiHits.zip(io.r.resp).map {
+    case ((multiHit, multiHitVec), resp) => Mux(resp.valid && multiHit, multiHitVec, 0.U(nWays.W))
+  })
+  XSError(io.w.valid && (w_hit_vec.asUInt & ~ParallelOR(multiHitConflicts)).orR,
+    s"${parentName} refill, duplicate with existing entries")
 
   val refill_vpn_reg = RegEnable(io.w.bits.data.s1.entry.tag, io.w.valid)
   val refill_wayIdx_reg = RegEnable(io.w.bits.wayIdx, io.w.valid)
@@ -434,6 +455,7 @@ class TlbStorageWrapper(ports: Int, q: TLBParameters, nDups: Int = 1)(implicit p
     SoftTLB = coreParams.softTLB
   )
   io.multiHit := page.multiHit
+  page.resetMultiHit := io.resetMultiHit
 
   for (i <- 0 until ports) {
     page.r_req_apply(
```
