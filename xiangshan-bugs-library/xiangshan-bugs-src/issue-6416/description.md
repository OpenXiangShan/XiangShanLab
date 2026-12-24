Follow-up #5996, with the initial 2-fetch implementation, the second fetch block is never touched and can result in wrong PLRU state.

This PR refactors ICacheReplacer for better parameterization support and adds a second touch port to it.

Could have slight timing risk:
- the original path: state(reg) -> gen_next_state(touch) -> gen_next_state(victim) -> state
  - in which touch is directly from ICacheMainPipe
- now becomes: state(reg) -> gen_next_state(touch0) -> gen_next_state(touch1) -> gen_next_state(victim) -> state
  - in which touch is from ICacheMainPipe, following by a `VecRotate` i.e. `Mux1H`
but should be fine as MainBtb has 4 in-serial gen_next_state and works fine.
