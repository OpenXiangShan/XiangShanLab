// src/main/scala/openncb/logical/NCBUpstreamRXREQ.scala:550-573
    io.addressOrderQuery.addr   := regRXREQ.flit.Addr.get
    io.addressOrderQuery.mask   := funcGetOrderMask(regRXREQ.flit.Size.get)
...
        case EnumAXIMasterOrder.WriteAddress => {
            io.queueAllocate.bits.order.valid   := io.addressOrderQuery.resultValid
            io.queueAllocate.bits.order.index   := io.addressOrderQuery.resultIndex
        }
