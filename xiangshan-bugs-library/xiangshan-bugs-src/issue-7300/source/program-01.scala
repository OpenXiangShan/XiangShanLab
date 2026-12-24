   io.wb.bits.hasData := writeback_data && !s3_tag_error_wb
   io.wb.bits.dirty := s3_coh === ClientStates.Dirty
   io.wb.bits.data := s3_data.asUInt
   io.wb.bits.corrupt := s3_tag_error_wb || s3_data_error_wb
