  val s2_s4_redirect = RegNextWithEnable(s1_s3_redirect)
  private val writeBackRedirects = Seq(s1_s3_redirect, s2_s4_redirect)
...
  private val delayedNotFlushedWriteBack = io.fromWB.wbData.map(x => {
    val valid = x.valid
    val killedByOlder = x.bits.robIdx.needFlush(writeBackRedirects)
    val delayed = Wire(Valid(new WriteBackRobBundle(x.bits.params, backendParams)))
    delayed.valid := GatedValidRegNext(valid && !killedByOlder)
