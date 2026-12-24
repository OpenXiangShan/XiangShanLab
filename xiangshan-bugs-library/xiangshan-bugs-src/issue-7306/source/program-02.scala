// src/main/scala/xiangshan/mem/lsqueue/VirtualLoadQueue.scala:232-234
    when (vecLdCommit(i) && isvec(i)) {
      committed(i) := true.B
    }
