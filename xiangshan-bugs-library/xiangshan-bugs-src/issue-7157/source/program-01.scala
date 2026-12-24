val firstEmpty = mem(enqIndex(i)).bits.branches.indexWhere(!_.valid)
val branchSlot = mem(enqIndex(i)).bits.branches(firstEmpty + PopCount(hitPrevious(i)))
