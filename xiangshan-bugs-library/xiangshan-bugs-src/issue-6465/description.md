When execute 0x400072d7 (vsetvli with vtype[10] set), vl is 1 instead of 0.

This bug is because when VsetDecoder detect a illegal vtype, it generate uop uvset_ill. But uvset_ill is regarded as vsetivli, and it interpret the input imm as {uimm[4:0], vtypei[9:0]}. However, as a vsetvli inst, it generate imm as {vtypei[10:0]}, so the bit 1 in vtypei[10] became the 1 in uimm and is passed as vl.

This commit add a input for uvset_ill and therefore fix this issue.
