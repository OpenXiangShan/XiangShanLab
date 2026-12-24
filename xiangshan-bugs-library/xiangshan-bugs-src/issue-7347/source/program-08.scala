// src/main/scala/xiangshan/backend/VecExcpDataMergeModule.scala:486-486
  o.status.busy := DelayN(state.isOneOf(State.waitRab, State.mergeVd, State.mvOldVd), 1)
