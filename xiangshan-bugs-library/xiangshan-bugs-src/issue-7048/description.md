The NC first pass can mark its virtual load queue slot complete before its data returns. If the slot is reused, the late writeback can mark the next occupant committed. Defer updateAddrValid until the NC data pass or a terminating exception.

Fixes OpenXiangShan/XiangShan#7029
