// Sbuffer.scala:898-903 (kunminghu-v3 @ b16357d26a84)
when (activeMask(i) && !cohTimeOutMask(i)) {
  cohCount(i) := cohCount(i) + 1.U
}
