val s3_amo_tl_error = s3_l2_error_wb.asUInt.orR || s3_flag_error_beu.asUInt.orR
// in the loop over the banks (lines 699-727)
val wmask = Mux(s3_req.word_idx === i.U && !s3_amo_tl_error, ~0.U(wordBytes.W), 0.U(wordBytes.W))
// SC: the mask of s3_sc_data_merged(i), which is assigned at line 708 and again at line 799
Mux(s3_req.word_idx === i.U && !s3_sc_fail && !s3_amo_tl_error, s3_req.amo_mask, 0.U(wordBytes.W))
// AMOCAS
val l_select = !s3_cas_fail && !s3_amo_tl_error && s3_req.word_idx === i.U
val h_select = !s3_cas_fail && !s3_amo_tl_error && s3_req.cmd === M_XA_CASQ && ...
