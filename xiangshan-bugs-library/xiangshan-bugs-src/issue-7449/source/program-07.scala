  // PageTableWalker.scala:1111-1115 (LLPTW proceeds to final HPTW on structurally valid VS leaf)
  val vsStagePf = ptes(index).isPf(0.U, s1Pbmte) || !ptes(index).isLeaf()
  val gStagePf = ptes(index).isStage1Gpf(io.csr.hgatp.mode) && !vsStagePf
  state(i) := Mux(entries(i).req_info.s2xlate === allStage && !(vsStagePf || gStagePf),
                  state_last_hptw_req, ...)

  // MMUBundle.scala:83-86
  def applyS2(item: HptwResp) = {
    this.pf := item.gpf
    this.af := item.gaf
