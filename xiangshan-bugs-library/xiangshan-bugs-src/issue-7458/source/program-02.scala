   when (rxrsp.bits.opcode === CompDBIDResp || rxrsp.bits.opcode === Comp) {
     denied := denied || rxrsp.bits.respErr === RespErrEncodings.NDERR || rxrsp.bits.respErr === RespErrEncodings.DERR
     // TODO: d_corrupt is reserved and must be 0 in TileLink
   }
   ...
   io.resp.bits.denied := denied
   io.resp.bits.corrupt := isRead && corrupt
