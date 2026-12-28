// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1336-1339
  val s2_troublem        = !s2_exception &&
                           (!s2_uncache || s2_nc_with_data) &&
                           !s2_prf &&
                           !s2_in.delayedLoadError
