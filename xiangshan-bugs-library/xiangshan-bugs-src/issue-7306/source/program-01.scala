// src/main/scala/xiangshan/mem/vector/VSplit.scala:525-526
class VLSplitBufferImp(implicit p: Parameters) extends VSplitBuffer(isVStore = false){
  io.out.bits.uop.lqIdx := issueUop.lqIdx + splitIdx
