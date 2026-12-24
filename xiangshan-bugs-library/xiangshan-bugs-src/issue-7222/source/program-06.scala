     val hasException = io.splitLoadResp.bits.vecActive &&
       ExceptionNO.selectByFu(io.splitLoadResp.bits.uop.exceptionVec, LduCfg).asUInt.orR || TriggerAction.isDmode(io.splitLoadResp.bits.uop.trigger)
     ...
     when (hasException || isUncache) {
       ...
       req.vaddr := io.splitLoadResp.bits.vaddr
       req.fullva := io.splitLoadResp.bits.fullva
       req.vaNeedExt := io.splitLoadResp.bits.vaNeedExt
       req.paddr := io.splitLoadResp.bits.paddr
       req.gpaddr := io.splitLoadResp.bits.gpaddr
       req.isForVSnonLeafPTE := io.splitLoadResp.bits.isForVSnonLeafPTE
       req.isHyper := io.splitLoadResp.bits.isHyper
     }
