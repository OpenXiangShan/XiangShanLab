   val s0_ldCancel = LoadShouldCancel(s0.bits.common.loadDependency, io.ldCancel)
   when (s0.fire && !s1_flush && !s0_ldCancel) {
     s1_valid := true.B
   }.otherwise {
     s1_valid := false.B
   }
