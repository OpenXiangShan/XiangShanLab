This PR extends elaborated  TopDown analysis with a ROB-head-centered bottleneck attribution
flow. It uses the oldest in-flight instruction as the key observation point,
tracks its issue/readiness/cancel/resource state, and attributes exposed
performance loss to the dominant bottleneck during that instruction's lifetime.

The oldest unfinished instruction in the ROB is often the point where internal
pipeline bottlenecks become visible: it can block commit and delay ROB, physical
register, issue queue, and other resource release. Observing the ROB head gives a
direct signal for identifying where performance loss is exposed.

Since multiple stall events may overlap in the same cycle, this PR avoids simply
summing every event duration. Instead, it divides the ROB-head instruction
lifetime into time slices and attributes each slice to the dominant bottleneck,
so the final accounting better matches the actual exposed performance-loss
cycles.

- Classify ROB-head stalls into execution not-ready, issue delay, issue cancel,
  not-issued, memory, and other resource-related categories.
- Track source-ready and ideal issue timing to identify issue-delay contribution.
- Track cancel source and multi-cancel contribution by source, avoiding repeated
  over-counting when events overlap.
- Support TopDown collection across uniform and distributed issue queues.
- Move part of ROB/IQ TopDown collection to DPI-C to reduce compile overhead.
- Add ROB-head FP wait counters and Intel Topdown/ROB-head analysis scripts.
- Fix memory stall attribution using replay allocation, SQ full, and SBuffer full
  signals.
- Update top-down README and bump the difftest submodule.
