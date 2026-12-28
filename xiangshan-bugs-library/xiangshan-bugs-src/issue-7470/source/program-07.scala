  when(io.en && io.wmode && wmask_legal && (io.addr(11,3) === 0.U)) {
    key_id := io.wdata(4,0)
    mode := io.wdata(6,5)
    tweak_flage := io.wdata(7)
    key_init_req := io.wdata(63).asBool
  }
...
  val keyTable = Module(new KeyTable())
    keyTable.io.write_req.keyid := io.keyextend_req.bits.keyid
    keyTable.io.write_req.enc_mode := io.keyextend_req.bits.enc_mode
...
  when(io.keyextend_req.bits.tweak_flage) {
    reg_tweak_round_keys(reg_count_round) := data_after_round(31, 0)
    keyTable.io.write_req.keyid_valid := false.B
  }.otherwise {
    keyTable.io.write_req.keyid_valid := current
  }
