## Summary

NC load request buffered under backpressure could survive a redirect after leaving UncacheEntry, causing stale writebacks.

Add redirect flushing to the NC output pipeline registers. Select the incoming ROB index on input handshake and the buffered ROB index otherwise
