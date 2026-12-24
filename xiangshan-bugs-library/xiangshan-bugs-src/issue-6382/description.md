## Problem
unalignQueue can only accept the address of the oldest cross-page unaligned store that is ready. Therefore, if a cross-page unaligned store is not the oldest, it cannot be completed.

In the current design, even if a non-oldest cross-page unaligned store cannot be completed, it will still inject a tail into s0.

Injecting an unaligned tail into s0 has side effects. At this point, normal store requests in s0 will be retried.

This may cause a non-oldest cross-page unaligned store to inject a tail into s0, leading to continuous retries of the oldest cross-page unaligned store, resulting in a deadlock.

## Solution
Non-oldest cross-page unaligned stores are killed in s1 and retried.

## Additional Work
Organized the cases where illegalIssue is killed in s1, unifying the logic. `fire` includes `kill`, so `nukeQueryReqValid`, `updateLFSTValid` and other valid signals do not need `&legalIssue`
