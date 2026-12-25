val rawAf = (!onlyS2 && perm.af) ||
  ((onlyS2 || allS2xlate) && g_perm.af)

val vsLeaf = perm.v.get && !perm.pf && !perm.af && (perm.r || perm.x)
val vsLeafPf = allS2xlate && s1_valid && vsLeaf &&
  (ldPf || ldUpdate || stPf || stUpdate || instrPf || instrUpdate)
val af = rawAf && !vsLeafPf
