// src/main/scala/xiangshan/cache/mmu/Repeater.scala:298-302
    for (i <- 0 until LdExuCnt) {
      hintIO.req(i).id := enqidx(i)
      hintIO.req(i).full := !canenq(i) || ptwResp_ReqMatchVec(i)
      hintIO.req(i).tlbWaitRob := false.B
    }
