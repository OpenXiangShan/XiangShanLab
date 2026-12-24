// src/main/scala/xiangshan/cache/dcache/mainpipe/MainPipe.scala:906-909
  io.meta_write.valid := s3_fire && update_meta
  io.meta_write.bits.idx := s3_idx
  io.meta_write.bits.way_en := s3_way_en
  io.meta_write.bits.meta.coh := new_coh
