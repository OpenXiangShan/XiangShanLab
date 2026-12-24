// src/main/scala/openncb/logical/NCBUpstreamRXREQ.scala:575-578
        case EnumAXIMasterOrder.None => {
            io.queueAllocate.bits.order.valid   := false.B
            io.queueAllocate.bits.order.index   := DontCare
        }
