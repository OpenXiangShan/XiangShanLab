  private val vldS6RobWb: Seq[Seq[ValidIO[Exu.ToRob]]] = in.fromMem.vldS3RobWb.map { iqWB => iqWB.map {
    exuWB => Pipe(exuWB, 3)
  }}
