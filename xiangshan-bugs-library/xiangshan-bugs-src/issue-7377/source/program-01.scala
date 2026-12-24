// src/main/scala/openncb/logical/NCBUpstreamRXREQ.scala:482-512
    io.queueAllocate.bits.op.chi.Comp.barrier.CHICancelOrAXIBresp   := (
        logicTransactionWrite
    ) && {
        if (paramCHI.issue == EnumCHIIssue.B)
            (!CHIFieldMemAttr.EWA.is(regRXREQ) && (
                (paramNCB.axiMasterOrder == EnumAXIMasterOrder.None ).B ||
                (paramNCB.writeNoError   == false                   ).B))
        else
            (!CHIFieldMemAttr.EWA.is(regRXREQ) || (
                (paramNCB.axiMasterOrder == EnumAXIMasterOrder.None ).B ||
                (paramNCB.writeNoError   == false                   ).B))
    }

    // allocate CHI operation 'DBIDResp'
    io.queueAllocate.bits.op.chi.DBIDResp.valid := (
        logicTransactionWrite
    ) && !io.queueAllocate.bits.op.chi.CompDBIDResp.valid

    // allocate CHI operation 'CompDBIDResp'
    io.queueAllocate.bits.op.chi.CompDBIDResp.valid := (
        logicTransactionWrite
    ) && (paramNCB.writeNoError            == true ).B &&
         (paramNCB.writeCompPreferSeperate == false).B && (
        (CHIFieldMemAttr.EWA.is(regRXREQ)) || (paramNCB.axiMasterOrder != EnumAXIMasterOrder.None).B
    )
