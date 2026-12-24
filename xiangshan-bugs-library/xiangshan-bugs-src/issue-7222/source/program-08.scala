     req.uop.trigger := Mux(io.splitLoadResp.bits.vecActive || TriggerAction.isDmode(io.splitLoadResp.bits.uop.trigger),
                            io.splitLoadResp.bits.uop.trigger, TriggerAction.None)
