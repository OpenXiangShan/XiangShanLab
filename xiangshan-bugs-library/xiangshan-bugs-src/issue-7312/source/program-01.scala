// src/main/scala/coupledL2/RequestBuffer.scala:103-107
  val buffer = RegInit(VecInit(Seq.fill(entries)(0.U.asTypeOf(new ReqEntry))))
  val issueArb = Module(new TwoLevelRRArbiter(new ReqEntry, entries))
  ArbPerf(issueArb, "issueArb")
  val chosenQ = Module(new Queue(new ChosenQBundle(entries), entries = 1, pipe = true, flow = false))
  val chosenQValid = chosenQ.io.deq.valid
