Initialize Sbuffer load-forward pipeline regs to avoid X on first forward after reset.

  valid_tag_match_reg / inflight_tag_match_reg (and optionally mask/data candidates) are plain RegEnable(..., forward.valid) without reset values. Before the first forward.valid, Mux1H select stays X, so forwardMask becomes X and pollutes LoadUnit.s2_full_fwd, LQR replay select, and later MissQueue GrantAck state.

Problem

  On first Sbuffer forward after reset, uninitialized RegEnables feed X into Mux1H, producing X on forwardMask and downstream replay/MSHR control.

  Fix

  Give these forward pipeline registers explicit RegInit / RegEnable(_, init, en) (sel regs required; candidate regs recommended).
