// src/main/scala/xiangshan/backend/rob/Rab.scala:255-263
  for (i <- 0 until RabCommitWidth) {
    val valid = (state === s_special_walk) && vecLoadExcp.valid && io.commits.commitValid(i)
    io.toVecExcpMod.logicPhyRegMap(i).valid := RegNext(valid)
    io.toVecExcpMod.logicPhyRegMap(i).bits match {
      case x =>
        x.lreg := RegEnable(io.commits.info(i).ldest, valid)
        x.preg := RegEnable(io.commits.info(i).pdest, valid)
    }
  }
