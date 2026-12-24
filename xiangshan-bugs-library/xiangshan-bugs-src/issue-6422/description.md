## Summary

This PR improves load replay performance and shortens several critical paths in the `MemBlock`. It reduces `LoadQueueReplay` latency, accelerates forward-fail and TLB-miss scheduling, re-times L2 hint handling, optimizes `DCache` and `Uncache` request timing paths, and adds detailed performance counters for replay and ROB-head analysis.

  ## Key Changes

  ### Load Replay Optimization

  - Reduce the `LRQ` replay pipeline from three stages to two.
  - Use bank-local one-hot selection and registered `uop` snapshots to shorten replay selection and metadata read paths.
  - Preserve redirect and flush cancellation behavior in the shortened pipeline.
  - Delay wakeup signals locally to keep store, refill, MMIO, and NC data aligned with the earlier replay request.
  - Allow forward-fail entries to become non-blocking when the corresponding store-data wakeup or `StoreQueue` write is already visible.
  - Add forward-fail fast replay using the current and previous store-data write windows.

  ### L2 and TLB Hint Handling

  - Re-timing L2 hint handling so the hint first unblocks the matching `DCache-miss` entry and normal `LRQ` selection occurs in the following cycle.
  - Preserve the original GrantData alignment:
      - Original: hint selects in cycle N, replay reaches the Load Pipeline in N+2.
      - New: hint unblocks in cycle N, selection occurs in N+1, and replay still reaches the Load Pipeline in N+2.

  - Add a fast `TLB` hint generated directly from the stage-2 `PTW` response.
  - Use the fast hint to wake and select matching TLB-miss replays while retaining the original TLB hint as a fallback.

  ### Timing Optimization

  - Replace the load bank-conflict replay arbiter with a two-level round-robin arbiter.
  - Isolate bank-conflict fast-replay arbitration from unrelated replay causes.
  - Simplify the load nuke-query request path while retaining precise cancellation in the following stage.
  - Add skid buffers to the `DCache MainPipe` and `Uncache` request paths to break long ready paths.
  - Preserve `Uncache` flush and drain semantics for requests already accepted by the skid buffer.
  - Move the reusable skid-buffer implementation into the common memory utilities and add enqueue gating and occupancy tracking.
  - Register `Uncache` exception outputs and `PrefetcherMonitor` inputs.
  - Simplify `VirtualLoadQueue` commit-count generation using a priority encoder.

  ### StoreQueue Optimization

  - Use the `Virtual StoreQueue` valid-entry count for force-write decisions so the threshold reflects the queue state visible to the virtual queue.

  ### Performance Counters

  - Add per-cause `LRQ` release count, residence latency, overflow, ROB-head release, and ROB-head blocked-cycle counters.
  - Cover all replay causes, including `TLB` miss, `DCache` miss/replay, bank conflict, forward fail, memory ambiguity, RAR/RAW rejection, nuke, uncache.
  - Add counters for successful `SQ/SBuffer` forwarding, partial/full forwarding, successful load writeback, and `LRQ` memory-ambiguity replay outcomes.
  - Add ROB-head load execute-fail counters grouped by load entrance.
  - Add ROB-head store-address and store-data writeback counters.
  - Add counters for forward-fail entries that are immediately unblocked or sent through fast replay.


## performance 

<img width="489" height="813" alt="image" src="https://github.com/user-attachments/assets/f647c366-f7eb-44dc-9246-6f00dd80d987" />

base: https://github.com/OpenXiangShan/XiangShan/actions/runs/32923421199

new: https://github.com/OpenXiangShan/XiangShan/actions/runs/32923457139
