A later element can report a fault before element 0 and trim vl. If element 0 then faults, the load must trap with the original vl, but the merge buffer passes the trimmed value to writeback.

Restore vl from originVl when recording the element 0 exception. If element 0 succeeds, the trim from a later fault still applies.

Fixes #7016
