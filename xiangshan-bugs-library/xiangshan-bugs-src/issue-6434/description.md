Extend the existing vector store partial replay mechanism to unit-stride stores.

`VMergeBuffer` now records missed unit-stride flows by their original `splitIndex`, retains the merge-buffer entry during replay, and feeds the replay mask back to the issue queue.

`VSplit` keeps the replay mask separate from the original access mask. The original `flowMask` still determines the byte mask and store data, while `vecReplayFlowMask` only selects which split should be reissued. 

This prevents completed unit-stride flows from being reissued and avoids cross-page flows repeatedly competing for the same TLB/GPA resource.
