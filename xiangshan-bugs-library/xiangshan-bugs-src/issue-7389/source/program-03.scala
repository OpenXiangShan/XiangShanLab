// src/main/scala/xiangshan/backend/vector/Exu.scala:203-209
val fuOutValidOH: Seq[Bool] = fus.flatMap(_.out.ex.map(_.valid))
val simultaneousOutCnt = PopCount(fuOutValidOH)

assert(
  simultaneousOutCnt <= 1.U,
  s"${param.name} produced multiple Exu outputs in one cycle"
)
