After #6237, a critical path is introduced: bpu t0_ready -> ubtb t0_target -> t1_hitTargetSame

This PR moves hit-checking logic to t1 and remove t1->t0 forward logic
