// IPrefetch.scala#L471-L474
from_bpu_s1_flush := s1_valid && !s1_isSoftPrefetch && io.flushFromBpu.shouldFlushByStage3(s1_req_ftqIdx)
s1_flush          := io.flush || from_bpu_s1_flush
io.itlbFlushPipe := s1_flush
