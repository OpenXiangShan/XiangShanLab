Prevent a reused `Uncache` SID from overwriting a load's buffered data and error flags while it waits for writeback.

Align the delayed `RAR` release valid and address by registering them separately, removing the unintended extra valid stage.

Validation: static review and git diff --check; no build or simulation.
