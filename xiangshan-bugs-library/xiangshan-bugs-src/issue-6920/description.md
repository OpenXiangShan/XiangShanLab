After a sub-predictor is disabled and re-enabled, MBTB s0/s1 stop advancing while the BPU keeps fetching. The stale s2 prediction was computed with the old startPc, producing a negative fetch range and truncated ICache data.
- Track s1/s2 validity with ValidHold, clear it on !io.enable, and gate the exposed predictions and hit mask with s2_valid.
- Add a position-mismatch assertion in ICacheMainPipe's s0 debug checks.
