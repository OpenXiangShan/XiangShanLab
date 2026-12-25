val af = (!onlyS2 && perm.af) || ((onlyS2 || allS2xlate) && g_perm.af)
...
io.out.excp.pf.ld    := (ldPf || ldUpdate) && s1_valid && !af && !isFakePte && !isNonLeaf
io.out.excp.pf.st    := (stPf || stUpdate) && s1_valid && !af && !isFakePte && !isNonLeaf
io.out.excp.pf.instr := (instrPf || instrUpdate) && s1_valid && !af && !isFakePte && !isNonLeaf
