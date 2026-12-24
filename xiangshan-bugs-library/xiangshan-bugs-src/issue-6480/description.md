When an unaligned load head replays through S4, its replay record
reaches LoadQueueReplay later than an ordinary load. The corresponding
TLB hint or DCache refill wakeup can therefore arrive before the record
is enqueued, leaving it blocked after completion.

Retain the previous TLB hint and an additional cycle of DCache wakeup
history. Mark S4-delayed unaligned-head records in LoadUnit and allow
only those records to consume the retained responses, preventing
ordinary loads from matching stale TLB or MSHR IDs.
