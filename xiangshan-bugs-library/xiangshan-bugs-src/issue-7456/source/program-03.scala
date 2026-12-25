// src/main/scala/xiangshan/cache/mmu/PageTableCache.scala:873-883
  def updateL0BitmapReg(l0BitmapReg: Vec[Vec[Vec[UInt]]], tran2D: Vec[UInt]) = {
    for (i <- 0 until l2tlbParams.l0nSets) {
      for (j <- 0 until l2tlbParams.l0nWays) {
        when (tran2D(i)(j) === 0.U) {
          for (k <- 0 until tlbcontiguous) {
            l0BitmapReg(i)(j)(k) := 0.U
          }
        }
      }
    }
  }
