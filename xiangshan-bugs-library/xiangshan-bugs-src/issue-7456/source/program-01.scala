// src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:565-574
    if (HasBitmapCheck) {
      l0bitmapreg := RegEnable(RegEnable(l0BitmapReg(ridx), stageReq.fire), stageDelay(1).fire)
      // cause llptw will trigger bitmapcheck
      // add a coniditonal logic
      // (s2x_info =/= allStage || ishptw)
      hit := Mux(bitmapEnable && (s2x_info =/= allStage || ishptw), ParallelOR(hitVec) && l0bitmapreg(hitWay)(pte_index) === 1.U, ParallelOR(hitVec))
      when (bitmapEnable && (s2x_info =/= allStage || ishptw) && ParallelOR(hitVec) && l0bitmapreg(hitWay)(pte_index) === 0.U) {
        jmp_bitmap_check := true.B
      }
    } else {
