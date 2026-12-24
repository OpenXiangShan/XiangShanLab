// src/main/scala/xiangshan/mem/vector/VMergeBuffer.scala:356-360
  for (i <- 0 until uopSize){
    when(allocated(i) && entries(i).allReady() && !needCancel(i)){
      uopFinish(i) := true.B
    }
  }
