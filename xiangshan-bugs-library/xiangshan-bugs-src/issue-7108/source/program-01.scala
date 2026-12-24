// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1262-1263
  val s2_exception = s2_vecActive &&
                    (s2_trigger_debug_mode || ExceptionNO.selectByFu(s2_exception_vec, LduCfg).asUInt.orR)
