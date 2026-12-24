VBTB exposes only the earliest matching branch during prediction. Training can still hit a hidden branch and suppress MBTB allocation, causing repeated prediction misses.

Suppress MBTB writes for VBTB residency only when the mispredicted branch was exposed during prediction and remains resident at training time. Pass all NumWay + 1 metadata entries to AlignBank to distinguish VBTB prediction hits from SRAM hits.

Only write conditional branch payloads when actually taken, since not-taken resolves carry the sequential next PC rather than the branch target. Apply this guard to both MBTB and VBTB while preserving counter training and IFU invalidation requests with attribute=None.
