// MainBtbAlignBank.scala:335-351 (kunminghu-v3 @ b16357d26a84)
t1_meta.zipWithIndex.foreach { case (meta, i) =>
  val hitMask = t1_branches.map { branch =>
    branch.valid && branch.bits.attribute.isConditional && meta.position === branch.bits.cfiPosition // <-- missing meta.rawHit!
  }
  ...
  t1_counterWayMask(i) := entryOverridden || hitMask.reduce(_ || _)
}
private val t1_actualTakenMask = VecInit(t1_meta.map { meta =>
  val hitMask = t1_branches.map(branch =>
    branch.valid && meta.position === branch.bits.cfiPosition && meta.rawHit && branch.bits.taken // <-- checks meta.rawHit
  )
  ...
})
