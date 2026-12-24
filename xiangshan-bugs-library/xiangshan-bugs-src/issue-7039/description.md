A younger store hit can bypass an outstanding miss to the same physical line (different alias) and be overwritten by its later refill. Check valid MSHRs and allocation/merge pipeline entries across all aliases before advancing.

Replay conflicting hits through Sbuffer and release S2 so probes and refills can make progress.

Fixes #6996
