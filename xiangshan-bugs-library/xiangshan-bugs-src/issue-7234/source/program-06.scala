     val maskWithexceptionMask = io.fromPipeline.map{ x=>
       Mux(
         TriggerAction.isExp(x.bits.trigger) || TriggerAction.isDmode(x.bits.trigger),
         ~x.bits.vecTriggerMask,
         Fill(x.bits.mask.getWidth, !ExceptionNO.selectByFuAndUnSelect(x.bits.exceptionVec, fuCfg, Seq(breakPoint)).asUInt.orR)
       ).asUInt & x.bits.mask
     }
