# Commit Log
- Issue: #6695
- Issue URL: https://github.com/OpenXiangShan/XiangShan/pull/6695
- Issue state: closed
- Tested RTL commit: -
- Related PR: #6695
- PR URL: https://github.com/OpenXiangShan/XiangShan/pull/6695
- Changed files: 2
- Additions: 8
- Deletions: 5

## Files
- `src/main/scala/xiangshan/cache/mmu/MMUBundle.scala`
- `src/main/scala/xiangshan/cache/mmu/PageTableCache.scala`

## Diff
```diff
diff --git a/src/main/scala/xiangshan/cache/mmu/MMUBundle.scala b/src/main/scala/xiangshan/cache/mmu/MMUBundle.scala
index 64232c4a8a3..51b9a5585c3 100644
--- a/src/main/scala/xiangshan/cache/mmu/MMUBundle.scala
+++ b/src/main/scala/xiangshan/cache/mmu/MMUBundle.scala
@@ -896,7 +896,8 @@ class PteBundle(implicit p: Parameters) extends PtwBundle{
     val pm = Wire(new PtePermBundle)
     pm.d := perm.d
     pm.a := perm.a
-    pm.g := perm.g
+    // V = 0 makes G a don't-care; it does not create a global mapping.
+    pm.g := perm.g && perm.v
     pm.u := perm.u
     pm.x := perm.x
     pm.w := perm.w
@@ -1017,7 +1018,7 @@ class PtwEntry(tagLen: Int, hasPerm: Boolean = false, hasLevel: Boolean = false,
     tag := vpn(vpnLen - 1, vpnLen - tagLen)
     pbmt := pte.asTypeOf(new PteBundle().cloneType).pbmt
     ppn := pte.asTypeOf(new PteBundle().cloneType).getPPN()
-    perm.map(_ := pte.asTypeOf(new PteBundle().cloneType).perm)
+    perm.map(_ := pte.asTypeOf(new PteBundle().cloneType).getPerm())
     when (s2xlate === onlyStage2) {
       // g bit in G-stage PTEs should be ignored by hardware
       perm.map(_.g := false.B)
@@ -1119,7 +1120,7 @@ class PtwEntries(num: Int, tagLen: Int, level: Int, hasPerm: Boolean, ReservedBi
       ps.ppns(i) := pte.getPPN()
       ps.vs(i)   := (pte.canRefill(levelUInt, s2xlate, pbmte, mode) && (if (hasPerm) pte.isLeaf() else !pte.isLeaf())) || (if (hasPerm) pte.onlyPf(levelUInt, s2xlate, pbmte) else false.B)
       ps.onlypf(i) := pte.onlyPf(levelUInt, s2xlate, pbmte)
-      ps.perms.map(_(i) := pte.perm)
+      ps.perms.map(_(i) := pte.getPerm())
       when (s2xlate === onlyStage2) {
         // g bit in G-stage PTEs should be ignored by hardware
         ps.perms.map(_(i).g := false.B)
diff --git a/src/main/scala/xiangshan/cache/mmu/PageTableCache.scala b/src/main/scala/xiangshan/cache/mmu/PageTableCache.scala
index 8e9148e85e0..f8b4088864b 100644
--- a/src/main/scala/xiangshan/cache/mmu/PageTableCache.scala
+++ b/src/main/scala/xiangshan/cache/mmu/PageTableCache.scala
@@ -1006,7 +1006,8 @@ class PtwCache()(implicit p: Parameters) extends XSModule with HasPtwConst with
     )
     ptwl0replace.access(l0RefillIdx, l0VictimWay)
     l0v := l0v | l0RfvOH
-    l0g := l0g & ~l0RfvOH | Mux(Cat(memPtes.map(_.perm.g)).andR && refill.req_info_dup(0).s2xlate =/= onlyStage2, l0RfvOH, 0.U)
+    l0g := l0g & ~l0RfvOH | Mux(Cat(memPtes.map(pte => pte.perm.g && pte.perm.v)).andR &&
+      refill.req_info_dup(0).s2xlate =/= onlyStage2, l0RfvOH, 0.U)
     l0h(l0RefillIdx)(l0VictimWay) := refill_h(0)
     if (HasBitmapCheck) {updateL0BitmapReg(l0BitmapReg, Tran2D(~l0RfvOH))}
     l0asids(l0RefillIdx)(l0VictimWay) := XORFold(l0Wasid, l2tlbParams.hashAsidWidth)
@@ -1044,7 +1045,8 @@ class PtwCache()(implicit p: Parameters) extends XSModule with HasPtwConst with
     )
     spreplace.access(spRefillIdx)
     spv := spv | spRfOH
-    spg := spg & ~spRfOH | Mux(memPte(0).perm.g && refill.req_info_dup(0).s2xlate =/= onlyStage2, spRfOH, 0.U)
+    spg := spg & ~spRfOH | Mux(memPte(0).perm.g && memPte(0).perm.v &&
+      refill.req_info_dup(0).s2xlate =/= onlyStage2, spRfOH, 0.U)
     sph(spRefillIdx) := refill_h(0)
 
     for (i <- 0 until l2tlbParams.spSize) {
```
