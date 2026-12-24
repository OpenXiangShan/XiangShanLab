// StoreQueue.scala:1219-1221, 1225 (dequeue)
val exceptionValid = if(i == 0) hasException(rdataPtrExt(0).value) else {
  hasException(rdataPtrExt(i).value) || (isVec(ptr) && isVec(rdataPtrExt(i-1).value) && !previousVecLastFlow &&
    hasException(rdataPtrExt(i-1).value) && uop(rdataPtrExt(i).value).robIdx === uop(rdataPtrExt(i-1).value).robIdx)
}
val vecHasExceptionFlagValid = vecExceptionFlag.valid && isVec(ptr) && vecExceptionFlag.bits.robIdx === uop(ptr).robIdx && !previousVecLastFlow
