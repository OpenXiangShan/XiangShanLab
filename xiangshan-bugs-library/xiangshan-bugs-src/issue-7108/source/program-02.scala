// src/main/scala/xiangshan/mem/pipeline/LoadUnit.scala:1373-1375
    s2_real_exceptionVec(hardwareError) := (s2_exception_vec(hardwareError) ||
    s2_fwd_frm_d_chan && s2_d_corrupt && !s2_d_denied ||
    s2_fwd_data_valid && s2_fwd_frm_mshr && s2_mshr_corrupt && !s2_mshr_denied) && !s2_prf
