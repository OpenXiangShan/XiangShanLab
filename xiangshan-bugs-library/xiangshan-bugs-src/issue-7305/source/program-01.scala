// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1037-1038
  s1_out.nc := (s1_nc || Pbmt.isNC(s1_pbmt)) && !s1_prf
  s1_out.mmio := Pbmt.isIO(s1_pbmt)
