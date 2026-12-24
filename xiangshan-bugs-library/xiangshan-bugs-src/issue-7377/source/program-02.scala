// src/main/scala/openncb/logical/NCBUpstreamRXREQ.scala:532-535
    io.queueAllocate.bits.op.axi.WriteAddress.valid     := logicTransactionWrite
    io.queueAllocate.bits.op.axi.WriteAddress.barrier.CHIWriteBackData := {
        (paramNCB.writeNoError == true).B && !uDecoder.is(WriteNoSnpFull)
    } || paramNCB.axiAWAfterFirstData.B
