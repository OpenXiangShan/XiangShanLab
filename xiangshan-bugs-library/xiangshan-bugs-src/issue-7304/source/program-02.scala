// src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala:1047-1051
  io.mainpipe_info.s2_valid := s2_valid && s2_req.miss
  io.mainpipe_info.s2_miss_id := s2_req.miss_id
  io.mainpipe_info.s2_replay_to_mq := s2_can_go_to_mq_no_data
  io.mainpipe_info.s2_evict_BtoT_way := s2_can_go_to_mq_evict_fail
  io.mainpipe_info.s2_next_evict_way := PriorityEncoderOH(~io.btot_ways_for_set)
