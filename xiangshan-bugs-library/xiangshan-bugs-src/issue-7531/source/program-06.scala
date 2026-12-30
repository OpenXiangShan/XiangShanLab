    replay_req(i).bits.mask := Mux(
      s1_vecReplay.isvec,
      s1_vecReplay.mask,
      genVWmask(replay_req_vaddr, replay_req_size)
    )
