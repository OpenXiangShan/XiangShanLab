// src/main/scala/openncb/logical/NCBUpstreamRXREQ.scala:391-425
    def funcGetOrderMask(size: UInt): UInt = {
        MuxLookup(size, 0.U)(Seq(
            CHIFieldSize.Size1B .U  -> "b111111".U(6.W),
            CHIFieldSize.Size2B .U  -> "b111110".U(6.W),
            CHIFieldSize.Size4B .U  -> "b111100".U(6.W),
            CHIFieldSize.Size8B .U  -> "b111000".U(6.W),
            CHIFieldSize.Size16B.U  -> "b110000".U(6.W),
            CHIFieldSize.Size32B.U  -> "b100000".U(6.W),
            CHIFieldSize.Size64B.U  -> "b000000".U(6.W)
        ))
    }
...
        case EnumAXIMasterOrder.WriteAddress => {
            io.addressOrderAllocate.en      := logicTransactionWrite
            io.addressOrderAllocate.strb    := io.freeListAllocate.strb
            io.addressOrderAllocate.addr    := regRXREQ.flit.Addr.get
            io.addressOrderAllocate.mask    := funcGetOrderMask(regRXREQ.flit.Size.get)
        }
