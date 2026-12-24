// src/main/scala/xiangshan/backend/decode/DecodeUnitComp.scala:1763-1764
      csBundle.head.waitForward := isUsSegment
      csBundle(numOfUop - 1.U).blockBackward := isUsSegment
