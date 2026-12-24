// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1555
  io.dcache.s2_kill := s2_pmp.ld || s2_pmp.st || s2_actually_uncache || s2_kill
